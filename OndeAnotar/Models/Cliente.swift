import Foundation
import SwiftData

/// Um cliente da consultoria: uma pessoa, um casal ou um autônomo.
///
/// Todas as propriedades têm valor padrão e os relacionamentos são opcionais
/// para que o modelo continue compatível com uma futura sincronização pelo iCloud.
@Model
final class Cliente {
    /// Identificador interno gerado no cadastro. Nunca muda, nem em backup e restauração.
    var id: UUID = UUID()
    /// Número do cliente na ordem de chegada (o 26º, o 30º…). Escolhido pela Marina.
    var numero: Int = 0
    var nome: String = ""
    var tipoRaw: String = TipoCliente.individual.rawValue
    var generoRaw: String = Genero.naoInformado.rawValue
    var aniversario: Date?
    var telefone: String = ""
    var email: String = ""
    var endereco: String = ""
    var cidade: String = ""
    var uf: String = ""
    var observacoes: String = ""
    var arquivado: Bool = false
    var criadoEm: Date = Date.now

    /// Link da planilha no Google Sheets.
    var planilhaURL: String = ""
    var planilhaNome: String = ""
    /// Planilha anexada como arquivo, para quem não usa o Google Sheets.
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

    init(numero: Int = 0, nome: String = "", tipo: TipoCliente = .individual) {
        self.id = UUID()
        self.numero = numero
        self.nome = nome
        self.tipoRaw = tipo.rawValue
        self.criadoEm = .now
    }
}

/// Cada pessoa de um casal, com o próprio aniversário e gênero.
@Model
final class Pessoa {
    var id: UUID = UUID()
    var nome: String = ""
    var generoRaw: String = Genero.naoInformado.rawValue
    var aniversario: Date?
    var telefone: String = ""
    var email: String = ""
    var ordem: Int = 0
    var cliente: Cliente?

    init(nome: String = "", ordem: Int = 0) {
        self.id = UUID()
        self.nome = nome
        self.ordem = ordem
    }

    var genero: Genero {
        get { Genero(rawValue: generoRaw) ?? .naoInformado }
        set { generoRaw = newValue.rawValue }
    }
}

/// Uma sessão de atendimento. Só deixa de ser rascunho com anotações e planilha.
@Model
final class Encontro {
    var id: UUID = UUID()
    var numero: Int = 1
    var data: Date = Date.now
    var anotacoes: String = ""
    /// Link (ou nome do arquivo) da planilha usada neste encontro.
    var planilhaURL: String = ""
    var rascunho: Bool = false
    var criadoEm: Date = Date.now
    var cliente: Cliente?

    init() {
        self.id = UUID()
        self.criadoEm = .now
    }

    var completo: Bool { !anotacoes.aparado.isEmpty && !planilhaURL.aparado.isEmpty }
}

/// Um contato fora dos encontros: WhatsApp, ligação, e-mail…
@Model
final class Contato {
    var id: UUID = UUID()
    var data: Date = Date.now
    var meioRaw: String = MeioContato.whatsapp.rawValue
    var resumo: String = ""
    var cliente: Cliente?

    init() { self.id = UUID() }

    var meio: MeioContato {
        get { MeioContato(rawValue: meioRaw) ?? .outro }
        set { meioRaw = newValue.rawValue }
    }
}

/// Um presente enviado ao cliente. Um cliente pode receber vários.
@Model
final class Presente {
    var id: UUID = UUID()
    var data: Date = Date.now
    var descricao: String = ""
    var ocasiao: String = ""
    var valor: Double?
    var cliente: Cliente?

    init() { self.id = UUID() }
}
