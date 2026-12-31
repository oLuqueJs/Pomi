import PomiCore
import SwiftUI

struct TimerView: View {
    static let defaultSize = CGSize(width: 340, height: 500)
    static let compactSize = CGSize(width: 220, height: 104)
    static func isCompact(_ s: CGSize) -> Bool { s.height < 300 || s.width < 310 }

    @Bindable var model: AppModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = model.palette(scheme)
        let fill = palette.fill(model.engine.phase)

        GeometryReader { g in
            ZStack {
                Color(hex: palette.background)
                Face(model: model, size: g.size, ink: palette.ink, paper: palette.background, fill: fill)
                if model.prefs.viz == .liquid {
                    // A mesma interface, invertida, revelada apenas onde há líquido.
                    ZStack {
                        Color(hex: fill)
                        Face(model: model, size: g.size, ink: palette.background, paper: fill, fill: palette.background)
                    }
                    .mask { LiveViz(model: model, style: .liquid, travel: g.size.height) }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .transition(.move(edge: .bottom))
                }
            }
            .animation(.smooth(duration: 0.6), value: palette)
            .animation(.smooth(duration: 0.6), value: model.engine.phase)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onHover { inside in
            withAnimation(.smooth(duration: 0.3)) { model.hovering = inside }
            if !inside { model.hovered = nil; model.pressed = nil }
            model.showWindowButtons(inside)
        }
    }
}

private struct Face: View {
    let model: AppModel
    let size: CGSize
    let ink, paper, fill: UInt32

    private var type: Typeface { Typeface(family: model.prefs.font, weight: model.prefs.weight) }
    private var controlsVisible: Bool { model.hovering || !model.engine.isRunning }
    private var isPaused: Bool { if case .paused = model.engine.status { true } else { false } }
    private let pad: CGFloat = 26

    var body: some View {
        Group {
            if TimerView.isCompact(size) { compact } else { poster }
        }
        .foregroundStyle(Color(hex: ink))
        .frame(width: size.width, height: size.height)
        .animation(.smooth(duration: 0.35), value: controlsVisible)
    }

    // MARK: Pôster

