#if DEBUG
import Foundation
import SwiftData

/// Clientes inventados, só nas compilações de teste (Debug). Útil para testar e para
/// fazer as capturas de tela da App Store sem expor clientes de verdade.
enum DadosExemplo {
    static func inserir(em ctx: ModelContext) {
        let cal = Calendar.current
        func dia(_ d: Int, _ m: Int, _ a: Int) -> Date {
            cal.date(from: DateComponents(year: a, month: m, day: d, hour: 12))!
        }
        func atras(_ dias: Int) -> Date { cal.date(byAdding: .day, value: -dias, to: .now)! }

        func cliente(_ n: Int, _ nome: String, _ tipo: TipoCliente, _ uf: String, _ cidade: String, _ genero: Genero,
                     _ niver: Date?, encontros: [(Int, String)], contatos: [(Int, MeioContato, String)],
                     presentes: [(Int, String, String)] = []) {
            let c = Cliente(numero: n, nome: nome, tipo: tipo)
            ctx.insert(c)
            c.uf = uf
            c.cidade = cidade
            c.genero = genero
            c.aniversario = niver
            c.telefone = "(31) 95555-01\(n)"
            c.email = nome.lowercased().split(separator: " ").first.map { "\($0)@exemplo.com" } ?? ""
            c.endereco = "Rua de Exemplo, \(n * 10)"
            c.planilhaURL = "https://docs.google.com/spreadsheets/d/exemplo-\(n)"
            c.planilhaNome = "Planilha \(nome)"
            for (i, e) in encontros.enumerated() {
                let x = Encontro()
                ctx.insert(x)
                x.numero = encontros.count - i
                x.data = atras(e.0)
                x.anotacoes = e.1
                x.planilhaURL = c.planilhaURL
                x.cliente = c
            }
            for k in contatos {
                let x = Contato()
                ctx.insert(x)
                x.data = atras(k.0)
                x.meio = k.1
                x.resumo = k.2
                x.cliente = c
            }
            for p in presentes {
                let x = Presente()
                ctx.insert(x)
                x.data = atras(p.0)
                x.descricao = p.1
                x.ocasiao = p.2
                x.cliente = c
            }
            if tipo == .casal {
                for (i, nomeP) in nome.components(separatedBy: " e ").enumerated() {
                    let p = Pessoa(nome: nomeP, ordem: i)
                    ctx.insert(p)
                    p.genero = i == 0 ? .feminino : .masculino
                    p.aniversario = i == 0 ? dia(2, 3, 1990) : dia(19, 8, 1988)
                    p.cliente = c
                }
            }
        }

        let hoje = Date.now
        let emDuasSemanas = cal.date(byAdding: .day, value: 14, to: hoje)!

        cliente(31, "Fernanda Castro", .individual, "MG", "Belo Horizonte", .feminino, emDuasSemanas,
                encontros: [], contatos: [(3, .whatsapp, "Confirmou o primeiro encontro")])
        cliente(30, "Ana e Pedro Lima", .casal, "MG", "Belo Horizonte", .naoInformado, nil,
                encontros: [
                    (8, "Revisamos a divisão das contas da casa. Meta de reserva: 6 meses de custo."),
                    (22, "Mapeamos as dívidas: cartão e consignado. Plano para quitar o cartão até março."),
                    (36, "Levantamento de gastos de três meses."),
                    (50, "Primeiro encontro: sonhos do casal, filho em 2028, apartamento próprio."),
                ],
                contatos: [(15, .whatsapp, "Mandaram os extratos de novembro")],
                presentes: [(5, "Livro sobre finanças do casal", "Fim de ano")])
        cliente(29, "Carla Mendes", .autonomo, "SP", "São Paulo", .feminino, dia(27, 1, 1985),
                encontros: [
                    (29, "Precificação do ateliê: custo da hora e ponto de equilíbrio."),
                    (43, "Separar conta PF e PJ; pró-labore fixo."),
                    (57, "Primeiro encontro."),
                ],
                contatos: [(20, .email, "Enviou a tabela de preços nova")],
                presentes: [(57, "Caderno de anotações", "Boas-vindas")])
        cliente(27, "Juliana Rocha", .individual, "MG", "Contagem", .feminino, dia(5, 6, 1992),
                encontros: [(93, "Encontro final: revisão do plano."), (107, "Aposentadoria."), (121, "Primeiro encontro.")],
                contatos: [(79, .whatsapp, "Mensagem de acompanhamento")],
                presentes: [(93, "Kit café", "Fim do plano")])
        cliente(26, "Rafael Souza", .autonomo, "RJ", "Rio de Janeiro", .masculino, dia(30, 11, 1987),
                encontros: [(163, "Encontro final."), (177, "Faturamento sazonal."), (191, "Primeiro encontro.")],
                contatos: [(128, .ligacao, "Pediu indicação de contador")])
        try? ctx.save()
    }
}
#endif
