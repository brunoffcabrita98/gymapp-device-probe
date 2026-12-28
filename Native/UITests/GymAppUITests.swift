import XCTest

final class GymAppUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor
    func testUnifiedPortugueseNavigationAndWatchState() throws {
        let app = launchApp()
        tap("Exercícios", in: app)
        XCTAssertTrue(app.webViews.staticTexts.matching(NSPredicate(format: "label CONTAINS 'exercícios'")).firstMatch.waitForExistence(timeout: 10))
        tap("Evolução", in: app)
        tap("Perfil", in: app)
        XCTAssertTrue(app.webViews.buttons.matching(NSPredicate(format: "label CONTAINS 'Registar medição'")).firstMatch.waitForExistence(timeout: 15))
        XCTAssertTrue(app.webViews.buttons.matching(NSPredicate(format: "label CONTAINS 'Registar refeição'")).firstMatch.exists)
        XCTAssertFalse(app.buttons["native-profile-close"].exists, "O Perfil deve pertencer à mesma interface Web.")
        capture(app, "01-perfil-unificado")
    }

    @MainActor
    func testMeasurementsPersistThroughNativeBridge() throws {
        let app = launchApp()
        tap("Perfil", in: app)
        tapContaining("Registar medição", in: app)
        enter("72,5", field: "Peso · kg", in: app)
        enter("81,5", field: "Cintura · cm (opcional)", in: app)
        tap("Guardar", in: app)
        XCTAssertTrue(app.webViews.staticTexts.matching(NSPredicate(format: "label CONTAINS '72,5 kg'")).firstMatch.waitForExistence(timeout: 10))
        app.terminate(); app.launch()
        XCTAssertTrue(app.webViews.buttons["Perfil"].firstMatch.waitForExistence(timeout: 40))
        tap("Perfil", in: app)
        XCTAssertTrue(app.webViews.staticTexts.matching(NSPredicate(format: "label CONTAINS '72,5 kg'")).firstMatch.waitForExistence(timeout: 15))
        capture(app, "02-medicoes-persistidas")
    }

    @MainActor
    func testMealsPersistThroughNativeBridge() throws {
        let app = launchApp()
        tap("Perfil", in: app)
        tapContaining("Registar refeição", in: app)
        enter("Almoço caseiro", field: "Alimento ou refeição", in: app)
        enter("650", field: "Calorias da porção · kcal", in: app)
        tap("Guardar", in: app)
        XCTAssertTrue(app.webViews.staticTexts["Almoço caseiro"].firstMatch.waitForExistence(timeout: 10))
        app.terminate(); app.launch()
        XCTAssertTrue(app.webViews.buttons["Perfil"].firstMatch.waitForExistence(timeout: 40))
        tap("Perfil", in: app)
        XCTAssertTrue(app.webViews.staticTexts["Almoço caseiro"].firstMatch.waitForExistence(timeout: 15))
        capture(app, "03-alimentacao-persistida")
    }

    @MainActor
    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(pt-PT)", "-AppleLocale", "pt_PT"]
        app.launch()
        XCTAssertTrue(app.webViews.buttons["Treinar"].firstMatch.waitForExistence(timeout: 40))
        return app
    }

    @MainActor
    private func tap(_ label: String, in app: XCUIApplication) {
        let button = app.webViews.buttons[label].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 15), "Botão indisponível: \(label)")
        button.tap()
    }

    @MainActor
    private func tapContaining(_ label: String, in app: XCUIApplication) {
        let button = app.webViews.buttons.matching(NSPredicate(format: "label CONTAINS %@", label)).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 15))
        button.tap()
    }

    @MainActor
    private func enter(_ text: String, field label: String, in app: XCUIApplication) {
        let field = app.webViews.textFields[label].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Campo indisponível: \(label)")
        field.tap(); field.typeText(text)
    }

    @MainActor
    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways
        add(attachment)
    }
}
