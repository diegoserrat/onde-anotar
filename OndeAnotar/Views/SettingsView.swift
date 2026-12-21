import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Ajustes: a page of the main window, opened from the bottom of the sidebar or with ⌘,.
/// Alerts, appearance, iCloud and backup.
struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @AppStorage(ClientNumbering.storageKey) private var highestIssued = 0
    @Query private var clients: [Client]
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @AppStorage(ReminderSettings.Keys.clientIntervalDays)
    private var clientIntervalDays = ReminderSettings.defaultClientIntervalDays
    @AppStorage(ReminderSettings.Keys.prospectIntervalDays)
    private var prospectIntervalDays = ReminderSettings.defaultProspectIntervalDays
    @AppStorage(ReminderSettings.Keys.birthdayAlertsEnabled) private var birthdayAlertsEnabled = true
    @AppStorage(ReminderSettings.Keys.birthdayLeadDays)
    private var birthdayLeadDays = ReminderSettings.defaultBirthdayLeadDays

    @State private var exportedFile: ExportedFile?
    @State private var exportedType: UTType = .json
    @State private var exportedName = ""
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var message: String?
    @AppStorage(CloudSync.Keys.enabled) private var cloudEnabled = false
    @State private var isShowingCloudInfo = false

    private var cloudStatus: CloudSync.Status {
        CloudSync.status(enabled: cloudEnabled, openedWithCloud: CloudSync.openedWithCloud,
                         buildSupportsCloud: CloudSync.buildSupportsCloud,
                         hasAccount: CloudSync.hasAccount, openingError: CloudSync.openingError)
    }

    var body: some View {
        Form {
            Section {
                intervalPicker("Paquerinhas: falar a cada", selection: $prospectIntervalDays)
                    .accessibilityIdentifier("settings.prospectInterval")
                intervalPicker("Clientes: falar a cada", selection: $clientIntervalDays)
                Toggle("Avisar aniversários", isOn: $birthdayAlertsEnabled)
                    .accessibilityIdentifier("settings.birthdayAlerts")
                if birthdayAlertsEnabled {
                    Picker("Aniversário: avisar", selection: $birthdayLeadDays) {
                        ForEach(BirthdayLead.options, id: \.self) { Text(BirthdayLead.title($0)).tag($0) }
                    }
                    .accessibilityIdentifier("settings.birthdayLead")
                }
                Button("Voltar aos padrões") {
                    prospectIntervalDays = ReminderSettings.defaultProspectIntervalDays
                    clientIntervalDays = ReminderSettings.defaultClientIntervalDays
                    birthdayAlertsEnabled = true
                    birthdayLeadDays = ReminderSettings.defaultBirthdayLeadDays
                }
                .buttonStyle(.link)
            } header: {
                Label("Alertas", systemImage: "bell")
            } footer: {
                Text("Padrões: paquerinhas a cada 1 mês, clientes a cada 1 mês e aniversário 1 semana antes. Passado o prazo desde o último contato, a paquerinha aparece no aviso da tela Paquerinhas e o cliente no filtro \u{201C}Hora de falar\u{201D}; cada um pode ter o seu prazo no cadastro. Os aniversários chegando aparecem no topo da tela Aniversários e no número ao lado dela. O app não manda notificações.")
                    .foregroundStyle(.secondary)
            }

            Section {
                Picker("Tema", selection: $appearance) {
                    ForEach(AppAppearance.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Aparência")
            } footer: {
                Text("O botão de lua e sol na barra (⇧⌘L) troca na hora. \u{201C}Igual ao Mac\u{201D} volta a seguir o sistema.")
                    .foregroundStyle(.secondary)
            }

            Section {
                LabeledContent {
                    Toggle("Guardar no iCloud", isOn: $cloudEnabled)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .accessibilityIdentifier("settings.icloud")
                } label: {
                    HStack(spacing: 6) {
                        Text("Guardar no iCloud")
                        Button {
                            isShowingCloudInfo.toggle()
                        } label: {
                            Image(systemName: "info.circle")
                        }
                        .buttonStyle(.borderless)
                        .help("Vantagens e onde os dados ficam")
                        .accessibilityLabel("Sobre o iCloud")
                        .accessibilityIdentifier("settings.icloudInfo")
                        .popover(isPresented: $isShowingCloudInfo, arrowEdge: .bottom) {
                            CloudInfoView()
                        }
                    }
                }
                if case .waitingForRestart = cloudStatus {
                    LabeledContent("Vale quando o app abrir de novo") {
                        Button("Fechar o app agora") { NSApp.terminate(nil) }
                            .accessibilityIdentifier("settings.icloudQuit")
                    }
                }
            } header: {
                Text("iCloud")
            } footer: {
                Text(CloudSync.message(for: cloudStatus))
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("settings.icloudStatus")
            }

            Section {
                LabeledContent("Arquivo de backup") {
                    HStack {
                        Button("Exportar…", action: exportBackup)
                        Button("Restaurar…") { isImporting = true }
                    }
                }
            } header: {
                Text("Backup")
            } footer: {
                Text("Os dados ficam só neste Mac. Exporte um backup com frequência e guarde numa pasta segura, como o Dropbox.")
                    .foregroundStyle(.secondary)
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
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
        .navigationTitle("Ajustes")
        .navigationSubtitle("Alertas, aparência e dados")
        .accessibilityIdentifier("settings.page")
        .fileExporter(isPresented: $isExporting, document: exportedFile, contentType: exportedType, defaultFilename: exportedName) { result in
            if case .failure(let error) = result { message = error.localizedDescription }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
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

    private func importFile(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else {
            if case .failure(let error) = result { message = error.localizedDescription }
            return
        }
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let restored = try BackupService.restore(data, into: context)
            highestIssued = max(highestIssued, restored.highestNumber)
            message = restored.message
        } catch {
            message = "Não consegui ler o arquivo: \(error.localizedDescription)"
        }
    }
}

/// The "i" next to "Guardar no iCloud": what turning it on gives and where the data stays.
struct CloudInfoView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Guardar no iCloud", systemImage: "icloud")
                .font(.headline)
                .foregroundStyle(Color.brand)
            group("Vantagens", [
                ("Uma cópia fora deste Mac.", "Se ele quebrar, for trocado ou roubado, tudo volta ao entrar com a mesma conta Apple."),
                ("Continuidade entre aparelhos.", "Os mesmos clientes nos outros Macs e, quando houver a versão para iPad, no iPad também."),
                ("Sem esforço.", "Cada mudança vai sozinha, sem exportar backup."),
            ])
            group("Onde os dados ficam", [
                ("No iCloud da sua conta Apple,", "numa área privada do app. Só você acessa; nem quem fez o app vê."),
                ("Criptografados", "no caminho e guardados na Apple."),
                ("E continuam neste Mac.", "O app funciona sem internet e envia quando a conexão volta."),
                ("Ocupa pouco espaço:", "são textos; só planilhas anexadas pesam mais."),
            ])
            Divider()
            Text("Ao desligar, nada some deste Mac.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(width: 380, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("settings.icloudInfoPanel")
    }

    private func group(_ title: String, _ items: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.caption.weight(.bold))
                .tracking(0.6)
                .foregroundStyle(Color.emphasis)
            ForEach(items, id: \.0) { item in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("•")
                    (Text(item.0).bold() + Text(" ") + Text(item.1).foregroundStyle(.secondary))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.callout)
            }
        }
    }
}
