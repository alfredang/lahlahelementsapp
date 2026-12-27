import XCTest

@MainActor
final class ElementsUITests: XCTestCase {
    private func launch(_ screen: String? = nil, mode: String? = nil) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        if let screen { app.launchEnvironment["LLE_SCREEN"] = screen }
        if let mode { app.launchEnvironment["LLE_MODE"] = mode }
        app.launch()
        return app
    }

    func testOpenElementFromTable() {
        let app = launch()
        let tile = app.buttons["tile-C"]
        XCTAssertTrue(tile.waitForExistence(timeout: 10))
        sleep(3)
        app.buttons["tile-Na"].tap()
        XCTAssertTrue(app.staticTexts["Where it is used"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Table salt"].exists)
    }

    func testSearch() {
        let app = launch()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("tungsten")
        app.staticTexts["Tungsten"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Did you know?"].waitForExistence(timeout: 5))
    }

    func testModes() {
        let app = launch()
        for mode in ["Uses", "Heat it up", "Trends"] {
            let chip = app.buttons[mode].firstMatch
            XCTAssertTrue(chip.waitForExistence(timeout: 10))
            chip.tap()
        }
        XCTAssertTrue(app.buttons["Atomic size"].firstMatch.waitForExistence(timeout: 5))
    }

    func testAskAnswersAndOpensElement() {
        let app = launch("ask:What is gold used for?")
        let link = app.buttons["Open Gold"]
        XCTAssertTrue(link.waitForExistence(timeout: 60))
        link.tap()
        XCTAssertTrue(app.staticTexts["Where it is used"].waitForExistence(timeout: 5))
    }

    func testQuizRound() {
        let app = launch("quiz")
        app.buttons["Start quiz"].tap()
        for index in 0..<10 {
            let option = app.buttons.matching(identifier: "option").firstMatch
            XCTAssertTrue(option.waitForExistence(timeout: 5))
            option.tap()
            let next = app.buttons[index < 9 ? "Next question" : "See my score"]
            XCTAssertTrue(next.waitForExistence(timeout: 5))
            for _ in 0..<3 where !next.isHittable { app.swipeUp() }
            next.tap()
        }
        XCTAssertTrue(app.buttons["Play again"].waitForExistence(timeout: 5))
    }

    func testMoreHasPrivacyAndTerms() {
        let app = launch("more")
        XCTAssertTrue(app.staticTexts["LahLah Elements"].waitForExistence(timeout: 10))
        for name in ["Privacy Policy", "Terms of Use"] {
            let link = app.descendants(matching: .any)[name].firstMatch
            for _ in 0..<4 where !link.exists { app.swipeUp() }
            XCTAssertTrue(link.exists, name)
        }
    }
}
