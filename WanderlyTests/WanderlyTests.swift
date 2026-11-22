//
//  WanderlyTests.swift
//  WanderlyTests
//
//  Created by inekrass on 20.11.2026.
//

import Foundation
import Testing
@testable import Wanderly

struct WanderlyTests {

    @Test func loadsBundledCatalog() throws {
        let attractions = try AttractionCatalog.load()

        #expect(attractions.count == 4)
        #expect(Set(attractions.map(\.id)).count == attractions.count)
        #expect(Set(attractions.map(\.name)) == [
            "Храм Гарни", "Монастырь Гегард", "Севанаванк", "Татевский монастырь"
        ])
        #expect(attractions.allSatisfy {
            $0.countryCode == "AM" && !$0.id.isEmpty && !$0.region.isEmpty
                && !$0.description.isEmpty && !$0.categories.isEmpty
                && $0.sourceURL?.scheme == "https"
        })
    }

    @Test func missingResourceThrows() {
        #expect(throws: AttractionCatalog.LoadError.fileNotFound("missing-catalog")) {
            try AttractionCatalog.load(resource: "missing-catalog")
        }
    }

    @Test(arguments: ["not json", "{}", "[{\"id\":\"incomplete\"}]"])
    func invalidJSONThrows(json: String) {
        do {
            _ = try AttractionCatalog.decode(Data(json.utf8))
            Issue.record("Некорректный JSON должен вызвать ошибку")
        } catch AttractionCatalog.LoadError.invalidJSON(let reason) {
            #expect(!reason.isEmpty)
        } catch {
            Issue.record("Ожидалась ошибка invalidJSON, получена: \(error)")
        }
    }

    @Test func duplicateIDsThrow() throws {
        let attraction = try #require(AttractionCatalog.load().first)
        let data = try JSONEncoder().encode([attraction, attraction])

        #expect(throws: AttractionCatalog.LoadError.duplicateID(attraction.id)) {
            try AttractionCatalog.decode(data)
        }
    }

    @Test func optionalFieldsCanBeOmitted() throws {
        let data = Data("""
        [{"id":"test","countryCode":"AM","name":"Test","region":"Test",
          "description":"Test","categories":["history"],"tier":"discovery","photos":[]}]
        """.utf8)
        let attraction = try #require(AttractionCatalog.decode(data).first)

        #expect(attraction.latitude == nil)
        #expect(attraction.longitude == nil)
        #expect(attraction.sourceURL == nil)
        #expect(attraction.photos.isEmpty)
        #expect(attraction.categories == [.history])
        #expect(attraction.tier == .discovery)
    }

    @Test func photoSourcesAndAttributionRoundTrip() throws {
        // Синтетические данные теста, не фотографии реальных объектов каталога.
        let url = try #require(URL(string: "https://example.com/test.jpg"))
        let photos = [
            Attraction.Photo(source: .local(name: "test-asset"), author: nil,
                             license: nil, originalURL: nil),
            Attraction.Photo(source: .remote(url: url), author: "Test author",
                             license: "Test license", originalURL: url)
        ]
        let data = try JSONEncoder().encode(photos)
        #expect(try JSONDecoder().decode([Attraction.Photo].self, from: data) == photos)
    }

    @Test func interestsUseStableIDsAndRussianTitles() throws {
        #expect(Interest.allCases.map(\.rawValue) == [
            "history", "architecture", "nature", "museumsAndArt", "gastronomy", "unusualPlaces"
        ])
        #expect(Interest.allCases.map(\.title) == [
            "История", "Архитектура", "Природа", "Музеи и искусство", "Гастрономия", "Необычные места"
        ])
        let data = try JSONEncoder().encode(Interest.allCases)
        #expect(try JSONDecoder().decode([Interest].self, from: data) == Interest.allCases)
    }
}
