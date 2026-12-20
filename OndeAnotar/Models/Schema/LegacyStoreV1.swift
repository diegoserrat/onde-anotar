import Foundation
import SwiftData

/// The models of build 1, frozen. Build 1 kept its data in the store "OndeAnotar" with
/// Portuguese entity and attribute names; build 2 started a new store. These classes
/// exist only so `LegacyStoreImporter` can read that old store.
///
/// Entity and attribute names must stay exactly as build 1 wrote them (that is why they
/// are in Portuguese). Do not edit, rename or use them anywhere else.
enum LegacyStoreV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [Cliente.self, Pessoa.self, Encontro.self, Contato.self, Presente.self]
    }

    @Model
    final class Cliente {
        var id: UUID = UUID()
        var numero: Int = 0
        var nome: String = ""
        var tipoRaw: String = "individual"
        var generoRaw: String = "naoInformado"
        var aniversario: Date?
        var telefone: String = ""
        var email: String = ""
        var endereco: String = ""
        var cidade: String = ""
        var uf: String = ""
        var observacoes: String = ""
        var arquivado: Bool = false
        var criadoEm: Date = Date.now
        var planilhaURL: String = ""
        var planilhaNome: String = ""
        @Attribute(.externalStorage) var planilhaArquivo: Data?
        var planilhaArquivoNome: String = ""

        @Relationship(deleteRule: .cascade, inverse: \Pessoa.cliente)
        var pessoas: [Pessoa]? = []
        @Relationship(deleteRule: .cascade, inverse: \Encontro.cliente)
        var encontros: [Encontro]? = []
        @Relationship(deleteRule: .cascade, inverse: \Contato.cliente)
        var contatos: [Contato]? = []
        @Relationship(deleteRule: .cascade, inverse: \Presente.cliente)
        var presentes: [Presente]? = []

        init() {}
    }

    @Model
    final class Pessoa {
        var id: UUID = UUID()
        var nome: String = ""
        var generoRaw: String = "naoInformado"
        var aniversario: Date?
        var telefone: String = ""
        var email: String = ""
        var ordem: Int = 0
        var cliente: Cliente?

        init() {}
    }

    @Model
    final class Encontro {
        var id: UUID = UUID()
        var numero: Int = 1
        var data: Date = Date.now
        var anotacoes: String = ""
        var planilhaURL: String = ""
        var rascunho: Bool = false
        var criadoEm: Date = Date.now
        var cliente: Cliente?

        init() {}
    }

    @Model
    final class Contato {
        var id: UUID = UUID()
        var data: Date = Date.now
        var meioRaw: String = "whatsapp"
        var resumo: String = ""
        var cliente: Cliente?

        init() {}
    }

    @Model
    final class Presente {
        var id: UUID = UUID()
        var data: Date = Date.now
        var descricao: String = ""
        var ocasiao: String = ""
        var valor: Double?
        var cliente: Cliente?

        init() {}
    }
}
