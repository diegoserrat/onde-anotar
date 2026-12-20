import Foundation

/// Address returned for a postal code (CEP).
struct PostalAddress: Equatable, Sendable {
    var street: String
    var complement: String
    var neighborhood: String
    var city: String
    var stateCode: String
}

enum PostalCodeError: LocalizedError, Equatable {
    case invalid
    case notFound
    case unavailable

    var errorDescription: String? {
        switch self {
        case .invalid: "O CEP tem 8 números."
        case .notFound: "CEP não encontrado. Confira os números ou preencha o endereço à mão."
        case .unavailable: "Não consegui buscar o CEP agora. Verifique a internet ou preencha à mão."
        }
    }
}

/// Looks up Brazilian postal codes with the free ViaCEP service (viacep.com.br).
/// Only the 8 CEP digits leave the Mac.
struct PostalCodeService: Sendable {
    func lookup(_ code: String) async throws -> PostalAddress {
        let digits = code.filter(\.isNumber)
        guard digits.count == 8, let url = URL(string: "https://viacep.com.br/ws/\(digits)/json/") else {
            throw PostalCodeError.invalid
        }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(from: url)
        } catch {
            throw PostalCodeError.unavailable
        }
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw PostalCodeError.notFound
        }
        return try Self.decode(data)
    }

    /// Decodes a ViaCEP answer. An unknown CEP comes back as `{"erro": true}` (or `"true"`).
    static func decode(_ data: Data) throws -> PostalAddress {
        struct Answer: Decodable {
            var logradouro: String?
            var complemento: String?
            var bairro: String?
            var localidade: String?
            var uf: String?
        }
        guard let answer = try? JSONDecoder().decode(Answer.self, from: data),
              let city = answer.localidade, !city.isEmpty
        else { throw PostalCodeError.notFound }
        return PostalAddress(
            street: answer.logradouro ?? "",
            complement: answer.complemento ?? "",
            neighborhood: answer.bairro ?? "",
            city: city,
            stateCode: answer.uf ?? ""
        )
    }
}
