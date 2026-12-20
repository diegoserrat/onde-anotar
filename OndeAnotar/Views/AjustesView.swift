import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Ajustes (⌘,): numeração, backup e importação/exportação em CSV.
struct AjustesView: View {
    private enum Importacao { case backup, csv }

    @Environment(\.modelContext) private var ctx
    @AppStorage(Numeracao.chave) private var maiorEmitido = 0
    @Query private var clientes: [Cliente]

    @State private var arquivo: ArquivoExportado?
    @State private var tipoExportado: UTType = .json
    @State private var nomeExportado = ""
    @State private var exportando = false
    @State private var importando = false
    @State private var modoImportacao: Importacao = .backup
    @State private var mensagem: String?

    var body: some View {
        Form {
            Section("Numeração de clientes") {
                LabeledContent("Próximo número", value: String(Numeracao.proximo(em: ctx, maiorEmitido: maiorEmitido)))
                Text("O número é a ordem de chegada do cliente. Nunca se repete e não é reaproveitado, mesmo se um cliente for excluído. Cada cliente também tem um ID interno, que aparece nos dados do cliente.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Section("Backup") {
                Text("Os dados ficam só neste Mac. Exporte um backup com frequência e guarde numa pasta segura, como o Dropbox.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Exportar backup…", action: exportarBackup)
                    Button("Restaurar backup…") {
                        modoImportacao = .backup
                        importando = true
                    }
                }
            }

            Section("Planilhas (CSV)") {
                Text("Para trazer os clientes que já existem, salve a planilha como CSV com as colunas: \(CSV.colunasAceitas). Só a coluna nome é obrigatória.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Importar clientes de CSV…") {
                        modoImportacao = .csv
                        importando = true
                    }
                    Button("Exportar lista de clientes…", action: exportarCSV)
                }
            }

            #if DEBUG
            Section("Desenvolvimento") {
                Button("Inserir clientes de exemplo") { DadosExemplo.inserir(em: ctx) }
            }
            #endif
        }
        .formStyle(.grouped)
        .frame(width: 540, height: 600)
        .fileExporter(isPresented: $exportando, document: arquivo, contentType: tipoExportado, defaultFilename: nomeExportado) { resultado in
            if case .failure(let e) = resultado { mensagem = e.localizedDescription }
        }
        .fileImporter(isPresented: $importando, allowedContentTypes: modoImportacao == .csv ? [.commaSeparatedText, .plainText] : [.json]) { resultado in
            importar(resultado)
        }
        .alert("Onde Anotar", isPresented: Binding(get: { mensagem != nil }, set: { if !$0 { mensagem = nil } })) {
            Button("OK") {}
        } message: {
            Text(mensagem ?? "")
        }
    }

    private var hoje: String {
        Date.now.formatted(.iso8601.year().month().day())
    }

    private func exportarBackup() {
        do {
            arquivo = ArquivoExportado(dados: try Backup.exportar(clientes, maiorEmitido: maiorEmitido))
            tipoExportado = .json
            nomeExportado = "Onde Anotar backup \(hoje).json"
            exportando = true
        } catch {
            mensagem = "Não consegui gerar o backup: \(error.localizedDescription)"
        }
    }

    private func exportarCSV() {
        arquivo = ArquivoExportado(dados: CSV.exportarClientes(clientes))
        tipoExportado = .commaSeparatedText
        nomeExportado = "Clientes \(hoje).csv"
        exportando = true
    }

    private func importar(_ resultado: Result<URL, Error>) {
        guard case .success(let url) = resultado else {
            if case .failure(let e) = resultado { mensagem = e.localizedDescription }
            return
        }
        let acesso = url.startAccessingSecurityScopedResource()
        defer { if acesso { url.stopAccessingSecurityScopedResource() } }
        do {
            let dados = try Data(contentsOf: url)
            switch modoImportacao {
            case .backup:
                let r = try Backup.importar(dados, em: ctx)
                maiorEmitido = max(maiorEmitido, r.maiorNumero)
                mensagem = r.mensagem
            case .csv:
                let texto = String(data: dados, encoding: .utf8) ?? String(data: dados, encoding: .isoLatin1) ?? ""
                mensagem = CSV.importarClientes(texto, em: ctx, maiorEmitido: maiorEmitido).mensagem
            }
        } catch {
            mensagem = "Não consegui ler o arquivo: \(error.localizedDescription)"
        }
    }
}
