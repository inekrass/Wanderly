import Foundation
import Observation

@MainActor
@Observable
final class FavoritesStore {
    private static let key = "favoriteAttractionIDs"
    private let defaults: UserDefaults
    private(set) var ids: Set<String>

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        ids = Set(defaults.stringArray(forKey: Self.key) ?? [])
    }

    func add(_ id: String) {
        if ids.insert(id).inserted {
            save()
        }
    }

    func remove(_ id: String) {
        if ids.remove(id) != nil {
            save()
        }
    }

    private func save() {
        defaults.set(ids.sorted(), forKey: Self.key)
    }
}
