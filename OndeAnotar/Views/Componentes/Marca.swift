import SwiftUI

/// Cores da marca. Claro: branco com o azul da logo. Escuro: azul profundo com branco.
extension Color {
    static let marca = Color("Marca")
    static let destaque = Color("Destaque")
    static let fundo = Color("Fundo")
    static let cartao = Color("Cartao")
    static let linha = Color("Linha")
    static let selecao = Color("Selecao")
    static let sobreSelecao = Color("SobreSelecao")
    static let etiqueta = Color("Etiqueta")
}

extension Font {
    /// Fonte do nome na logo (Bowlby One SC), para títulos e números de cliente.
    static func marca(_ tamanho: CGFloat) -> Font {
        .custom("BowlbyOneSC-Regular", size: tamanho)
    }
}

/// Bloco com título, botão de ação à direita e conteúdo.
struct Cartao<Acessorio: View, Conteudo: View>: View {
    let titulo: String
    @ViewBuilder var acessorio: Acessorio
    @ViewBuilder var conteudo: Conteudo

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(titulo).font(.headline)
                Spacer()
                acessorio
            }
            conteudo
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cartao, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.linha))
    }
}

struct Etiqueta: View {
    let texto: String
    var cor: Color = .marca

    var body: some View {
        Text(texto)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(Color.etiqueta, in: Capsule())
            .foregroundStyle(cor)
    }
}

/// Item obrigatório de um encontro: anotações e planilha.
struct Requisito: View {
    let ok: Bool
    let texto: String

    var body: some View {
        Label(texto, systemImage: ok ? "checkmark.circle.fill" : "circle")
            .font(.caption)
            .foregroundStyle(ok ? Color.green : Color.secondary)
    }
}

/// Chip de filtro da barra lateral.
struct Chip: View {
    let titulo: String
    let contagem: Int
    let ativo: Bool
    let acao: () -> Void

    var body: some View {
        Button(action: acao) {
            HStack(spacing: 4) {
                Text(titulo)
                Text("\(contagem)").opacity(0.7)
            }
            .font(.callout.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .foregroundStyle(ativo ? Color.sobreSelecao : Color.primary)
            .background(Capsule().fill(ativo ? Color.selecao : Color.clear))
            .overlay(Capsule().strokeBorder(ativo ? Color.clear : Color.secondary.opacity(0.35), lineWidth: 1.5))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(ativo ? .isSelected : [])
    }
}

/// Distribui os chips em linhas que quebram conforme a largura.
struct FlowLayout: Layout {
    var espaco: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let largura = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, alturaLinha: CGFloat = 0, maxX: CGFloat = 0
        for s in subviews {
            let t = s.sizeThatFits(.unspecified)
            if x > 0, x + t.width > largura {
                x = 0
                y += alturaLinha + espaco
                alturaLinha = 0
            }
            x += t.width + espaco
            alturaLinha = max(alturaLinha, t.height)
            maxX = max(maxX, x - espaco)
        }
        return CGSize(width: maxX, height: y + alturaLinha)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, alturaLinha: CGFloat = 0
        for s in subviews {
            let t = s.sizeThatFits(.unspecified)
            if x > bounds.minX, x + t.width > bounds.maxX {
                x = bounds.minX
                y += alturaLinha + espaco
                alturaLinha = 0
            }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(t))
            x += t.width + espaco
            alturaLinha = max(alturaLinha, t.height)
        }
    }
}

/// Abre um formulário em folha, para um item novo (`item == nil`) ou existente.
struct Edicao<T>: Identifiable {
    let id = UUID()
    let item: T?
}
