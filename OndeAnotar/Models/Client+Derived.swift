import Foundation

/// One entry of the contact history: a logged contact or a meeting.
struct HistoryItem: Identifiable {
    let id: UUID
    let date: Date
    let channel: ContactChannel
    let summary: String
    /// The source contact; `nil` when the item is a meeting.
    let contact: Contact?
    /// Date agreed in a meeting to talk again.
    var followUp: Date? = nil
}

struct PersonBirthday: Identifiable {
    let id: UUID
    let name: String
    let date: Date
    var daysUntil: Int { Dates.daysUntilBirthday(date) }
}

extension Client {
    var kind: ClientKind {
        get { ClientKind(rawValue: kindRaw) ?? .individual }
        set { kindRaw = newValue.rawValue }
    }

    var gender: Gender {
        get { Gender(rawValue: genderRaw) ?? .unspecified }
        set { genderRaw = newValue.rawValue }
    }

    var kindTitle: String { kind.title }

    var stage: ClientStage {
        get { ClientStage(rawValue: stageRaw) ?? .client }
        set { stageRaw = newValue.rawValue }
    }

    var isProspect: Bool { stage == .prospect }

    // MARK: Responsible client

    /// A prospect from before build 4 that still has no responsible client.
    var needsResponsibleClient: Bool { isProspect && responsibleClient == nil }

    /// Sort key for the "Responsável" column.
    var responsibleName: String { responsibleClient?.name ?? "" }

    /// The prospects this client is responsible for, newest first (converted ones excluded).
    var currentProspects: [Client] {
        (managedProspects ?? []).filter(\.isProspect).sorted { $0.createdAt > $1.createdAt }
    }

    /// Short mark shown before the name: the client number, or "P" for a prospect.
    var numberMark: String { isProspect ? "P" : String(number) }

    /// "Nº 30 · Ana e Pedro Lima" or "Paquerinha · Fernanda Castro".
    var reference: String {
        isProspect ? "Paquerinha · \(name)" : "Nº \(number) · \(name)"
    }

    /// Came by referral of the responsible client (every prospect does).
    var cameByReferral: Bool {
        responsibleClient != nil && (origin.trimmed.isEmpty || ClientOrigins.isReferral(origin))
    }

    /// "De onde veio" as shown: a referral names who referred ("Indicação · Nº 30 · Ana").
    var originDescription: String {
        guard cameByReferral, let responsible = responsibleClient else { return origin }
        return "\(ClientOrigins.referral) · \(responsible.reference)"
    }

    /// "Cliente nº 30" or "Paquerinha".
    var stageDescription: String {
        isProspect ? "Paquerinha" : "Cliente nº \(number)"
    }

    // MARK: Contact reminders

    /// Days between contacts: the client's own interval or the default for its stage.
    func contactInterval(_ settings: ReminderSettings) -> Int {
        if contactIntervalDays > 0 { return contactIntervalDays }
        return isProspect ? settings.prospectIntervalDays : settings.clientIntervalDays
    }

    /// When Marina should talk to this client again. A date agreed in the latest
    /// meeting wins; otherwise it is the last contact (or the registration) plus the interval.
    func nextContactDue(_ settings: ReminderSettings, calendar: Calendar = .current) -> Date {
        if let last = lastContact {
            if let agreed = last.followUp { return agreed }
            return calendar.date(byAdding: .day, value: contactInterval(settings), to: last.date) ?? last.date
        }
        return calendar.date(byAdding: .day, value: contactInterval(settings), to: createdAt) ?? createdAt
    }

    /// Due date with the saved settings; used to sort tables.
    var nextContactDueDate: Date { nextContactDue(.load()) }

    /// Days until the next contact is due; zero or negative means it is time to talk.
    func daysUntilContactDue(_ settings: ReminderSettings, today: Date = .now, calendar: Calendar = .current) -> Int {
        -Dates.daysSince(nextContactDue(settings, calendar: calendar), today: today, calendar: calendar)
    }

    /// Reminders on, not archived and the due date is today or already past.
    func isContactDue(_ settings: ReminderSettings, today: Date = .now, calendar: Calendar = .current) -> Bool {
        remindersEnabled && !isArchived && daysUntilContactDue(settings, today: today, calendar: calendar) <= 0
    }

    var sortedPeople: [Person] {
        (people ?? []).sorted { $0.position < $1.position }
    }

    /// Meetings from newest to oldest.
    var sortedMeetings: [Meeting] {
        (meetings ?? []).sorted { ($0.date, $0.number) > ($1.date, $1.number) }
    }

