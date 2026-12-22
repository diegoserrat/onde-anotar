import XCTest

/// Build 5: birthday alert on the Aniversários screen and in the sidebar badge, and the
/// Ajustes page opened from the bottom of the sidebar.
final class AlertsE2ETests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    func testBirthdayAlertListsWhoHasABirthdayThisWeek() {
        let app = E2E.launch()
        app.openSection("sidebar.birthdays")
        let alert = app.element("birthdayAlert")
        XCTAssertTrue(alert.waitForExistence(timeout: E2E.timeout), "Aviso de aniversários não apareceu")
        // The name is a link-style button: depending on the macOS version it is a button or a link.
        let fernanda = alert.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@ OR title == %@", "Fernanda Castro", "Fernanda Castro")).firstMatch
        XCTAssertTrue(fernanda.waitForExistence(timeout: E2E.timeout),
                      "Fernanda faz aniversário em 3 dias e deveria estar no aviso\n\(alert.debugDescription)")
        XCTAssertTrue(alert.staticTexts.matching(NSPredicate(format: "value CONTAINS %@ OR label CONTAINS %@",
                                                             "1 semana antes", "1 semana antes")).firstMatch.exists,
                      "O aviso deveria dizer com quanta antecedência avisa")
    }

    @MainActor
    func testSettingsPageOpensFromTheSidebarAndChangesTheBirthdayAlert() {
        let app = E2E.launch()
        app.openSection("sidebar.settings")
        XCTAssertTrue(app.element("settings.birthdayLead").waitForExistence(timeout: E2E.timeout),
                      "A página de Ajustes deveria abrir na janela principal")
        XCTAssertEqual(app.windows.count, 1, "Ajustes é uma página da janela, não uma janela nova")
        let page = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        page.name = "Ajustes"
        page.lifetime = .keepAlways
        add(page)
        // Cards like the other pages; their titles are headings.
        for card in ["Alertas", "Aparência", "iCloud", "Backup"] {
            let title = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label == %@ OR value == %@", card, card)).firstMatch
            XCTAssertTrue(title.exists, "Ajustes deveria ter o cartão \(card)")
        }
        XCTAssertFalse(app.anyElement(containing: "Planilhas (CSV)").exists, "Planilhas saiu dos Ajustes")
        XCTAssertFalse(app.anyElement(containing: "Numeração de clientes").exists, "Numeração saiu dos Ajustes")
        XCTAssertFalse(app.anyElement(containing: "Cópias automáticas").exists, "Cópias automáticas saiu dos Ajustes")
        XCTAssertFalse(app.anyElement(containing: "Endereço pelo CEP").exists, "Endereço pelo CEP saiu dos Ajustes")

        app.choose("1 mês antes", in: "settings.birthdayLead")
        app.openSection("sidebar.birthdays")
        let alert = app.element("birthdayAlert")
        XCTAssertTrue(alert.waitForExistence(timeout: E2E.timeout), "Aviso de aniversários não apareceu")
        XCTAssertTrue(alert.staticTexts.matching(NSPredicate(format: "value CONTAINS %@ OR label CONTAINS %@",
                                                             "1 mês antes", "1 mês antes")).firstMatch.exists,
                      "O aviso deveria seguir o prazo escolhido em Ajustes")

        // ⌘, comes back to the page.
        app.typeKey(",", modifierFlags: .command)
        XCTAssertTrue(app.element("settings.birthdayLead").waitForExistence(timeout: E2E.timeout), "⌘, deveria abrir os Ajustes")
    }

    @MainActor
    func testICloudSwitchExplainsWhereTheDataGoes() {
        let app = E2E.launch()
        app.openSection("sidebar.settings")
        let toggle = app.element("settings.icloud")
        XCTAssertTrue(toggle.waitForExistence(timeout: E2E.timeout), "O iCloud deveria estar nos Ajustes")
        XCTAssertEqual(toggle.value as? Int ?? Int(toggle.value as? String ?? ""), 0, "O iCloud começa desligado")
        XCTAssertTrue(app.anyElement(containing: "os dados ficam só neste Mac").waitForExistence(timeout: E2E.timeout),
                      "Desligado, os dados ficam só no Mac")

        app.element("settings.icloudInfo").click()
        XCTAssertTrue(app.anyElement(containing: "Uma cópia fora deste Mac").waitForExistence(timeout: E2E.timeout),
                      "O i deveria mostrar as vantagens")
        XCTAssertTrue(app.anyElement(containing: "No iCloud da sua conta Apple").exists, "O i deveria dizer onde os dados ficam")
        app.typeKey(.escape, modifierFlags: [])

        // A build without iCloud says it is coming and does not let it be turned on.
        XCTAssertTrue(app.anyElement(containing: "O iCloud chega numa próxima versão").exists,
                      "Sem iCloud nesta versão, o Ajustes deveria dizer que ele chega depois")
        XCTAssertFalse(toggle.isEnabled, "Sem iCloud nesta versão, o botão não deveria ligar")
    }
}

