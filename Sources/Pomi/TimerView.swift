import PomiCore
import SwiftUI

struct TimerView: View {
    static let defaultSize = CGSize(width: 320, height: 456)
    static let compactSize = CGSize(width: 208, height: 80)
    static func isCompact(_ s: CGSize) -> Bool { s.height < 320 || s.width < 270 }

    @Bindable var model: AppModel
    @Environment(\.colorScheme) private var scheme
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        let palette = model.palette(scheme)
        let fill = palette.fill(model.engine.phase)

        GeometryReader { g in
            ZStack {
                Color(hex: palette.background)
                Face(model: model, size: g.size, ink: palette.ink, paper: palette.background, fill: fill)
            }
            .animation(.smooth(duration: 0.5), value: palette)
            .animation(.smooth(duration: 0.5), value: model.engine.phase)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onAppear { model.openSettings = { openSettings() } }
        .onHover { inside in
            model.hovering = inside
            if !inside { model.hovered = nil; model.pressed = nil }
        }
    }
}

private struct Face: View {
    let model: AppModel
    let size: CGSize
    let ink, paper, fill: UInt32
    @Namespace private var tabs

    private var type: Typeface { Typeface(family: model.prefs.font, weight: model.prefs.weight) }
    private var controlsVisible: Bool { model.hovering || !model.engine.isRunning }
    private func tone(_ o: Double) -> Color { Color(hex: ink).opacity(o) }

    private static let margin: CGFloat = 32, top: CGFloat = 40, tabsHeight: CGFloat = 28, bar: CGFloat = 36, bottom: CGFloat = 28

    var body: some View {
        Group {
            if TimerView.isCompact(size) { compact } else { full }
        }
        .foregroundStyle(Color(hex: ink))
        .frame(width: size.width, height: size.height)
        .animation(.smooth(duration: 0.3), value: controlsVisible)
    }

    // MARK: Janela

    private var full: some View {
        let stageSize = CGSize(width: max(1, size.width - Self.margin * 2),
                               height: max(1, size.height - Self.top - Self.tabsHeight - Self.bar - Self.bottom - 40))
        return VStack(spacing: 20) {
            phases.frame(height: Self.tabsHeight)
            stage(stageSize).frame(width: stageSize.width, height: stageSize.height)
            bar
        }
        .padding(.top, Self.top)
        .padding(.bottom, Self.bottom)
    }

    private var phases: some View {
        HStack(spacing: 2) {
            if let f = model.finished {
                Text(f == .focus ? "Foco concluído" : "Pausa encerrada").transition(.opacity)
            } else {
                ForEach(Phase.allCases, id: \.self) { p in
                    let current = p == model.engine.phase
                    if current || controlsVisible {
                        Tap(model: model, id: .phase(p), label: p.title) { model.select(p) } content: {
                            Text(p.title)
                                .opacity(current ? 1 : model.hovered == .phase(p) ? 0.9 : 0.58)
                                .padding(.horizontal, 12)
                                .frame(height: Self.tabsHeight)
                                .background {
                                    if current {
                                        Capsule().fill(tone(controlsVisible ? 0.08 : 0))
                                            .matchedGeometryEffect(id: "tab", in: tabs)
                                    }
                                }
                        }
                        .transition(.opacity)
                    }
                }
            }
        }
        .font(.system(size: 13, weight: .medium))
        .lineLimit(1)
        .fixedSize()
        .animation(.smooth(duration: 0.35), value: model.finished)
        .animation(.smooth(duration: 0.35), value: model.engine.phase)
    }

    @ViewBuilder
    private func stage(_ box: CGSize) -> some View {
        let scale = model.prefs.digitScale
        let m = type.metrics
        let row = m.digit * 4 + m.colon
        Group {
            switch model.prefs.viz {
            case .ring, .ticks:
                let side = min(box.width, box.height)
                let dial = model.prefs.viz == .ticks
                ZStack {
                    viz(travel: side * 3).frame(width: side, height: side)
                    if dial { Numerals(lap: model.lap, side: side).foregroundStyle(tone(0.6)) }
                    digits(side * (dial ? 0.66 : 0.76) / row * scale)
                    cycle(max(14, side * 0.05)).offset(y: side * 0.2)
                }
                .overlay {
                    if model.canWind { DialGrip(model: model).frame(width: side + 16, height: side + 16) }
                }

            case .dots, .eclipse, .tomato:
                VStack(spacing: 24) {
                    viz(travel: box.width)
                    digits(box.width * 0.62 / row * scale)
                    cycle()
                }

            case .line:
                VStack(spacing: 28) {
                    digits(box.width / row * min(1, scale * 1.15))
                    viz(travel: box.width).frame(height: 16)
                    cycle()
                }
            }
        }
        .id(model.prefs.viz)
        .transition(.opacity)
    }

    private func viz(travel: CGFloat) -> some View {
        let style = model.prefs.viz
        return ZStack {
            if style != .tomato {
                VizShape(style: style, part: .track, units: model.winding && style == .ring ? 60 : model.units)
                    .fill(tone(0.34))
            }
            LiveViz(model: model, style: style, travel: travel).foregroundStyle(Color(hex: fill))
        }
        .accessibilityHidden(true)
    }

