import XCTest

/// Shared helpers for the end-to-end (regression) tests.
///
/// Every test launches the real app with:
/// - `-demo`: in-memory database with the sample clients and prospects
///   (`SampleData`): Marina's real data is never opened;
/// - `-uitest`: a separate preferences store (`AppDefaults`), so appearance,
///   intervals and numbering on this Mac are never changed;
/// - `-uitest-reset`: that store starts empty (left out to test persistence).
///
/// Sample data the tests rely on (keep `SampleData.swift` in step):
/// clients 31 Fernanda Castro, 30 Ana e Pedro Lima, 29 Carla Mendes,
/// 27 Juliana Rocha and 26 Rafael Souza (the last two are past their contact interval);
/// prospects Beatriz Nogueira (due), Thiago e Lara Pires and Marcos Vieira.
enum E2E {
    static let timeout: TimeInterval = 8

    @MainActor
    static func launch(reset: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-uitest", "-ApplePersistenceIgnoreState", "YES"]
        if reset { app.launchArguments.append("-uitest-reset") }
        app.launch()
        app.activate()
        return app
    }
}

extension XCUIApplication {
    /// Any element with this accessibility identifier.
    func element(_ identifier: String) -> XCUIElement {
        descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// A text inside a list row. SwiftUI tables show up as outlines on macOS
    /// (the sidebar is the outline labelled "Barra Lateral").
    func tableItem(containing text: String) -> XCUIElement {
        outlines.matching(NSPredicate(format: "label != %@", "Barra Lateral"))
            .staticTexts
            .matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text))
            .firstMatch
    }

    /// Any element whose label contains `text`.
    func anyElement(containing text: String) -> XCUIElement {
        descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text))
            .firstMatch
    }

    func openSection(_ identifier: String) {
        let row = element(identifier)
        XCTAssertTrue(row.waitForExistence(timeout: E2E.timeout), "Seção \(identifier) não apareceu")
        row.click()
    }

    /// Opens a collapsed filter group in the sidebar ("Estados com mais clientes", "Tipo", "Atenção").
    func expandSidebarGroup(_ title: String) {
        let sidebar = outlines["Barra Lateral"]
        let row = sidebar.outlineRows
            .containing(NSPredicate(format: "label == %@ OR value == %@", title, title))
            .firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: E2E.timeout), "Grupo \(title) não apareceu")
        let triangle = row.disclosureTriangles.firstMatch
        if (triangle.value as? Int) != 1 { triangle.click() }
    }

    /// Types into the field with this identifier, after focusing it.
    func type(_ text: String, into identifier: String) {
        let field = element(identifier)
        XCTAssertTrue(field.waitForExistence(timeout: E2E.timeout), "Campo \(identifier) não apareceu")
        field.click()
        field.typeText(text)
    }
}

extension XCUIElement {
    /// Waits until the element disappears.
    @discardableResult
    func waitForDisappearance(timeout: TimeInterval = E2E.timeout) -> Bool {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: self)
        return XCTWaiter().wait(for: [gone], timeout: timeout) == .completed
    }

    /// Waits until the element's value becomes `expected`.
    @discardableResult
    func waitForValue(_ expected: String, timeout: TimeInterval = E2E.timeout) -> Bool {
        let match = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", expected), object: self)
        return XCTWaiter().wait(for: [match], timeout: timeout) == .completed
    }
}
