import Foundation
import SwiftData

/// The client number is the arrival order. It never repeats and is never reused,
/// not even after a client is deleted.
enum ClientNumbering {
    /// UserDefaults key holding the highest number ever issued.
    static let storageKey = "clientNumbering.highestIssued"

    static func highestStored(in context: ModelContext) -> Int {
        var descriptor = FetchDescriptor<Client>(sortBy: [SortDescriptor(\.number, order: .reverse)])
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor).first?.number) ?? 0
    }

    static func next(in context: ModelContext, highestIssued: Int) -> Int {
        max(highestStored(in: context), highestIssued) + 1
    }

    static func isInUse(_ number: Int, excluding id: UUID?, in context: ModelContext) -> Bool {
        let descriptor = FetchDescriptor<Client>(predicate: #Predicate { $0.number == number })
        let found = (try? context.fetch(descriptor)) ?? []
        return found.contains { $0.id != id }
    }

    /// Turns a prospect into a client, with `number` or the next free one. Returns the number.
    @discardableResult
    static func convert(
        _ client: Client,
        number chosen: Int? = nil,
        in context: ModelContext,
        defaults: UserDefaults = AppDefaults.store
    ) -> Int {
        let number = chosen ?? next(in: context, highestIssued: defaults.integer(forKey: storageKey))
        client.number = number
        client.stage = .client
        client.convertedAt = .now
        register(number, defaults: defaults)
        return number
    }

    static func register(_ number: Int, defaults: UserDefaults = AppDefaults.store) {
        if number > defaults.integer(forKey: storageKey) { defaults.set(number, forKey: storageKey) }
    }
}
