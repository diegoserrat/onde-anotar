import Foundation
import Observation

/// Estado compartilhado entre o menu do app e as janelas.
@MainActor @Observable
final class EstadoApp {
    var novoCliente = false
}

/// Filtros prontos da barra lateral.
enum Atencao: String, CaseIterable, Identifiable {
    case semContato30, aniversario30, semEncontros, arquivados

    var id: String { rawValue }

    var titulo: String {
        switch self {
        case .semContato30: "Sem contato há 30+ dias"
        case .aniversario30: "Aniversário em 30 dias"
        case .semEncontros: "Ainda sem encontros"
        case .arquivados: "Arquivados"
        }
    }

    func aplica(_ c: Cliente) -> Bool {
        switch self {
        case .semContato30:
            guard let u = c.ultimoContato else { return true }
            return Datas.diasDesde(u.data) > 30
        case .aniversario30:
            return c.diasAteAniversario <= 30
        case .semEncontros:
            return c.totalEncontros == 0
        case .arquivados:
            return c.arquivado
        }
    }
}

@MainActor @Observable
final class Filtros {
    var uf: String?
    var tipo: TipoCliente?
    var atencao: Atencao?

    var ativo: Bool { uf != nil || tipo != nil || atencao != nil }

    func limpar() {
        uf = nil
        tipo = nil
        atencao = nil
    }

    /// Arquivados só aparecem com o filtro "Arquivados".
    func aplica(_ c: Cliente) -> Bool {
        if atencao == .arquivados {
            guard c.arquivado else { return false }
        } else if c.arquivado {
            return false
        }
        if let uf, c.uf != uf { return false }
        if let tipo, c.tipo != tipo { return false }
        if let atencao, atencao != .arquivados, !atencao.aplica(c) { return false }
        return true
    }
}
