import AppKit
import Testing
@testable import OndeAnotar

@Suite("Aparência")
@MainActor
struct AppearanceTests {
    @Test func storedValuesAndTitles() {
        #expect(AppAppearance(rawValue: "dark") == .dark)
        #expect(AppAppearance(rawValue: "anything") == nil)
        #expect(AppAppearance.allCases.map(\.title) == ["Igual ao Mac", "Claro", "Escuro"])
    }

    @Test func choiceIsSavedAsTheDefault() throws {
        let defaults = try #require(UserDefaults(suiteName: "tests.appearance"))
        defaults.removePersistentDomain(forName: "tests.appearance")
        #expect(AppAppearance.stored(in: defaults) == .system)
        defaults.set(AppAppearance.dark.rawValue, forKey: AppAppearance.storageKey)
        #expect(AppAppearance.stored(in: defaults) == .dark)
        defaults.set("broken", forKey: AppAppearance.storageKey)
        #expect(AppAppearance.stored(in: defaults) == .system)
    }

    @Test func toggledIsTheOppositeOfTheScreen() {
        let previous = NSApp.appearance
        defer { NSApp.appearance = previous }
        AppAppearance.light.apply()
        #expect(AppAppearance.toggled == .dark)
        AppAppearance.dark.apply()
        #expect(AppAppearance.toggled == .light)
    }
}
