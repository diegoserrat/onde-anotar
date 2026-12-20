import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Settings (⌘,): numbering, backup and CSV import/export.
struct SettingsView: View {
    private enum ImportMode { case backup, csv }

    @Environment(\.modelContext) private var context
    @AppStorage(ClientNumbering.storageKey) private var highestIssued = 0
    @Query private var clients: [Client]
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @AppStorage(ReminderSettings.Keys.clientIntervalDays)
    private var clientIntervalDays = ReminderSettings.defaultClientIntervalDays
    @AppStorage(ReminderSettings.Keys.prospectIntervalDays)
    private var prospectIntervalDays = ReminderSettings.defaultProspectIntervalDays

    @State private var exportedFile: ExportedFile?
    @State private var exportedType: UTType = .json
    @State private var exportedName = ""
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var importMode: ImportMode = .backup
    @State private var message: String?

    var body: some View {
        Form {
            Section {
                Picker("Aparência", selection: $appearance) {
                    ForEach(AppAppearance.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            } footer: {
                Text("O botão de lua e sol na barra (⇧⌘L) troca na hora. \u{201C}Igual ao Mac\u{201D} volta a seguir o sistema.")
                    .foregroundStyle(.secondary)
            }

            Section("Numeração de clientes") {
                LabeledContent("Próximo número", value: String(ClientNumbering.next(in: context, highestIssued: highestIssued)))
                Text("O número é a ordem de chegada do cliente. Nunca se repete e não é reaproveitado, mesmo se um cliente for excluído. Paquerinhas só recebem número quando viram clientes. Cada cadastro também tem um ID interno, que aparece nos dados.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Section {
                intervalPicker("Clientes: falar a cada", selection: $clientIntervalDays)
                intervalPicker("Paquerinhas: falar a cada", selection: $prospectIntervalDays)
            } header: {
                Text("Lembretes de contato")
            } footer: {
                Text("Passado o prazo desde o último contato, o cliente entra no filtro \u{201C}Hora de falar\u{201D} e a paquerinha aparece no aviso da tela Paquerinhas. Cada um pode ter o seu prazo no cadastro. O app não manda notificações.")
                    .foregroundStyle(.secondary)
            }

            Section("Backup") {
                Text("Os dados ficam só neste Mac. Exporte um backup com frequência e guarde numa pasta segura, como o Dropbox.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Exportar backup…", action: exportBackup)
                    Button("Restaurar backup…") {
                        importMode = .backup
                        isImporting = true
                    }
                }
                LabeledContent("Cópias automáticas") {
                    Button("Mostrar no Finder") {
                        try? FileManager.default.createDirectory(at: StoreBackups.folder, withIntermediateDirectories: true)
                        NSWorkspace.shared.open(StoreBackups.folder)
                    }
                }
                Text("Antes de cada versão nova abrir os dados, o app guarda uma cópia deles. As \(StoreBackups.keep) cópias mais recentes ficam guardadas.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Planilhas (CSV)") {
                Text("Para trazer os clientes que já existem, salve a planilha como CSV com as colunas: \(CSVService.acceptedColumns). Só a coluna nome é obrigatória.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Importar clientes de CSV…") {
                        importMode = .csv
                        isImporting = true
                    }
                    Button("Exportar lista de clientes…", action: exportCSV)
                }
            }

            Section("Endereço pelo CEP") {
                Text("Ao digitar um CEP no cadastro, o app consulta o serviço gratuito ViaCEP. Só os números do CEP saem do Mac.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            #if DEBUG
            Section("Desenvolvimento") {
                Button("Inserir clientes de exemplo") { SampleData.insert(into: context) }
            }
            #endif
        }
        .formStyle(.grouped)
        .frame(width: 540, height: 840)
        .appliesAppAppearance(appearance)
        .fileExporter(isPresented: $isExporting, document: exportedFile, contentType: exportedType, defaultFilename: exportedName) { result in
            if case .failure(let error) = result { message = error.localizedDescription }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: importMode == .csv ? [.commaSeparatedText, .plainText] : [.json]) { result in
            importFile(result)
        }
        .alert("Onde Anotar", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") {}
        } message: {
            Text(message ?? "")
        }
    }

    private func intervalPicker(_ title: String, selection: Binding<Int>) -> some View {
        Picker(title, selection: selection) {
            ForEach(ReminderInterval.options, id: \.self) { Text(ReminderInterval.title($0)).tag($0) }
        }
    }

    private var today: String {
        Date.now.formatted(.iso8601.year().month().day())
    }

    private func exportBackup() {
        do {
            exportedFile = ExportedFile(data: try BackupService.export(clients, highestIssued: highestIssued))
            exportedType = .json
            exportedName = "Onde Anotar backup \(today).json"
            isExporting = true
        } catch {
            message = "Não consegui gerar o backup: \(error.localizedDescription)"
        }
    }

    private func exportCSV() {
        exportedFile = ExportedFile(data: CSVService.exportClients(clients))
        exportedType = .commaSeparatedText
        exportedName = "Clientes \(today).csv"
        isExporting = true
    }

    private func importFile(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else {
            if case .failure(let error) = result { message = error.localizedDescription }
            return
        }
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            switch importMode {
            case .backup:
                let restored = try BackupService.restore(data, into: context)
                highestIssued = max(highestIssued, restored.highestNumber)
                message = restored.message
            case .csv:
                let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? ""
                message = CSVService.importClients(text, into: context, highestIssued: highestIssued).message
            }
        } catch {
            message = "Não consegui ler o arquivo: \(error.localizedDescription)"
        }
    }
}
