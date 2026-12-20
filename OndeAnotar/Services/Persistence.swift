import CoreText
import Foundation
import SwiftData

enum Persistence {
    static func schema() -> Schema {
        Schema([Client.self, Person.self, Meeting.self, Contact.self, Gift.self])
    }

    /// Local store inside the app's container on the Mac. No server and no iCloud for now.
    ///
    /// The store is named "OndeAnotarStore". Build 1 used a store named "OndeAnotar" with
    /// Portuguese entity names; it is left untouched on disk and is not read anymore.
    static func makeContainer() -> ModelContainer {
        #if DEBUG
        // Demo mode (Debug only): in-memory store with sample clients.
        // Launch with the -demo argument to test or take screenshots.
        if CommandLine.arguments.contains("-demo") {
            let memory = ModelConfiguration("Demo", schema: schema(), isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            if let container = try? ModelContainer(for: schema(), configurations: memory) {
                MainActor.assumeIsolated { SampleData.insert(into: container.mainContext) }
                return container
            }
        }
        #endif
        let configuration = ModelConfiguration("OndeAnotarStore", schema: schema(), cloudKitDatabase: .none)
        do {
            return try ModelContainer(for: schema(), configurations: configuration)
        } catch {
            fatalError("Could not open the Onde Anotar store: \(error)")
        }
    }

    /// In-memory container for tests and previews.
    static func makeInMemoryContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema(), isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        return try ModelContainer(for: schema(), configurations: configuration)
    }
}

enum BrandFonts {
    /// Registers the brand fonts bundled with the app.
    static func register() {
        for url in Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [] {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

/// Spreadsheet links: Google Sheets, OneDrive, Dropbox or any other web address.
enum SpreadsheetLink {
    /// Adds https:// when the link is pasted without it.
    static func normalized(_ text: String) -> String {
        let t = text.trimmed
        guard !t.isEmpty, !t.contains("://") else { return t }
        return "https://" + t
    }

    static func url(_ text: String) -> URL? {
        let t = normalized(text)
        guard let url = URL(string: t), url.host != nil else { return nil }
        return url
    }
}
