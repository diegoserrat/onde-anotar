import AppKit
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// File types accepted as an attached spreadsheet.
enum SpreadsheetTypes {
    static var all: [UTType] {
        [.spreadsheet, .commaSeparatedText] + ["xlsx", "xls", "numbers", "ods"].compactMap { UTType(filenameExtension: $0) }
    }
}

/// The client file: collapsed client data, spreadsheet, meetings, contacts and gifts.
struct ClientDetailView: View {
    @Bindable var client: Client

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var sheet: ClientSheet?
    @State private var isConfirmingDelete = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                ClientDataSection(client: client)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 18) {
                        VStack(spacing: 18) { spreadsheet; meetings }
                            .frame(minWidth: 440)
                        VStack(spacing: 18) { prospects; contacts; gifts }
                            .frame(width: 340)
                    }
                    VStack(spacing: 18) { spreadsheet; meetings; prospects; contacts; gifts }
                }
            }
            .padding(24)
            .frame(maxWidth: 1180, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color.appBackground)
        .navigationTitle(client.name)
        .navigationSubtitle(client.stageDescription)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                AppearanceToggleButton()
                if client.isProspect {
                    Button("Virou cliente!", systemImage: "star") { sheet = .convert(client) }
                        .help("Transformar a paquerinha em cliente, com número")
                }
                Button(client.isProspect ? "Editar paquerinha" : "Editar cliente", systemImage: "pencil") {
                    sheet = .edit(client)
                }
                Menu("Mais", systemImage: "ellipsis.circle") {
                    ClientActions(client: client) { sheet = $0 }
                    Divider()
                    Button(client.isProspect ? "Excluir paquerinha…" : "Excluir cliente…", systemImage: "trash",
                           role: .destructive) { isConfirmingDelete = true }
                }
            }
        }
        .clientSheet($sheet)
        .confirmationDialog("Excluir \(client.name)?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            if client.currentProspects.isEmpty {
                Button("Excluir", role: .destructive, action: delete)
            }
        } message: {
            if !client.currentProspects.isEmpty {
                Text("\(client.name) é responsável por \(client.currentProspects.count) paquerinha(s). Toda paquerinha precisa de um cliente responsável: passe-as para outro cliente antes de excluir. Para só tirar da lista, use Arquivar.")
            } else {
                Text(client.isProspect
                 ? "Apaga a paquerinha com todos os encontros, contatos e presentes. Para só tirar da lista, use Arquivar."
                 : "Apaga o cliente com todos os encontros, contatos e presentes. O nº \(client.number) não será usado de novo. Para só tirar da lista, use Arquivar.")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                if client.isProspect {
                    Label { Text("Paquerinha") } icon: { AnimatedSectionIcon(kind: .prospects, size: 24) }
                        .font(.brand(22))
                        .foregroundStyle(Color.brand)
                } else {
                    Text(verbatim: "Nº \(client.number)")
                        .font(.brand(30))
                        .foregroundStyle(Color.brand)
                }
                Text(client.name)
                    .font(.title.bold())
                Tag(text: client.kind.title)
                if client.isArchived { Tag(text: "Arquivado", color: .emphasis) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("client.header")
            if client.isProspect { responsibleLine }
            ContactReminderBar(client: client) { sheet = $0 }
        }
    }

    /// Who is responsible for this prospect, or a warning when nobody is yet.
    @ViewBuilder
    private var responsibleLine: some View {
        if let responsible = client.responsibleClient {
            HStack(spacing: 6) {
                Image(systemName: "person.crop.circle.badge.checkmark").foregroundStyle(.secondary)
                Text("Cliente responsável:").foregroundStyle(.secondary)
                NavigationLink(value: responsible.id) {
                    Text(responsible.reference)
                }
                .buttonStyle(.link)
            }
            .font(.callout)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Cliente responsável: \(responsible.reference)")
            .accessibilityIdentifier("prospect.responsible")
        } else {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.circle.fill").foregroundStyle(Color.emphasis)
                Text("Esta paquerinha ainda não tem cliente responsável.")
                Spacer()
                Button("Escolher cliente…") { sheet = .edit(client) }
            }
            .padding(10)
            .background(Color.emphasis.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("prospect.missingResponsible")
        }
    }

    /// Clients only: the prospects this client is responsible for.
    @ViewBuilder
    private var prospects: some View {
        if !client.isProspect {
            Card(title: "Paquerinhas · \(client.currentProspects.count)") {
                Button("Nova paquerinha", systemImage: "plus") { sheet = .newProspect(responsible: client) }
                    .accessibilityIdentifier("client.newProspect")
            } content: {
                let list = client.currentProspects
                if list.isEmpty {
                    Text("Nenhuma paquerinha sob \(client.kind == .couple ? "estes clientes" : "este cliente").")
                        .foregroundStyle(.secondary)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(list) { prospect in
                            if prospect.id != list.first?.id { Divider() }
                            NavigationLink(value: prospect.id) {
                                HStack {
                                    SectionIcon(kind: .prospects, size: 16)
                                    Text(prospect.name)
                                    Spacer()
                                    DisclosureIndicator()
                                }
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(prospect.name)
                            .accessibilityIdentifier("client.prospectRow")
                        }
                    }
                }
            }
        }
    }

    private var spreadsheet: some View { SpreadsheetCard(client: client) }

    private var meetings: some View {
        Card(title: "Encontros · \(client.meetingCount)") {
            Button("Novo encontro", systemImage: "plus") { sheet = .meeting(client) }
        } content: {
            let list = client.sortedMeetings
            if list.isEmpty {
                Text("Nenhum encontro registrado ainda.").foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(list) { meeting in
                        if meeting.id != list.first?.id { Divider() }
                        Button { sheet = .meeting(client, meeting) } label: {
                            MeetingRow(meeting: meeting)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Editar…") { sheet = .meeting(client, meeting) }
                            Button("Excluir", role: .destructive) { remove(meeting) }
                        }
                    }
                }
            }
        }
    }

    private var contacts: some View {
        Card(title: "Contatos") {
            Button("Contato", systemImage: "plus") { sheet = .contact(client) }
        } content: {
            let history = client.history
            if history.isEmpty {
                Text("Nenhum contato registrado.").foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(history.enumerated()), id: \.element.id) { index, item in
                        if let contact = item.contact {
                            Button { sheet = .contact(client, contact) } label: {
                                HistoryRow(item: item, isLatest: index == 0, isEditable: true)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button("Editar…") { sheet = .contact(client, contact) }
                                Button("Excluir", role: .destructive) { remove(contact) }
                            }
                        } else {
                            HistoryRow(item: item, isLatest: index == 0, isEditable: false)
                        }
                    }
                }
            }
        }
    }

    private var gifts: some View {
        Card(title: "Presentes") {
            Button("Presente", systemImage: "plus") { sheet = .gift(client) }
        } content: {
            let list = client.sortedGifts
            if list.isEmpty {
                Text("Nenhum presente enviado.").foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(list) { gift in
                        Button { sheet = .gift(client, gift) } label: {
                            GiftRow(gift: gift)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Editar…") { sheet = .gift(client, gift) }
                            Button("Excluir", role: .destructive) { remove(gift) }
                        }
                    }
                }
            }
        }
    }

    // MARK: Actions

    private func remove(_ model: some PersistentModel) {
        context.delete(model)
        try? context.save()
    }

    private func delete() {
        let target = client
        if !target.isProspect { ClientNumbering.register(target.number) }
        dismiss()
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            context.delete(target)
            try? context.save()
        }
    }
}

