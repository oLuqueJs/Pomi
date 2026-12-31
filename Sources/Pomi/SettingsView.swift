import PomiCore
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    enum Tab: String, CaseIterable { case timer = "Timer", look = "Aparência", alerts = "Alertas", history = "Histórico" }

    @Bindable var model: AppModel
    @Local var tab = Tab.timer
    @Environment(\.colorScheme) private var scheme
    @Namespace private var underline

    var body: some View {
        let p = model.palette(scheme)
        let ink = Color(hex: p.ink)
        let accent = Color(hex: p.focus)

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 22) {
                ForEach(Tab.allCases, id: \.self) { t in
                    Button { withAnimation(.smooth(duration: 0.35)) { tab = t } } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(t.rawValue).font(.system(size: 14, weight: .semibold)).opacity(t == tab ? 1 : 0.45)
                            ZStack {
                                Color.clear
                                if t == tab { accent.matchedGeometryEffect(id: "u", in: underline) }
                            }
                            .frame(height: 2)
                        }
                        .fixedSize()
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(t == tab ? .isSelected : [])
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 46)

            ScrollView {
                Group {
                    switch tab {
                    case .timer: TimerTab(model: model)
                    case .look: LookTab(model: model, palette: p)
                    case .alerts: AlertsTab(model: model)
                    case .history: HistoryTab(model: model)
                    }
                }
                .padding(28)
                .frame(maxWidth: .infinity, alignment: .leading)
                .id(tab)
                .transition(.blurReplace)
            }
            .scrollIndicators(.never)
        }
        .font(.system(size: 13))
        .foregroundStyle(ink)
        .tint(accent)
        .frame(width: 500, height: 560)
        .background(Color(hex: p.background).ignoresSafeArea())
        .ignoresSafeArea()
        .animation(.smooth(duration: 0.5), value: p)
        .background(WindowReader { w in
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.styleMask.insert(.fullSizeContentView)
            w.isMovableByWindowBackground = true
        })
    }
}

private struct Row<Trailing: View>: View {
    let title: String
    var note: String?
    @ViewBuilder let trailing: Trailing
    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                if let note { Text(note).font(.system(size: 11)).opacity(0.6).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 0)
            trailing
        }
        .frame(minHeight: 44)
    }
}

private struct Switch: View {
    let title: String
    var note: String?
    @Binding var on: Bool
    var body: some View {
        Row(title: title, note: note) {
            Toggle(title, isOn: $on).toggleStyle(InkToggle())
        }
    }
}

/// O switch nativo some em paletas de destaque branco; este recorta o botão no próprio traço.
private struct InkToggle: ToggleStyle {
    func makeBody(configuration c: Configuration) -> some View {
        Button { c.isOn.toggle() } label: {
            ToggleShape(on: c.isOn ? 1 : 0)
                .fill(.tint.opacity(c.isOn ? 1 : 0.28), style: FillStyle(eoFill: true))
                .frame(width: 36, height: 20)
                .contentShape(Capsule())
                .animation(.spring(duration: 0.3, bounce: 0.2), value: c.isOn)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: c.$isOn) { c.label } }
    }
}

private struct ToggleShape: Shape {
    var on: Double
    var animatableData: Double { get { on } set { on = newValue } }
    func path(in r: CGRect) -> Path {
        var p = Path(roundedRect: r, cornerRadius: r.height / 2)
        let d = r.height - 6
        p.addEllipse(in: CGRect(x: r.minX + 3 + (r.width - r.height) * on, y: r.minY + 3, width: d, height: d))
        return p
    }
}

