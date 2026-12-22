import Foundation
import SwiftData

/// Imports and exports the client list as CSV, to bring in existing clients and to
/// open the list in Excel, Numbers or Google Sheets. Column names are Portuguese,
/// because they come from Marina's spreadsheets.
enum CSVService {
    /// Accepted import columns (shown to the user; accents and case don't matter).
    static let acceptedColumns = "número, nome, etapa (cliente ou paquerinha), tipo, telefone, e-mail, CEP, endereço, número da casa, complemento, bairro, cidade, UF, gênero, aniversário, planilha, de onde veio, cliente responsável (número ou nome)"

    // MARK: Reading

    /// Splits the text into rows and fields. Detects ";" or "," and honours quotes.
    static func rows(_ text: String) -> [[String]] {
        var text = text
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        let firstLine = text.prefix { $0 != "\n" && $0 != "\r" && $0 != "\r\n" }
        let separator: Character = firstLine.filter { $0 == ";" }.count >= firstLine.filter { $0 == "," }.count ? ";" : ","

        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        let chars = Array(text)
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if inQuotes {
                if ch == "\"" {
                    if i + 1 < chars.count, chars[i + 1] == "\"" {
                        field.append("\"")
                        i += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(ch)
                }
            } else if ch == "\"" {
                inQuotes = true
            } else if ch == separator {
                row.append(field)
                field = ""
            } else if ch == "\n" || ch == "\r" || ch == "\r\n" {
                row.append(field)
                field = ""
                if !(row.count == 1 && row[0].trimmed.isEmpty) { rows.append(row) }
                row = []
            } else {
                field.append(ch)
            }
            i += 1
        }
        if !field.isEmpty || !row.isEmpty {
            row.append(field)
            rows.append(row)
        }
        return rows
    }

    private static func headerKey(_ header: String) -> String {
        header.searchKey.filter { $0.isLetter || $0.isNumber }
    }

    /// Internal field → header spellings found in real spreadsheets.
    private static let synonyms: [String: [String]] = [
        "number": ["numero", "n", "no", "nº", "num", "numerodocliente", "nºdocliente", "cliente"],
        "name": ["nome", "nomedocliente", "nomecompleto"],
        "kind": ["tipo", "tipodecliente"],
        "stage": ["etapa", "status", "situacao"],
        "phone": ["telefone", "celular", "whatsapp", "fone", "tel"],
        "email": ["email"],
        "postalCode": ["cep"],
        "street": ["endereco", "rua", "logradouro"],
        "streetNumber": ["numerodacasa", "numerodoendereco", "nrocasa"],
        "complement": ["complemento"],
        "neighborhood": ["bairro"],
        "city": ["cidade", "municipio"],
        "stateCode": ["uf", "estado"],
        "gender": ["genero", "sexo"],
        "birthday": ["aniversario", "nascimento", "datadenascimento", "datadeaniversario"],
        "spreadsheet": ["planilha", "linkdaplanilha", "googlesheets"],
        "origin": ["deondeveio", "origem", "canal", "fonte", "comochegou"],
        "responsible": ["responsavel", "clienteresponsavel"],
    ]

    /// Finds the responsible client written in a CSV cell: "30", "Nº 30 · Ana e Pedro Lima"
    /// or just the name. Only registered clients count.
    static func responsible(_ text: String, among clients: [Client]) -> Client? {
        let t = text.trimmed
        guard !t.isEmpty else { return nil }
        let candidates = clients.filter { !$0.isProspect }
        if let match = t.firstMatch(of: /^(?:[Nn][ºo°.]?\s*)?(\d+)/), let number = Int(match.1) {
            return candidates.first { $0.number == number }
        }
        return candidates.first { $0.name.comparableKey == t.comparableKey }
    }

