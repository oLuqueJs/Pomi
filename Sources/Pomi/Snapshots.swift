#if DEBUG
import AppKit
import PomiCore
import SwiftUI

/// `POMI_SNAPSHOT=/pasta` renderiza as telas em PNG sem tocar nos dados do usuário.
@MainActor
enum Snapshots {
    static func run(_ dir: String) {
        func prefs(_ theme: String, _ font: String = "", _ weight: Int = 2, _ viz: VizStyle = .ring) -> Prefs {
            var p = Prefs(); p.viz = viz; p.theme = theme; p.font = font; p.weight = weight; return p
        }
        func timer(_ p: Prefs, _ elapsed: Double, _ hover: Bool = false) -> TimerView {
            let m = AppModel(prefs: p)
            if elapsed > 0 { m.debugStart(elapsed: elapsed) }
            m.hovering = hover
            return TimerView(model: m)
        }
        func paused() -> TimerView {
            let m = AppModel(prefs: prefs("light")); m.debugStart(elapsed: 640); m.debugPause(); return TimerView(model: m)
        }
        let big = TimerView.defaultSize, small = TimerView.compactSize
        let shots: [(String, AnyView, CGSize)] = [
            ("1-tomato", AnyView(timer(prefs("light", "", 2, .tomato), 640, true)), big),
            ("2-ring", AnyView(timer(prefs("light", "", 2, .ring), 640)), big),
            ("3-ticks", AnyView(timer(prefs("dark", "", 1, .ticks), 640, true)), big),
            ("4-dots", AnyView(timer(prefs("gruvbox", ".mono", 2, .dots), 640)), big),
            ("5-eclipse", AnyView(timer(prefs("mocha", ".rounded", 2, .eclipse), 800)), big),
            ("6-line", AnyView(timer(prefs("bone", ".serif", 1, .line), 640)), big),
            ("0-idle", AnyView(TimerView(model: AppModel(prefs: prefs("light")))), big),
            ("0-idle-ticks", AnyView(TimerView(model: AppModel(prefs: prefs("dark", "", 2, .ticks)))), CGSize(width: 340, height: 500)),
            ("0-paused", AnyView(paused()), big),
            ("a-rayo", AnyView(timer(prefs("rayo"), 640)), big),
            ("a-rayo-light", AnyView(timer(prefs("rayo-light"), 640)), big),
            ("7-compact", AnyView(timer(prefs("light"), 700)), small),
            ("8-compact-line", AnyView(timer(prefs("nord", "", 2, .ring), 700)), small),
            ("8-compact-hover", AnyView(timer(prefs("nord"), 700, true)), small),
        ] + SettingsView.Tab.allCases.map { t in
            ("9-" + "\(t)", AnyView(SettingsPane(model: AppModel(prefs: prefs(t == .look ? "custom" : "light")), tab: t)), CGSize(width: 480, height: t.height))
        }
        Task {
            exportIcon(dir)
            await docs(dir)
            await rollCheck(dir)
            await motionCheck(dir)
            for (name, view, size) in shots {
                let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
                host.frame = CGRect(origin: .zero, size: size)
                let w = NSWindow(contentRect: CGRect(origin: CGPoint(x: -5000, y: -5000), size: size),
                                 styleMask: .borderless, backing: .buffered, defer: false)
                w.isReleasedWhenClosed = false
                w.appearance = NSAppearance(named: .aqua)
                w.contentView = host
                w.orderFrontRegardless()
                try? await Task.sleep(for: .milliseconds(500))
                let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
                host.cacheDisplay(in: host.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])!
                    .write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
                w.close()
            }
            NSApp.terminate(nil)
        }
    }

    static func write(_ rep: NSBitmapImageRep, _ path: String) {
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }

    /// Gera Pomi.iconset; `scripts/icon.sh` o converte em Support/Pomi.icns.
    private static func exportIcon(_ dir: String) {
        let set = dir + "/Pomi.iconset"
        try? FileManager.default.createDirectory(atPath: set, withIntermediateDirectories: true)
        for s in [16, 32, 128, 256, 512] {
            for k in [1, 2] {
                let r = ImageRenderer(content: AppIcon())
                r.scale = CGFloat(s * k) / 1024
                guard let image = r.cgImage else { continue }
                write(NSBitmapImageRep(cgImage: image), "\(set)/icon_\(s)x\(s)\(k == 2 ? "@2x" : "").png")
            }
        }
    }

    /// Captura a troca de dígitos no meio da animação.
    private static func rollCheck(_ dir: String) async {
        let size = CGSize(width: 420, height: 160)
        let w = NSWindow(contentRect: CGRect(origin: CGPoint(x: 0, y: 0), size: size), styleMask: .borderless, backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false
        let v = DigitRowView(frame: CGRect(origin: .zero, size: size))
        w.contentView = v
        w.orderFrontRegardless()
        let face = Typeface(family: "", weight: 2)
        v.update(Array("20:00"), face, 120, 0)
        try? await Task.sleep(for: .milliseconds(300))
        v.update(Array("19:59"), face, 120, 0)
        for ms in [60, 60, 400] {
            try? await Task.sleep(for: .milliseconds(ms))
            guard let l = v.layer?.presentation(),
                  let ctx = CGContext(data: nil, width: 840, height: 320, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { continue }
            ctx.setFillColor(.white); ctx.fill(CGRect(x: 0, y: 0, width: 840, height: 320))
            ctx.translateBy(x: 0, y: 320); ctx.scaleBy(x: 2, y: -2)
            l.render(in: ctx)
            if let i = ctx.makeImage() { write(NSBitmapImageRep(cgImage: i), dir + "/roll-\(ms)-\(Int(now() * 1000) % 100000).png") }
        }
        w.close()
    }

    /// Gira o mostrador com eventos de mouse de verdade e captura o alarme tocando.
    private static func motionCheck(_ dir: String) async {
        let size = TimerView.defaultSize
        for viz in [VizStyle.ring, .ticks] {
            var p = Prefs(); p.viz = viz; p.theme = "light"
            let m = AppModel(prefs: p), s = Stage(AnyView(TimerView(model: m)), size)
            try? await Task.sleep(for: .milliseconds(400))
            let c = CGPoint(x: size.width / 2, y: size.height - 40 - 28 - 20 - (size.height - 172) / 2)
            func send(_ type: NSEvent.EventType, _ degrees: Double) {
                let a = degrees * .pi / 180, r = 126.0
                let e = NSEvent.mouseEvent(with: type, location: CGPoint(x: c.x + r * sin(a), y: c.y + r * cos(a)), modifierFlags: [],
                                           timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: s.window.windowNumber,
                                           context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
                s.window.sendEvent(e)
            }
            send(.leftMouseDown, 150)
            for d in stride(from: 150.0, through: 240, by: 3) { send(.leftMouseDragged, d) }
            try? await Task.sleep(for: .milliseconds(1800))
            write(s.capture(), "\(dir)/wind-\(viz)-hold.png")
            print("corda", viz, m.clock, m.winding)
            send(.leftMouseUp, 240)
            try? await Task.sleep(for: .milliseconds(1800))
            write(s.capture(), "\(dir)/wind-\(viz)-done.png")
            print("solto", viz, m.clock, m.winding)
            s.close()
        }
        for viz in VizStyle.allCases {
            var p = Prefs(); p.viz = viz; p.theme = "light"
            let m = AppModel(prefs: p), s = Stage(AnyView(TimerView(model: m)), size)
            try? await Task.sleep(for: .milliseconds(300))
            m.motion.kick(offset: -0.9, ring: true, at: now())
            for i in 0..<3 {
                try? await Task.sleep(for: .milliseconds(300))
                write(s.capture(), "\(dir)/alarm-\(viz)-\(i).png")
            }
            s.close()
        }
        // A janela de Ajustes de verdade, com a barra de abas do sistema.
        let items = NSApp.mainMenu?.items.first?.submenu?.items ?? []
        if let item = items.first(where: { $0.keyEquivalent == "," }), let action = item.action {
            NSApp.sendAction(action, to: item.target, from: item)
            try? await Task.sleep(for: .milliseconds(900))
            for w in NSApp.windows where w.isVisible && w.toolbar != nil {
                guard let v = w.contentView?.superview, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { continue }
                v.cacheDisplay(in: v.bounds, to: rep)
                write(rep, dir + "/settings-window.png")
                w.close()
            }
        }
    }

    /// Percorre os estados da janela real: compacta, minimizada, ampliada e em tela cheia.
    static func windowCheck(_ m: AppModel, _ dir: String) async {
        guard let w = m.window else { return }
        func shot(_ name: String) async {
            try? await Task.sleep(for: .milliseconds(1500))
            let b = [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].compactMap { w.standardWindowButton($0) }
            print(name, "janela", w.frame, "min", w.contentMinSize, "mini", w.isMiniaturized, "cheia", w.styleMask.contains(.fullScreen), "compacta", TimerView.isCompact(w.frame.size), "hover", m.hovering,
                  "botoes", b.map { "\($0.convert($0.bounds, to: nil).origin) a=\($0.alphaValue) on=\($0.isEnabled) h=\($0.isHidden)" })
            if let v = w.contentView?.superview, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
                v.cacheDisplay(in: v.bounds, to: rep); write(rep, "\(dir)/win-\(name).png")
            }
        }
        func hover(_ on: Bool) { m.hovering = on }
        if ProcessInfo.processInfo.environment["POMI_CLICKS"] != nil { await clickCheck(m, w, dir); return }
        await shot("0-inicio")
        hover(true); await shot("1-hover")
        m.toggleCompact(); await shot("2-compacta")
        m.toggleCompact(); await shot("3-expandida")
        m.toggleCompact(); hover(false); await shot("4-compacta-sem-mouse")
        m.toggleCompact(); m.toggleCompact(); m.toggleCompact(); await shot("5-cliques-rapidos")
        m.toggleCompact(); w.miniaturize(nil); await shot("5b-compacta-minimizada"); w.deminiaturize(nil)
        try? await Task.sleep(for: .seconds(1)); m.toggleCompact()
        w.miniaturize(nil); await shot("6-minimizada"); w.deminiaturize(nil); await shot("7-restaurada")
        w.performZoom(nil); await shot("8-zoom"); w.performZoom(nil); await shot("9-zoom-volta")
        print("comportamento", w.collectionBehavior, "ativo", NSApp.isActive, "politica", NSApp.activationPolicy().rawValue); NSApp.activate(); w.makeKeyAndOrderFront(nil)
        try? await Task.sleep(for: .seconds(1)); w.toggleFullScreen(nil); await shot("A-tela-cheia"); w.toggleFullScreen(nil); await shot("B-volta")
    }

    private static func click(_ w: NSWindow, _ x: Double, _ yFromTop: Double) async {
        for type in [NSEvent.EventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
            let e = NSEvent.mouseEvent(with: type, location: CGPoint(x: x, y: w.frame.height - yFromTop), modifierFlags: [],
                                       timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber,
                                       context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            NSApp.postEvent(e, atStart: false)
            try? await Task.sleep(for: .milliseconds(120))
        }
        try? await Task.sleep(for: .milliseconds(900))
    }

    /// Clica nos ícones da janela e percorre as abas dos Ajustes.
    private static func clickCheck(_ m: AppModel, _ w: NSWindow, _ dir: String) async {
        NSApp.activate(); w.makeKeyAndOrderFront(nil); w.ignoresMouseEvents = false
        try? await Task.sleep(for: .seconds(1))
        m.hovering = true
        try? await Task.sleep(for: .milliseconds(600))
        func save(_ w: NSWindow, _ name: String) {
            guard let v = w.contentView?.superview, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return }
            v.cacheDisplay(in: v.bounds, to: rep); write(rep, "\(dir)/\(name).png")
        }
        save(w, "click-0")
        for _ in 0..<2 {
            await click(w, w.frame.width / 2, w.frame.height - 46)
            print("controle: Pausar/Retomar -> rodando", m.engine.isRunning)
        }
        for x in stride(from: w.frame.width - 130, to: w.frame.width, by: 12) {
            m.hovered = nil
            let before = (m.prefs.viz, w.frame.size)
            await click(w, x, 15)
            let s = NSApp.windows.first { $0 !== w && $0.isVisible && $0.toolbar != nil }
            print("x=\(x - w.frame.width)", "sobre", m.hovered as Any, "viz", before.0, "->", m.prefs.viz, "tam", before.1, "->", w.frame.size, "ajustes", s != nil)
            if TimerView.isCompact(w.frame.size) { m.toggleCompact(); try? await Task.sleep(for: .milliseconds(600)) }
            if let s { await settings(s, save); s.close(); w.makeKeyAndOrderFront(nil); m.hovering = true }
        }
    }

    private static func settings(_ s: NSWindow, _ save: (NSWindow, String) -> Void) async {
        for i in s.toolbar?.items.indices ?? 0..<0 {
            guard let item = s.toolbar?.items[i], let action = item.action else { continue }
            NSApp.sendAction(action, to: item.target, from: item)
            for ms in [80, 1200] {
                try? await Task.sleep(for: .milliseconds(ms))
                print("  aba", i, item.label, "após", ms, "ms:", s.title, s.frame); save(s, "tab-\(i)-\(ms)")
            }
        }
    }

    // MARK: Imagens do README

    private static func docs(_ dir: String) async {
        func timer(_ viz: VizStyle, _ theme: String, _ elapsed: Double, font: String = "", weight: Int = 2) -> AnyView {
            var p = Prefs(); p.viz = viz; p.theme = theme; p.font = font; p.weight = weight
            let m = AppModel(prefs: p)
            m.debugStart(elapsed: elapsed)
            return AnyView(TimerView(model: m))
        }
        let big = TimerView.defaultSize
        let shots: [(String, AnyView)] = [
            ("anel", timer(.ring, "light", 640)),
            ("relogio", timer(.ticks, "tokyo", 640, weight: 1)),
            ("minutos", timer(.dots, "gruvbox", 640, font: ".mono")),
            ("eclipse", timer(.eclipse, "mocha", 800, font: ".rounded")),
            ("linha", timer(.line, "bone", 640, font: ".serif", weight: 1)),
            ("tomate", timer(.tomato, "dark", 400)),
        ]
        for (name, view) in shots {
            let stage = Stage(view, big)
            try? await Task.sleep(for: .milliseconds(400))
            write(framed([stage.capture()], big), "\(dir)/doc-\(name).png")
            stage.close()
        }
        var look = Prefs(); look.theme = "light"
        let settings = CGSize(width: 480, height: 640)
        let s = Stage(AnyView(SettingsPane(model: AppModel(prefs: look), tab: .look)), settings)
        try? await Task.sleep(for: .milliseconds(400))
        write(framed([s.capture()], settings), "\(dir)/doc-ajustes.png")
        s.close()

        // Uma sessão inteira em poucos segundos. O GIF só tem transparência total, daí a borda sem suavização.
        let models = [(VizStyle.ring, "light"), (.tomato, "dark"), (.dots, "rayo")].map { v, theme in
            var p = Prefs(); p.viz = v; p.theme = theme; return AppModel(prefs: p)
        }
        let stages = models.map { m in m.debugStart(elapsed: 0); return Stage(AnyView(TimerView(model: m)), big) }
        try? await Task.sleep(for: .milliseconds(400))
        let url = URL(fileURLWithPath: dir + "/doc-sessao.gif") as CFURL
        let times = Array(stride(from: 0.0, to: 1500, by: 1500.0 / 72))
        guard let movie = CGImageDestinationCreateWithURL(url, "com.compuserve.gif" as CFString, times.count, nil) else { return }
        CGImageDestinationSetProperties(movie, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        for t in times {
            models.forEach { $0.debugStart(elapsed: t) }
            try? await Task.sleep(for: .milliseconds(60))
            let frame = framed(stages.map { $0.capture() }, big, scale: 1.5, hardEdge: true)
            CGImageDestinationAddImage(movie, frame.cgImage!, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.08]] as CFDictionary)
        }
        CGImageDestinationFinalize(movie)
        stages.forEach { $0.close() }
    }

    @MainActor private final class Stage {
        let host: NSHostingView<AnyView>, window: NSWindow
        init(_ view: AnyView, _ size: CGSize) {
            host = NSHostingView(rootView: AnyView(view.frame(width: size.width, height: size.height)))
            host.frame = CGRect(origin: .zero, size: size)
            window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -5000, y: -5000), size: size),
                              styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.appearance = NSAppearance(named: .aqua)
            window.contentView = host
            window.orderFrontRegardless()
        }
        func capture() -> NSBitmapImageRep {
            let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
            host.cacheDisplay(in: host.bounds, to: rep)
            return rep
        }
        func close() { window.close() }
    }

    /// Cantos arredondados e um fio de contorno, como uma janela.
    private static func framed(_ reps: [NSBitmapImageRep], _ size: CGSize, scale: CGFloat = 2, hardEdge: Bool = false) -> NSBitmapImageRep {
        let gap: CGFloat = 18, pad: CGFloat = 2
        let w = size.width * CGFloat(reps.count) + gap * CGFloat(reps.count - 1) + pad * 2, h = size.height + pad * 2
        let out = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(w * scale), pixelsHigh: Int(h * scale), bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: out)
        NSGraphicsContext.current?.cgContext.scaleBy(x: scale, y: scale)
        for (i, rep) in reps.enumerated() {
            let r = CGRect(x: pad + CGFloat(i) * (size.width + gap), y: pad, width: size.width, height: size.height)
            let shape = NSBezierPath(roundedRect: r, xRadius: 16, yRadius: 16)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current?.shouldAntialias = !hardEdge
            shape.addClip()
            rep.draw(in: r)
            NSColor(white: 0.5, alpha: 0.35).setStroke()
            // Por dentro do recorte, sobre o cartão: nada se mistura com o fundo da página.
            if hardEdge { shape.lineWidth = 2.5; shape.stroke() }
            NSGraphicsContext.restoreGraphicsState()
            NSColor(white: 0.5, alpha: 0.35).setStroke()
            if !hardEdge {
                shape.lineWidth = 1
                shape.stroke()
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        return out
    }
}
#endif
