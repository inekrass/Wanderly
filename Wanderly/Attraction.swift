import Foundation

nonisolated struct Attraction: Codable, Identifiable, Equatable {
    let id: String
    let countryCode: String
    let name: String
    let region: String
    let description: String
    let categories: [Interest]
    let tier: Tier
    let latitude: Double?
    let longitude: Double?
    let photos: [Photo]
    let sourceURL: URL?

    // Редакционная категория каталога, а не измеренная популярность.
    nonisolated enum Tier: String, Codable {
        case mustSee
        case discovery
    }

    nonisolated struct Photo: Codable, Equatable {
        let source: Source
        let author: String?
        let license: String?
        let originalURL: URL?
        var title: String? = nil
        var licenseURL: URL? = nil
        var credit: String? = nil
        var modifications: String? = nil
        var caption: String? = nil

        nonisolated enum Source: Codable, Equatable {
            case local(name: String)
            case remote(url: URL)
        }
    }
}
