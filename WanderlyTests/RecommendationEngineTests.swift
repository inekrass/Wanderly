import Testing
@testable import Wanderly

struct RecommendationEngineTests {
    private func place(_ id: String, country: String = "AM", tier: Attraction.Tier = .mustSee,
                       categories: [Interest] = [.history]) -> Attraction {
        Attraction(id: id, countryCode: country, name: id, region: "Test", description: "Test",
                   categories: categories, tier: tier, latitude: nil, longitude: nil,
                   photos: [], sourceURL: nil)
    }

    @Test func filtersCountryAndUnmatchedInterests() {
        var engine = RecommendationEngine(attractions: [
            place("foreign", country: "GE", categories: [.history, .nature]),
            place("unrelated", categories: [.gastronomy]), place("match")
        ], countryCode: "AM", interests: [.history])

        #expect(engine.generate().map(\.id) == ["match"])
        #expect(!engine.hasMore)
    }

    @Test func ranksByNumberOfDistinctMatches() {
        var engine = RecommendationEngine(attractions: [
            place("a", categories: [.history, .history, .history]),
            place("c", categories: [.history, .nature, .architecture]),
            place("b", categories: [.history, .nature]),
            place("d", categories: [.history, .gastronomy, .museumsAndArt])
        ], countryCode: "AM", interests: [.history, .nature, .architecture])

        #expect(engine.generate().map(\.id) == ["c", "b", "a", "d"])
    }

    @Test func firstBatchUsesOnlyMustSeeWithoutDiscoveryFill() {
        var engine = RecommendationEngine(attractions: [
            place("must"),
            place("discovery", tier: .discovery, categories: [.history, .nature])
        ], countryCode: "AM", interests: [.history, .nature])

        #expect(engine.generate().map(\.id) == ["must"])
        #expect(engine.hasMore)
        #expect(engine.generate().map(\.id) == ["discovery"])
    }

    @Test func firstBatchFallsBackWhenNoRelevantMustSeeExists() {
        var engine = RecommendationEngine(attractions: [
            place("irrelevant-must", categories: [.architecture]),
            place("foreign-must", country: "FR"),
            place("discovery", tier: .discovery)
        ], countryCode: "AM", interests: [.history])

        #expect(engine.generate().map(\.id) == ["discovery"])
    }

    @Test func laterBatchesPrioritizeDiscoveryThenFillWithRemainingMustSee() {
        let mustSee = (0..<6).map { place("m\($0)", categories: [.history, .nature]) }
        let discovery = (0..<2).map { place("d\($0)", tier: .discovery) }
        var engine = RecommendationEngine(attractions: mustSee + discovery,
                                          countryCode: "AM", interests: [.history, .nature])

        #expect(engine.generate().map(\.id) == ["m0", "m1", "m2", "m3"])
        // Tier priority applies even though the remaining mustSee have more matches.
        #expect(engine.generate().map(\.id) == ["d0", "d1", "m4", "m5"])
        #expect(!engine.hasMore)
    }

    @Test func expandsCoverageWhenRelevanceIsEqual() {
        var engine = RecommendationEngine(attractions: [
            place("e"), place("d", categories: [.architecture]),
            place("c", categories: [.nature]), place("b"), place("a")
        ], countryCode: "AM", interests: [.history, .nature, .architecture])

        #expect(engine.generate().map(\.id) == ["a", "c", "d", "b"])
    }

    @Test func coverageNeverOverridesHigherRelevance() {
        var engine = RecommendationEngine(attractions: [
            place("a", categories: [.history, .nature]),
            place("b", categories: [.history, .nature]), place("c", categories: [.architecture])
        ], countryCode: "AM", interests: [.history, .nature, .architecture])

        #expect(engine.generate().map(\.id) == ["a", "b", "c"])
    }

    @Test func orderingIsStableAcrossInputOrderAndCoverageResetsEachBatch() {
        let places = [place("a"), place("b"), place("c", categories: [.nature]),
                      place("d", categories: [.architecture]), place("e"),
                      place("f", categories: [.nature]), place("g", categories: [.architecture])]
        var first = RecommendationEngine(attractions: places, countryCode: "AM",
                                         interests: [.history, .nature, .architecture])
        var second = RecommendationEngine(attractions: Array(places.reversed()), countryCode: "AM",
                                          interests: [.history, .nature, .architecture])

        #expect(first.generate().map(\.id) == second.generate().map(\.id))
        #expect(first.generate().map(\.id) == ["e", "f", "g"])
        #expect(second.generate().map(\.id) == ["e", "f", "g"])
    }

