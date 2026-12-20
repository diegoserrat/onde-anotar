import SwiftData
import SwiftUI

@main
struct OndeAnotarApp: App {
    @State private var appState = AppState()
    private let container: ModelContainer

    init() {
        BrandFonts.register()
        // The saved light/dark choice is in place before the first window draws.
        AppAppearance.stored().apply()
        container = Persistence.makeContainer()
    }

    var body: some Scene {
        Window("Onde Anotar", id: "main") {
            ContentView()
                .environment(appState)
                .environment(\.locale, Dates.locale)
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
            CommandGroup(after: .toolbar) {
                Button("Alternar modo claro e escuro") {
                    UserDefaults.standard.set(AppAppearance.toggled.rawValue, forKey: AppAppearance.storageKey)
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])
            }
        }

        Settings {
            SettingsView()
                .environment(\.locale, Dates.locale)
        }
        .modelContainer(container)
    }
}
