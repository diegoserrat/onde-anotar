// Fills a store with the exact models that build 1 shipped (compiled from git, commit 6eba457).
// Used only by scripts/make-store-fixtures.sh. Names are in Portuguese because build 1 was.
import Foundation
import SwiftData

extension String { var aparado: String { trimmingCharacters(in: .whitespacesAndNewlines) } }

let url = URL(fileURLWithPath: CommandLine.arguments[1])
let schema = Schema([Cliente.self, Pessoa.self, Encontro.self, Contato.self, Presente.self])
let container = try ModelContainer(for: schema, configurations: ModelConfiguration("OndeAnotar", schema: schema, url: url, cloudKitDatabase: .none))
let context = ModelContext(container)

let couple = Cliente(numero: 7, nome: "Carla e Bruno Mendes", tipo: .casal)
context.insert(couple)
couple.id = UUID(uuidString: "B1000000-0000-0000-0000-000000000007")!
couple.aniversario = Date(timeIntervalSince1970: 479_433_600)
couple.telefone = "(31) 98888-7777"
couple.email = "carla@exemplo.com"
couple.endereco = "Rua das Flores, 120"
couple.cidade = "Belo Horizonte"
couple.uf = "MG"
couple.observacoes = "Querem trocar de carro"
couple.planilhaURL = "https://docs.google.com/spreadsheets/d/abc"
couple.planilhaNome = "Planejamento Mendes"
couple.planilhaArquivo = Data("planilha".utf8)
couple.planilhaArquivoNome = "mendes.xlsx"
couple.criadoEm = Date(timeIntervalSince1970: 1_793_491_200)

let carla = Pessoa(nome: "Carla", ordem: 0); context.insert(carla)
carla.genero = .feminino; carla.aniversario = Date(timeIntervalSince1970: 479_433_600); carla.cliente = couple
let bruno = Pessoa(nome: "Bruno", ordem: 1); context.insert(bruno)
bruno.genero = .masculino; bruno.telefone = "(31) 97777-6666"; bruno.cliente = couple

let first = Encontro(); context.insert(first)
first.numero = 1; first.data = Date(timeIntervalSince1970: 1_793_836_800)
first.anotacoes = "Primeira conversa"; first.planilhaURL = "https://docs.google.com/spreadsheets/d/abc"; first.cliente = couple
let draft = Encontro(); context.insert(draft)
draft.numero = 2; draft.rascunho = true; draft.cliente = couple

let call = Contato(); context.insert(call)
call.meio = .ligacao; call.resumo = "Ligou para remarcar"; call.data = Date(timeIntervalSince1970: 1_794_000_000); call.cliente = couple
let visit = Contato(); context.insert(visit)
visit.meio = .presencial; visit.resumo = "Café"; visit.cliente = couple

let wine = Presente(); context.insert(wine)
wine.descricao = "Vinho"; wine.ocasiao = "Natal"; wine.valor = 120.5; wine.cliente = couple

let paulo = Cliente(numero: 8, nome: "Paulo Lima", tipo: .individual)
context.insert(paulo)
paulo.generoRaw = Genero.masculino.rawValue
paulo.arquivado = true

let ana = Cliente(numero: 9, nome: "Ana Autônoma", tipo: .autonomo)
context.insert(ana)
ana.generoRaw = Genero.naoBinario.rawValue

try context.save()
print("build 1 store written to \(url.path)")
