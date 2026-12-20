import Foundation
import SwiftData

/// Editable copy of one person of a couple.
struct PersonDraft: Identifiable {
    var id = UUID()
    var existing: Person?
    var name = ""
    var gender: Gender = .unspecified
    /// Typed birthday, "dd/mm/aaaa". Empty means no birthday.
    var birthday = ""
    var phone = ""
    var email = ""
}

/// Value-type copy of a client used by the form. Edits stay here until saved,
/// so Cancel never touches the model.
struct ClientDraft {
    var stage: ClientStage = .client
    var number = 0
    var name = ""
    var kind: ClientKind = .individual
    var gender: Gender = .unspecified
    /// Typed birthday, "dd/mm/aaaa". Empty means no birthday.
    var birthday = ""
    var phone = ""
    var email = ""
    var postalCode = ""
    var street = ""
    var streetNumber = ""
    var complement = ""
    var neighborhood = ""
    var city = ""
    var stateCode = ""
    var notes = ""
    var spreadsheetURL = ""
    var spreadsheetName = ""
    /// 0 uses the default interval from Settings.
    var contactIntervalDays = 0
    var remindersEnabled = true
    var people: [PersonDraft] = [PersonDraft(), PersonDraft()]

    init() {}

    init(client: Client) {
        stage = client.stage
        number = client.number
        contactIntervalDays = client.contactIntervalDays
        remindersEnabled = client.remindersEnabled
        name = client.name
        kind = client.kind
        gender = client.gender
        birthday = Dates.typed(client.birthday)
        phone = client.phone
        email = client.email
        postalCode = client.postalCode
        street = client.street
        streetNumber = client.streetNumber
        complement = client.complement
        neighborhood = client.neighborhood
        city = client.city
        stateCode = client.stateCode
        notes = client.notes
        spreadsheetURL = client.spreadsheetURL
        spreadsheetName = client.spreadsheetName
        var list = client.sortedPeople.map {
            PersonDraft(existing: $0, name: $0.name, gender: $0.gender, birthday: Dates.typed($0.birthday),
                        phone: $0.phone, email: $0.email)
        }
        while list.count < 2 { list.append(PersonDraft()) }
        people = list
    }

    /// Every masked field is empty or complete.
    var maskedFieldsAreValid: Bool {
        var checks: [(String, InputMask)] = [(phone, .phone), (email, .email), (postalCode, .postalCode)]
        if kind == .couple {
            for p in people { checks += [(p.birthday, .date), (p.phone, .phone), (p.email, .email)] }
        } else {
            checks.append((birthday, .date))
        }
        return checks.allSatisfy { text, mask in text.isEmpty || mask.isComplete(text) }
    }

    var spreadsheetLinkIsValid: Bool {
        spreadsheetURL.trimmed.isEmpty || SpreadsheetLink.url(spreadsheetURL) != nil
    }

    /// Fills the address from a postal code lookup, keeping a complement already typed.
    mutating func fill(from address: PostalAddress) {
        street = address.street
        neighborhood = address.neighborhood
        city = address.city
        if BrazilianState.all.contains(address.stateCode) { stateCode = address.stateCode }
        if complement.trimmed.isEmpty { complement = address.complement }
    }

    /// Writes the draft into `client`, creating, updating or deleting people as needed.
    func apply(to client: Client, in context: ModelContext) {
        client.stage = stage
        client.number = stage == .prospect ? 0 : number
        client.contactIntervalDays = max(0, contactIntervalDays)
        client.remindersEnabled = remindersEnabled
        client.name = name.trimmed
        client.kind = kind
        client.gender = kind == .couple ? .unspecified : gender
        client.birthday = kind == .couple ? nil : Dates.parseTyped(birthday)
        client.phone = phone
        client.email = email
        client.postalCode = postalCode
        client.street = street.trimmed
        client.streetNumber = streetNumber.trimmed
        client.complement = complement.trimmed
        client.neighborhood = neighborhood.trimmed
        client.city = city.trimmed
        client.stateCode = stateCode
        client.notes = notes
        client.spreadsheetURL = SpreadsheetLink.normalized(spreadsheetURL)
        client.spreadsheetName = spreadsheetURL.trimmed.isEmpty ? "" : spreadsheetName.trimmed

        let existing = client.people ?? []
        var kept: Set<UUID> = []
        if kind == .couple {
            for (index, draft) in people.enumerated() where !draft.name.trimmed.isEmpty || !draft.birthday.isEmpty {
                let person: Person
                if let current = draft.existing {
                    person = current
                } else {
                    person = Person()
                    context.insert(person)
                    person.client = client
                }
                person.name = draft.name.trimmed
                person.gender = draft.gender
                person.birthday = Dates.parseTyped(draft.birthday)
                person.phone = draft.phone
                person.email = draft.email
                person.position = index
                kept.insert(person.id)
            }
        }
        for person in existing where !kept.contains(person.id) {
            context.delete(person)
        }
    }
}
