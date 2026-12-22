import Foundation
import SwiftData

/// "De onde veio": where clients and prospects came from. The form suggests the values
/// already used and saving reuses their spelling, so one origin is never written two ways.
enum ClientOrigins {
    /// A prospect always comes through its responsible client, so its origin is this one.
    static let referral = "Indicação"

    static func isReferral(_ text: String) -> Bool { text.comparableKey == referral.comparableKey }

    /// What a saved record keeps: the text typed for a client; for a prospect, a referral
    /// (an origin it already had, from before this rule, is kept).
    static func toSave(_ text: String, stage: ClientStage, among existing: [String]) -> String {
        let typed = canonical(text, among: existing)
        guard stage == .prospect, typed.isEmpty else { return typed }
        return canonical(referral, among: existing)
    }

    /// Every origin in use, without repeats, in alphabetical order.
    static func all(in context: ModelContext) -> [String] {
        let clients = (try? context.fetch(FetchDescriptor<Client>())) ?? []
        return unique(clients.map(\.origin))
    }

    static func unique(_ values: [String]) -> [String] {
        var seen: Set<String> = []
        var result: [String] = []
        for value in values {
            let tidy = tidied(value)
            guard !tidy.isEmpty, seen.insert(tidy.comparableKey).inserted else { continue }
            result.append(tidy)
        }
        return result.sorted { $0.compare($1, locale: Dates.locale) == .orderedAscending }
    }

    /// The text to save: the existing spelling when it matches one ignoring case, accents
    /// and extra spaces ("instagram " → "Instagram"), otherwise the tidied text.
    static func canonical(_ text: String, among existing: [String]) -> String {
        let tidy = tidied(text)
        return existing.first { $0.comparableKey == tidy.comparableKey } ?? tidy
    }

    private static func tidied(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
