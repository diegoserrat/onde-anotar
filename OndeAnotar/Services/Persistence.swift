import CoreText
import Foundation
import SwiftData

enum Persistence {
    /// Name of the store file in the app's container. **Never change it**: a new name opens
    /// an empty store and Marina's clients disappear (that is what happened to build 1).
    static let storeName = "OndeAnotarStore"

    static func schema() -> Schema {
        Schema(versionedSchema: CurrentSchema.self)
    }

    static var storeURL: URL {
        ModelConfiguration(storeName, schema: schema(), cloudKitDatabase: .none).url
    }

    /// Local store inside the app's container on the Mac. No server and no iCloud for now.
    /// Before a new build opens it, the store is copied to "Cópias automáticas".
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
        do {
            try StoreBackups.backUpIfBuildChanged(stores: [storeURL])
        } catch {
            // A failed copy must not stop Marina from working; the store itself is untouched.
            print("Onde Anotar: automatic copy failed: \(error)")
        }
        do {
            return try openStore(at: storeURL)
        } catch {
            // The store and its automatic copy stay on disk; nothing is deleted.
            fatalError("Could not open the Onde Anotar store: \(error)")
        }
    }

    /// Opens (and, through the migration plan, upgrades) the store at `url`.
    static func openStore(at url: URL) throws -> ModelContainer {
        let configuration = ModelConfiguration(storeName, schema: schema(), url: url, cloudKitDatabase: .none)
        return try ModelContainer(for: schema(), migrationPlan: StoreMigrationPlan.self, configurations: configuration)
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
