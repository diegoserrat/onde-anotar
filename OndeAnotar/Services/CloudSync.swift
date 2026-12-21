import Foundation
import Security
import SwiftData

/// iCloud (CloudKit) copy of the store. Off by default; Marina turns it on in Ajustes.
///
/// - The store is the same file either way: turning iCloud on uploads what is already on the
///   Mac, turning it off keeps everything on the Mac.
/// - The choice applies when the app opens, so the store is never swapped while in use.
/// - Before the store is first opened with iCloud, it is copied to "Cópias automáticas".
/// - Only builds signed with the iCloud entitlements use it. They are kept in
///   `OndeAnotar-iCloud.entitlements` until the iCloud setup is done (README): then the
///   Release configuration points at that file. Debug builds, tests and CI stay local.
/// - With iCloud on, model changes must be additive: new attributes with a default value or
///   optional, never renamed or removed. The CloudKit schema goes to Production in the
///   CloudKit Console before a build that changes it ships.
enum CloudSync {
    static let containerID = "iCloud.com.diego-serrat.ondeanotar"

    enum Keys {
        /// Marina's choice in Ajustes.
        static let enabled = "cloud.enabled"
        /// Whether the store was ever opened with iCloud (for the copy made before the first time).
        static let everOpenedWithCloud = "cloud.everOpenedWithCloud"
    }

    /// How the store was opened in this run of the app.
    nonisolated(unsafe) static var openedWithCloud = false
    /// Set when iCloud was chosen but the store had to open without it.
    nonisolated(unsafe) static var openingError: String?

    /// Whether this build was signed with iCloud (Release builds only).
    static let buildSupportsCloud: Bool = {
        guard let task = SecTaskCreateFromSelf(nil),
              let value = SecTaskCopyValueForEntitlement(task, "com.apple.developer.icloud-services" as CFString, nil)
        else { return false }
        return (value as? [String])?.contains("CloudKit") == true
    }()

    /// Whether the Mac is signed in to iCloud (only answers in builds with iCloud).
    static var hasAccount: Bool { FileManager.default.ubiquityIdentityToken != nil }

    static func shouldUseCloud(enabled: Bool, buildSupportsCloud: Bool, isDemo: Bool) -> Bool {
        enabled && buildSupportsCloud && !isDemo
    }

    static func database(useCloud: Bool) -> ModelConfiguration.CloudKitDatabase {
        useCloud ? .private(containerID) : .none
    }

    /// What Ajustes says under the switch.
    enum Status: Equatable {
        case off
        case on
        case onWithoutAccount
        /// The switch changed; it applies when the app opens again.
        case waitingForRestart(turningOn: Bool)
        /// A build without iCloud (Debug, tests, and the builds before the iCloud setup).
        case notInThisBuild
        /// iCloud was chosen but the store opened without it.
        case failed(String)
    }

    static func status(enabled: Bool, openedWithCloud: Bool, buildSupportsCloud: Bool,
                       hasAccount: Bool, openingError: String?) -> Status {
        if !buildSupportsCloud { return .notInThisBuild }
        if enabled, !openedWithCloud, let openingError { return .failed(openingError) }
        if enabled != openedWithCloud { return .waitingForRestart(turningOn: enabled) }
        guard enabled else { return .off }
        return hasAccount ? .on : .onWithoutAccount
    }

    static func message(for status: Status) -> String {
        switch status {
        case .off:
            "Desligado: os dados ficam só neste Mac."
        case .on:
            "Ligado: os dados vão para o iCloud da sua conta Apple e continuam neste Mac."
        case .onWithoutAccount:
            "Ligado, mas este Mac não está com o iCloud. Entre na sua conta Apple em Ajustes do Sistema para começar a guardar."
        case .waitingForRestart(true):
            "O iCloud liga na próxima vez que o app abrir. Antes, o app guarda uma cópia dos dados."
        case .waitingForRestart(false):
            "O iCloud desliga na próxima vez que o app abrir. Nada some deste Mac."
        case .notInThisBuild:
            "O iCloud chega numa próxima versão do app. Por enquanto, os dados ficam só neste Mac."
        case .failed(let error):
            "Não deu para abrir com o iCloud, então os dados abriram só deste Mac. O app tenta de novo na próxima vez. (\(error))"
        }
    }
}
