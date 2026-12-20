import XCTest

/// Regression: Paquerinhas screen, its "hora de falar" alert, new prospect and
/// "Virou cliente!".
final class ProspectsE2ETests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testScreenListsProspectsAndAlertsWhoIsDue() {
        let app = E2E.launch()
        app.openSection("sidebar.prospects")

        let alert = app.element("prospectAlert")
        XCTAssertTrue(alert.waitForExistence(timeout: E2E.timeout), "Aviso de hora de falar não apareceu")
        XCTAssertTrue(alert.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Beatriz Nogueira")).firstMatch.exists)
        XCTAssertTrue(app.tableItem(containing: "Marcos Vieira").exists)
        XCTAssertTrue(app.tableItem(containing: "Thiago e Lara Pires").exists)
        XCTAssertFalse(app.tableItem(containing: "Ana e Pedro Lima").exists, "Cliente apareceu em Paquerinhas")
    }

    @MainActor
    func testLoggingAContactClearsTheAlert() {
        let app = E2E.launch()
        app.openSection("sidebar.prospects")

        let logContact = app.element("prospectAlert.logContact")
        XCTAssertTrue(logContact.waitForExistence(timeout: E2E.timeout))
        logContact.click()
        app.type("Respondeu e quer marcar", into: "contact.summary")
        app.element("sheet.primary").click()

        XCTAssertTrue(app.element("prospectAlert").waitForDisappearance(), "O aviso continuou depois do contato")
        XCTAssertTrue(app.element("prospectsAllSet").waitForExistence(timeout: E2E.timeout))
    }

    @MainActor
    func testNewProspectHasNoNumber() {
        let app = E2E.launch()
        XCTAssertTrue(app.tableItem(containing: "Ana e Pedro Lima").waitForExistence(timeout: E2E.timeout))
        app.typeKey("n", modifierFlags: [.command, .shift])

        XCTAssertTrue(app.element("client.name").waitForExistence(timeout: E2E.timeout))
        XCTAssertFalse(app.element("client.number").exists, "Paquerinha não deveria ter número")
        app.type("Paquerinha Regressão", into: "client.name")
        app.element("sheet.primary").click()

        XCTAssertTrue(app.anyElement(containing: "Paquerinha Regressão").waitForExistence(timeout: E2E.timeout))
        // The new prospect opens inside Paquerinhas; go through Clientes to get back to the list.
        app.openSection("sidebar.clients")
        app.openSection("sidebar.prospects")
        XCTAssertTrue(app.tableItem(containing: "Paquerinha Regressão").waitForExistence(timeout: E2E.timeout))
    }

    @MainActor
    func testConvertedProspectGetsNextNumberAndMovesToClients() {
        let app = E2E.launch()
        app.openSection("sidebar.prospects")

        let row = app.tableItem(containing: "Beatriz Nogueira")
        XCTAssertTrue(row.waitForExistence(timeout: E2E.timeout))
        row.click()

        let convert = app.toolbars.buttons["Virou cliente!"].firstMatch
        XCTAssertTrue(convert.waitForExistence(timeout: E2E.timeout))
        convert.click()
        app.element("sheet.primary").click()
        XCTAssertTrue(app.anyElement(containing: "Nº 32").waitForExistence(timeout: E2E.timeout))

        app.openSection("sidebar.clients")
        XCTAssertTrue(app.tableItem(containing: "Beatriz Nogueira").waitForExistence(timeout: E2E.timeout))
        app.openSection("sidebar.prospects")
        XCTAssertTrue(app.tableItem(containing: "Beatriz Nogueira").waitForDisappearance(),
                      "Quem virou cliente continuou em Paquerinhas")
    }
}
