import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Backup completo em JSON: todos os clientes com pessoas, encontros, contatos,
/// presentes e planilhas anexadas. Restaurar não apaga nada: só acrescenta
/// clientes cujo ID ainda não existe.
enum Backup {
    struct Arquivo: Codable {
        var versao = 1
        var exportadoEm: Date
        var maiorNumeroEmitido: Int
        var clientes: [ClienteDTO]
    }

    struct ClienteDTO: Codable {
        var id: UUID
        var numero: Int
        var nome: String
        var tipo: String
        var genero: String
        var aniversario: Date?
        var telefone: String
        var email: String
        var endereco: String
        var cidade: String
        var uf: String
        var observacoes: String
        var arquivado: Bool
        var criadoEm: Date
        var planilhaURL: String
        var planilhaNome: String
        var planilhaArquivo: Data?
        var planilhaArquivoNome: String
        var pessoas: [PessoaDTO]
        var encontros: [EncontroDTO]
        var contatos: [ContatoDTO]
        var presentes: [PresenteDTO]
    }

    struct PessoaDTO: Codable {
        var id: UUID, nome: String, genero: String, aniversario: Date?, telefone: String, email: String, ordem: Int
    }

    struct EncontroDTO: Codable {
        var id: UUID, numero: Int, data: Date, anotacoes: String, planilhaURL: String, rascunho: Bool, criadoEm: Date
    }

    struct ContatoDTO: Codable {
        var id: UUID, data: Date, meio: String, resumo: String
    }

    struct PresenteDTO: Codable {
        var id: UUID, data: Date, descricao: String, ocasiao: String, valor: Double?
    }

    struct Resultado {
        var importados = 0
        var jaExistiam = 0
        var conflitos: [Int] = []
        var maiorNumero = 0

        var mensagem: String {
            var m = "\(importados) cliente(s) restaurado(s)."
            if jaExistiam > 0 { m += " \(jaExistiam) já estavam no app e foram mantidos." }
            if !conflitos.isEmpty {
                m += " Não restaurados porque o número já é de outro cliente: "
                m += conflitos.map { "nº \($0)" }.joined(separator: ", ") + "."
            }
            return m
        }
    }

    static func exportar(_ clientes: [Cliente], maiorEmitido: Int) throws -> Data {
        let dto = clientes.sorted { $0.numero < $1.numero }.map { c in
            ClienteDTO(
                id: c.id, numero: c.numero, nome: c.nome, tipo: c.tipoRaw, genero: c.generoRaw,
                aniversario: c.aniversario, telefone: c.telefone, email: c.email, endereco: c.endereco,
                cidade: c.cidade, uf: c.uf, observacoes: c.observacoes, arquivado: c.arquivado,
                criadoEm: c.criadoEm, planilhaURL: c.planilhaURL, planilhaNome: c.planilhaNome,
                planilhaArquivo: c.planilhaArquivo, planilhaArquivoNome: c.planilhaArquivoNome,
                pessoas: c.pessoasOrdenadas.map {
                    PessoaDTO(id: $0.id, nome: $0.nome, genero: $0.generoRaw, aniversario: $0.aniversario,
                              telefone: $0.telefone, email: $0.email, ordem: $0.ordem)
                },
                encontros: (c.encontros ?? []).map {
                    EncontroDTO(id: $0.id, numero: $0.numero, data: $0.data, anotacoes: $0.anotacoes,
                                planilhaURL: $0.planilhaURL, rascunho: $0.rascunho, criadoEm: $0.criadoEm)
                },
                contatos: (c.contatos ?? []).map {
                    ContatoDTO(id: $0.id, data: $0.data, meio: $0.meioRaw, resumo: $0.resumo)
                },
                presentes: (c.presentes ?? []).map {
                    PresenteDTO(id: $0.id, data: $0.data, descricao: $0.descricao, ocasiao: $0.ocasiao, valor: $0.valor)
                }
            )
        }
        let maior = max(maiorEmitido, clientes.map(\.numero).max() ?? 0)
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try enc.encode(Arquivo(exportadoEm: .now, maiorNumeroEmitido: maior, clientes: dto))
    }

    static func importar(_ dados: Data, em ctx: ModelContext) throws -> Resultado {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        let arquivo = try dec.decode(Arquivo.self, from: dados)
        let existentes = try ctx.fetch(FetchDescriptor<Cliente>())
        var ids = Set(existentes.map(\.id))
        var numeros = Set(existentes.map(\.numero))
        var r = Resultado(maiorNumero: arquivo.maiorNumeroEmitido)

        for d in arquivo.clientes {
            if ids.contains(d.id) { r.jaExistiam += 1; continue }
            if numeros.contains(d.numero) { r.conflitos.append(d.numero); continue }

            let c = Cliente(numero: d.numero, nome: d.nome)
            ctx.insert(c)
            c.id = d.id
            c.tipoRaw = d.tipo
            c.generoRaw = d.genero
            c.aniversario = d.aniversario
            c.telefone = d.telefone
            c.email = d.email
            c.endereco = d.endereco
            c.cidade = d.cidade
            c.uf = d.uf
            c.observacoes = d.observacoes
            c.arquivado = d.arquivado
            c.criadoEm = d.criadoEm
            c.planilhaURL = d.planilhaURL
            c.planilhaNome = d.planilhaNome
            c.planilhaArquivo = d.planilhaArquivo
            c.planilhaArquivoNome = d.planilhaArquivoNome

            for p in d.pessoas {
                let n = Pessoa(nome: p.nome, ordem: p.ordem)
                ctx.insert(n)
                n.id = p.id
                n.generoRaw = p.genero
                n.aniversario = p.aniversario
                n.telefone = p.telefone
                n.email = p.email
                n.cliente = c
            }
            for e in d.encontros {
                let n = Encontro()
                ctx.insert(n)
                n.id = e.id
                n.numero = e.numero
                n.data = e.data
                n.anotacoes = e.anotacoes
                n.planilhaURL = e.planilhaURL
                n.rascunho = e.rascunho
                n.criadoEm = e.criadoEm
                n.cliente = c
            }
            for k in d.contatos {
                let n = Contato()
                ctx.insert(n)
                n.id = k.id
                n.data = k.data
                n.meioRaw = k.meio
                n.resumo = k.resumo
                n.cliente = c
            }
            for p in d.presentes {
                let n = Presente()
                ctx.insert(n)
                n.id = p.id
                n.data = p.data
                n.descricao = p.descricao
                n.ocasiao = p.ocasiao
                n.valor = p.valor
                n.cliente = c
            }
            ids.insert(d.id)
            numeros.insert(d.numero)
            r.importados += 1
        }
        try ctx.save()
        return r
    }
}

/// Documento genérico para exportar JSON ou CSV pelo painel de salvar do macOS.
struct ArquivoExportado: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText] }
    var dados: Data

    init(dados: Data) { self.dados = dados }

    init(configuration: ReadConfiguration) throws {
        dados = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: dados)
    }
}
