import Foundation

/// Os três públicos da consultoria, como no site da Marina.
enum TipoCliente: String, CaseIterable, Identifiable, Codable, Sendable {
    case individual, casal, autonomo

    var id: String { rawValue }

    var titulo: String {
        switch self {
        case .individual: "Individual"
        case .casal: "Casal"
        case .autonomo: "Autônomo"
        }
    }
}

enum Genero: String, CaseIterable, Identifiable, Codable, Sendable {
    case feminino, masculino, naoBinario, naoInformado

    var id: String { rawValue }

    var titulo: String {
        switch self {
        case .feminino: "Feminino"
        case .masculino: "Masculino"
        case .naoBinario: "Não binário"
        case .naoInformado: "Não informado"
        }
    }
}

enum MeioContato: String, CaseIterable, Identifiable, Codable, Sendable {
    case whatsapp, ligacao, email, presencial, encontro, outro

    var id: String { rawValue }

    var titulo: String {
        switch self {
        case .whatsapp: "WhatsApp"
        case .ligacao: "Ligação"
        case .email: "E-mail"
        case .presencial: "Presencial"
        case .encontro: "Encontro"
        case .outro: "Outro"
        }
    }

    var simbolo: String {
        switch self {
        case .whatsapp: "message.fill"
        case .ligacao: "phone.fill"
        case .email: "envelope.fill"
        case .presencial: "person.fill"
        case .encontro: "person.2.fill"
        case .outro: "ellipsis.bubble.fill"
        }
    }

    /// Meios que a Marina registra à mão. Os encontros entram sozinhos no histórico.
    static var registraveis: [MeioContato] { [.whatsapp, .ligacao, .email, .presencial, .outro] }
}

enum UF {
    static let todas = [
        "AC", "AL", "AP", "AM", "BA", "CE", "DF", "ES", "GO", "MA", "MT", "MS", "MG", "PA",
        "PB", "PR", "PE", "PI", "RJ", "RN", "RS", "RO", "RR", "SC", "SP", "SE", "TO",
    ]
}
