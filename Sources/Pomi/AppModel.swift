import AppKit
import PomiCore
import Observation
import ServiceManagement
import SwiftUI

typealias Prefs = PomiCore.Settings

/// Relógio monotônico que continua contando enquanto o Mac dorme
/// e não é afetado por mudanças de hora ou fuso.
func now() -> TimeInterval { Double(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1e9 }

enum Control: Hashable { case toggle, reset, skip, viz, settings, compact, phase(Phase) }

@MainActor @Observable
final class AppModel {
    #if DEBUG
    static let shared = demo() ?? AppModel()

    /// `POMI_DEMO=5`: inicia com 5 s restantes, sem ler nem gravar dados do usuário.
    private static func demo() -> AppModel? {
        guard let left = ProcessInfo.processInfo.environment["POMI_DEMO"].flatMap(Double.init) else { return nil }
        var p = Prefs(); p.notify = false; p.autoBreaks = true
        p.viz = ProcessInfo.processInfo.environment["POMI_VIZ"].flatMap(VizStyle.init) ?? .ring
        p.menuBar = ProcessInfo.processInfo.environment["POMI_NOMENU"] == nil
        let m = AppModel(prefs: p)
        Task {
            try? await Task.sleep(for: .seconds(1))
            m.debugStart(elapsed: m.engine.total - left)
            m.schedule()
            m.window?.ignoresMouseEvents = true
            if let dir = ProcessInfo.processInfo.environment["POMI_WINDOW"] { await Snapshots.windowCheck(m, dir); NSApp.terminate(nil) }
            while true {
                print(m.engine.phase, m.clock, "running:", m.engine.isRunning, "done:", m.engine.completed,
                      "finished:", m.finished as Any, "moving:", m.motion.moving, "hoje:", m.history.day(Date()).sessions)
                fflush(stdout)
                try? await Task.sleep(for: .seconds(1))
            }
        }
        return m
    }
    #else
    static let shared = AppModel()
    #endif

    private(set) var engine: Engine
    private(set) var seconds: Int
    private(set) var history: History
    /// Fase recém-terminada, até o usuário reagir.
    private(set) var finished: Phase?
    let motion = Motion()

    var hovering = false
    var toolsHovered = false
    var hovered: Control?
    var pressed: Control?
    /// Teclas sem modificador só valem com a janela do timer em foco.
    private(set) var windowIsKey = false

    var prefs: Prefs {
        didSet {
            guard prefs != oldValue else { return }
            save(prefs, "settings")
            apply(from: oldValue)
        }
    }

    @ObservationIgnored weak var window: NSWindow?
    @ObservationIgnored private weak var tools: NSTitlebarAccessoryViewController?
    /// Emprestada da TimerView: a ação só existe no ambiente da cena.
    @ObservationIgnored var openSettings: (() -> Void)?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var alertLoop: Task<Void, Never>?
    @ObservationIgnored private var activity: NSObjectProtocol?
    @ObservationIgnored private var expandedSize: NSSize?
    @ObservationIgnored private var scrollRemainder: CGFloat = 0
    @ObservationIgnored private var keyObservers: [NSObjectProtocol] = []
    @ObservationIgnored let persists: Bool

    init(prefs: Prefs? = nil) {
        persists = prefs == nil
        let d = UserDefaults.standard
        let p = prefs ?? Prefs.load(from: d.data(forKey: "settings"))
        self.prefs = p
        history = persists
            ? d.data(forKey: "history").flatMap { try? JSONDecoder().decode(History.self, from: $0) } ?? History()
            : History()
        let e = Engine(config: p.config)
        engine = e
        seconds = Int(e.total)
    }

    func launch() {
        Notifier.shared.setUp()
        applyAppearance()
        HotKey.set(prefs.hotKey)
        if persists { Updater.shared.startAutomaticChecks { [unowned self] in prefs.autoUpdate } }
    }

    private func save(_ value: some Encodable, _ key: String) {
        guard persists, let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    private func apply(from old: Prefs) {
        if prefs.viz != old.viz { motion.kick(offset: 0, at: now()) }
        if prefs.config != old.config { change { $0.update(prefs.config) } }
        if prefs.theme != old.theme || prefs.custom != old.custom { applyAppearance() }
        if prefs.hotKey != old.hotKey { HotKey.set(prefs.hotKey) }
        if prefs.onTop != old.onTop { applyLevel() }
        if prefs.notify && !old.notify { Notifier.shared.requestPermission() }
    }

    // MARK: Aparência

    func palette(_ scheme: ColorScheme) -> Palette {
        switch prefs.theme {
        case Theme.customID: prefs.custom
        case Theme.autoID: scheme == .dark ? Theme.monoDark : Theme.monoLight
        default: Theme.all.first { $0.id == prefs.theme }?.palette ?? Theme.monoLight
        }
    }

    private func applyAppearance() {
        guard persists else { return }
        NSApp.appearance = prefs.theme == Theme.autoID
            ? nil : NSAppearance(named: palette(.light).isDark ? .darkAqua : .aqua)
    }

    // MARK: Mostrador

    var isPaused: Bool { if case .paused = engine.status { true } else { false } }
    var units: Int { Int((engine.total / 60).rounded(.up)) }

    /// Uma volta vale 60 minutos, ou 120 se a fase não couber em uma.
    var lap: Int { engine.total > 3600 ? 120 : 60 }

    /// Quanto do mostrador está cheio. O Relógio, e o Anel enquanto se dá corda, usam a escala da volta.
    func dial(_ style: VizStyle, at t: TimeInterval) -> Double {
        style == .ticks || (style == .ring && winding)
            ? engine.remaining(at: t) / Double(lap * 60) : engine.fraction(at: t)
    }

    /// Girando o mostrador para escolher os minutos, como num timer de cozinha.
    private(set) var winding = false
    var canWind: Bool { engine.isIdle && finished == nil }

    func wind(_ on: Bool) {
        guard on != winding else { return }
        change { _ in winding = on }
    }

    // MARK: Timer

    /// Toda mudança passa por aqui: o desenho parte de onde está, sem saltos.
    private func change(ring: Bool = false, _ body: (inout Engine) -> Void) {
        let t = now()
        let before = motion.level(target: dial(prefs.viz, at: t), at: t)
        body(&engine)
        motion.kick(offset: before - dial(prefs.viz, at: t), body: isPaused ? 0.3 : 1, ring: ring, at: t)
        seconds = Int(engine.remaining(at: t).rounded(.up))
        schedule()
    }

    func toggle() {
        acknowledge()
        if engine.isRunning {
            change { $0.pause(at: now()) }
        } else {
            if prefs.notify { Notifier.shared.requestPermission() }
            change { $0.start(at: now()) }
        }
    }
    func start() { if !engine.isRunning { toggle() } }
    func reset() { acknowledge(); change { $0.reset() } }
    func skip() { acknowledge(); change { $0.skip() } }
    func select(_ p: Phase) { acknowledge(); change { $0.select(p) } }
    func extend(minutes: Int) {
        guard !engine.isIdle else { return }
        change { $0.extend(by: Double(minutes) * 60, at: now()) } }

    func nextViz() {
        withAnimation(.smooth(duration: 0.5)) { prefs.viz = prefs.viz.next }
    }

    func adjust(_ delta: Int) {
        guard engine.isIdle, delta != 0 else { return }
        prefs.setMinutes(prefs.minutes(engine.phase) + delta, for: engine.phase)
    }

    func scroll(_ e: NSEvent) {
        // Só com a janela ativa e fora do alerta, para não mudar a duração por acidente.
        guard engine.isIdle, finished == nil, window?.isKeyWindow == true else { return }
        if e.phase == .began { scrollRemainder = 0 }
        guard e.momentumPhase == [] else { return }
        let inverted: CGFloat = e.isDirectionInvertedFromDevice ? -1 : 1
        scrollRemainder += e.scrollingDeltaY * inverted / (e.hasPreciseScrollingDeltas ? 14 : 1)
        let steps = scrollRemainder.rounded(.towardZero)
        scrollRemainder -= steps
        adjust(Int(steps))
    }

    private func acknowledge() {
        alertLoop?.cancel()
        finished = nil
        Notifier.shared.clear()
    }

    /// Um único despertar por segundo, alinhado à virada do dígito.
    private func schedule() {
        ticker?.cancel()
        guard engine.isRunning else {
            if let activity { ProcessInfo.processInfo.endActivity(activity) }
            activity = nil
            return
        }
        if activity == nil {
            // Evita que o App Nap atrase o alerta; não impede o Mac de dormir.
            activity = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep, reason: "Pomodoro em andamento")
        }
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let r = engine.remaining(at: now())
                if r <= 0 { finish(); return }
                let shown = Int(r.rounded(.up))
                if shown != seconds { seconds = shown }
                try? await Task.sleep(for: .seconds(max(0.002, r - Double(shown - 1))), tolerance: .milliseconds(15))
            }
        }
    }

    private func finish() {
        var done: (phase: Phase, duration: TimeInterval)?
        change(ring: true) { done = $0.finishIfDue(at: now()) }
        guard let done else { return }
        if done.phase == .focus {
            history.record(done.duration, on: Date())
            save(history, "history")
        }
        finished = done.phase
        let auto = engine.phase == .focus ? prefs.autoFocus : prefs.autoBreaks

        Notifier.shared.play(prefs)
        if prefs.notify { Notifier.shared.post(done: done.phase, next: engine.phase, minutes: prefs.minutes(engine.phase), auto: auto) }
        if prefs.raiseWindow, let window {
            if window.isMiniaturized { window.deminiaturize(nil) }
            if window.isVisible { window.orderFrontRegardless() }
        }
        NSApp.requestUserAttention(.informationalRequest)

        alertLoop?.cancel()
        alertLoop = Task { [weak self] in
            if auto {
                // Deixa o desenho encher antes de começar a esvaziar de novo.
                try? await Task.sleep(for: .seconds(1.6))
                guard !Task.isCancelled, let self else { return }
                change { $0.start(at: now()) }
                try? await Task.sleep(for: .seconds(4))
                if !Task.isCancelled { finished = nil }
            } else {
                for _ in 0..<8 {
                    try? await Task.sleep(for: .seconds(2.4))
                    guard !Task.isCancelled, let self else { return }
                    motion.kick(offset: 0, ring: true, at: now())
                }
            }
        }
    }

    // MARK: Janela

    func attach(_ w: NSWindow) {
        if window !== w {
            keyObservers.forEach(NotificationCenter.default.removeObserver)
            keyObservers = [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification].map { name in
                NotificationCenter.default.addObserver(forName: name, object: w, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.windowIsKey = name == NSWindow.didBecomeKeyNotification }
                }
            }
            func observe(_ name: Notification.Name, _ body: @escaping @MainActor (AppModel) -> Void) {
                keyObservers.append(NotificationCenter.default.addObserver(forName: name, object: w, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { if let self { body(self) } }
                })
            }
            observe(NSWindow.didResizeNotification) { $0.updateWindowButtons() }
            // A janela some sob o cursor e o sistema não avisa que ele saiu.
            observe(NSWindow.didMiniaturizeNotification) { $0.hovering = false; $0.toolsHovered = false; $0.hovered = nil; $0.pressed = nil }
        }
        if tools == nil {
            let accessory = NSTitlebarAccessoryViewController()
            let view = NSHostingView(rootView: WindowTools(model: self))
            view.frame.size = view.fittingSize
            accessory.view = view
            accessory.layoutAttribute = .trailing
            w.addTitlebarAccessoryViewController(accessory)
            tools = accessory
        }
        window = w
        windowIsKey = w.isKeyWindow
        w.isMovableByWindowBackground = true
        applyLevel()
        updateWindowButtons()
    }

    private func applyLevel() {
        window?.level = prefs.onTop ? .floating : .normal
        window?.collectionBehavior = prefs.onTop ? [.canJoinAllSpaces, .fullScreenAuxiliary] : [.fullScreenPrimary]
    }

    /// Os botões nativos ficam sempre à mostra: com transparência 0 o macOS os desativa,
    /// e minimizar, ampliar e tela cheia deixam de funcionar. Só saem da janela compacta, onde não cabem.
    private func updateWindowButtons() {
        guard let window else { return }
        let compact = TimerView.isCompact(window.frame.size)
        if let tools, tools.isHidden != compact { tools.isHidden = compact }
        for b in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            guard let button = window.standardWindowButton(b), button.isHidden != compact else { continue }
            button.isHidden = compact
        }
    }

    func toggleCompact() {
        guard let window else { return }
        if window.styleMask.contains(.fullScreen) { window.toggleFullScreen(nil); return }
        let compact = TimerView.isCompact(window.frame.size)
        let size = compact ? expandedSize ?? TimerView.defaultSize : TimerView.compactSize
        if !compact { expandedSize = window.frame.size }
        // Ancorada no canto superior direito, sem sair da tela.
        var f = NSRect(x: window.frame.maxX - size.width, y: window.frame.maxY - size.height,
                       width: size.width, height: size.height)
        if let s = window.screen?.visibleFrame {
            f.origin.x = max(s.minX, min(f.origin.x, s.maxX - f.width))
            f.origin.y = max(s.minY, min(f.origin.y, s.maxY - f.height))
        }
        window.setFrame(f, display: true, animate: true)
    }

    var clock: String { String(format: "%02d:%02d", seconds / 60, seconds % 60) }

    #if DEBUG
    func debugStart(elapsed: TimeInterval) {
        // Parado antes, senão uma segunda chamada não teria efeito.
        engine.reset()
        engine.start(at: now() - elapsed)
        seconds = Int(engine.remaining(at: now()).rounded(.up))
    }
    func debugPause() { toggle() }
    #endif
}
