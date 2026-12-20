import AppKit
import SwiftUI

/// Light (white) or dark (brand blue) look. "Sistema" follows the Mac.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark

    static let storageKey = "appearance"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "Igual ao Mac"
        case .light: "Claro"
        case .dark: "Escuro"
        }
    }

    /// The choice Marina made last time. It stays the default until she picks another.
    static func stored(in defaults: UserDefaults = AppDefaults.store) -> AppAppearance {
        defaults.string(forKey: storageKey).flatMap(AppAppearance.init(rawValue:)) ?? .system
    }

    /// Applies the look to every window of the app, Settings included.
    @MainActor
    func apply() {
        NSApplication.shared.appearance = switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    /// The opposite of what is on screen right now.
    @MainActor
    static var toggled: AppAppearance {
        NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .light : .dark
    }
}

/// Toolbar button that swaps light and dark mode. It shows where the click leads:
/// the moon in light mode, the sun in dark mode. On every change, whether from this
/// button, the menu (⇧⌘L) or Settings, the symbol turns half a circle while the
/// moon gives way to the sun with a small bounce. With "Reduzir movimento" on,
/// it only cross-fades.
struct AppearanceToggleButton: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system

    /// Drives the symbol, so its change can run inside an animation.
    @State private var showsSun = false
    @State private var turns = 0.0
    @State private var isReady = false

    var body: some View {
        Button {
            appearance = AppAppearance.toggled
        } label: {
            Label(showsSun ? "Usar modo claro" : "Usar modo escuro", systemImage: showsSun ? "sun.max" : "moon")
                .contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace.downUp))
                .symbolEffect(.bounce, options: .speed(1.4), value: reduceMotion ? 0 : turns)
                .rotationEffect(.degrees(turns * 180))
        }
        .help(showsSun ? "Usar modo claro (⇧⌘L)" : "Usar modo escuro (⇧⌘L)")
        .accessibilityIdentifier("appearanceToggle")
        .accessibilityValue(showsSun ? "escuro" : "claro")
        .onAppear {
            showsSun = colorScheme == .dark
            isReady = true
        }
        .onChange(of: colorScheme) { _, scheme in
            let isDark = scheme == .dark
            guard isReady, isDark != showsSun else { return }
            if reduceMotion {
                withAnimation(.easeInOut(duration: 0.2)) { showsSun = isDark }
            } else {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.62)) {
                    showsSun = isDark
                    turns += 1
                }
            }
        }
    }
}

extension View {
    /// Keeps `NSApp.appearance` in step with the stored choice.
    func appliesAppAppearance(_ appearance: AppAppearance) -> some View {
        onChange(of: appearance, initial: true) { _, value in value.apply() }
    }
}

#Preview {
    AppearanceToggleButton()
        .padding()
}
