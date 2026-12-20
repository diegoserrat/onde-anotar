import Foundation
import SwiftData

/// Importa e exporta a lista de clientes em CSV, para trazer os clientes que já existem
/// e para abrir a lista no Excel, Numbers ou Google Sheets.
enum CSV {
    /// Colunas aceitas na importação (o nome da coluna pode ter acento e maiúsculas).
    static let colunasAceitas = "número, nome, tipo, telefone, e-mail, endereço, cidade, UF, gênero, aniversário, planilha"

    // MARK: Leitura

    /// Lê o texto em linhas e campos. Detecta ";" ou "," e respeita aspas.
    static func linhas(_ texto: String) -> [[String]] {
        var texto = texto
        if texto.hasPrefix("\u{FEFF}") { texto.removeFirst() }
        let primeira = texto.prefix { $0 != "\n" && $0 != "\r" && $0 != "\r\n" }
        let sep: Character = primeira.filter { $0 == ";" }.count >= primeira.filter { $0 == "," }.count ? ";" : ","

        var linhas: [[String]] = []
        var linha: [String] = []
        var campo = ""
        var aspas = false
        let chars = Array(texto)
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if aspas {
                if ch == "\"" {
                    if i + 1 < chars.count, chars[i + 1] == "\"" {
                        campo.append("\"")
                        i += 1
                    } else {
                        aspas = false
                    }
                } else {
                    campo.append(ch)
                }
            } else if ch == "\"" {
                aspas = true
            } else if ch == sep {
                linha.append(campo)
                campo = ""
            } else if ch == "\n" || ch == "\r" || ch == "\r\n" {
                linha.append(campo)
                campo = ""
                if !(linha.count == 1 && linha[0].aparado.isEmpty) { linhas.append(linha) }
                linha = []
            } else {
                campo.append(ch)
            }
            i += 1
        }
        if !campo.isEmpty || !linha.isEmpty {
            linha.append(campo)
            linhas.append(linha)
        }
        return linhas
    }

    private static func chave(_ cabecalho: String) -> String {
        cabecalho.paraBusca.filter { $0.isLetter || $0.isNumber }
    }

    private static let sinonimos: [String: [String]] = [
        "numero": ["numero", "n", "no", "nº", "num", "numerodocliente", "nºdocliente", "cliente"],
        "nome": ["nome", "nomedocliente", "nomecompleto"],
        "tipo": ["tipo", "tipodecliente"],
        "telefone": ["telefone", "celular", "whatsapp", "fone", "tel"],
        "email": ["email"],
        "endereco": ["endereco"],
        "cidade": ["cidade", "municipio"],
        "uf": ["uf", "estado"],
        "genero": ["genero", "sexo"],
        "aniversario": ["aniversario", "nascimento", "datadenascimento", "datadeaniversario"],
        "planilha": ["planilha", "linkdaplanilha", "googlesheets"],
    ]

    /// Aceita 14/01/1990, 14/01 e 1990-01-14. Sem ano, usa 2000 (o ano não aparece no app).
    static func data(_ texto: String) -> Date? {
        let t = texto.aparado
        guard !t.isEmpty else { return nil }
        var dia = 0, mes = 0, ano = 2000
        if t.contains("-") {
            let p = t.split(separator: "-").compactMap { Int($0) }
            guard p.count == 3 else { return nil }
            (ano, mes, dia) = (p[0], p[1], p[2])
        } else {
            let p = t.split(separator: "/").compactMap { Int($0) }
            guard p.count >= 2 else { return nil }
            (dia, mes) = (p[0], p[1])
            if p.count == 3 { ano = p[2] < 100 ? 1900 + p[2] : p[2] }
        }
        guard (1...31).contains(dia), (1...12).contains(mes) else { return nil }
        return Calendar.current.date(from: DateComponents(year: ano, month: mes, day: dia, hour: 12))
    }

    static func tipo(_ texto: String) -> TipoCliente {
        let t = texto.paraBusca
        if t.hasPrefix("casal") { return .casal }
        if t.hasPrefix("autonom") { return .autonomo }
        return .individual
    }

    static func genero(_ texto: String) -> Genero {
        let t = texto.paraBusca.aparado
        if t.hasPrefix("f") { return .feminino }
        if t.hasPrefix("m") { return .masculino }
        if t.hasPrefix("n") && t.contains("bin") { return .naoBinario }
        return .naoInformado
    }

    struct Resultado {
        var importados = 0
        var conflitos: [Int] = []
        var semNome = 0
        var erro: String?

        var mensagem: String {
            if let erro { return erro }
            var m = "\(importados) cliente(s) importado(s)."
            if !conflitos.isEmpty {
                m += " Ignorados porque o número já existe: " + conflitos.map { "nº \($0)" }.joined(separator: ", ") + "."
            }
            if semNome > 0 { m += " \(semNome) linha(s) sem nome foram ignoradas." }
            return m
        }
    }

    static func importarClientes(_ texto: String, em ctx: ModelContext, maiorEmitido: Int) -> Resultado {
        var r = Resultado()
        let todas = linhas(texto)
        guard let cab = todas.first, todas.count > 1 else {
            r.erro = "O arquivo está vazio ou só tem o cabeçalho."
            return r
        }
        var indice: [String: Int] = [:]
        for (i, c) in cab.enumerated() {
            let k = chave(c)
            if let campo = sinonimos.first(where: { $0.value.contains(k) })?.key, indice[campo] == nil {
                indice[campo] = i
            }
        }
        guard indice["nome"] != nil else {
            r.erro = "Não achei a coluna \"nome\". Colunas aceitas: \(colunasAceitas)."
            return r
        }

        var proximo = Numeracao.proximo(em: ctx, maiorEmitido: maiorEmitido)
        for linha in todas.dropFirst() {
            func v(_ campo: String) -> String {
                guard let i = indice[campo], i < linha.count else { return "" }
                return linha[i].aparado
            }
            let nome = v("nome")
            guard !nome.isEmpty else { r.semNome += 1; continue }

            let numero: Int
            if let n = Int(v("numero").filter(\.isNumber)), n > 0 {
                numero = n
            } else {
                numero = proximo
            }
            if Numeracao.emUso(numero, exceto: nil, em: ctx) {
                r.conflitos.append(numero)
                continue
            }
            proximo = max(proximo, numero + 1)

            let c = Cliente(numero: numero, nome: nome, tipo: tipo(v("tipo")))
            ctx.insert(c)
            c.telefone = v("telefone")
            c.email = v("email")
            c.endereco = v("endereco")
            c.cidade = v("cidade")
            let uf = v("uf").uppercased()
            c.uf = UF.todas.contains(uf) ? uf : ""
            c.genero = genero(v("genero"))
            c.aniversario = data(v("aniversario"))
            c.planilhaURL = Links.normalizar(v("planilha"))
            Numeracao.registrar(numero)
            r.importados += 1
        }
        try? ctx.save()
        return r
    }

    // MARK: Escrita

    private static func escapar(_ s: String) -> String {
        guard s.contains(where: { $0 == ";" || $0 == "\"" || $0.isNewline }) else { return s }
        return "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    /// Separado por ";" e com BOM, para o Excel em português abrir com acentos certos.
    static func exportarClientes(_ clientes: [Cliente]) -> Data {
        let cab = ["Número", "Nome", "Tipo", "Telefone", "E-mail", "Endereço", "Cidade", "UF", "Gênero",
                   "Aniversário", "Último contato", "Encontros", "Planilha", "Arquivado", "ID"]
        var linhas = [cab.joined(separator: ";")]
        for c in clientes.sorted(by: { $0.numero < $1.numero }) {
            let campos = [
                String(c.numero), c.nome, c.tipo.titulo, c.telefone, c.email, c.endereco, c.cidade, c.uf,
                c.generoDescricao, c.aniversarioTexto, c.ultimoContato.map { Datas.curta($0.data) } ?? "",
                String(c.totalEncontros), c.referenciaPlanilha, c.arquivado ? "sim" : "não", c.id.uuidString,
            ]
            linhas.append(campos.map(escapar).joined(separator: ";"))
        }
        return Data(("\u{FEFF}" + linhas.joined(separator: "\r\n") + "\r\n").utf8)
    }
}