private struct Stepped: View {
    let title: String
    let unit: String
    let range: ClosedRange<Int>
    @Binding var value: Int
    var body: some View {
        Row(title: title) {
            HStack(spacing: 6) {
                button("minus", -1)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(value)").font(.system(size: 22, weight: .bold)).monospacedDigit()
                        .contentTransition(.numericText(value: Double(value)))
                        .animation(.smooth(duration: 0.3), value: value)
                    if !unit.isEmpty { Text(unit).font(.system(size: 11)).opacity(0.6) }
                }
                .frame(width: 66)
                button("plus", 1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(value) \(unit)")
        .accessibilityAdjustableAction { step($0 == .increment ? 1 : -1) }
    }
    private func step(_ d: Int) { value = min(max(value + d, range.lowerBound), range.upperBound) }
    private func button(_ symbol: String, _ d: Int) -> some View {
        Button { step(d) } label: {
            Image(systemName: symbol).font(.system(size: 12, weight: .bold))
                .frame(width: 30, height: 30).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .disabled(!range.contains(value + d))
    }
}

private struct TimerTab: View {
    @Bindable var model: AppModel
    @Local private var atLogin = SMAppService.mainApp.status == .enabled
    @Local private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Stepped(title: "Foco", unit: "min", range: Prefs.minutes, value: $model.prefs.focus)
            Stepped(title: "Pausa", unit: "min", range: Prefs.minutes, value: $model.prefs.short)
            Stepped(title: "Pausa longa", unit: "min", range: Prefs.minutes, value: $model.prefs.long)
            Stepped(title: "Focos até a pausa longa", unit: "", range: 1...8, value: $model.prefs.cycle)
            Spacer().frame(height: 16)
            Switch(title: "Iniciar pausas automaticamente", on: $model.prefs.autoBreaks)
            Switch(title: "Iniciar focos automaticamente", on: $model.prefs.autoFocus)
            Spacer().frame(height: 16)
            Switch(title: "Manter janela sempre visível", on: $model.prefs.onTop)
            Switch(title: "Mostrar na barra de menus", on: $model.prefs.menuBar)
            Switch(title: "Atalho global", note: "⌃⌥P inicia ou pausa de qualquer app", on: $model.prefs.hotKey)
            Switch(title: "Abrir ao iniciar o Mac", note: loginError, on: $atLogin)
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
    }
}

private struct LookTab: View {
    @Bindable var model: AppModel
    let palette: Palette
    @Environment(\.colorScheme) private var scheme
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 14), count: 4)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Visualização").font(.system(size: 18, weight: .bold))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6)) {
                ForEach(VizStyle.allCases, id: \.self) { vizCard($0) }
            }
            Row(title: "Tamanho dos números") {
                Slider(value: $model.prefs.digitScale, in: 0.5...1).frame(width: 180)
                    .accessibilityLabel("Tamanho dos números")
            }
            Text("Paleta").font(.system(size: 18, weight: .bold)).padding(.top, 10)
            LazyVGrid(columns: columns, spacing: 16) {
                card(Theme.autoID, "Automático", scheme == .dark ? Theme.monoDark : Theme.monoLight)
                ForEach(Theme.all) { card($0.id, $0.name, $0.palette) }
                card(Theme.customID, "Personalizada", model.prefs.custom)
            }
            if model.prefs.theme == Theme.customID {
                VStack(spacing: 0) {
                    picker("Fundo", \.background)
                    picker("Texto", \.ink)
                    picker("Foco", \.focus)
                    picker("Pausa", \.short)
                    picker("Pausa longa", \.long)
                }
                .transition(.blurReplace)
            }

            Text("Fonte").font(.system(size: 18, weight: .bold)).padding(.top, 18)
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(Typeface.featured, id: \.id) { f in
                    let on = model.prefs.font == f.id
                    Button { model.prefs.font = f.id } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("25").font(Typeface(family: f.id, weight: model.prefs.weight).font(34))
                                .frame(maxWidth: .infinity).frame(height: 58)
                                .foregroundStyle(Color(hex: on ? palette.background : palette.ink))
                                .background(Color(hex: palette.ink).opacity(on ? 1 : 0.08))
                            Text(f.name).font(.system(size: 11)).lineLimit(1).opacity(on ? 1 : 0.65)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(f.name)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .animation(.smooth(duration: 0.25), value: model.prefs.font)

            Row(title: "Peso") {
                Picker("Peso", selection: $model.prefs.weight) {
                    ForEach(Typeface.weights.indices, id: \.self) { Text(Typeface.weights[$0].name).tag($0) }
                }
                .labelsHidden().pickerStyle(.segmented).fixedSize()
            }
            Row(title: "Outra fonte instalada") {
                Picker("Outra fonte instalada", selection: $model.prefs.font) {
                    if model.prefs.font.isEmpty || model.prefs.font.hasPrefix(".") {
                        Text("Escolher…").tag(model.prefs.font)
                    }
                    ForEach(Typeface.families, id: \.self) { Text($0).tag($0) }
                }
                .labelsHidden().frame(width: 200)
            }
        }
        .animation(.smooth(duration: 0.35), value: model.prefs.theme)
    }

    private func picker(_ title: String, _ key: WritableKeyPath<Palette, UInt32>) -> some View {
        Row(title: title) {
            ColorPicker(title, selection: Binding(
                get: { Color(hex: model.prefs.custom[keyPath: key]) },
                set: { model.prefs.custom[keyPath: key] = $0.hex }
            ), supportsOpacity: false).labelsHidden()
        }
    }

    private func vizCard(_ v: VizStyle) -> some View {
        let on = model.prefs.viz == v
        let ink = Color(hex: palette.ink)
        return Button { withAnimation(.smooth(duration: 0.5)) { model.prefs.viz = v } } label: {
            VStack(spacing: 6) {
                VizShape(style: v, level: 0.62, units: 16)
                    .fill(ink)
                    .padding(v == .liquid ? 0 : 11)
                    .frame(height: 58)
                    .background(ink.opacity(0.08))
                    .padding(4)
                    .overlay { Rectangle().strokeBorder(ink, lineWidth: 2).opacity(on ? 1 : 0) }
                Text(v.title).font(.system(size: 11)).opacity(on ? 1 : 0.65)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(v.title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// Miniatura da própria janela, com o líquido pela metade.
    private func card(_ id: String, _ name: String, _ p: Palette) -> some View {
        let on = model.prefs.theme == id
        let number = Text("25").font(.system(size: 34, weight: .bold))
        return Button { model.prefs.theme = id } label: {
            VStack(alignment: .leading, spacing: 6) {
                ZStack {
                    Color(hex: p.background)
                    number.foregroundStyle(Color(hex: p.ink))
                    ZStack { Color(hex: p.focus); number.foregroundStyle(Color(hex: p.background)) }
                        .mask { LiquidShape(level: 0.5, amplitude: 0, time: 0) }
                }
                .frame(height: 74)
                .overlay { Rectangle().strokeBorder(Color(hex: palette.ink).opacity(0.18)) }
                .padding(4)
                .overlay { Rectangle().strokeBorder(Color(hex: palette.ink), lineWidth: 2).opacity(on ? 1 : 0) }
                Text(name).font(.system(size: 11)).lineLimit(1).minimumScaleFactor(0.85)
                    .opacity(on ? 1 : 0.65).padding(.horizontal, 4)
            }
            .contentShape(Rectangle())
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
        VStack(alignment: .leading, spacing: 4) {
            Switch(title: "Notificação do macOS", note: "Com botões para iniciar ou pular a próxima fase",
                   on: $model.prefs.notify)
            if denied && model.prefs.notify {
                Row(title: "As notificações estão bloqueadas", note: "Permita o Pomi em Ajustes do Sistema > Notificações") {
                    Button("Abrir Ajustes") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
                    }
                }
            }
            Switch(title: "Trazer a janela para a frente", note: "Sem tirar o foco do app que você está usando",
                   on: $model.prefs.raiseWindow)
            Spacer().frame(height: 16)
            Row(title: "Som") {
                Picker("Som", selection: $model.prefs.sound) {
                    Text("Nenhum").tag("")
                    ForEach(Notifier.sounds, id: \.self) { Text($0).tag($0) }
                }
                .labelsHidden().frame(width: 150)
                .onChange(of: model.prefs.sound) { Notifier.shared.play(model.prefs) }
            }
            Row(title: "Volume") {
                Slider(value: $model.prefs.volume, in: 0.05...1) { editing in
                    if !editing { Notifier.shared.play(model.prefs) }
                }
                .frame(width: 150)
                .accessibilityLabel("Volume")
            }
            .disabled(model.prefs.sound.isEmpty)
        }
        .task(id: model.prefs.notify) { denied = await Notifier.shared.isDenied() }
    }
}

private struct HistoryTab: View {
    let model: AppModel
    var body: some View {
        let h = model.history, today = Date()
        let streak = h.streak(from: today)
        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 2) {
                Text(time(h.day(today).seconds)).font(.system(size: 64, weight: .bold)).monospacedDigit()
                Text("de foco hoje, em \(count(h.day(today).sessions))").opacity(0.65)
            }
            VStack(spacing: 0) {
                line("Últimos 7 dias", h.last(7, from: today))
                line("Desde o início", h.all)
                Row(title: "Sequência") { Text(streak == 1 ? "1 dia" : "\(streak) dias").fontWeight(.semibold) }
            }
        }
    }
    private func line(_ title: String, _ d: History.Day) -> some View {
        Row(title: title, note: count(d.sessions)) { Text(time(d.seconds)).fontWeight(.semibold).monospacedDigit() }
    }
    private func count(_ n: Int) -> String { n == 1 ? "1 sessão" : "\(n) sessões" }
    private func time(_ s: Double) -> String {
        let m = Int(s / 60)
        return m < 60 ? "\(m) min" : String(format: "%dh%02d", m / 60, m % 60)
    }
}
