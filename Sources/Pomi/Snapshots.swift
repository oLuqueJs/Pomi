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
        let big = TimerView.defaultSize, small = TimerView.compactSize
        let shots: [(String, AnyView, CGSize)] = [
            ("1-tomato", AnyView(timer(prefs("light", "", 2, .tomato), 640, true)), big),
            ("2-ring", AnyView(timer(prefs("light", "", 2, .ring), 640)), big),
            ("3-ticks", AnyView(timer(prefs("dark", "", 1, .ticks), 640, true)), big),
            ("4-dots", AnyView(timer(prefs("gruvbox", ".mono", 2, .dots), 640)), big),
            ("5-eclipse", AnyView(timer(prefs("mocha", ".rounded", 2, .eclipse), 800)), big),
            ("6-line", AnyView(timer(prefs("bone", ".serif", 1, .line), 640)), big),
            ("7-compact", AnyView(timer(prefs("light"), 700)), small),
            ("8-compact-line", AnyView(timer(prefs("nord", "", 2, .ring), 700)), small),
            ("8-compact-hover", AnyView(timer(prefs("nord"), 700, true)), small),
        ] + SettingsView.Tab.allCases.map { t in
            ("9-" + "\(t)", AnyView(SettingsView(model: AppModel(prefs: prefs(t == .look ? "custom" : "light")), tab: t)), CGSize(width: 500, height: 560))
        }
        Task {
            exportIcon(dir)
            await docs(dir)
            await rollCheck(dir)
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
        let settings = CGSize(width: 500, height: 560)
        let s = Stage(AnyView(SettingsView(model: AppModel(prefs: look), tab: .look)), settings)
        try? await Task.sleep(for: .milliseconds(400))
        write(framed([s.capture()], settings), "\(dir)/doc-ajustes.png")
        s.close()

        // Uma sessão inteira em poucos segundos.
        let models = [VizStyle.ring, .tomato, .dots].map { v in
            var p = Prefs(); p.viz = v; p.theme = v == .tomato ? "dark" : "light"; return AppModel(prefs: p)
        }
        let stages = models.map { m in m.debugStart(elapsed: 0); return Stage(AnyView(TimerView(model: m)), big) }
        try? await Task.sleep(for: .milliseconds(400))
        let url = URL(fileURLWithPath: dir + "/doc-sessao.gif") as CFURL
        let times = Array(stride(from: 0.0, to: 1500, by: 1500.0 / 72))
        guard let gif = CGImageDestinationCreateWithURL(url, "com.compuserve.gif" as CFString, times.count, nil) else { return }
        CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        for t in times {
            models.forEach { $0.debugStart(elapsed: t) }
            try? await Task.sleep(for: .milliseconds(60))
            let frame = framed(stages.map { $0.capture() }, big, background: .white, scale: 1.5)
            CGImageDestinationAddImage(gif, frame.cgImage!, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.08]] as CFDictionary)
        }
        CGImageDestinationFinalize(gif)
        stages.forEach { $0.close() }
    }

    private final class Stage {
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
    private static func framed(_ reps: [NSBitmapImageRep], _ size: CGSize, background: NSColor = .clear, scale: CGFloat = 2) -> NSBitmapImageRep {
        let gap: CGFloat = 18, pad: CGFloat = 2
        let w = size.width * CGFloat(reps.count) + gap * CGFloat(reps.count - 1) + pad * 2, h = size.height + pad * 2
        let out = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(w * scale), pixelsHigh: Int(h * scale), bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: out)
        NSGraphicsContext.current?.cgContext.scaleBy(x: scale, y: scale)
        background.setFill()
        CGRect(x: 0, y: 0, width: w, height: h).fill()
        for (i, rep) in reps.enumerated() {
            let r = CGRect(x: pad + CGFloat(i) * (size.width + gap), y: pad, width: size.width, height: size.height)
            let shape = NSBezierPath(roundedRect: r, xRadius: 16, yRadius: 16)
            NSGraphicsContext.saveGraphicsState()
            shape.addClip()
            rep.draw(in: r)
            NSGraphicsContext.restoreGraphicsState()
            NSColor(white: 0.5, alpha: 0.35).setStroke()
            shape.lineWidth = 1
            shape.stroke()
        }
        NSGraphicsContext.restoreGraphicsState()
        return out
    }
}
#endif
