import Foundation

public struct Settings: Codable, Equatable, Sendable {
    public var focus = 25, short = 5, long = 15, cycle = 4
    public var autoBreaks = false, autoFocus = false

    public var theme = Theme.autoID
    public var custom = Palette(0xF2EDE4, 0x1F1B17, 0xC8401A, 0x3F6B4F, 0x2F5673)
    /// Vazio = fonte do sistema; ".rounded", ".serif", ".mono" = variantes; senão, família instalada.
    public var font = ""
    public var weight = 2
    public var viz = VizStyle.ring
    /// Tamanho dos números em relação ao máximo que cabe na janela.
    public var digitScale = 0.78

    public var notify = true
    public var sound = "Glass"
    public var volume = 0.7
    public var raiseWindow = true

    public var onTop = false
    public var menuBar = true
    public var hotKey = false
    public var autoUpdate = true

    public init() {}

    public static let minutes = 1...99

    public mutating func setMinutes(_ m: Int, for p: Phase) {
        let v = min(max(m, Self.minutes.lowerBound), Self.minutes.upperBound)
        switch p { case .focus: focus = v; case .short: short = v; case .long: long = v }
    }
    public func minutes(_ p: Phase) -> Int {
        switch p { case .focus: focus; case .short: short; case .long: long }
    }

    public var config: Engine.Config {
        .init(focus: Double(focus) * 60, short: Double(short) * 60, long: Double(long) * 60, cycle: cycle)
    }

    /// Sobrepõe o que foi salvo aos padrões, para que campos novos não apaguem ajustes antigos.
    public static func load(from data: Data?) -> Settings {
        guard let data,
              let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let base = try? JSONEncoder().encode(Settings()),
              var merged = try? JSONSerialization.jsonObject(with: base) as? [String: Any]
        else { return Settings() }
        merged.merge(saved) { $1 }
        guard let out = try? JSONSerialization.data(withJSONObject: merged) else { return Settings() }
        return (try? JSONDecoder().decode(Settings.self, from: out)) ?? Settings()
    }
}

public struct History: Codable, Sendable {
    public struct Day: Codable, Sendable { public var sessions = 0; public var seconds = 0.0 }
    public private(set) var days: [String: Day] = [:]
    public init() {}

    static func key(_ d: Date, _ cal: Calendar) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    public mutating func record(_ seconds: TimeInterval, on date: Date, calendar: Calendar = .current) {
        days[Self.key(date, calendar), default: Day()].sessions += 1
        days[Self.key(date, calendar)]!.seconds += seconds
    }

    public func day(_ date: Date, calendar: Calendar = .current) -> Day { days[Self.key(date, calendar)] ?? Day() }

    /// Soma dos últimos `n` dias, incluindo hoje.
    public func last(_ n: Int, from date: Date, calendar: Calendar = .current) -> Day {
        (0..<n).reduce(into: Day()) { sum, i in
            let d = day(calendar.date(byAdding: .day, value: -i, to: date)!, calendar: calendar)
            sum.sessions += d.sessions; sum.seconds += d.seconds
        }
    }

    /// Dias seguidos com ao menos um foco. Hoje ainda vazio não quebra a sequência.
    public func streak(from date: Date, calendar: Calendar = .current) -> Int {
        var d = date, n = 0
        if day(d, calendar: calendar).sessions == 0 { d = calendar.date(byAdding: .day, value: -1, to: d)! }
        while day(d, calendar: calendar).sessions > 0 {
            n += 1
            d = calendar.date(byAdding: .day, value: -1, to: d)!
        }
        return n
    }

    public var all: Day { days.values.reduce(into: Day()) { $0.sessions += $1.sessions; $0.seconds += $1.seconds } }
}
