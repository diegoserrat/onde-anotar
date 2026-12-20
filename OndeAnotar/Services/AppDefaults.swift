import Foundation

/// The preferences store used by the whole app (`@AppStorage` included, through
/// `.defaultAppStorage`). Normally `UserDefaults.standard`.
///
/// End-to-end tests launch the app with `-uitest`: it then uses a separate store,
/// so a test run never changes Marina's appearance, intervals or numbering.
/// `-uitest-reset` empties that store first, giving every test a clean start.
enum AppDefaults {
    static let uiTestSuite = "com.diego-serrat.ondeanotar.uitests"

    /// `UserDefaults` is documented as thread-safe; it just isn't marked `Sendable` yet.
    nonisolated(unsafe) static let store: UserDefaults = {
        #if DEBUG
        let arguments = CommandLine.arguments
        if arguments.contains("-uitest"), let isolated = UserDefaults(suiteName: uiTestSuite) {
            if arguments.contains("-uitest-reset") {
                isolated.removePersistentDomain(forName: uiTestSuite)
            }
            return isolated
        }
        #endif
        return .standard
    }()
}
