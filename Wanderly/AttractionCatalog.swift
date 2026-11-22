import Foundation

nonisolated struct AttractionCatalog {
    nonisolated enum LoadError: LocalizedError, Equatable {
        case fileNotFound(String)
        case unreadableFile(String)
        case invalidJSON(String)
        case duplicateID(String)

        var errorDescription: String? {
            switch self {
            case .fileNotFound(let name):
                "Файл каталога \(name).json не найден в ресурсах приложения."
            case .unreadableFile(let name):
                "Не удалось прочитать файл каталога \(name).json."
            case .invalidJSON(let reason):
                "Некорректный JSON каталога: \(reason)"
            case .duplicateID(let id):
                "В каталоге повторяется идентификатор достопримечательности: \(id)."
            }
        }
    }

    static func load(resource: String = "attractions", bundle: Bundle = .main) throws -> [Attraction] {
        guard let url = bundle.url(forResource: resource, withExtension: "json") else {
            throw LoadError.fileNotFound(resource)
        }

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw LoadError.unreadableFile(resource)
        }
        return try decode(data)
    }

    static func decode(_ data: Data) throws -> [Attraction] {
        let attractions: [Attraction]
        do {
            attractions = try JSONDecoder().decode([Attraction].self, from: data)
        } catch {
            throw LoadError.invalidJSON(String(describing: error))
        }

        var ids: Set<String> = []
        for attraction in attractions {
            guard ids.insert(attraction.id).inserted else {
                throw LoadError.duplicateID(attraction.id)
            }
        }
        return attractions
    }
}
