import XCTest

final class GymAppUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testWorkoutSurvivesRelaunchAndAppearsInHistory() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(pt-PT)", "-AppleLocale", "pt_PT"]
        app.launch()

        XCTAssertTrue(app.buttons["start-free-workout"].waitForExistence(timeout: 15))
        capture(app, "01-inicio")
        app.tabBars.buttons["Exercícios"].tap()
        XCTAssertTrue(app.navigationBars["Exercícios"].waitForExistence(timeout: 5))
        capture(app, "02-catalogo")
        app.tabBars.buttons["Perfil"].tap()
        XCTAssertTrue(app.navigationBars["Perfil"].waitForExistence(timeout: 5))
        capture(app, "03-perfil")
        app.tabBars.buttons["Treinar"].tap()

        tap("start-free-workout", in: app)
        tap("add-exercise", in: app)
        tap("pick-bench-press", in: app)
        tap("catalog-done", in: app)
        tap("complete-set-0", in: app)
        XCTAssertEqual(app.buttons["complete-set-0"].firstMatch.label, "Série concluída")
        capture(app, "04-treino-serie-concluida")

        // A new process must recover the recorded series from local storage.
        app.terminate()
        app.launch()
        tap("resume-workout", in: app)
        let savedSet = app.buttons["complete-set-0"].firstMatch
        XCTAssertTrue(savedSet.waitForExistence(timeout: 5))
        XCTAssertEqual(savedSet.label, "Série concluída")
        tap("finish-workout", in: app)
        tap("save-workout", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["workout-summary"].firstMatch.waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Treino livre"].firstMatch.exists)
        capture(app, "05-resumo")

        app.buttons["Concluir"].firstMatch.tap()
        app.tabBars.buttons["Evolução"].tap()
        XCTAssertTrue(app.staticTexts["Treino livre"].firstMatch.waitForExistence(timeout: 8))
        capture(app, "06-historico")

        // The finished session remains in history after another process restart.
        app.terminate()
        app.launch()
        app.tabBars.buttons["Evolução"].tap()
        XCTAssertTrue(app.staticTexts["Treino livre"].firstMatch.waitForExistence(timeout: 8))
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
