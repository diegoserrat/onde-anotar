# Onde Anotar

macOS app (SwiftUI + SwiftData, Swift 6, macOS 14+) that Marina, a financial planner, uses to track clients, prospects ("paquerinhas"), meetings, contacts and gifts. Talk to the user in Brazilian Portuguese. Code, identifiers, enums and comments are in English; text the user sees in the app is in Portuguese.

## Regression gate

- `scripts/regression.sh` runs every unit test (`OndeAnotarTests`) and every E2E test (`OndeAnotarUITests`). Nothing is committed, pushed or uploaded to TestFlight unless it passes. The `.githooks/` hooks and `scripts/release.sh` enforce this; never bypass them with `--no-verify` or by skipping or weakening tests.
- Every new feature or bug fix adds at least one regression test: a unit test for logic, an E2E test for anything done on screen. See `.claude/agents/e2e-regression-tester.md` for how the E2E tests work.
- Commit or push only when the user asks.

## Marina's data survives every update

The user's rule: no new version may lose any data. Data lives in the SwiftData store `OndeAnotarStore` inside the app's container on Marina's Mac.

- Never rename the store (`Persistence.storeName`), an entity or an attribute, and never delete store files. Build 1 used another store name, and build 2 opened empty: `LegacyStoreImporter` now brings build 1's data back.
- Changing a model means a new schema version: freeze the current models in `SchemaV<N>`, add `SchemaV<N+1>` and a `MigrationStage` in `OndeAnotar/Models/Schema/SchemaVersions.swift`, add the fixture of the build being replaced to `scripts/make-store-fixtures.sh` (generated from that build's commit, never from current code), and test in `DataSafetyTests` that it opens with every field. `DataSafetyTests.currentSchemaIsFrozen` fails on purpose when a model changes without this (it prints the new value for `OndeAnotarTests/Fixtures/CurrentSchema-hashes.json`).
- Build 4 introduced `SchemaV3` (responsible client of a prospect, "De onde veio"); builds 2 and 3 wrote `SchemaV2`. After build 4 ships, add its fixture to `scripts/make-store-fixtures.sh` from its commit.
- Before a new build opens the store, `StoreBackups` copies it to `Application Support/Cópias automáticas` (Ajustes → Backup → Mostrar no Finder).

## Conventions

- `UserDefaults` and `@AppStorage` go through `AppDefaults.store` so that tests never touch the real preferences.
- Controls used by tests have an `accessibilityIdentifier`.
- Alerts about contacts stay inside the app; the app sends no macOS notifications.
- The spreadsheet link is optional and added through a button, never prefilled.
