import AppKit
import CryptoKit
import Observation
import PomiCore

/// Procura versões novas nas releases do GitHub, baixa, confere e troca o app.
/// A troca só acontece ao encerrar, para nunca interromper um foco.
@MainActor @Observable
final class Updater {
    static let shared = Updater()
    nonisolated static let repository = "oLuqueJs/Pomi"

    enum State: Equatable {
        case idle, checking, current
        case downloading(String)
        case ready(String)
        case failed(String)
    }
    private(set) var state = State.idle

    @ObservationIgnored private var staged: URL?
    @ObservationIgnored private var relaunch = false
    @ObservationIgnored private var loop: Task<Void, Never>?

    /// Versão completa, com o sufixo de pré-release que o macOS não aceita em CFBundleShortVersionString.
    /// Builds de desenvolvimento não têm a chave e nunca se atualizam.
    let installed = (Bundle.main.object(forInfoDictionaryKey: "PomiVersion") as? String).flatMap(Version.init)

    private var busy: Bool {
        switch state { case .checking, .downloading: true; default: false }
    }

    func startAutomaticChecks(enabled: @escaping @MainActor () -> Bool) {
        guard installed != nil, loop == nil else { return }
        loop = Task {
            try? await Task.sleep(for: .seconds(8))
            while !Task.isCancelled {
                if enabled() { await check() }
                try? await Task.sleep(for: .seconds(24 * 3600), tolerance: .seconds(1800))
            }
        }
    }

    func check() async {
        guard !busy, staged == nil else { return }
        guard let installed else { state = .failed("Este é um build de desenvolvimento, que não se atualiza."); return }
        state = .checking
        do {
            var request = URLRequest(url: URL(string: "https://api.github.com/repos/\(Self.repository)/releases/latest")!)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            let release = try JSONDecoder().decode(Release.self, from: try await Self.fetch(request))
            guard let version = release.version else { throw Problem("A resposta do GitHub não traz uma versão válida.") }
            guard version > installed else { state = .current; return }

            let app = Bundle.main.bundleURL
            guard !app.path.contains("/AppTranslocation/"), FileManager.default.isWritableFile(atPath: app.deletingLastPathComponent().path),
                  FileManager.default.isWritableFile(atPath: app.path)
            else { throw Problem("Mova o Pomi para a pasta Aplicativos para receber a versão \(version).") }

            state = .downloading("\(version)")
            staged = try await Self.download(release, version, replacing: app)
            state = .ready("\(version)")
        } catch is CancellationError {
            state = .idle
        } catch let e as Problem {
            state = .failed(e.message)
        } catch is URLError {
            state = .failed("Sem conexão com o GitHub. Tente de novo mais tarde.")
        } catch {
            state = .failed("Não foi possível atualizar: \(error.localizedDescription)")
        }
    }

    #if DEBUG
    /// `POMI_UPDATE=1`: verifica, mostra o resultado e reinicia se houver versão nova.
    func debugRun() async {
        await check()
        print("atualização:", state); fflush(stdout)
        if case .ready = state { restart() } else { NSApp.terminate(nil) }
    }
    #endif

    func restart() {
        relaunch = true
        NSApp.terminate(nil)
    }

