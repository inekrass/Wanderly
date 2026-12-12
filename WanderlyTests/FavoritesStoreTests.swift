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

    @Test func groupsSavedPlacesByLocalizedCountryName() throws {
        let catalog = try AttractionCatalog.load()
        let armenian = Array(catalog.filter { $0.countryCode == "AM" }.prefix(2))
        let georgian = try #require(catalog.first { $0.countryCode == "GE" })
        let otherCountries = ["JP", "TR"].map { code in
            Attraction(id: code, countryCode: code, name: code, region: "",
                       description: "", categories: [], tier: .discovery,
                       latitude: nil, longitude: nil, photos: [], sourceURL: nil)
        }
        let savedIDs = Set((armenian + [georgian] + otherCountries).map(\.id))
        let sections = FavoritesView.sections(in: otherCountries + catalog, savedIDs: savedIDs)

        #expect(sections.map(\.name) == ["Армения", "Грузия", "Турция", "Япония"])
        #expect(sections.map { $0.attractions.count } == [2, 1, 1, 1])
        #expect(sections.first?.attractions.map(\.id) == armenian.map(\.id))
        #expect(sections.dropFirst().first?.attractions.map(\.id) == [georgian.id])
    }

    @Test func restoresAttractionsFromEightCountriesAndRemovesEmptySections() throws {
        let catalog = try AttractionCatalog.load()
        let countries = ["AM", "GE", "ES", "IT", "TH", "TR", "FR", "JP"]
        let places = try countries.map { code in
            try #require(catalog.first { $0.countryCode == code })
        }
        let georgian = try #require(places.first { $0.countryCode == "GE" })
        let secondGeorgian = try #require(catalog.first { $0.countryCode == "GE" && $0.id != georgian.id })
        let otherPlaces = places.filter { $0.countryCode != "GE" }
        try withIsolatedDefaults { defaults in
            let store = FavoritesStore(defaults: defaults)
            for attraction in places + [secondGeorgian] {
                store.add(attraction.id)
            }

            let restored = FavoritesStore(defaults: defaults)
            let sections = FavoritesView.sections(in: catalog, savedIDs: restored.ids)
            #expect(sections.map(\.id) == countries)
            #expect(sections.map { $0.attractions.count } == [1, 2, 1, 1, 1, 1, 1, 1])

            restored.remove(georgian.id)
            let afterFirstRemoval = FavoritesView.sections(in: catalog, savedIDs: restored.ids)
            #expect(afterFirstRemoval.map(\.id) == countries)
            #expect(afterFirstRemoval.allSatisfy { $0.attractions.count == 1 })

            restored.remove(secondGeorgian.id)
            let afterSecondRemoval = FavoritesView.sections(in: catalog, savedIDs: restored.ids)
            #expect(afterSecondRemoval.map(\.id) == otherPlaces.map(\.countryCode))
            #expect(FavoritesStore(defaults: defaults).ids == Set(otherPlaces.map(\.id)))

            for attraction in otherPlaces {
                restored.remove(attraction.id)
            }
            #expect(FavoritesView.sections(in: catalog, savedIDs: restored.ids).isEmpty)
            #expect(FavoritesStore(defaults: defaults).ids.isEmpty)
        }
    }
}