    /// Meetings held (drafts don't count). Always computed, never typed.
    var meetingCount: Int {
        (meetings ?? []).filter { !$0.isDraft }.count
    }

    var nextMeetingNumber: Int {
        ((meetings ?? []).map(\.number).max() ?? 0) + 1
    }

    var hasSpreadsheet: Bool {
        !spreadsheetURL.trimmed.isEmpty || spreadsheetFile != nil
    }

    var spreadsheetReference: String {
        if !spreadsheetURL.trimmed.isEmpty { return spreadsheetURL.trimmed }
        if spreadsheetFile != nil { return "Arquivo: \(spreadsheetFileName)" }
        return ""
    }

    var spreadsheetDisplayName: String {
        if !spreadsheetName.trimmed.isEmpty { return spreadsheetName }
        if spreadsheetURL.trimmed.isEmpty, spreadsheetFile != nil { return spreadsheetFileName }
        return "Planilha de \(name)"
    }

    /// "Rua X, 120 · apto 3 · Bairro", without the city.
    var addressLine: String {
        var first = street.trimmed
        if !streetNumber.trimmed.isEmpty { first += first.isEmpty ? streetNumber.trimmed : ", \(streetNumber.trimmed)" }
        return [first, complement.trimmed, neighborhood.trimmed].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// Logged contacts and held meetings, newest first.
    var history: [HistoryItem] {
        let logged = (contacts ?? []).map {
            HistoryItem(id: $0.id, date: $0.date, channel: $0.channel, summary: $0.summary, contact: $0)
        }
        let held = (meetings ?? []).filter { !$0.isDraft }.map {
            HistoryItem(id: $0.id, date: $0.date, channel: .meeting, summary: "Encontro \($0.number)", contact: nil,
                        followUp: $0.nextContactDate)
        }
        return (logged + held).sorted { $0.date > $1.date }
    }

    var lastContact: HistoryItem? { history.first }

    /// Used for sorting; clients without contacts go last.
    var lastContactDate: Date { lastContact?.date ?? .distantPast }

    /// The client's birthdays. A couple has one per person.
    var birthdays: [PersonBirthday] {
        if kind == .couple {
            return sortedPeople.compactMap { p in
                p.birthday.map { PersonBirthday(id: p.id, name: p.name, date: $0) }
            }
        }
        return birthday.map { [PersonBirthday(id: id, name: name, date: $0)] } ?? []
    }

    /// A birthday of this client (or of someone in the couple) is close enough to announce.
    func isBirthdaySoon(_ settings: ReminderSettings) -> Bool {
        !isArchived && daysUntilBirthday != Int.max && settings.announcesBirthday(inDays: daysUntilBirthday)
    }

    /// Days until the next birthday (`Int.max` without a date).
    var daysUntilBirthday: Int {
        birthdays.map(\.daysUntil).min() ?? Int.max
    }

    var birthdayText: String {
        birthdays.map { Dates.dayMonth($0.date) }.joined(separator: " e ")
    }

    var genderDescription: String {
        if kind == .couple {
            let genders = sortedPeople.map(\.gender.title)
            return genders.isEmpty ? Gender.unspecified.title : genders.joined(separator: " e ")
        }
        return gender.title
    }

    var sortedGifts: [Gift] {
        (gifts ?? []).sorted { $0.date > $1.date }
    }

    /// WhatsApp chat link for the client's phone (Brazil country code added when missing).
    var whatsappURL: URL? {
        let digits = phone.filter(\.isNumber)
        guard digits.count >= 10 else { return nil }
        let full = digits.count <= 11 ? "55" + digits : digits
        return URL(string: "https://wa.me/\(full)")
    }

    var emailURL: URL? {
        let address = email.trimmed
        guard InputMask.email.isComplete(address) else { return nil }
        return URL(string: "mailto:\(address)")
    }

    func matches(search: String) -> Bool {
        let term = search.trimmed.searchKey
        guard !term.isEmpty else { return true }
        let fields = [name, email, city, stateCode, neighborhood, origin, isProspect ? "paquerinha" : String(number)]
            + sortedPeople.map(\.name) + [responsibleName]
        if fields.contains(where: { $0.searchKey.contains(term) }) { return true }
        let digits = term.filter(\.isNumber)
        return !digits.isEmpty && phone.filter(\.isNumber).contains(digits)
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    /// Case- and accent-insensitive form used by search and CSV headers.
    var searchKey: String { folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Dates.locale) }
    /// Trimmed, with single spaces, compared without case or accents ("  Ana  Souza" ≈ "ana souza").
    var comparableKey: String { split(whereSeparator: \.isWhitespace).joined(separator: " ").searchKey }
}
