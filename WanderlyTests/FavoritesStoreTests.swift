import Foundation
import Testing
@testable import Wanderly

@MainActor
struct FavoritesStoreTests {
    private func withIsolatedDefaults(_ test: (UserDefaults) -> Void) throws {
        let suite = "Wanderly.FavoritesTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        test(defaults)
    }

    @Test func addsAnAttraction() throws {
        try withIsolatedDefaults { defaults in
            let store = FavoritesStore(defaults: defaults)
            #expect(store.ids.isEmpty)
            store.add("am-garni-temple")
            #expect(store.ids == ["am-garni-temple"])
        }
    }

    @Test func removesOnlyTheRequestedAttraction() throws {
        try withIsolatedDefaults { defaults in
            let store = FavoritesStore(defaults: defaults)
            store.add("am-garni-temple")
            store.add("am-areni-1-cave")
            store.remove("am-garni-temple")
            #expect(store.ids == ["am-areni-1-cave"])
        }
    }

    @Test func repeatedAddDoesNotCreateDuplicates() throws {
        try withIsolatedDefaults { defaults in
            let store = FavoritesStore(defaults: defaults)
            store.add("am-garni-temple")
            store.add("am-garni-temple")
            #expect(store.ids.count == 1)
            #expect(FavoritesStore(defaults: defaults).ids == ["am-garni-temple"])
        }
    }

    @Test func restoresSavedIDsAndPersistsRemoval() throws {
        try withIsolatedDefaults { defaults in
            FavoritesStore(defaults: defaults).add("am-garni-temple")
            let restored = FavoritesStore(defaults: defaults)
            #expect(restored.ids == ["am-garni-temple"])
            restored.remove("am-garni-temple")
            #expect(FavoritesStore(defaults: defaults).ids.isEmpty)
        }
    }
}
