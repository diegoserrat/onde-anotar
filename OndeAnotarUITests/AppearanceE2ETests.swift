import XCTest

/// Regression: the moon/sun button swaps light and dark mode, and the choice
/// stays the default the next time the app opens.
final class AppearanceE2ETests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testToggleSwapsModeAndIsRememberedAfterRelaunch() {
        var app = E2E.launch()
        let toggle = app.element("appearanceToggle")
        XCTAssertTrue(toggle.waitForExistence(timeout: E2E.timeout))

        let before = toggle.value as? String
        let expected = before == "escuro" ? "claro" : "escuro"
        toggle.click()
        XCTAssertTrue(toggle.waitForValue(expected), "O modo não trocou")

        app.terminate()
        app = E2E.launch(reset: false)
        let again = app.element("appearanceToggle")
        XCTAssertTrue(again.waitForExistence(timeout: E2E.timeout))
        XCTAssertEqual(again.value as? String, expected, "A escolha não ficou salva depois de reabrir o app")
    }

    @MainActor
    func testMenuShortcutAlsoSwapsMode() {
        let app = E2E.launch()
        let toggle = app.element("appearanceToggle")
        XCTAssertTrue(toggle.waitForExistence(timeout: E2E.timeout))
        let before = toggle.value as? String
        app.typeKey("l", modifierFlags: [.command, .shift])
        XCTAssertTrue(toggle.waitForValue(before == "escuro" ? "claro" : "escuro"), "⇧⌘L não trocou o modo")
    }
}
