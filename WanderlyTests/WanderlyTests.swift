//
//  WanderlyTests.swift
//  WanderlyTests
//
//  Created by inekrass on 20.11.2026.
//

import Foundation
import Testing
import UIKit
@testable import Wanderly

struct WanderlyTests {

    @Test func loadsBundledCatalog() throws {
        let attractions = try AttractionCatalog.load()

        let byCountry = Dictionary(grouping: attractions, by: \.countryCode)
        #expect(byCountry.mapValues(\.count) == [
            "AM": 21, "GE": 18, "TR": 16, "IT": 15, "FR": 15, "ES": 15, "JP": 15, "TH": 15
        ])
        #expect(byCountry["JP"]?.flatMap(\.photos).count == 30)
        #expect(byCountry["TH"]?.flatMap(\.photos).count == 32)
        #expect(attractions.filter { ["JP", "TH"].contains($0.countryCode) }
            .allSatisfy { (2...3).contains($0.photos.count) })
        #expect(Set(attractions.map(\.id)).count == attractions.count)
        let originalPlaces = [
            "am-garni-temple": "Храм Гарни",
            "am-geghard-monastery": "Монастырь Гегард",
            "am-sevanavank": "Севанаванк",
            "am-tatev-monastery": "Татевский монастырь"
        ]
        for (id, name) in originalPlaces {
            #expect(attractions.first { $0.id == id }?.name == name)
        }
        for country in byCountry.values {
            #expect(Set(country.flatMap(\.categories)) == Set(Interest.allCases))
            #expect(country.contains { $0.tier == .mustSee })
            #expect(country.contains { $0.tier == .discovery })
        }
        #expect(attractions.allSatisfy {
            $0.id.hasPrefix($0.countryCode.lowercased() + "-") && !$0.region.isEmpty
                && !$0.description.isEmpty && !$0.categories.isEmpty
                && Set($0.categories).count == $0.categories.count
                && $0.sourceURL?.scheme == "https" && $0.sourceURL?.host != nil
        })
        for attraction in attractions {
            switch (attraction.latitude, attraction.longitude) {
            case (nil, nil):
                break
            case let (latitude?, longitude?):
                #expect(latitude.isFinite && (-90...90).contains(latitude))
                #expect(longitude.isFinite && (-180...180).contains(longitude))
            default:
                Issue.record("Координаты должны отсутствовать или содержать обе компоненты: \(attraction.id)")
            }
        }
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

    @Test func photoAuthorAndAttributionDetailsAreSeparate() throws {
        let catalog = try AttractionCatalog.load()
        let alhambra = try #require(catalog.first { $0.id == "es-alhambra" })
        let courtyard = try #require(alhambra.photos.dropFirst().first)

        #expect(courtyard.author == "Kolforn")
        #expect(courtyard.credit?.contains("Автор просит связаться с ним") == true)
        #expect(courtyard.license == "CC BY-SA 4.0")
        #expect(catalog.flatMap(\.photos).count == 270)
        for photo in catalog.flatMap(\.photos) {
            let author = try #require(photo.author)
            #expect(!author.contains("@") && !author.contains("://") && !author.contains("\n"))
            #expect(!author.localizedCaseInsensitiveContains(" is licensed "))
        }
    }

    @MainActor
    @Test func reviewedPhotosHaveBundledAssetsAndAttribution() throws {
        let catalog = try AttractionCatalog.load()
        let illustrated = catalog.filter { !$0.photos.isEmpty }
        #expect(Set(illustrated.map(\.countryCode)) == ["AM", "GE", "TR", "IT", "FR", "ES", "JP", "TH"])
        var names: Set<String> = []
        var originals: Set<URL> = []
        for attraction in illustrated {
            #expect((1...3).contains(attraction.photos.count))
            let isNewCountry = ["JP", "TH"].contains(attraction.countryCode)
            for (index, photo) in attraction.photos.enumerated() {
                guard case let .local(name) = photo.source else {
                    Issue.record("Expected a bundled photo for \(attraction.id)")
                    continue
                }
                #expect(names.insert(name).inserted)
                let image = try #require(UIImage(named: name))
                let bitmap = try #require(image.cgImage)
                #expect(max(bitmap.width, bitmap.height) <= 1200)
                if isNewCountry && index == 0 {
                    #expect(bitmap.width > bitmap.height)
                }
                #expect(photo.author?.isEmpty == false)
                #expect(photo.title?.isEmpty == false)
                #expect(photo.license?.isEmpty == false)
                if ["TR", "IT", "FR", "ES", "JP", "TH"].contains(attraction.countryCode) {
                    let caption = try #require(photo.caption)
                    #expect(caption.range(of: #"[А-Яа-яЁё]"#, options: .regularExpression) != nil)
                }
                let licenseURL = try #require(photo.licenseURL)
                #expect(licenseURL.scheme == "https" && licenseURL.host == "creativecommons.org")
                let original = try #require(photo.originalURL)
                #expect(original.scheme == "https" && original.host == "commons.wikimedia.org")
                #expect(originals.insert(original).inserted)
                #expect(photo.modifications?.isEmpty == false)
            }
        }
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
