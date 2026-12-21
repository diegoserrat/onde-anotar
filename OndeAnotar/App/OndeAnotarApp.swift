import SwiftData
import SwiftUI

@main
struct OndeAnotarApp: App {
    @State private var appState: AppState
    private let container: ModelContainer

    init() {
        // One-time iCloud setup by the developer (see CloudSync.initializeSchema): touches no data.
        if CommandLine.arguments.contains(CloudSync.initializeSchemaArgument) {
            do {
                try CloudSync.initializeSchema()
                print("CloudKit schema: OK")
                exit(0)
            } catch {
                print("CloudKit schema: ERROR \(error)")
                exit(1)
            }
        }
        BrandFonts.register()
        // The saved light/dark choice is in place before the first window draws.
        AppAppearance.stored().apply()
        container = Persistence.makeContainer()
        let state = AppState()
        if !CommandLine.arguments.contains("-demo") {
            state.notice = Self.importBuild1Data(into: container.mainContext)
        }
        _appState = State(initialValue: state)
    }

    /// Brings back what was saved with build 1, once. The old store is only read.
    private static func importBuild1Data(into context: ModelContext) -> AppState.Notice? {
        do {
            guard let result = try LegacyStoreImporter.importIfNeeded(into: context), result.imported > 0 else { return nil }
            return AppState.Notice(title: "Seus dados da versão anterior voltaram", message: result.message)
        } catch {
            return AppState.Notice(
                title: "Não deu para trazer os dados da versão anterior",
                message: "Eles continuam guardados no Mac e o app tenta de novo na próxima vez que abrir. (\(error.localizedDescription))"
            )
        }
    }

    var body: some Scene {
        Window("Onde Anotar", id: "main") {
            ContentView()
                .environment(appState)
                .environment(\.locale, Dates.locale)
                .defaultAppStorage(AppDefaults.store)
        }
        .modelContainer(container)
        .defaultSize(width: 1240, height: 800)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Novo cliente") { appState.newRecord = .client }
                    .keyboardShortcut("n")
                Button("Nova paquerinha") { appState.newRecord = .prospect }
                    .keyboardShortcut("n", modifiers: [.command, .shift])
            }
            // Ajustes is a page of the main window, not a window of its own.
            CommandGroup(replacing: .appSettings) {
                Button("Ajustes…") { appState.settingsRequests += 1 }
                    .keyboardShortcut(",")
            }
            CommandGroup(after: .toolbar) {
                Button("Alternar modo claro e escuro") {
                    AppDefaults.store.set(AppAppearance.toggled.rawValue, forKey: AppAppearance.storageKey)
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])
            }
        }
    }
}