// MARK: - Client data

private struct ClientDataSection: View {
    let client: Client
    @State private var isExpanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            VStack(alignment: .leading, spacing: 14) {
                Grid(alignment: .leading, horizontalSpacing: 28, verticalSpacing: 12) {
                    GridRow {
                        field("Telefone", client.phone)
                        field("E-mail", client.email)
                        field("CEP", client.postalCode)
                    }
                    GridRow {
                        field("Endereço", client.addressLine)
                        field("Cidade", client.city)
                        field("UF", client.stateCode)
                    }
                    GridRow {
                        field("Aniversário", client.birthdayText)
                        field("Gênero", client.genderDescription)
                        field("Encontros feitos", "\(client.meetingCount)")
                    }
                    GridRow {
                        if client.isProspect {
                            field("Paquerinha desde", Dates.short(client.createdAt))
                        } else {
                            field("Cliente desde", Dates.short(client.convertedAt ?? client.createdAt))
                        }
                        field("De onde veio", client.originDescription, id: "client.originValue")
                        if !client.isProspect, !client.cameByReferral, let responsible = client.responsibleClient {
                            field("Era paquerinha de", responsible.reference)
                        }
                    }
                }
                if client.kind == .couple {
                    ForEach(client.sortedPeople) { person in
                        Divider()
                        Text(person.name.isEmpty ? "Pessoa \(person.position + 1)" : person.name).font(.subheadline.bold())
                        Grid(alignment: .leading, horizontalSpacing: 28, verticalSpacing: 12) {
                            GridRow {
                                field("Gênero", person.gender.title)
                                field("Aniversário", person.birthday.map(Dates.dayMonth) ?? "")
                                field("Telefone", person.phone)
                                field("E-mail", person.email)
                            }
                        }
                    }
                }
                if !client.notes.trimmed.isEmpty {
                    Divider()
                    field("Observações", client.notes)
                }
                Text("ID \(client.id.uuidString)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.tertiary)
                    .textSelection(.enabled)
            }
            .padding(.top, 10)
        } label: {
            Button {
                withAnimation { isExpanded.toggle() }
            } label: {
                Text("Dados do cliente")
                    .font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("client.dataToggle")
        }
        .padding(16)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.cardBorder))
    }

    @ViewBuilder
    private func field(_ title: String, _ value: String, id: String? = nil) -> some View {
        let content = VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value.trimmed.isEmpty ? "—" : value).textSelection(.enabled)
        }
        if let id {
            // Title and value read as one element, which tests find by `id`.
            content.accessibilityElement(children: .combine).accessibilityIdentifier(id)
        } else {
            content
        }
    }
}

