import SwiftUI

/// Brand colors. Light: white with the logo blue. Dark: deep blue with white.
extension Color {
    static let brand = Color("Brand")
    static let emphasis = Color("Emphasis")
    static let appBackground = Color("AppBackground")
    static let cardBackground = Color("CardBackground")
    static let cardBorder = Color("CardBorder")
    static let chipSelection = Color("ChipSelection")
    static let onChipSelection = Color("OnChipSelection")
    static let tagBackground = Color("TagBackground")
}

extension Font {
    /// The logo typeface (Bowlby One SC), for titles and client numbers.
    static func brand(_ size: CGFloat) -> Font {
        .custom("BowlbyOneSC-Regular", size: size)
    }
}

/// A rounded block with a title, a trailing accessory and content.
struct Card<Accessory: View, Content: View>: View {
    let title: String
    @ViewBuilder var accessory: Accessory
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                accessory
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.cardBorder))
    }
}

/// Small capsule label ("Casal", "Rascunho"…).
struct Tag: View {
    let text: String
    var color: Color = .brand

    var body: some View {
        Text(text)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(Color.tagBackground, in: Capsule())
            .foregroundStyle(color)
    }
}

/// Trailing chevron that tells a row can be clicked.
struct DisclosureIndicator: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.tertiary)
            .accessibilityHidden(true)
    }
}

/// Sidebar filter chip.
struct FilterChip: View {
    let title: String
    let count: Int
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                Text("\(count)").opacity(0.7)
            }
            .font(.callout.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .foregroundStyle(isSelected ? Color.onChipSelection : Color.primary)
            .background(Capsule().fill(isSelected ? Color.chipSelection : Color.clear))
            .overlay(Capsule().strokeBorder(isSelected ? Color.clear : Color.secondary.opacity(0.35), lineWidth: 1.5))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(count)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Lays chips out in rows that wrap to the available width.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            maxX = max(maxX, x - spacing)
        }
        return CGSize(width: maxX, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
