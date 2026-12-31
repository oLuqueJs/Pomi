public enum VizStyle: String, Codable, CaseIterable, Sendable {
    case ring, liquid, ticks, dots, eclipse, line

    public var title: String {
        switch self {
        case .liquid: "Líquido"
        case .ring: "Anel"
        case .ticks: "Relógio"
        case .dots: "Minutos"
        case .eclipse: "Eclipse"
        case .line: "Linha"
        }
    }
    public var next: VizStyle {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }
}