// MARK: - Spreadsheet

/// Optional spreadsheet: a link from anywhere or an attached file.
private struct SpreadsheetCard: View {
    @Bindable var client: Client

    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL

    @State private var isEditingLink = false
    @State private var linkText = ""
    @State private var isAttaching = false
    @State private var errorMessage: String?

    var body: some View {
        Card(title: "Planilha") {
            if client.hasSpreadsheet {
                Button("Abrir planilha", action: openSpreadsheet)
                    .buttonStyle(.borderedProminent)
            }
        } content: {
            if client.hasSpreadsheet {
                linked
            } else {
                empty
            }
        }
        .fileImporter(isPresented: $isAttaching, allowedContentTypes: SpreadsheetTypes.all, onCompletion: attach)
        .alert("Link da planilha", isPresented: $isEditingLink) {
            TextField("Cole o link", text: $linkText)
            Button("Salvar", action: saveLink)
            Button("Cancelar", role: .cancel) { linkText = "" }
        } message: {
            Text("Google Sheets, OneDrive, Dropbox ou qualquer outro endereço.")
        }
        .alert("Não deu certo", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var linked: some View {
        HStack(spacing: 12) {
            Image(systemName: "tablecells.fill")
                .font(.title)
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(client.spreadsheetDisplayName).fontWeight(.semibold)
                Text(client.spreadsheetURL.isEmpty ? "Arquivo anexado" : client.spreadsheetURL)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            Menu("Opções da planilha", systemImage: "ellipsis.circle") {
                Button("Trocar link…") {
                    linkText = client.spreadsheetURL
                    isEditingLink = true
                }
                Button("Anexar arquivo…") { isAttaching = true }
                Divider()
                Button("Desvincular planilha", role: .destructive, action: unlink)
            }
            .labelStyle(.iconOnly)
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Nenhuma planilha vinculada. É opcional: adicione um link de qualquer lugar ou anexe o arquivo.")
                .foregroundStyle(.secondary)
            HStack {
                Button("Adicionar link…", systemImage: "link.badge.plus") {
                    linkText = ""
                    isEditingLink = true
                }
                Button("Anexar arquivo…", systemImage: "paperclip") { isAttaching = true }
            }
        }
    }

    private func saveLink() {
        guard !linkText.trimmed.isEmpty else { return }
        guard SpreadsheetLink.url(linkText) != nil else {
            errorMessage = "Esse link não parece válido. Copie o endereço da barra do navegador."
            return
        }
        client.spreadsheetURL = SpreadsheetLink.normalized(linkText)
        linkText = ""
        try? context.save()
    }

    private func unlink() {
        client.spreadsheetURL = ""
        client.spreadsheetName = ""
        client.spreadsheetFile = nil
        client.spreadsheetFileName = ""
        try? context.save()
    }

    private func openSpreadsheet() {
        if !client.spreadsheetURL.trimmed.isEmpty {
            if let url = SpreadsheetLink.url(client.spreadsheetURL) {
                openURL(url)
            } else {
                errorMessage = "O link salvo não é válido. Use Trocar link."
            }
            return
        }
        guard let data = client.spreadsheetFile else { return }
        let name = client.spreadsheetFileName.isEmpty ? "planilha-\(client.number).xlsx" : client.spreadsheetFileName
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            NSWorkspace.shared.open(url)
        } catch {
            errorMessage = "Não consegui abrir o arquivo: \(error.localizedDescription)"
        }
    }

    private func attach(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let hasAccess = url.startAccessingSecurityScopedResource()
            defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
            do {
                client.spreadsheetFile = try Data(contentsOf: url)
                client.spreadsheetFileName = url.lastPathComponent
                try? context.save()
            } catch {
                errorMessage = "Não consegui ler o arquivo: \(error.localizedDescription)"
            }
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Rows

private struct MeetingRow: View {
    let meeting: Meeting

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Encontro \(meeting.number)").fontWeight(.semibold)
                    if meeting.isDraft { Tag(text: "Rascunho", color: .emphasis) }
                    if !meeting.spreadsheetURL.isEmpty {
                        Image(systemName: "tablecells")
                            .foregroundStyle(.secondary)
                            .help("Tem link de planilha")
                    }
                    Spacer()
                    Text(Dates.short(meeting.date)).foregroundStyle(.secondary)
                }
                Text(meeting.notes.trimmed.isEmpty ? "Sem anotações" : meeting.notes)
                    .lineLimit(4)
                    .foregroundStyle(meeting.notes.trimmed.isEmpty ? Color.secondary : Color.primary)
                    .multilineTextAlignment(.leading)
            }
            DisclosureIndicator()
                .padding(.top, 3)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

private struct HistoryRow: View {
    let item: HistoryItem
    let isLatest: Bool
    let isEditable: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(isLatest ? Color.emphasis : Color.cardBorder)
                .frame(width: 10, height: 10)
                .padding(.top, 5)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Image(systemName: item.channel.systemImage).foregroundStyle(.secondary)
                    Text(item.channel.title)
                    Spacer()
                    Text(Dates.short(item.date)).foregroundStyle(.secondary)
                }
                .fontWeight(isLatest ? .semibold : .regular)
                if !item.summary.isEmpty {
                    Text(item.summary).font(.callout).foregroundStyle(.secondary)
                }
                if isLatest {
                    Text("Último contato, \(Dates.relativePast(item.date))")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.emphasis)
                }
            }
            if isEditable {
                DisclosureIndicator().padding(.top, 3)
            }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}