    private func digits(_ s: CGFloat) -> some View {
        ClockDigits(model: model, face: type, size: max(12, s), color: ink)
            .opacity(model.isPaused ? 0.5 : 1)
            .animation(.smooth(duration: 0.3), value: model.isPaused)
    }

    /// Um tomate por foco do ciclo.
    private func cycle(_ d: CGFloat = 14) -> some View {
        let e = model.engine
        return HStack(spacing: d * 0.36) {
            ForEach(0..<e.config.cycle, id: \.self) { i in
                TomatoMark(remaining: 1).fill(tone(i < e.completed ? 1 : 0.24)).frame(width: d, height: d)
            }
        }
        .animation(.smooth(duration: 0.5), value: e.completed)
        .accessibilityElement()
        .accessibilityLabel("\(e.completed) de \(e.config.cycle) focos no ciclo")
    }

    /// Contando, mostra a que horas termina; ao passar o mouse, dá lugar aos controles.
    private var bar: some View {
        ZStack {
            if controlsVisible {
                HStack(spacing: 10) {
                    icon(.reset, "arrow.counterclockwise", "Reiniciar", Self.bar) { model.reset() }
                    playButton
                    icon(.skip, "forward.end", "Pular", Self.bar) { model.skip() }
                }
                .transition(.opacity.combined(with: .offset(y: 6)))
            } else {
                Text("até \(Date(timeIntervalSinceNow: model.engine.remaining(at: now())), format: .dateTime.hour().minute())")
                    .font(.system(size: 13)).monospacedDigit()
                    .opacity(0.62)
                    .transition(.opacity)
            }
        }
        .frame(height: Self.bar)
    }

    private var playButton: some View {
        let running = model.engine.isRunning
        let title = running ? "Pausar" : model.isPaused ? "Retomar" : "Iniciar"
        return Tap(model: model, id: .toggle, label: title) { model.toggle() } content: {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .contentTransition(.opacity)
                .foregroundStyle(Color(hex: paper))
                .frame(width: 112, height: Self.bar)
                .background(Color(hex: ink).opacity(model.hovered == .toggle ? 0.86 : 1), in: .capsule)
                .animation(.smooth(duration: 0.2), value: title)
        }
    }

    // MARK: Compacto

    private var compact: some View {
        let m = type.metrics
        let side = min(size.height - 32, size.width * 0.28)
        let room = size.width - side - 56
        let s = min(room / (m.digit * 4 + m.colon), (size.height - 32) / m.cap)
        return ZStack {
            HStack(spacing: 14) {
                ZStack {
                    VizShape(style: .ring, part: .track).fill(tone(0.34))
                    LiveViz(model: model, style: .ring, travel: side * 3).foregroundStyle(Color(hex: fill))
                }
                .frame(width: side, height: side)
                .accessibilityHidden(true)
                digits(s)
            }
            .opacity(model.hovering ? 0 : 1)

            if model.hovering {
                HStack(spacing: 4) {
                    icon(.reset, "arrow.counterclockwise", "Reiniciar") { model.reset() }
                    icon(.toggle, model.engine.isRunning ? "pause.fill" : "play.fill",
                         model.engine.isRunning ? "Pausar" : "Iniciar", 40) { model.toggle() }
                    icon(.skip, "forward.end", "Pular") { model.skip() }
                    icon(.compact, "arrow.up.left.and.arrow.down.right", "Expandir") { model.toggleCompact() }
                }
                .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.2), value: model.hovering)
    }

    private func icon(_ id: Control, _ symbol: String, _ label: String, _ d: CGFloat = 28, _ action: @escaping () -> Void) -> some View {
        Tap(model: model, id: id, label: label, action: action) {
            Glyph(symbol: symbol, lit: model.hovered == id, tone: tone(0.08), d: d)
        }
    }
}

/// Ações da janela, na linha dos botões de fechar e minimizar. Vivem num acessório da barra de título:
/// desenhadas no conteúdo, ficariam embaixo dela e não receberiam cliques.
struct WindowTools: View {
    let model: AppModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Color(hex: model.palette(scheme).ink)
        HStack(spacing: 0) {
            button(.viz, "circle.lefthalf.filled", "Mudar visualização: \(model.prefs.viz.next.title)", ink) { model.nextViz() }
            button(.compact, "arrow.down.right.and.arrow.up.left", "Modo compacto", ink) { model.toggleCompact() }
            button(.settings, "gearshape", "Ajustes", ink) { model.openSettings?() }
        }
        .foregroundStyle(ink)
        .padding(.trailing, 8)
        .frame(height: 28)
        .fixedSize()
        .opacity(model.hovering || model.toolsHovered ? 1 : 0)
        .animation(.smooth(duration: 0.25), value: model.hovering || model.toolsHovered)
        .onHover { model.toolsHovered = $0 }
    }

    private func button(_ id: Control, _ symbol: String, _ label: String, _ ink: Color, _ action: @escaping () -> Void) -> some View {
        Tap(model: model, id: id, label: label, action: action) {
            Glyph(symbol: symbol, lit: model.hovered == id, tone: ink.opacity(0.08))
        }
    }
}

