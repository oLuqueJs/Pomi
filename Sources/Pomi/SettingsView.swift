import PomiCore
import ServiceManagement
import SwiftUI

/// Ajustes com as peças do próprio macOS: abas na barra, formulário agrupado, controles nativos.
struct SettingsView: View {
    enum Tab: String, CaseIterable {
        case timer = "Timer", look = "Aparência", alerts = "Alertas", history = "Histórico"
        var symbol: String {
            switch self {
            case .timer: "timer"
            case .look: "circle.lefthalf.filled"
            case .alerts: "bell"
            case .history: "calendar"
            }
        }
        var height: CGFloat {
            switch self { case .timer: 660; case .look: 640; case .alerts: 330; case .history: 270 }
        }
    }

    let model: AppModel
    @Local private var tab = Tab.timer

    var body: some View {
        TabView(selection: $tab) {
            ForEach(Tab.allCases, id: \.self) { t in
                SettingsPane(model: model, tab: t)
                    .tabItem { Label(t.rawValue, systemImage: t.symbol) }
                    .tag(t)
            }
        }
        .frame(width: 480, height: tab.height)
    }
}

struct SettingsPane: View {
    let model: AppModel
    let tab: SettingsView.Tab
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Form {
            switch tab {
            case .timer: TimerTab(model: model)
            case .look: LookTab(model: model)
            case .alerts: AlertsTab(model: model)
            case .history: HistoryTab(model: model)
            }
        }
        .formStyle(.grouped)
        .tint(tint)
    }

    /// Destaque claro demais esconderia o botão branco dos controles nativos.
    private var tint: Color {
        let focus = model.palette(scheme).focus
        return Palette.luminance(focus) > 0.6 ? Color(hex: 0x8A8A8A) : Color(hex: focus)
    }
}

private struct Minutes: View {
    let title: String
    @Binding var value: Int
    var range = Prefs.minutes
    var unit = " min"
    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 8) {
                Text("\(value)\(unit)").monospacedDigit()
                Stepper(title, value: $value, in: range).labelsHidden()
            }
        }
    }
}

private struct TimerTab: View {
    @Bindable var model: AppModel
    @Local private var atLogin = SMAppService.mainApp.status == .enabled
    @Local private var loginError: String?

    var body: some View {
        Section("Duração") {
            Minutes(title: "Foco", value: $model.prefs.focus)
            Minutes(title: "Pausa", value: $model.prefs.short)
            Minutes(title: "Pausa longa", value: $model.prefs.long)
            Minutes(title: "Focos até a pausa longa", value: $model.prefs.cycle, range: 1...8, unit: "")
        }
        Section("Ao terminar") {
            Toggle("Iniciar pausas automaticamente", isOn: $model.prefs.autoBreaks)
            Toggle("Iniciar focos automaticamente", isOn: $model.prefs.autoFocus)
        }
        Section("Aplicativo") {
            Toggle("Manter janela sempre visível", isOn: $model.prefs.onTop)
            Toggle("Mostrar na barra de menus", isOn: $model.prefs.menuBar)
            Toggle(isOn: $model.prefs.hotKey) {
                Text("Atalho global")
                Text("⌃⌥P inicia ou pausa de qualquer app")
            }
            Toggle(isOn: $atLogin) {
                Text("Abrir ao iniciar o Mac")
                if let loginError { Text(loginError) }
            }
            .onChange(of: atLogin) { _, on in
                guard on != (SMAppService.mainApp.status == .enabled) else { return }
                do {
                    if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                    loginError = nil
                } catch {
                    loginError = "Não foi possível alterar: \(error.localizedDescription)"
                    atLogin = !on
                }
            }
        }
        UpdateSection(model: model)
    }
}

private struct UpdateSection: View {
    @Bindable var model: AppModel
    private let updater = Updater.shared

    var body: some View {
        Section("Atualizações") {
            Toggle(isOn: $model.prefs.autoUpdate) {
                Text("Atualizar automaticamente")
                Text("Baixa do GitHub e instala quando você encerra o Pomi")
            }
            .onChange(of: model.prefs.autoUpdate) { _, on in if on { Task { await updater.check() } } }
            LabeledContent {
                if case .ready = updater.state {
                    Button("Reiniciar") { updater.restart() }
                } else {
                    Button("Verificar agora") { Task { await updater.check() } }.disabled(busy)
                }
            } label: {
                Text("Versão \(updater.installed.map { "\($0)" } ?? "de desenvolvimento")")
                if let status { Text(status) }
            }
        }
    }

    private var busy: Bool {
        switch updater.state { case .checking, .downloading: true; default: false }
    }
    private var status: String? {
        switch updater.state {
        case .idle: nil
        case .checking: "Verificando…"
        case .current: "É a mais recente"
        case .downloading(let v): "Baixando a \(v)…"
        case .ready(let v):
            model.engine.isIdle ? "A \(v) está pronta para instalar" : "A \(v) está pronta. Reiniciar descarta a fase em andamento"
        case .failed(let m): m
        }
    }
}

