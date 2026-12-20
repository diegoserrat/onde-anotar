import CoreText
import Foundation
import SwiftData

enum Persistencia {
    static func schema() -> Schema {
        Schema([Cliente.self, Pessoa.self, Encontro.self, Contato.self, Presente.self])
    }

    /// Banco local, dentro do contêiner do app no Mac. Sem servidor e sem iCloud por enquanto.
    static func criarContainer() -> ModelContainer {
        #if DEBUG
        // Modo demonstração (só em Debug): banco em memória com clientes de exemplo.
        // Abra com o argumento -demo para testar ou fazer capturas de tela.
        if CommandLine.arguments.contains("-demo") {
            let memoria = ModelConfiguration("Demo", schema: schema(), isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            if let c = try? ModelContainer(for: schema(), configurations: memoria) {
                MainActor.assumeIsolated { DadosExemplo.inserir(em: c.mainContext) }
                return c
            }
        }
        #endif
        let config = ModelConfiguration("OndeAnotar", schema: schema(), cloudKitDatabase: .none)
        do {
            return try ModelContainer(for: schema(), configurations: config)
        } catch {
            fatalError("Não foi possível abrir o banco de dados do Onde Anotar: \(error)")
        }
    }
}

enum Fontes {
    /// Registra as fontes da marca que vão dentro do app.
    static func registrar() {
        for url in Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [] {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

enum Links {
    /// Acrescenta https:// quando a Marina cola o link sem ele.
    static func normalizar(_ texto: String) -> String {
        let t = texto.aparado
        guard !t.isEmpty, !t.contains("://") else { return t }
        return "https://" + t
    }

    static func url(_ texto: String) -> URL? {
        let t = normalizar(texto)
        guard let url = URL(string: t), url.host != nil else { return nil }
        return url
    }
}
