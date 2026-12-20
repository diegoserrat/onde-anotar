import Foundation
import SwiftData

/// Número do cliente: a ordem de chegada. Nunca se repete e nunca é reaproveitado,
/// nem quando um cliente é excluído.
enum Numeracao {
    /// Guarda o maior número já usado, para não reaproveitar números de clientes excluídos.
    static let chave = "numeracao.maiorEmitido"

    static func maiorNoBanco(_ ctx: ModelContext) -> Int {
        var d = FetchDescriptor<Cliente>(sortBy: [SortDescriptor(\.numero, order: .reverse)])
        d.fetchLimit = 1
        return (try? ctx.fetch(d).first?.numero) ?? 0
    }

    static func proximo(em ctx: ModelContext, maiorEmitido: Int) -> Int {
        max(maiorNoBanco(ctx), maiorEmitido) + 1
    }

    static func emUso(_ numero: Int, exceto id: UUID?, em ctx: ModelContext) -> Bool {
        let d = FetchDescriptor<Cliente>(predicate: #Predicate { $0.numero == numero })
        let achados = (try? ctx.fetch(d)) ?? []
        return achados.contains { $0.id != id }
    }

    static func registrar(_ numero: Int) {
        let d = UserDefaults.standard
        if numero > d.integer(forKey: chave) { d.set(numero, forKey: chave) }
    }
}