    /// Chamado quando o app está encerrando. Se a troca falhar, o app atual continua no lugar.
    func installIfReady() {
        let app = Bundle.main.bundleURL
        if let staged {
            _ = try? FileManager.default.replaceItemAt(app, withItemAt: staged)
            try? FileManager.default.removeItem(at: staged.deletingLastPathComponent())
            self.staged = nil
        }
        guard relaunch else { return }
        // Espera este processo sair para abrir o novo.
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", #"while kill -0 "$0" 2>/dev/null; do sleep 0.1; done; exec /usr/bin/open "$1""#,
                       "\(ProcessInfo.processInfo.processIdentifier)", app.path]
        try? p.run()
    }

    // MARK: Download e conferência, fora da thread principal

    private struct Problem: Error {
        let message: String
        init(_ m: String) { message = m }
    }

    /// Sem cookies nem cache: o GitHub recebe só o pedido.
    private nonisolated static let session = URLSession(configuration: .ephemeral)

    private nonisolated static func fetch(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await session.data(for: request)
        try expectOK(response)
        return data
    }

    private nonisolated static func expectOK(_ response: URLResponse) throws {
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else { throw Problem("O GitHub respondeu com o erro \(code). Tente de novo mais tarde.") }
    }

    private nonisolated static func download(_ release: Release, _ version: Version, replacing app: URL) async throws -> URL {
        #if arch(arm64)
        let arch = "arm64"
        #else
        let arch = "x86_64"
        #endif
        guard let (archive, sums) = release.package(repository: repository, arch: arch) else {
            throw Problem("A versão \(version) não tem um pacote para este Mac.")
        }
        let list = String(decoding: try await fetch(URLRequest(url: sums.url)), as: UTF8.self)
        let (temp, response) = try await session.download(for: URLRequest(url: archive.url))
        defer { try? FileManager.default.removeItem(at: temp) }
        try expectOK(response)

        let hash = SHA256.hash(data: try Data(contentsOf: temp, options: .mappedIfSafe)).map { String(format: "%02x", $0) }.joined()
        guard let expected = Release.checksum(of: archive.name, in: list), hash == expected else {
            throw Problem("O download não confere com o SHA-256 publicado e foi descartado.")
        }

        // No mesmo volume do app, para a troca ser atômica.
        let dir = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true)
        do {
            try run("/usr/bin/ditto", ["-x", "-k", temp.path, dir.path])
            let new = dir.appendingPathComponent("Pomi.app")
            try verify(new, version)
            return new
        } catch {
            try? FileManager.default.removeItem(at: dir)
            throw error
        }
    }

    private nonisolated static func verify(_ app: URL, _ version: Version) throws {
        guard let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist")),
              info["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier,
              (info["CFBundleShortVersionString"] as? String).flatMap(Version.init) == version
        else { throw Problem("O pacote baixado não é o Pomi \(version) e foi descartado.") }

        var code: SecStaticCode?
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code, flags, nil) == errSecSuccess
        else { throw Problem("A assinatura do pacote baixado é inválida e ele foi descartado.") }

        let os = ProcessInfo.processInfo.operatingSystemVersion
        if let minimum = info["LSMinimumSystemVersion"] as? String,
           minimum.compare("\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)", options: .numeric) == .orderedDescending {
            throw Problem("A versão \(version) requer o macOS \(minimum) ou superior.")
        }
    }

    private nonisolated static func run(_ tool: String, _ arguments: [String]) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = arguments
        try p.run()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw Problem("Não foi possível extrair o pacote baixado.") }
    }

    // MARK: Menu

    /// Pelo menu não há onde mostrar o resultado, então ele vem num alerta.
    func checkFromMenu() {
        Task {
            await check()
            let alert = NSAlert()
            switch state {
            case .ready(let v):
                alert.messageText = "Pomi \(v) está pronto"
                alert.informativeText = AppModel.shared.engine.isIdle
                    ? "Reinicie agora ou deixe para a próxima vez que encerrar o app."
                    : "Reiniciar agora descarta a fase em andamento. Se preferir, a atualização entra quando você encerrar o app."
                alert.addButton(withTitle: "Reiniciar")
                alert.addButton(withTitle: "Depois")
            case .current:
                alert.messageText = "O Pomi está atualizado"
                alert.informativeText = "Você tem a versão \(installed.map { "\($0)" } ?? "mais recente")."
            case .failed(let m):
                alert.messageText = "Não foi possível verificar"
                alert.informativeText = m
            default: return
            }
            NSApp.activate()
            let choice = alert.runModal()
            if case .ready = state, choice == .alertFirstButtonReturn { restart() }
        }
    }
}
