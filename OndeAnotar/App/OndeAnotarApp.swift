import SwiftData
import SwiftUI

@main
struct OndeAnotarApp: App {
    @State private var estado = EstadoApp()
    private let container: ModelContainer

    init() {
        Fontes.registrar()
        container = Persistencia.criarContainer()
    }

    var body: some Scene {
        Window("Onde Anotar", id: "principal") {
            ContentView()
                .environment(estado)
                .environment(\.locale, Datas.locale)
        }
        .modelContainer(container)
        .defaultSize(width: 1240, height: 800)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Novo cliente") { estado.novoCliente = true }
                    .keyboardShortcut("n")
            }
        }

        Settings {
            AjustesView()
                .environment(\.locale, Datas.locale)
        }
        .modelContainer(container)
    }
}
