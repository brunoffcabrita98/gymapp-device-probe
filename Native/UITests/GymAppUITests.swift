import XCTest

final class GymAppUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testForkWebViewOpensAndClosesNativeProfile() throws {
        let app = launchPortugueseApp()
        openNativeProfile(in: app)
        XCTAssertTrue(app.buttons["profile-measurements"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["profile-food"].isHittable)
        capture(app, "01-perfil-nativo")
        tap("native-profile-close", in: app)
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 8))
        XCTAssertTrue(app.webViews.buttons["Calorias e medições"].firstMatch.waitForExistence(timeout: 8))
    }
    @MainActor
    func testMeasurementsAreAccessibleAndSurviveRelaunch() throws {
        let app = launchPortugueseApp()
        openNativeProfile(in: app)
        let measurements = app.buttons["profile-measurements"].firstMatch
        XCTAssertTrue(measurements.waitForExistence(timeout: 8))
        XCTAssertTrue(measurements.isHittable, "O acesso a medições deve estar visível ao abrir o Perfil.")
        measurements.tap()
        tap("measurement-add", in: app)
        XCTAssertFalse(app.buttons["measurement-save"].isEnabled)
        replaceText(in: app.textFields["measurement-weight"], with: "72,5")
        replaceText(in: app.textFields["measurement-waist"], with: "81,5")
        tap("measurement-save", in: app)
        assertMeasurement(in: app)
        capture(app, "07-medicoes")

        app.terminate()
        app.launch()
        openNativeProfile(in: app)
        tap("profile-measurements", in: app)
        assertMeasurement(in: app)
        tap("measurement-delete", in: app)
        tap("measurement-delete-confirm", in: app)
        assertAbsent(app.staticTexts["measurement-value"].firstMatch)
        XCTAssertTrue(app.staticTexts["Ainda não tens medições. Regista o peso para começares a acompanhar a evolução."].exists)
    }

    @MainActor
    func testMealsTotalCaloriesPersistAndCanBeDeleted() throws {
        let app = launchPortugueseApp()
        openNativeProfile(in: app)
        let food = app.buttons["profile-food"].firstMatch
        XCTAssertTrue(food.waitForExistence(timeout: 8))
        XCTAssertTrue(food.isHittable, "O acesso às calorias deve estar visível ao abrir o Perfil.")
        food.tap()
        assertLabel("0", on: app.staticTexts["food-total"].firstMatch)
        addFood("Lanche da manhã", calories: "250", in: app)
        addFood("Almoço leve", calories: "650", in: app)
        assertLabel("900", on: app.staticTexts["food-total"].firstMatch)
        capture(app, "08-alimentacao")

        app.terminate()
        app.launch()
        openNativeProfile(in: app)
        tap("profile-food", in: app)
        assertLabel("900", on: app.staticTexts["food-total"].firstMatch)
        tap("food-delete-Lanche da manhã", in: app)
        tap("food-delete-confirm", in: app)
        assertLabel("650", on: app.staticTexts["food-total"].firstMatch)
        capture(app, "09-alimentacao-apos-remover")

        tap("food-delete-Almoço leve", in: app)
        tap("food-delete-confirm", in: app)
        assertLabel("0", on: app.staticTexts["food-total"].firstMatch)
        XCTAssertFalse(app.staticTexts["Almoço leve"].exists)
    }

    @MainActor
    private func launchPortugueseApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(pt-PT)", "-AppleLocale", "pt_PT"]
        app.launch()
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 30))
        return app
    }

    @MainActor
    private func openNativeProfile(in app: XCUIApplication) {
        let button = app.webViews.buttons["Calorias e medições"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 30), "O fork deve disponibilizar o acesso ao Perfil nativo.")
        let available = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: button)
        XCTAssertEqual(XCTWaiter.wait(for: [available], timeout: 15), .completed)
        button.tap()
        XCTAssertTrue(app.buttons["native-profile-close"].waitForExistence(timeout: 10))
    }

    @MainActor
    private func replaceText(in field: XCUIElement, with text: String) {
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.tap()
        if let current = field.value as? String, !current.isEmpty {
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        }
        field.typeText(text)
    }

    @MainActor
    private func addFood(_ name: String, calories: String, in app: XCUIApplication) {
        tap("food-add", in: app)
        replaceText(in: app.textFields["food-name"], with: name)
        replaceText(in: app.textFields["food-calories"], with: calories)
        tap("food-save", in: app)
    }

    @MainActor
    private func assertMeasurement(in app: XCUIApplication) {
        let value = app.staticTexts["measurement-value"].firstMatch
        XCTAssertTrue(value.waitForExistence(timeout: 8))
        XCTAssertTrue(value.label.contains("72,5"))
        XCTAssertTrue(value.label.contains("81,5"))
    }

    @MainActor
    private func assertLabel(_ label: String, on element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 8))
        let match = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", label), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [match], timeout: 8), .completed)
    }

    @MainActor
    private func assertAbsent(_ element: XCUIElement) {
        let absent = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [absent], timeout: 8), .completed)
    }

    @MainActor
    private func tap(_ identifier: String, in app: XCUIApplication) {
        let button = app.buttons[identifier].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10), "Botão indisponível: \(identifier)")
        for _ in 0..<6 where !button.isHittable { app.swipeUp() }
        XCTAssertTrue(button.isHittable, "Botão inacessível: \(identifier)")
        button.tap()
    }

    @MainActor
    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