    /// Accepts 14/01/1990, 14/01 and 1990-01-14. Without a year, uses 2000 (the year is never shown).
    static func date(_ text: String) -> Date? {
        let t = text.trimmed
        guard !t.isEmpty else { return nil }
        var day = 0, month = 0, year = 2000
        if t.contains("-") {
            let p = t.split(separator: "-").compactMap { Int($0) }
            guard p.count == 3 else { return nil }
            (year, month, day) = (p[0], p[1], p[2])
        } else {
            let p = t.split(separator: "/").compactMap { Int($0) }
            guard p.count >= 2 else { return nil }
            (day, month) = (p[0], p[1])
            if p.count == 3 { year = p[2] < 100 ? 1900 + p[2] : p[2] }
        }
        guard (1...31).contains(day), (1...12).contains(month) else { return nil }
        return Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    }

    static func kind(_ text: String) -> ClientKind {
        let t = text.searchKey
        if t.hasPrefix("casal") { return .couple }
        if t.hasPrefix("autonom") { return .selfEmployed }
        return .individual
    }

    /// "Paquerinha", "prospect", "lead" or "potencial" mean a prospect; anything else is a client.
    static func stage(_ text: String) -> ClientStage {
        let t = text.searchKey.trimmed
        let prospect = ["paquer", "prospect", "lead", "potencia", "em negocia"]
        return prospect.contains { t.hasPrefix($0) } ? .prospect : .client
    }

    static func gender(_ text: String) -> Gender {
        let t = text.searchKey.trimmed
        if t.hasPrefix("f") { return .female }
        if t.hasPrefix("m") { return .male }
        if t.hasPrefix("n") && t.contains("bin") { return .nonBinary }
        return .unspecified
    }

    struct ImportResult {
        var imported = 0
        var prospects = 0
        var numberConflicts: [Int] = []
        var rowsWithoutName = 0
        /// Prospects left without a responsible client (no or unknown "responsável" column).
        var prospectsWithoutResponsible = 0
        var error: String?

        var message: String {
            if let error { return error }
            var m = "\(imported - prospects) cliente(s) importado(s)."
            if prospects > 0 { m += " \(prospects) paquerinha(s) importada(s)." }
            if !numberConflicts.isEmpty {
                m += " Ignorados porque o número já existe: " + numberConflicts.map { "nº \($0)" }.joined(separator: ", ") + "."
            }
            if rowsWithoutName > 0 { m += " \(rowsWithoutName) linha(s) sem nome foram ignoradas." }
            if prospectsWithoutResponsible > 0 {
                m += " \(prospectsWithoutResponsible) paquerinha(s) ficaram sem cliente responsável: escolha na tela Paquerinhas."
            }
            return m
        }
    }

