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
        // Clients are not listed as prospects; they only show up as someone's responsible client.
        XCTAssertFalse(app.tableItem(containing: "Fernanda Castro").exists, "Cliente apareceu em Paquerinhas")
        XCTAssertTrue(app.tableItem(containing: "Nº 30 · Ana e Pedro Lima").exists, "Falta o cliente responsável na lista")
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
        XCTAssertFalse(app.element("client.origin").exists, "De onde veio é só do cliente: a paquerinha é indicação")
        app.fill("Paquerinha Regressão", into: "client.name")
        XCTAssertFalse(app.element("sheet.primary").isEnabled, "Paquerinha sem cliente responsável não pode ser cadastrada")
        app.choose("Nº 30 · Ana e Pedro Lima", in: "client.responsible")
        XCTAssertTrue(app.element("sheet.primary").isEnabled)
        app.element("sheet.primary").click()

        app.clientHeader(contains: "Paquerinha", "Paquerinha Regressão")
        XCTAssertTrue(app.element("prospect.responsible").waitForLabel(containing: "Nº 30 · Ana e Pedro Lima"),
                      "A ficha deveria mostrar o cliente responsável")
        app.element("client.dataToggle").click()
        XCTAssertTrue(app.element("client.originValue").waitForText(containing: "Indicação · Nº 30 · Ana e Pedro Lima"),
                      "De onde veio deveria ser a indicação do cliente responsável")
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
        app.clientHeader(contains: "Nº 32", "Beatriz Nogueira")

        app.openSection("sidebar.clients")
        XCTAssertTrue(app.tableItem(containing: "Beatriz Nogueira").waitForExistence(timeout: E2E.timeout))
        app.openSection("sidebar.prospects")
        XCTAssertTrue(app.tableItem(containing: "Beatriz Nogueira").waitForDisappearance(),
                      "Quem virou cliente continuou em Paquerinhas")
    }

    @MainActor
    func testNewProspectFromAClientFileComesWithThatClient() {
        let app = E2E.launch()
        let row = app.tableItem(containing: "Ana e Pedro Lima")
        XCTAssertTrue(row.waitForExistence(timeout: E2E.timeout))
        row.click()
        app.clientHeader(contains: "Nº 30")

        let add = app.element("client.newProspect")
        XCTAssertTrue(add.waitForExistence(timeout: E2E.timeout))
        add.click()
        app.fill("Indicada pela Ana", into: "client.name")
        XCTAssertTrue(app.element("sheet.primary").isEnabled, "O cliente da ficha já deveria vir escolhido")
        app.element("sheet.primary").click()

        let newRow = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND label CONTAINS %@", "client.prospectRow", "Indicada pela Ana"))
            .firstMatch
        XCTAssertTrue(newRow.waitForExistence(timeout: E2E.timeout), "A paquerinha nova deveria aparecer na ficha do cliente responsável")
    }

    @MainActor
    func testProspectWithoutResponsibleIsFlaggedUntilOneIsChosen() {
        let app = E2E.launch()
        app.openSection("sidebar.prospects")
        let bar = app.element("prospects.missingResponsible")
        XCTAssertTrue(bar.waitForExistence(timeout: E2E.timeout), "Marcos Vieira não tem responsável e deveria ser avisado")

        bar.buttons["Marcos Vieira"].firstMatch.click()
        app.choose("Nº 27 · Juliana Rocha", in: "client.responsible")
        app.element("sheet.primary").click()

        XCTAssertTrue(bar.waitForDisappearance(), "O aviso deveria sumir depois de escolher o responsável")
    }
}