    @Test func duplicateIDsAreNotRepeatedWithinOrBetweenBatches() {
        let duplicate = place("a")
        var engine = RecommendationEngine(attractions: [duplicate, duplicate,
            place("b"), place("c"), place("d"), place("e", tier: .discovery)
        ], countryCode: "AM", interests: [.history])

        let first = engine.generate()
        let second = engine.generate()
        #expect(first.map(\.id) == ["a", "b", "c", "d"])
        #expect(second.map(\.id) == ["e"])
        #expect(Set(first.map(\.id)).isDisjoint(with: second.map(\.id)))
        #expect(engine.shownIDs.count == 5)
    }

    @Test func shortBatchNeverAddsIrrelevantPlaces() {
        var engine = RecommendationEngine(attractions: [place("a"), place("b"),
            place("irrelevant", categories: [.nature])
        ], countryCode: "AM", interests: [.history])

        #expect(engine.generate().map(\.id) == ["a", "b"])
        #expect(!engine.hasMore)
    }

    @Test func noResultsForEmptyCatalogOrPreferences() {
        var emptyCatalog = RecommendationEngine(attractions: [], countryCode: "AM", interests: [.history])
        var emptyInterests = RecommendationEngine(attractions: [place("a")], countryCode: "AM", interests: [])
        var noMatch = RecommendationEngine(attractions: [place("a")], countryCode: "GE", interests: [.nature])

        #expect(emptyCatalog.generate().isEmpty)
        #expect(emptyInterests.generate().isEmpty)
        #expect(noMatch.generate().isEmpty)
        #expect(!emptyCatalog.hasMatches && !emptyCatalog.hasMore)
        #expect(!emptyInterests.hasMatches && !emptyInterests.hasMore)
        #expect(!noMatch.hasMatches && !noMatch.hasMore)
    }

    @Test func exhaustionReturnsEmptyWithoutRepeating() {
        var engine = RecommendationEngine(attractions: [place("a"), place("b", tier: .discovery)],
                                          countryCode: "AM", interests: [.history])

        #expect(engine.hasMatches && engine.hasMore)
        #expect(engine.generate().count == 1)
        #expect(engine.hasMore)
        #expect(engine.generate().map(\.id) == ["b"])
        #expect(engine.hasMatches && !engine.hasMore)
        #expect(engine.generate().isEmpty)
        #expect(engine.generate().isEmpty)
    }

    @Test func newSessionClearsHistoryAndRestoresFirstBatchRules() {
        var engine = RecommendationEngine(attractions: [place("a"), place("b", tier: .discovery)],
                                          countryCode: "AM", interests: [.history])
        let first = engine.generate()
        _ = engine.generate()
        engine.resetSession()

        #expect(engine.shownIDs.isEmpty && engine.hasMore)
        #expect(engine.generate() == first)
        #expect(engine.generate().map(\.id) == ["b"])
    }

    @Test(arguments: ["AM", "GE", "TR", "IT", "FR", "ES", "JP", "TH"])
    func realCatalogIsExhaustedExactlyOnce(countryCode: String) throws {
        let catalog = try AttractionCatalog.load()
        let expected = Set(catalog.filter { $0.countryCode == countryCode }.map(\.id))
        #expect(!expected.isEmpty)
        var engine = RecommendationEngine(attractions: catalog, countryCode: countryCode,
                                          interests: Set(Interest.allCases))
        var ids: [String] = []
        // Bounded loop also catches an engine incorrectly reporting hasMore forever.
        for _ in 0..<catalog.count where engine.hasMore {
            let batch = engine.generate()
            #expect(!batch.isEmpty && batch.count <= 4)
            ids.append(contentsOf: batch.map(\.id))
        }
        #expect(!engine.hasMore)
        #expect(ids.count == expected.count)
        #expect(Set(ids) == expected)
    }
}
