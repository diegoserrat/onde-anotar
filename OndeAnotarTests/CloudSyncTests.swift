import CoreData
import Foundation
import Testing
@testable import OndeAnotar

/// iCloud is optional, off by default, and never keeps Marina from her data.
@Suite("iCloud sync")
struct CloudSyncTests {
    @Test("iCloud is used only when chosen, in a build signed with it, outside demo mode")
    func cloudOnlyWhenChosenAndSupported() {
        #expect(CloudSync.shouldUseCloud(enabled: true, buildSupportsCloud: true, isDemo: false))
        #expect(!CloudSync.shouldUseCloud(enabled: false, buildSupportsCloud: true, isDemo: false))
        #expect(!CloudSync.shouldUseCloud(enabled: true, buildSupportsCloud: false, isDemo: false))
        #expect(!CloudSync.shouldUseCloud(enabled: true, buildSupportsCloud: true, isDemo: true))
    }

    @Test("Test and Debug builds are not signed with iCloud, so tests never touch it")
    func testBuildHasNoCloud() {
        #expect(!CloudSync.buildSupportsCloud)
        #expect(!CloudSync.openedWithCloud)
    }

    @Test("iCloud starts off")
    func offByDefault() throws {
        let defaults = try #require(UserDefaults(suiteName: "CloudSyncTests-\(UUID().uuidString)"))
        #expect(!defaults.bool(forKey: CloudSync.Keys.enabled))
    }

    @Test("What Ajustes says under the switch")
    func statusMessages() {
        func status(_ enabled: Bool, opened: Bool, supported: Bool = true, account: Bool = true,
                    error: String? = nil) -> CloudSync.Status {
            CloudSync.status(enabled: enabled, openedWithCloud: opened, buildSupportsCloud: supported,
                             hasAccount: account, openingError: error)
        }
        #expect(status(false, opened: false) == .off)
        #expect(status(true, opened: true) == .on)
        #expect(status(true, opened: true, account: false) == .onWithoutAccount)
        #expect(status(true, opened: false) == .waitingForRestart(turningOn: true))
        #expect(status(false, opened: true) == .waitingForRestart(turningOn: false))
        #expect(status(true, opened: false, supported: false) == .notInThisBuild)
        #expect(status(false, opened: false, supported: false) == .notInThisBuild)
        #expect(CloudSync.message(for: .notInThisBuild).contains("próxima versão"))
        #expect(status(true, opened: false, error: "sem rede") == .failed("sem rede"))
        #expect(CloudSync.message(for: .off).contains("só neste Mac"))
        #expect(CloudSync.message(for: .waitingForRestart(turningOn: true)).contains("cópia"))
        #expect(CloudSync.message(for: .waitingForRestart(turningOn: false)).contains("Nada some"))
    }

    @Test("Before the first time with iCloud, the store is copied")
    func copyBeforeTurningCloudOn() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "CloudSync-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = folder.appending(path: "OndeAnotarStore.store")
        try Data("db".utf8).write(to: store)
        let copies = folder.appending(path: "Copies", directoryHint: .isDirectory)

        let copy = try #require(try StoreBackups.backUp(stores: [store], label: "antes de ligar o iCloud", into: copies))
        #expect(copy.lastPathComponent.hasSuffix("antes de ligar o iCloud"))
        #expect(try Data(contentsOf: copy.appending(path: "OndeAnotarStore.store")) == Data("db".utf8))
        #expect(try StoreBackups.backUp(stores: [folder.appending(path: "missing.store")], label: "x", into: copies) == nil)
    }

    @Test("The models follow iCloud's rules: no unique attributes, optional relationships with inverses")
    func modelsFollowCloudKitRules() throws {
        let model = try #require(NSManagedObjectModel.makeManagedObjectModel(for: CurrentSchema.models))
        for entity in model.entities {
            #expect(entity.uniquenessConstraints.isEmpty, "\(entity.name ?? "?") has a unique attribute")
            for (name, relationship) in entity.relationshipsByName {
                #expect(relationship.inverseRelationship != nil, "\(entity.name ?? "?").\(name) has no inverse")
                #expect(relationship.isOptional, "\(entity.name ?? "?").\(name) is not optional")
                #expect(relationship.deleteRule != .denyDeleteRule, "\(entity.name ?? "?").\(name) denies deletion")
            }
        }
    }
}

