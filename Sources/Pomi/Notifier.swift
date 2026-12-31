import AppKit
import Carbon.HIToolbox
import PomiCore
import UserNotifications

@MainActor
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()
    static let sounds = ["Glass", "Hero", "Ping", "Purr", "Submarine", "Blow", "Tink", "Funk"]

    private var playing: NSSound?
    // Fora de um .app (ex.: `swift run`) o centro de notificações derruba o processo.
    private let center = Bundle.main.bundleURL.pathExtension == "app" ? UNUserNotificationCenter.current() : nil

    func setUp() {
        center?.delegate = self
        let start = UNNotificationAction(identifier: "start", title: "Iniciar")
        let skip = UNNotificationAction(identifier: "skip", title: "Pular")
        center?.setNotificationCategories([
            UNNotificationCategory(identifier: "next", actions: [start, skip], intentIdentifiers: []),
        ])
    }

    func requestPermission() {
        center?.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func isDenied() async -> Bool {
        guard let center else { return false }
        return await center.notificationSettings().authorizationStatus == .denied
    }

    func post(done: Phase, next: Phase, minutes: Int, auto: Bool) {
        let c = UNMutableNotificationContent()
        c.title = done == .focus ? "Foco concluído" : "Pausa encerrada"
        let what = next == .focus ? "\(minutes) min de foco" : "\(minutes) min de \(next.title.lowercased())"
        c.body = auto ? "Começando agora: \(what)." : "A seguir: \(what)."
        if !auto { c.categoryIdentifier = "next" }
        c.interruptionLevel = .active
        center?.add(UNNotificationRequest(identifier: "phase", content: c, trigger: nil))
    }

    func clear() { center?.removeDeliveredNotifications(withIdentifiers: ["phase"]) }

    func play(_ p: Prefs) {
        guard !p.sound.isEmpty, let s = NSSound(named: p.sound) else { return }
        playing?.stop()
        s.volume = Float(p.volume)
        s.play()
        playing = s
    }

    nonisolated func userNotificationCenter(_: UNUserNotificationCenter, willPresent _: UNNotification) async
        -> UNNotificationPresentationOptions { [.banner, .list] }

    nonisolated func userNotificationCenter(_: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
        let id = r.actionIdentifier
        await MainActor.run {
            switch id {
            case "start": AppModel.shared.start()
            case "skip": AppModel.shared.skip()
            default:
                NSApp.activate()
                AppModel.shared.window?.makeKeyAndOrderFront(nil)
            }
        }
    }
}

/// Atalho global ⌃⌥P. A API Carbon dispensa a permissão de Acessibilidade.
@MainActor
enum HotKey {
    private static var ref: EventHotKeyRef?
    private static var installed = false

    static func set(_ on: Bool) {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
        guard on else { return }
        if !installed {
            installed = true
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
                DispatchQueue.main.async { AppModel.shared.toggle() }
                return noErr
            }, 1, &spec, nil, nil)
        }
        RegisterEventHotKey(UInt32(kVK_ANSI_P), UInt32(controlKey | optionKey),
                            EventHotKeyID(signature: 0x504F4D49, id: 1), GetApplicationEventTarget(), 0, &ref)
    }
}