private struct GiftRow: View {
    let gift: Gift

    private var details: String {
        [Dates.short(gift.date), gift.occasion, gift.value.map { $0.formatted(.currency(code: "BRL")) } ?? ""]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            SectionIcon(kind: .gifts, size: 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(gift.title).fontWeight(.medium)
                Text(details).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            DisclosureIndicator().padding(.top, 3)
        }
        .contentShape(Rectangle())
    }
}

// MARK: - Contact reminder

/// "Próximo contato: 12/01, em 5 dias" under the header; highlighted when it is time to talk.
private struct ContactReminderBar: View {
    let client: Client
    let present: (ClientSheet) -> Void

    @AppStorage(ReminderSettings.Keys.clientIntervalDays)
    private var clientIntervalDays = ReminderSettings.defaultClientIntervalDays
    @AppStorage(ReminderSettings.Keys.prospectIntervalDays)
    private var prospectIntervalDays = ReminderSettings.defaultProspectIntervalDays

    var body: some View {
        let settings = ReminderSettings(clientIntervalDays: clientIntervalDays, prospectIntervalDays: prospectIntervalDays)
        if client.remindersEnabled, !client.isArchived {
            let days = client.daysUntilContactDue(settings)
            let isDue = days <= 0
            HStack(spacing: 8) {
                Image(systemName: isDue ? "bell.badge.fill" : "bell")
                    .foregroundStyle(isDue ? Color.emphasis : Color.secondary)
                Text(isDue ? "Hora de falar" : "Próximo contato")
                    .fontWeight(.semibold)
                Text("\(Dates.short(client.nextContactDue(settings))) · \(ContactDueText.describe(daysUntil: days)) · a cada \(ReminderInterval.title(client.contactInterval(settings)))")
                    .foregroundStyle(.secondary)
                if isDue {
                    Button("Registrar contato") { present(.contact(client)) }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                }
            }
            .font(.callout)
            .foregroundStyle(isDue ? Color.emphasis : Color.primary)
        }
    }
}
