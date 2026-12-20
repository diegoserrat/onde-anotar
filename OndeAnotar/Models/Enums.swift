import Foundation

/// Where someone is in Marina's relationship: a client, or a "paquerinha", someone
/// who is not a client yet but is on the way.
enum ClientStage: String, CaseIterable, Identifiable, Codable, Sendable {
    case client, prospect

    var id: String { rawValue }

    var title: String {
        switch self {
        case .client: "Cliente"
        case .prospect: "Paquerinha"
        }
    }

    var pluralTitle: String {
        switch self {
        case .client: "Clientes"
        case .prospect: "Paquerinhas"
        }
    }

    var newTitle: String {
        switch self {
        case .client: "Novo cliente"
        case .prospect: "Nova paquerinha"
        }
    }

    var systemImage: String {
        switch self {
        case .client: "person.2"
        case .prospect: "sparkles"
        }
    }
}

/// The consultancy's three audiences, as listed on Marina's website.
enum ClientKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case individual, couple, selfEmployed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .individual: "Individual"
        case .couple: "Casal"
        case .selfEmployed: "Autônomo"
        }
    }
}

enum Gender: String, CaseIterable, Identifiable, Codable, Sendable {
    case female, male, nonBinary, unspecified

    var id: String { rawValue }

    var title: String {
        switch self {
        case .female: "Feminino"
        case .male: "Masculino"
        case .nonBinary: "Não binário"
        case .unspecified: "Não informado"
        }
    }
}

/// How a contact with the client happened.
enum ContactChannel: String, CaseIterable, Identifiable, Codable, Sendable {
    case whatsapp, call, email, inPerson, meeting, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .whatsapp: "WhatsApp"
        case .call: "Ligação"
        case .email: "E-mail"
        case .inPerson: "Presencial"
        case .meeting: "Encontro"
        case .other: "Outro"
        }
    }

    var systemImage: String {
        switch self {
        case .whatsapp: "message.fill"
        case .call: "phone.fill"
        case .email: "envelope.fill"
        case .inPerson: "person.fill"
        case .meeting: "person.2.fill"
        case .other: "ellipsis.bubble.fill"
        }
    }

    /// Channels logged by hand. Meetings enter the history on their own.
    static var manual: [ContactChannel] { [.whatsapp, .call, .email, .inPerson, .other] }
}

/// Brazilian state codes (UF).
enum BrazilianState {
    static let all = [
        "AC", "AL", "AP", "AM", "BA", "CE", "DF", "ES", "GO", "MA", "MT", "MS", "MG", "PA",
        "PB", "PR", "PE", "PI", "RJ", "RN", "RS", "RO", "RR", "SC", "SP", "SE", "TO",
    ]
}