private struct LookTab: View {
    @Bindable var model: AppModel
    @Environment(\.colorScheme) private var scheme
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 6)

    var body: some View {
        let current = model.palette(scheme)
        Section("Visualização") {
            LazyVGrid(columns: columns) {
                ForEach(VizStyle.allCases, id: \.self) { v in
                    Swatch(name: v.title, on: model.prefs.viz == v, palette: current, style: v) {
                        withAnimation(.smooth(duration: 0.35)) { model.prefs.viz = v }
                    }
                }
            }
            .padding(.vertical, 4)
        }
        Section("Paleta") {
            LazyVGrid(columns: columns, spacing: 12) {
                theme(Theme.autoID, "Automática", scheme == .dark ? Theme.monoDark : Theme.monoLight)
                ForEach(Theme.all) { theme($0.id, $0.name, $0.palette) }
                theme(Theme.customID, "Sua", model.prefs.custom)
            }
            .padding(.vertical, 4)
            if model.prefs.theme == Theme.customID {
                color("Fundo", \.background)
                color("Texto", \.ink)
                color("Foco", \.focus)
                color("Pausa", \.short)
                color("Pausa longa", \.long)
            }
        }
        Section("Números") {
            Picker("Fonte", selection: $model.prefs.font) {
                ForEach(Typeface.featured, id: \.id) { Text($0.name).tag($0.id) }
                Divider()
                ForEach(others, id: \.self) { Text($0).tag($0) }
            }
            Picker("Peso", selection: $model.prefs.weight) {
                ForEach(Typeface.weights.indices, id: \.self) { Text(Typeface.weights[$0].name).tag($0) }
            }
            .pickerStyle(.segmented)
            Slider(value: $model.prefs.digitScale, in: 0.5...1) { Text("Tamanho") }
        }
    }

    private var others: [String] {
        let shown = Set(Typeface.featured.map(\.id))
        return Typeface.families.filter { !shown.contains($0) }
    }

    private func theme(_ id: String, _ name: String, _ p: Palette) -> some View {
        Swatch(name: name, on: model.prefs.theme == id, palette: p, style: .ring) { model.prefs.theme = id }
    }

    private func color(_ title: String, _ key: WritableKeyPath<Palette, UInt32>) -> some View {
        ColorPicker(title, selection: Binding(
            get: { Color(hex: model.prefs.custom[keyPath: key]) },
            set: { model.prefs.custom[keyPath: key] = $0.hex }
        ), supportsOpacity: false)
    }
}

/// Miniatura da janela, no molde do seletor de aparência dos Ajustes do Sistema.
private struct Swatch: View {
    let name: String
    let on: Bool
    let palette: Palette
    let style: VizStyle
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    VizShape(style: style, part: .track, units: 9).fill(Color(hex: palette.ink).opacity(style == .tomato ? 0.14 : 0.34))
                    VizShape(style: style, level: 0.66, units: 9).fill(Color(hex: palette.focus))
                }
                .padding(style == .line ? 8 : 12)
                .frame(maxWidth: .infinity).frame(height: 54)
                .background(Color(hex: palette.background), in: .rect(cornerRadius: 8))
                .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.12)) }
                .padding(3)
                .overlay { RoundedRectangle(cornerRadius: 11).strokeBorder(.primary, lineWidth: 2).opacity(on ? 1 : 0) }
                Text(name).font(.system(size: 11, weight: on ? .semibold : .regular))
                    .foregroundStyle(on ? .primary : .secondary)
                    .multilineTextAlignment(.center).lineLimit(2)
            }
            .contentShape(Rectangle())
            .animation(.smooth(duration: 0.2), value: on)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

private struct AlertsTab: View {
    @Bindable var model: AppModel
    @Local private var denied = false

    var body: some View {
        Section("Aviso") {
            Toggle(isOn: $model.prefs.notify) {
                Text("Notificação do macOS")
                Text("Com botões para iniciar ou pular a próxima fase")
            }
            .task(id: model.prefs.notify) { denied = await Notifier.shared.isDenied() }
            if denied && model.prefs.notify {
                LabeledContent {
                    Button("Abrir Ajustes") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
                    }
                } label: {
                    Text("As notificações estão bloqueadas")
                    Text("Permita o Pomi em Ajustes do Sistema > Notificações")
                }
            }
            Toggle(isOn: $model.prefs.raiseWindow) {
                Text("Trazer a janela para a frente")
                Text("Sem tirar o foco do app que você está usando")
            }
        }
        Section("Som") {
            Picker("Som", selection: $model.prefs.sound) {
                Text("Nenhum").tag("")
                ForEach(Notifier.sounds, id: \.self) { Text($0).tag($0) }
            }
            .onChange(of: model.prefs.sound) { Notifier.shared.play(model.prefs) }
            Slider(value: $model.prefs.volume, in: 0.05...1) { Text("Volume") } onEditingChanged: { editing in
                if !editing { Notifier.shared.play(model.prefs) }
            }
            .disabled(model.prefs.sound.isEmpty)
        }
    }
}

private struct HistoryTab: View {
    let model: AppModel
    var body: some View {
        let h = model.history, today = Date()
        let streak = h.streak(from: today)
        Section("Tempo em foco") {
            line("Hoje", h.day(today))
            line("Últimos 7 dias", h.last(7, from: today))
            line("Desde o início", h.all)
        }
        Section {
            LabeledContent("Dias seguidos com foco", value: "\(streak)")
        }
    }
    private func line(_ title: String, _ d: History.Day) -> some View {
        LabeledContent { Text(time(d.seconds)).monospacedDigit() } label: {
            Text(title)
            Text(d.sessions == 1 ? "1 sessão" : "\(d.sessions) sessões")
        }
    }
    private func time(_ s: Double) -> String {
        let m = Int(s / 60)
        return m < 60 ? "\(m) min" : String(format: "%dh%02d", m / 60, m % 60)
    }
}
