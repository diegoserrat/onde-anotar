import XCTest

/// Regression: client list, client file, registration with masks and the
/// "Hora de falar" filter.
final class ClientsE2ETests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testListShowsClientsButNotProspects() {
        let app = E2E.launch()
        XCTAssertTrue(app.tableItem(containing: "Ana e Pedro Lima").waitForExistence(timeout: E2E.timeout))
        XCTAssertTrue(app.tableItem(containing: "Juliana Rocha").exists)
        XCTAssertFalse(app.tableItem(containing: "Beatriz Nogueira").exists, "Paquerinha apareceu na lista de clientes")
    }

    @MainActor
    func testClickOpensClientFileWithNextContact() {
        let app = E2E.launch()
        let row = app.tableItem(containing: "Ana e Pedro Lima")
        XCTAssertTrue(row.waitForExistence(timeout: E2E.timeout))
        row.click()
        app.clientHeader(contains: "Nº 30", "Ana e Pedro Lima")
        XCTAssertTrue(app.anyElement(containing: "Próximo contato").exists)
    }

    @MainActor
    func testNewClientFormatsMaskedFieldsAndOpensTheFile() {
        let app = E2E.launch()
        XCTAssertTrue(app.tableItem(containing: "Ana e Pedro Lima").waitForExistence(timeout: E2E.timeout))
        app.typeKey("n", modifierFlags: .command)

        app.fill("Teste Regressão", into: "client.name")
        XCTAssertEqual(app.element("client.number").value as? String, "32", "Número sugerido deveria ser o próximo da ordem")
        app.type("31999998888", into: "field.Telefone")
        XCTAssertTrue(app.element("field.Telefone").waitForValue("(31) 99999-8888"))
        // Birthdays are day and month only: extra digits are ignored.
        app.type("19101989", into: "field.Aniversário")
        XCTAssertTrue(app.element("field.Aniversário").waitForValue("19/10"))
        // "De onde veio" completes from the origins already used.
        app.type("Ind", into: "client.origin")
        XCTAssertTrue(app.element("client.origin").waitForValue("Indicação"), "De onde veio deveria completar com Indicação")

        app.element("sheet.primary").click()
        app.clientHeader(contains: "Nº 32", "Teste Regressão")
    }

    @MainActor
    func testInvalidEmailBlocksSaving() {
        let app = E2E.launch()
        XCTAssertTrue(app.tableItem(containing: "Ana e Pedro Lima").waitForExistence(timeout: E2E.timeout))
        app.typeKey("n", modifierFlags: .command)
        app.fill("Cliente Sem Email", into: "client.name")
        app.type("cliente@semdominio", into: "field.E-mail")
        app.element("client.name").click()
        XCTAssertTrue(app.anyElement(containing: "E-mail inválido").waitForExistence(timeout: E2E.timeout))
        XCTAssertFalse(app.element("sheet.primary").isEnabled, "Cadastrar deveria ficar desativado com e-mail inválido")
        app.element("sheet.cancel").click()
    }

    @MainActor
    func testContactDueFilterUsesEachClientInterval() {
        let app = E2E.launch()
        XCTAssertTrue(app.tableItem(containing: "Ana e Pedro Lima").waitForExistence(timeout: E2E.timeout))

        app.expandSidebarGroup("Atenção")

        let chip = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Hora de falar")).firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: E2E.timeout))
        chip.click()

        XCTAssertTrue(app.tableItem(containing: "Juliana Rocha").waitForExistence(timeout: E2E.timeout))
        XCTAssertTrue(app.tableItem(containing: "Rafael Souza").exists)
        XCTAssertTrue(app.tableItem(containing: "Ana e Pedro Lima").waitForDisappearance(),
                      "Cliente com contato recente não deveria estar em Hora de falar")
    }
}
