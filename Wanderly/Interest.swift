nonisolated enum Interest: String, Codable, CaseIterable, Identifiable {
    case history
    case architecture
    case nature
    case museumsAndArt
    case gastronomy
    case unusualPlaces

    var id: String { rawValue }

    var title: String {
        switch self {
        case .history: "История"
        case .architecture: "Архитектура"
        case .nature: "Природа"
        case .museumsAndArt: "Музеи и искусство"
        case .gastronomy: "Гастрономия"
        case .unusualPlaces: "Необычные места"
        }
    }
}