    private var poster: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            stage(CGSize(width: max(1, size.width - pad * 2), height: max(1, size.height - 42 - 20 - 46 - 24)))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            footer
        }
        .padding(.horizontal, pad)
        .padding(.top, 42)
        .padding(.bottom, 24)
    }

    @ViewBuilder
    private func stage(_ box: CGSize) -> some View {
        let scale = model.prefs.digitScale
        let m = type.metrics
        let row = m.digit * 4 + m.colon
        Group {
            switch model.prefs.viz {
            case .liquid:
                let s = min(box.width / (m.digit * 2), (box.height - 60) / (m.cap * 2.14)) * scale
                VStack(alignment: .leading, spacing: s * m.cap * 0.14) {
                    digits(.minutes, s)
                    digits(.seconds, s)
                }
                .padding(.bottom, 26)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)

            case .ring, .ticks:
                let side = min(box.width, box.height - 40)
                ZStack {
                    viz(travel: side * 3).frame(width: side, height: side)
                    digits(.full, side * 0.72 / row * scale)
                }

            case .dots, .eclipse:
                let s = box.width / row * scale * 0.8
                VStack(alignment: .leading, spacing: 26) {
                    viz(travel: box.width)
                    digits(.full, s)
                }
                .padding(.vertical, 26)

            case .line:
                VStack(alignment: .leading, spacing: 24) {
                    digits(.full, box.width / row * min(1, scale * 1.2))
                    viz(travel: box.width).frame(height: 24)
                }
                .padding(.bottom, 26)
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
        .id(model.prefs.viz)
        .transition(.opacity.combined(with: .scale(scale: 0.95)))
    }

    private func viz(travel: CGFloat) -> some View {
        ZStack {
            VizShape(style: model.prefs.viz, level: 1, units: Int((model.engine.total / 60).rounded(.up)), leading: true)
                .fill(Color(hex: ink).opacity(0.12))
            LiveViz(model: model, style: model.prefs.viz, travel: travel)
                .foregroundStyle(Color(hex: fill))
        }
        .accessibilityHidden(true)
    }

    private func digits(_ part: ClockDigits.Part, _ s: CGFloat) -> some View {
        ClockDigits(model: model, part: part, face: type, size: max(12, s), color: ink)
            .opacity(isPaused ? 0.45 : 1)
            .animation(.smooth(duration: 0.4), value: isPaused)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            if let f = model.finished {
                Text(f == .focus ? "Foco concluído. Respire." : "Pausa encerrada. Vamos?")
                    .font(type.font(13))
                    .transition(.blurReplace)
            } else {
                HStack(spacing: 14) {
                    ForEach(Phase.allCases, id: \.self) { p in
                        let current = p == model.engine.phase
                        if current || controlsVisible {
                            Tap(model: model, id: .phase(p), label: p.title) { model.select(p) } content: {
                                Text(p.title)
                                    .font(type.font(13))
                                    .opacity(current ? 1 : model.hovered == .phase(p) ? 0.85 : 0.5)
                            }
                            .transition(.blurReplace)
                        }
                    }
                }
                .transition(.blurReplace)
            }
            Spacer(minLength: 0)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(height: 20)
        .animation(.smooth(duration: 0.5), value: model.finished)
    }

    private var footer: some View {
        HStack(spacing: 12) {
            playButton(46)
            if controlsVisible {
                HStack(spacing: 5) {
                    icon(.reset, "arrow.counterclockwise", "Reiniciar") { model.reset() }
                    icon(.skip, "forward.end", "Pular") { model.skip() }
                    icon(.viz, "circle.lefthalf.filled", "Mudar visualização: \(model.prefs.viz.next.title)") { model.nextViz() }
                    icon(.compact, "arrow.down.right.and.arrow.up.left", "Modo compacto") { model.toggleCompact() }
                    SettingsTap(model: model)
                }
                .transition(.opacity)
            }
            Spacer(minLength: 0)
            pips
        }
        .frame(height: 46)
    }

    private var pips: some View {
        let e = model.engine
        let d: CGFloat = e.config.cycle > 5 ? 4 : 6
        return HStack(spacing: d - 1) {
            ForEach(0..<e.config.cycle, id: \.self) { i in
                let active = i == e.completed && e.phase == .focus
                Capsule()
                    .fill(Color(hex: ink).opacity(i < e.completed || active ? 1 : 0.28))
                    .frame(width: active ? 16 : d, height: d)
            }
        }
        .animation(.smooth(duration: 0.6), value: e.completed)
        .accessibilityElement()
        .accessibilityLabel("\(e.completed) de \(e.config.cycle) focos no ciclo")
    }

    // MARK: Compacto

    private var compact: some View {
        let m = type.metrics
        let s = min((size.width - 36) / (m.digit * 4 + m.colon), (size.height - 40) / m.cap) * min(1, model.prefs.digitScale * 1.15)
        return ZStack {
            if model.prefs.viz != .liquid {
                LiveViz(model: model, style: .line, travel: size.width)
                    .foregroundStyle(Color(hex: fill))
                    .frame(height: 6)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            digits(.full, s).opacity(model.hovering ? 0.12 : 1)

            if model.hovering {
                HStack(spacing: 14) {
                    icon(.reset, "arrow.counterclockwise", "Reiniciar") { model.reset() }
                    playButton(40)
                    icon(.skip, "forward.end", "Pular") { model.skip() }
                    icon(.compact, "arrow.up.left.and.arrow.down.right", "Expandir") { model.toggleCompact() }
                }
                .transition(.blurReplace)
            }
        }
    }

    // MARK: Peças

    private func playButton(_ d: CGFloat) -> some View {
        let running = model.engine.isRunning
        return Tap(model: model, id: .toggle, label: running ? "Pausar" : "Iniciar") { model.toggle() } content: {
            Circle().fill(Color(hex: ink)).frame(width: d, height: d)
                .overlay {
                    Image(systemName: running ? "pause.fill" : "play.fill")
                        .font(.system(size: d * 0.36, weight: .bold))
                        .foregroundStyle(Color(hex: paper))
                        .contentTransition(.symbolEffect(.replace))
                        .offset(x: running ? 0 : 1)
                        .animation(.smooth(duration: 0.3), value: running)
                }
        }
    }

    private func icon(_ id: Control, _ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Tap(model: model, id: id, label: label, action: action) { Glyph(symbol: symbol, lit: model.hovered == id) }
    }
}

/// Isolada para que a virada do segundo reavalie só os números, não a tela toda.
private struct ClockDigits: View {
    enum Part { case minutes, seconds, full }
    let model: AppModel
    let part: Part
    let face: Typeface
    let size: CGFloat
    let color: UInt32

    var body: some View {
        let clock = model.clock
        let text = switch part {
        case .minutes: String(clock.prefix(2))
        case .seconds: String(clock.suffix(2))
        case .full: clock
        }
        DigitRow(text: text, face: face, size: size, color: color)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Tempo restante")
            .accessibilityValue(clock)
            .accessibilityHidden(part == .seconds)
    }
}

private struct Glyph: View {
    let symbol: String
    let lit: Bool
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .semibold))
            .opacity(lit ? 1 : 0.7)
            .frame(width: 24, height: 30)
            .contentShape(Rectangle())
    }
}

private struct SettingsTap: View {
    let model: AppModel
    @Environment(\.openSettings) private var openSettings
    var body: some View {
        Tap(model: model, id: .settings, label: "Ajustes") { openSettings() } content: {
            Glyph(symbol: "slider.horizontal.3", lit: model.hovered == .settings)
        }
    }
}

/// Botão cujo estado visual vive no modelo, para as duas cópias reagirem juntas.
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
                .scaleEffect(pressed ? 0.88 : model.hovered == id ? 1.06 : 1)
                .animation(.spring(duration: 0.3, bounce: 0.4), value: pressed)
                .animation(.smooth(duration: 0.2), value: model.hovered)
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
