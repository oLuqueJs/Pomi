import AppKit
import PomiCore
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_: Notification) {
        #if DEBUG
        if let dir = ProcessInfo.processInfo.environment["POMI_SNAPSHOT"] { Snapshots.run(dir); return }
        if ProcessInfo.processInfo.environment["POMI_UPDATE"] != nil { Task { await Updater.shared.debugRun() }; return }
        #endif
        let model = AppModel.shared
        model.launch()
        NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { e in
            if let w = model.window, e.window === w { model.scroll(e); return nil }
            return e
        }
    }
    func applicationWillTerminate(_: Notification) { Updater.shared.installIfReady() }
    func applicationShouldTerminateAfterLastWindowClosed(_: NSApplication) -> Bool { false }
}

@main
struct PomiApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @Bindable private var model = AppModel.shared

    var body: some Scene {
        Window("Pomi", id: "main") {
            TimerView(model: model)
                .frame(minWidth: 180, minHeight: 52)
                .background(WindowReader { model.attach($0) })
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(TimerView.defaultSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .appInfo) {
                Button("Verificar Atualizações…") { Updater.shared.checkFromMenu() }
            }
            CommandMenu("Timer") { TimerCommands(model: model) }
        }

        SwiftUI.Settings { SettingsView(model: model) }

        MenuBarExtra(isInserted: $model.prefs.menuBar) {
            MenuBarContent(model: model)
        } label: {
            MenuBarLabel(model: model)
        }
    }
}

/// View própria: lida direto na cena, a hora faria o SwiftUI refazer todos os menus a cada segundo.
private struct MenuBarLabel: View {
    let model: AppModel
    var body: some View {
        if !model.engine.isIdle {
            Text(model.clock).monospacedDigit()
        } else if model.finished == nil {
            Image(nsImage: TomatoMark.menuBar)
        } else {
            Image(systemName: "bell.fill")
        }
    }
}

private struct TimerCommands: View {
    @Bindable var model: AppModel

    private func bare(_ key: KeyEquivalent) -> KeyboardShortcut? {
        model.windowIsKey ? KeyboardShortcut(key, modifiers: []) : nil
    }

    var body: some View {
        Button(model.engine.isRunning ? "Pausar" : "Iniciar") { model.toggle() }
            .keyboardShortcut(bare(.space))
        Button("Reiniciar") { model.reset() }.keyboardShortcut("r")
        Button("Pular") { model.skip() }.keyboardShortcut(.rightArrow)
        Divider()
        Button("Mais 1 minuto") { if model.engine.isIdle { model.adjust(1) } else { model.extend(minutes: 1) } }
            .keyboardShortcut(bare(.upArrow))
        Button("Menos 1 minuto") { model.adjust(-1) }
            .keyboardShortcut(bare(.downArrow))
            .disabled(!model.engine.isIdle)
        Divider()
        ForEach(Array(Phase.allCases.enumerated()), id: \.element) { i, p in
            Button(p.title) { model.select(p) }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)")))
        }
        Divider()
        Picker("Visualização", selection: $model.prefs.viz.animation(.smooth(duration: 0.5))) {
            ForEach(VizStyle.allCases, id: \.self) { Text($0.title).tag($0) }
        }
        Button("Próxima visualização") { model.nextViz() }.keyboardShortcut(bare("v"))
        Button("Modo compacto") { model.toggleCompact() }.keyboardShortcut("m", modifiers: [.command, .shift])
        Toggle("Sempre visível", isOn: $model.prefs.onTop).keyboardShortcut("t")
    }
}

private struct MenuBarContent: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    var body: some View {
        Text("\(model.engine.phase.title) · \(model.clock)")
        Button(model.engine.isRunning ? "Pausar" : "Iniciar") { model.toggle() }
        Button("Reiniciar") { model.reset() }
        Button("Pular") { model.skip() }
        if !model.engine.isIdle { Button("Mais 5 minutos") { model.extend(minutes: 5) } }
        Divider()
        Button("Abrir Pomi") { NSApp.activate(); openWindow(id: "main") }
        Button("Ajustes…") { NSApp.activate(); openSettings() }
        Divider()
        if case .ready(let v) = Updater.shared.state {
            Button("Reiniciar para atualizar (\(v))") { Updater.shared.restart() }
        }
        Button("Encerrar") { NSApp.terminate(nil) }
    }
}