/// Os minutos gravados no mostrador do Relógio.
private struct Numerals: View {
    let lap: Int
    let side: CGFloat
    var body: some View {
        ZStack {
            ForEach(0..<12, id: \.self) { i in
                let a: CGFloat = CGFloat(i) / 6 * CGFloat.pi - CGFloat.pi / 2
                let r: CGFloat = side / 2 - side * 0.062 - 13
                Text("\(i * lap / 12)").offset(x: r * cos(a), y: r * sin(a))
            }
        }
        .font(.system(size: 11, weight: .medium)).monospacedDigit()
        .accessibilityHidden(true)
    }
}

/// Dá corda no mostrador: 6° por minuto, com um toque no trackpad a cada um.
/// Em AppKit porque a janela inteira é arrastável e só a borda do círculo não deve ser.
private struct DialGrip: NSViewRepresentable {
    let model: AppModel
    func makeNSView(context: Context) -> Grip { Grip(model) }
    func updateNSView(_: Grip, context: Context) {}
    static func dismantleNSView(_ v: Grip, coordinator: ()) { v.release() }

    final class Grip: NSView {
        private let model: AppModel
        private var last = 0.0, turned = 0.0
        init(_ model: AppModel) { self.model = model; super.init(frame: .zero); setAccessibilityElement(false) }
        required init?(coder: NSCoder) { fatalError() }

        override var mouseDownCanMoveWindow: Bool { false }
        override func hitTest(_ point: NSPoint) -> NSView? {
            let p = convert(point, from: superview), r = hypot(p.x - bounds.midX, p.y - bounds.midY)
            return r > bounds.width * 0.38 && r < bounds.width * 0.5 ? self : nil
        }

        private func angle(_ e: NSEvent) -> Double {
            let p = convert(e.locationInWindow, from: nil)
            let dy: CGFloat = isFlipped ? bounds.midY - p.y : p.y - bounds.midY
            return Double(atan2(p.x - bounds.midX, dy))
        }
        override func mouseDown(with e: NSEvent) { last = angle(e); turned = 0; NSCursor.closedHand.push() }
        override func mouseDragged(with e: NSEvent) {
            model.wind(true)
            let a = angle(e)
            let delta: Double = remainder(a - last, 2 * Double.pi)
            turned += delta * 30 / Double.pi
            last = a
            let steps = Int(turned.rounded())
            guard steps != 0 else { return }
            turned -= Double(steps)
            model.adjust(steps)
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
        override func mouseUp(with _: NSEvent) { NSCursor.pop(); release() }
        func release() { model.wind(false) }
    }
}

/// Isolada para que a virada do segundo reavalie só os números, não a tela toda.
private struct ClockDigits: View {
    let model: AppModel
    let face: Typeface
    let size: CGFloat
    let color: UInt32

    var body: some View {
        let clock = model.clock
        DigitRow(text: clock, face: face, size: size, color: color)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Tempo restante")
            .accessibilityValue(clock)
            .accessibilityAdjustableAction { model.adjust($0 == .increment ? 1 : -1) }
    }
}

private struct Glyph: View {
    let symbol: String
    let lit: Bool
    let tone: Color
    var d: CGFloat = 28
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: d > 30 ? 14 : 12, weight: .medium))
            .contentTransition(.symbolEffect(.replace))
            .opacity(lit ? 1 : 0.7)
            .frame(width: d, height: d)
            .background(tone.opacity(lit ? 1 : 0), in: .circle)
            .contentShape(Circle())
    }
}

/// Botão com resposta ao passar e ao pressionar.
private struct Tap<Content: View>: View {
    let model: AppModel
    let id: Control
    let label: String
    let action: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        let pressed = model.pressed == id
        Button { model.pressed = nil; action() } label: {
            content
                .scaleEffect(pressed ? 0.95 : 1)
                .animation(.snappy(duration: 0.18), value: pressed)
                .animation(.smooth(duration: 0.15), value: model.hovered)
        }
        .buttonStyle(PressReader { model.pressed = $0 ? id : nil })
        .onHover { inside in
            if inside { model.hovered = id } else if model.hovered == id { model.hovered = nil }
        }
        .help(label)
        .accessibilityLabel(label)
    }
}

private struct PressReader: ButtonStyle {
    let changed: (Bool) -> Void
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .onChange(of: configuration.isPressed) { changed($1) }
    }
}

/// Entrega a NSWindow assim que a view entra nela.
struct WindowReader: NSViewRepresentable {
    let found: (NSWindow) -> Void
    final class Probe: NSView {
        var found: ((NSWindow) -> Void)?
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window { found?(window) }
        }
    }
    func makeNSView(context: Context) -> Probe {
        let v = Probe(); v.found = found; return v
    }
    func updateNSView(_ v: Probe, context: Context) {}
}
