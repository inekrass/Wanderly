//
//  WanderlyUITests.swift
//  WanderlyUITests
//
//  Created by inekrass on 20.11.2026.
//

import XCTest

final class WanderlyUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testExample() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication()
        app.launch()

        // Use XCTAssert and related functions to verify your tests produce the correct results.
        // XCUIAutomation Documentation
        // https://developer.apple.com/documentation/xcuiautomation
    }

    @MainActor
    func testRecommendationsReplaceResultsAndNewSessionPreservesInterests() throws {
        let app = XCUIApplication()
        app.launch()
        app.buttons["Армения"].tap()

        let gastronomy = app.buttons["interest-gastronomy"]
        XCTAssertTrue(gastronomy.waitForExistence(timeout: 5))
        let submit = app.buttons["Подобрать места"]
        let history = app.buttons["interest-history"]
        XCTAssertFalse(submit.isEnabled)
        history.tap()
        XCTAssertEqual(history.value as? String, "Выбрано")
        XCTAssertTrue(submit.isEnabled)
        history.tap()
        XCTAssertEqual(history.value as? String, "Не выбрано")
        XCTAssertFalse(submit.isEnabled)

        history.tap()
        gastronomy.tap()
        XCTAssertEqual(history.value as? String, "Выбрано")
        XCTAssertEqual(gastronomy.value as? String, "Выбрано")
        history.tap()
        XCTAssertTrue(submit.isEnabled)
        submit.tap()

        let cave = app.descendants(matching: .any).matching(identifier: "recommendation-am-areni-1-cave").firstMatch
        XCTAssertTrue(cave.waitForExistence(timeout: 5))
        cave.tap()
        XCTAssertTrue(app.navigationBars["Достопримечательность"].waitForExistence(timeout: 5))
        let position = app.descendants(matching: .any).matching(identifier: "gallery-position").firstMatch
        XCTAssertTrue(position.waitForExistence(timeout: 5))
        XCTAssertTrue(position.label.hasPrefix("Фото 1 из"))
        XCTAssertEqual(app.staticTexts["photo-author"].label, "Автор: Serouj")
        let gallery = app.descendants(matching: .any).matching(identifier: "attraction-gallery").firstMatch
        gallery.swipeLeft()
        XCTAssertTrue(position.label.hasPrefix("Фото 2 из"))
        XCTAssertEqual(app.staticTexts["photo-author"].label, "Автор: Kiwiodysee")
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "JPEG")).firstMatch.exists)
        app.buttons["photo-credits"].tap()
        XCTAssertTrue(app.navigationBars["О фотографии"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["photo-credit-author"].label, "Автор: Kiwiodysee")
        XCTAssertFalse(app.staticTexts["photo-modifications"].exists)
        app.buttons["Подробности обработки"].tap()
        XCTAssertTrue(app.staticTexts["photo-modifications"].label.contains("JPEG"))
        app.buttons["Готово"].tap()

        let favorite = app.buttons["toggle-favorite"]
        let initialFavoriteAction = favorite.label
        favorite.tap()
        XCTAssertNotEqual(favorite.label, initialFavoriteAction)
        favorite.tap()
        XCTAssertEqual(favorite.label, initialFavoriteAction)

        app.swipeUp()
        XCTAssertTrue(app.staticTexts["Пещера Арени-1"].exists)
        XCTAssertTrue(app.buttons["Открыть на карте"].exists)
        XCTAssertTrue(app.links["Источник сведений"].exists)
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let more = app.buttons["generate-more"]
        XCTAssertTrue(cave.waitForExistence(timeout: 5))
        XCTAssertEqual(more.label, "Следующая подборка")
        XCTAssertTrue(more.isEnabled)
        more.tap()

        let museum = app.buttons["recommendation-am-wine-history-museum"]
        XCTAssertTrue(museum.waitForExistence(timeout: 5))
        XCTAssertTrue(museum.label.contains("Фотографии пока нет"))
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "recommendation-am-hin-areni-winery").firstMatch.exists)
        XCTAssertFalse(cave.exists)
        XCTAssertTrue(app.staticTexts["catalog-exhausted"].exists)
        XCTAssertFalse(more.isEnabled)
        for _ in 0..<2 where !museum.isHittable { app.scrollViews["recommendations-list"].swipeUp() }
        museum.tap()
        XCTAssertTrue(app.navigationBars["Достопримечательность"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Фотографии пока нет"].exists)
        XCTAssertFalse(app.buttons["photo-credits"].exists)
        XCTAssertFalse(app.buttons["Открыть на карте"].exists)
        XCTAssertTrue(app.links["Источник сведений"].exists)
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(gastronomy.waitForExistence(timeout: 5))
        XCTAssertEqual(gastronomy.value as? String, "Выбрано")
        app.buttons["Подобрать места"].tap()
        XCTAssertTrue(cave.waitForExistence(timeout: 5))
        XCTAssertTrue(more.isEnabled)
    }

    @MainActor
    func testNextBatchReturnsToTopOfRecommendations() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["Армения"].tap()
        let history = app.buttons["interest-history"]
        XCTAssertTrue(history.waitForExistence(timeout: 5))
        history.tap()
        app.buttons["Подобрать места"].tap()

        let results = app.scrollViews["recommendations-list"]
        let country = results.staticTexts["Армения"]
        XCTAssertTrue(country.waitForExistence(timeout: 5))
        let startY = country.frame.minY
        results.swipeUp()
        XCTAssertLessThan(country.frame.minY, startY - 40)

        let next = app.buttons["generate-more"]
        XCTAssertTrue(next.isHittable)
        next.tap()
        let returnedToTop = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in abs(country.frame.minY - startY) < 8 },
            object: nil
        )
        XCTAssertEqual(XCTWaiter.wait(for: [returnedToTop], timeout: 5), .completed)
    }

    @MainActor
    func testHomeScrollsAndOpensCountryFavoritesAndPhotoCredits() {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.staticTexts["Куда поедем?"].waitForExistence(timeout: 5))
        let credits = app.buttons["country-photo-credits-AM"]
        XCTAssertTrue(credits.waitForExistence(timeout: 5))
        credits.tap()
        XCTAssertTrue(app.navigationBars["О фотографии"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["photo-attribution-details"].label, "Собственная работа автора")
        XCTAssertTrue(app.links["Оригинал на Wikimedia Commons"].exists)
        app.buttons["Готово"].tap()

        let countries = app.scrollViews["country-list"]
        let thailand = app.buttons["Таиланд"]
        for _ in 0..<3 where !thailand.isHittable {
            countries.swipeUp()
        }
        XCTAssertTrue(thailand.isHittable)
        thailand.tap()
        XCTAssertTrue(app.navigationBars["Ваши интересы"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()

        app.buttons["open-favorites"].tap()
        XCTAssertTrue(app.navigationBars["Избранное"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testFavoritesPersistAndUpdateSectionsAfterBothRemovalActions() {
        let app = XCUIApplication()
        app.launch()
        let openFavorites = app.buttons["open-favorites"]
        openFavorites.tap()
        let empty = app.staticTexts["Избранное пока пусто"]
        XCTAssertTrue(empty.waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()

        savePlace("am-wine-history-museum", in: "Армения", nextBatch: true, app: app)
        savePlace("ge-kvareli-wine-cave", in: "Грузия", app: app)

        app.terminate()
        app.launch()
        openFavorites.tap()

        let armenia = app.staticTexts["favorites-country-AM"]
        let georgia = app.staticTexts["favorites-country-GE"]
        XCTAssertTrue(armenia.waitForExistence(timeout: 5))
        XCTAssertEqual(armenia.label, "Армения, сохранено мест: 1")
        XCTAssertEqual(georgia.label, "Грузия, сохранено мест: 1")
        let museum = app.buttons["favorite-am-wine-history-museum"]
        let winery = app.buttons["favorite-ge-kvareli-wine-cave"]
        XCTAssertTrue(museum.label.contains("Фотографии пока нет"))
        XCTAssertTrue(winery.exists)

        let start = winery.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        let end = winery.coordinate(withNormalizedOffset: CGVector(dx: 0.48, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: end)
        app.buttons["Удалить"].tap()
        XCTAssertTrue(georgia.waitForNonExistence(timeout: 5))
        XCTAssertTrue(museum.exists)

        museum.tap()
        XCTAssertTrue(app.navigationBars["Достопримечательность"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Музей истории вина Армении"].exists)
        let heart = app.buttons["toggle-favorite"]
        XCTAssertEqual(heart.label, "Удалить из избранного")
        heart.tap()
        XCTAssertEqual(heart.label, "Добавить в избранное")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(empty.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Сохраняйте понравившиеся места, чтобы вернуться к ним позже"].exists)
        XCTAssertFalse(armenia.exists)
    }

    @MainActor
    private func savePlace(_ id: String, in country: String, nextBatch: Bool = false, app: XCUIApplication) {
        app.buttons[country].tap()
        let gastronomy = app.buttons["interest-gastronomy"]
        XCTAssertTrue(gastronomy.waitForExistence(timeout: 5))
        gastronomy.tap()
        app.buttons["Подобрать места"].tap()
        if nextBatch {
            app.buttons["generate-more"].tap()
        }
        let place = app.buttons["recommendation-\(id)"]
        XCTAssertTrue(place.waitForExistence(timeout: 5))
        for _ in 0..<2 where !place.isHittable { app.scrollViews["recommendations-list"].swipeUp() }
        place.tap()
        let heart = app.buttons["toggle-favorite"]
        XCTAssertTrue(heart.waitForExistence(timeout: 5))
        XCTAssertEqual(heart.label, "Добавить в избранное")
        heart.tap()
        XCTAssertEqual(heart.label, "Удалить из избранного")
        for _ in 0..<3 { app.navigationBars.buttons.firstMatch.tap() }
    }

    @MainActor
    func testGeorgiaIsAvailableAndShowsGeorgianRecommendations() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Армения"].isEnabled)
        XCTAssertTrue(app.buttons["Турция"].isEnabled)
        XCTAssertTrue(app.buttons["Италия"].isEnabled)
        XCTAssertTrue(app.buttons["Франция"].isEnabled)
        XCTAssertTrue(app.buttons["Испания"].isEnabled)
        XCTAssertTrue(app.buttons["Япония"].isEnabled)
        XCTAssertTrue(app.buttons["Таиланд"].isEnabled)
        XCTAssertTrue(app.buttons["Грузия"].isEnabled)
        app.buttons["Грузия"].tap()

        let gastronomy = app.buttons["interest-gastronomy"]
        XCTAssertTrue(gastronomy.waitForExistence(timeout: 5))
        gastronomy.tap()
        app.buttons["Подобрать места"].tap()

        let tunnel = app.descendants(matching: .any).matching(identifier: "recommendation-ge-kvareli-wine-cave").firstMatch
        XCTAssertTrue(tunnel.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "recommendation-ge-tsinandali-estate").firstMatch.exists)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "recommendation-am-areni-1-cave").firstMatch.exists)
        tunnel.tap()
        XCTAssertTrue(app.navigationBars["Достопримечательность"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testAlhambraGalleryShowsShortAuthorAndSeparateAttribution() throws {
        let app = XCUIApplication()
        app.launch()
        app.buttons["Испания"].tap()

        let history = app.buttons["interest-history"]
        XCTAssertTrue(history.waitForExistence(timeout: 5))
        history.tap()
        app.buttons["Подобрать места"].tap()

        let alhambra = app.descendants(matching: .any)
            .matching(identifier: "recommendation-es-alhambra").firstMatch
        XCTAssertTrue(alhambra.waitForExistence(timeout: 5))
        alhambra.tap()

        let gallery = app.descendants(matching: .any)
            .matching(identifier: "attraction-gallery").firstMatch
        XCTAssertTrue(gallery.waitForExistence(timeout: 5))
        gallery.swipeLeft()
        XCTAssertEqual(app.staticTexts["photo-author"].label, "Автор: Kolforn")
        XCTAssertFalse(app.staticTexts["photo-attribution-details"].exists)
        app.buttons["photo-credits"].tap()

        let details = app.staticTexts["photo-attribution-details"]
        XCTAssertTrue(details.waitForExistence(timeout: 5))
        XCTAssertTrue(details.label.contains("Автор просит связаться с ним"))
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
