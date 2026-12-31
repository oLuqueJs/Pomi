public enum VizStyle: String, Codable, CaseIterable, Sendable {
    case ring, ticks, dots, eclipse, line, tomato

    public var title: String {
        switch self {
        case .ring: "Anel"
        case .ticks: "Relógio"
        case .dots: "Minutos"
        case .eclipse: "Eclipse"
        case .line: "Linha"
        case .tomato: "Tomate"
        }
    }
    /// Um valor desconhecido (visualização removida ou de versão mais nova) vira o padrão,
    /// em vez de invalidar todos os ajustes salvos.
    public init(from decoder: Decoder) throws {
        self = VizStyle(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .ring
    }

    public var next: VizStyle {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }
}
