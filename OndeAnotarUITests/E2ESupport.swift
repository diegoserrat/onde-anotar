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
/// Fernanda Castro's birthday is in 3 days (inside the default 1-week alert).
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
    /// Header of the open client or prospect file: number, name and kind in one label.
    /// Waits until the header exists and its label contains every text in `texts`.
    func clientHeader(contains texts: String..., file: StaticString = #filePath, line: UInt = #line) {
        let header = element("client.header")
        XCTAssertTrue(header.waitForExistence(timeout: E2E.timeout), "A ficha não abriu", file: file, line: line)
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: texts.map {
            NSPredicate(format: "label CONTAINS %@", $0)
        })
        let found = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: header)], timeout: E2E.timeout)
        XCTAssertEqual(found, .completed, "Cabeçalho \"\(header.label)\" sem \(texts)", file: file, line: line)
    }

    /// A text on screen (SwiftUI `Text`). Searching only static texts keeps the query fast:
    /// matching every element of a busy screen times out on slower Macs such as the CI runners.
    func anyElement(containing text: String) -> XCUIElement {
        staticTexts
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
    /// Picks `title` in the pop-up menu (SwiftUI `Picker`) with `identifier`.
    func choose(_ title: String, in identifier: String) {
        let popUp = element(identifier)
        XCTAssertTrue(popUp.waitForExistence(timeout: E2E.timeout), "Menu \(identifier) não apareceu")
        popUp.click()
        let item = menuItems[title].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: E2E.timeout), "Opção \(title) não apareceu")
        item.click()
    }

    /// Types `text` into a plain (unmasked) field and checks it arrived whole: UI tests type
    /// faster than a person and a keystroke is sometimes lost. Retypes up to twice.
    func fill(_ text: String, into identifier: String, file: StaticString = #filePath, line: UInt = #line) {
        let field = element(identifier)
        XCTAssertTrue(field.waitForExistence(timeout: E2E.timeout), "Campo \(identifier) não apareceu", file: file, line: line)
        for _ in 0..<3 {
            field.click()
            field.typeKey("a", modifierFlags: .command)
            field.typeTextKeepingC(text)
            if field.waitForValue(text, timeout: 2) { return }
        }
        XCTFail("O campo \(identifier) ficou com \"\(field.value ?? "")\" em vez de \"\(text)\"", file: file, line: line)
    }

    func type(_ text: String, into identifier: String) {
        let field = element(identifier)
        XCTAssertTrue(field.waitForExistence(timeout: E2E.timeout), "Campo \(identifier) não apareceu")
        field.click()
        field.typeTextKeepingC(text)
    }
}

extension XCUIElement {
    /// `typeText` drops every lowercase "c" on this Mac (even in the system search field);
    /// a single `typeKey("c")` gets through. Types the text in pieces around each "c".
    func typeTextKeepingC(_ text: String) {
        let pieces = text.split(separator: "c", omittingEmptySubsequences: false)
        for (index, piece) in pieces.enumerated() {
            if index > 0 { typeKey("c", modifierFlags: []) }
            if !piece.isEmpty { typeText(String(piece)) }
        }
    }

    /// Waits until the element disappears.
    @discardableResult
    func waitForDisappearance(timeout: TimeInterval = E2E.timeout) -> Bool {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: self)
        return XCTWaiter().wait(for: [gone], timeout: timeout) == .completed
    }

    /// Waits until the element's value becomes `expected`.
    @discardableResult
    /// Waits until the element's label contains `text` (labels can arrive a moment after the element).
    func waitForLabel(containing text: String, timeout: TimeInterval = E2E.timeout) -> Bool {
        let match = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", text), object: self)
        return XCTWaiter().wait(for: [match], timeout: timeout) == .completed
    }

    /// Static texts on macOS carry their text in `value`, other elements in `label`.
    func waitForText(containing text: String, timeout: TimeInterval = E2E.timeout) -> Bool {
        let predicate = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)
        let match = XCTNSPredicateExpectation(predicate: predicate, object: self)
        return XCTWaiter().wait(for: [match], timeout: timeout) == .completed
    }

    func waitForValue(_ expected: String, timeout: TimeInterval = E2E.timeout) -> Bool {
        let match = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", expected), object: self)
        return XCTWaiter().wait(for: [match], timeout: timeout) == .completed
    }
}
