import Foundation

/// Um item do histórico de contatos: um contato registrado ou um encontro.
struct ItemHistorico: Identifiable {
    let id: UUID
    let data: Date
    let meio: MeioContato
    let resumo: String
    /// O contato de origem; `nil` quando o item é um encontro.
    let contato: Contato?
}

struct AniversarioPessoa: Identifiable {
    let id: UUID
    let nome: String
    let data: Date
    var dias: Int { Datas.diasAteAniversario(data) }
}

extension Cliente {
    var tipo: TipoCliente {
        get { TipoCliente(rawValue: tipoRaw) ?? .individual }
        set { tipoRaw = newValue.rawValue }
    }

    var genero: Genero {
        get { Genero(rawValue: generoRaw) ?? .naoInformado }
        set { generoRaw = newValue.rawValue }
    }

    var tipoTitulo: String { tipo.titulo }

    var pessoasOrdenadas: [Pessoa] {
        (pessoas ?? []).sorted { $0.ordem < $1.ordem }
    }

    /// Encontros do mais recente para o mais antigo.
    var encontrosOrdenados: [Encontro] {
        (encontros ?? []).sorted { ($0.data, $0.numero) > ($1.data, $1.numero) }
    }

    /// Encontros feitos (rascunhos não contam). Sempre calculado, nunca digitado.
    var totalEncontros: Int {
        (encontros ?? []).filter { !$0.rascunho }.count
    }

    var proximoNumeroEncontro: Int {
        ((encontros ?? []).map(\.numero).max() ?? 0) + 1
    }

    var temPlanilha: Bool {
        !planilhaURL.aparado.isEmpty || planilhaArquivo != nil
    }

    /// Texto que identifica a planilha do cliente para registrar em um encontro.
    var referenciaPlanilha: String {
        if !planilhaURL.aparado.isEmpty { return planilhaURL.aparado }
        if planilhaArquivo != nil { return "Arquivo: \(planilhaArquivoNome)" }
        return ""
    }

    var nomePlanilha: String {
        if !planilhaNome.aparado.isEmpty { return planilhaNome }
        if planilhaURL.aparado.isEmpty, planilhaArquivo != nil { return planilhaArquivoNome }
        return "Planilha de \(nome)"
    }

    /// Contatos registrados e encontros feitos, do mais recente para o mais antigo.
    var historico: [ItemHistorico] {
        let c = (contatos ?? []).map {
            ItemHistorico(id: $0.id, data: $0.data, meio: $0.meio, resumo: $0.resumo, contato: $0)
        }
        let e = (encontros ?? []).filter { !$0.rascunho }.map {
            ItemHistorico(id: $0.id, data: $0.data, meio: .encontro, resumo: "Encontro \($0.numero)", contato: nil)
        }
        return (c + e).sorted { $0.data > $1.data }
    }

    var ultimoContato: ItemHistorico? { historico.first }

    /// Para ordenar a lista; clientes sem contato vão para o fim.
    var ultimoContatoData: Date { ultimoContato?.data ?? .distantPast }

    /// Aniversários do cliente. Num casal, um por pessoa.
    var aniversarios: [AniversarioPessoa] {
        if tipo == .casal {
            return pessoasOrdenadas.compactMap { p in
                p.aniversario.map { AniversarioPessoa(id: p.id, nome: p.nome, data: $0) }
            }
        }
        return aniversario.map { [AniversarioPessoa(id: id, nome: nome, data: $0)] } ?? []
    }

    /// Dias até o próximo aniversário (Int.max quando não há data).
    var diasAteAniversario: Int {
        aniversarios.map(\.dias).min() ?? Int.max
    }

    var aniversarioTexto: String {
        aniversarios.map { Datas.diaMes($0.data) }.joined(separator: " e ")
    }

    var generoDescricao: String {
        if tipo == .casal {
            let g = pessoasOrdenadas.map(\.genero.titulo)
            return g.isEmpty ? "Não informado" : g.joined(separator: " e ")
        }
        return genero.titulo
    }

    var presentesOrdenados: [Presente] {
        (presentes ?? []).sorted { $0.data > $1.data }
    }

    func corresponde(busca: String) -> Bool {
        let termo = busca.aparado.paraBusca
        guard !termo.isEmpty else { return true }
        let campos = [nome, email, cidade, uf, String(numero)] + pessoasOrdenadas.map(\.nome)
        if campos.contains(where: { $0.paraBusca.contains(termo) }) { return true }
        let digitos = termo.filter(\.isNumber)
        return !digitos.isEmpty && telefone.filter(\.isNumber).contains(digitos)
    }
}

extension String {
    var aparado: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var paraBusca: String { folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Datas.locale) }
}
