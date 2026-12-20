import SwiftData

// MARK: - Store versions
//
// Every build that reaches Marina writes her data with one of these schemas, and every
// later build must open that data without losing anything. The rules:
//
// 1. Never rename the store (`Persistence.storeName`) or an entity/attribute without a
//    migration stage: SwiftData would open an empty store or fail to open it.
// 2. To change a model, first freeze the current one: copy the model classes as they are
//    into a new `enum SchemaV<N>` nested namespace (like `LegacyStoreV1`), then change
//    the top-level classes, add `SchemaV<N+1>` with them, and add a `MigrationStage` from
//    N to N+1 below. Prefer `.lightweight` (new optional or defaulted attributes).
// 3. Add the fixture of the build that is about to change (`scripts/make-store-fixtures.sh`)
//    and a test in `DataSafetyTests` that opens it with the new code and checks every field.
// 4. Update `DataSafetyTests.shippedSchemaHashes`, which fails on purpose when a model
//    changes so that steps 1–3 are not forgotten.

/// Schema shipped in build 2 (December 2026) and still current.
enum SchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [Client.self, Person.self, Meeting.self, Contact.self, Gift.self]
    }
}

/// The schema this build writes.
typealias CurrentSchema = SchemaV2

/// How older stores reach the current schema. Build 1's store had another name and
/// Portuguese entities, so it is imported by `LegacyStoreImporter` instead.
enum StoreMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV2.self] }
    static var stages: [MigrationStage] { [] }
}