    static func importClients(
        _ text: String,
        into context: ModelContext,
        highestIssued: Int,
        defaults: UserDefaults = AppDefaults.store
    ) -> ImportResult {
        var result = ImportResult()
        let all = rows(text)
        guard let header = all.first, all.count > 1 else {
            result.error = "O arquivo está vazio ou só tem o cabeçalho."
            return result
        }
        var index: [String: Int] = [:]
        for (i, column) in header.enumerated() {
            let key = headerKey(column)
            if let field = synonyms.first(where: { $0.value.contains(key) })?.key, index[field] == nil {
                index[field] = i
            }
        }
        guard index["name"] != nil else {
            result.error = "Não achei a coluna \"nome\". Colunas aceitas: \(acceptedColumns)."
            return result
        }

        var next = ClientNumbering.next(in: context, highestIssued: highestIssued)
        var origins = ClientOrigins.all(in: context)
        var pendingResponsible: [(Client, String)] = []
        var importedProspects: [Client] = []
        for row in all.dropFirst() {
            func value(_ field: String) -> String {
                guard let i = index[field], i < row.count else { return "" }
                return row[i].trimmed
            }
            let name = value("name")
            guard !name.isEmpty else { result.rowsWithoutName += 1; continue }

            let rowStage = Self.stage(value("stage"))
            let number: Int
            if let n = Int(value("number").filter(\.isNumber)), n > 0 {
                number = n
            } else {
                number = next
            }
            if rowStage == .client {
                if ClientNumbering.isInUse(number, excluding: nil, in: context) {
                    result.numberConflicts.append(number)
                    continue
                }
                next = max(next, number + 1)
            }

            let client = Client(number: number, name: name, kind: kind(value("kind")), stage: rowStage)
            context.insert(client)
            client.phone = InputMask.phone.apply(value("phone"))
            client.email = InputMask.email.apply(value("email"))
            client.postalCode = InputMask.postalCode.apply(value("postalCode"))
            client.street = value("street")
            client.streetNumber = value("streetNumber")
            client.complement = value("complement")
            client.neighborhood = value("neighborhood")
            client.city = value("city")
            let state = value("stateCode").uppercased()
            client.stateCode = BrazilianState.all.contains(state) ? state : ""
            client.gender = gender(value("gender"))
            client.birthday = date(value("birthday"))
            client.spreadsheetURL = SpreadsheetLink.normalized(value("spreadsheet"))
            client.origin = ClientOrigins.canonical(value("origin"), among: origins)
            if !client.origin.isEmpty, !origins.contains(client.origin) { origins.append(client.origin) }
            if !value("responsible").isEmpty { pendingResponsible.append((client, value("responsible"))) }
            if rowStage == .client {
                ClientNumbering.register(number, defaults: defaults)
            } else {
                result.prospects += 1
                importedProspects.append(client)
            }
            result.imported += 1
        }
        // Linked last, so a row can name a client that comes further down in the file.
        if !pendingResponsible.isEmpty {
            let everyone = (try? context.fetch(FetchDescriptor<Client>())) ?? []
            for (client, text) in pendingResponsible {
                client.responsibleClient = responsible(text, among: everyone.filter { $0.id != client.id })
                // A prospect comes by referral of its responsible client.
                if client.isProspect, client.responsibleClient != nil, client.origin.isEmpty {
                    client.origin = ClientOrigins.canonical(ClientOrigins.referral, among: origins)
                }
            }
        }
        result.prospectsWithoutResponsible = importedProspects.filter(\.needsResponsibleClient).count
        try? context.save()
        return result
    }

    // MARK: Writing

    private static func escape(_ s: String) -> String {
        guard s.contains(where: { $0 == ";" || $0 == "\"" || $0.isNewline }) else { return s }
        return "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    /// ";"-separated with a BOM, so Excel in Portuguese opens accents correctly.
    static func exportClients(_ clients: [Client]) -> Data {
        let header = ["Número", "Nome", "Etapa", "Tipo", "Telefone", "E-mail", "CEP", "Endereço", "Número da casa",
                      "Complemento", "Bairro", "Cidade", "UF", "Gênero", "Aniversário", "Último contato",
                      "Encontros", "Próximo contato", "Planilha", "De onde veio", "Cliente responsável", "Arquivado", "ID"]
        let settings = ReminderSettings.load()
        var lines = [header.joined(separator: ";")]
        for c in clients.sorted(by: { ($0.isProspect ? 1 : 0, $0.number) < ($1.isProspect ? 1 : 0, $1.number) }) {
            let fields = [
                c.isProspect ? "" : String(c.number), c.name, c.stage.title, c.kind.title, c.phone, c.email, c.postalCode, c.street, c.streetNumber,
                c.complement, c.neighborhood, c.city, c.stateCode, c.genderDescription, c.birthdayText,
                c.lastContact.map { Dates.short($0.date) } ?? "", String(c.meetingCount),
                c.remindersEnabled ? Dates.short(c.nextContactDue(settings)) : "",
                c.spreadsheetReference, c.origin, c.responsibleClient?.reference ?? "",
                c.isArchived ? "sim" : "não", c.id.uuidString,
            ]
            lines.append(fields.map(escape).joined(separator: ";"))
        }
        return Data(("\u{FEFF}" + lines.joined(separator: "\r\n") + "\r\n").utf8)
    }
}
