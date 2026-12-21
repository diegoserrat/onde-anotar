# Onde Anotar

macOS app (SwiftUI + SwiftData, Swift 6, macOS 14+) that Marina, a financial planner, uses to track clients, prospects ("paquerinhas"), meetings, contacts and gifts. Talk to the user in Brazilian Portuguese. Code, identifiers, enums and comments are in English; text the user sees in the app is in Portuguese.

## Regression gate

- `scripts/regression.py` (Python 3.9+, standard library only) runs every unit test (`OndeAnotarTests`) and every E2E test (`OndeAnotarUITests`) and validates the run: no failure, no skipped test, both bundles ran, and no fewer tests than the last pass (fewer only with the user's OK, `--allow-fewer`). The push hook, `scripts/release.sh` and the GitHub CI (`--ci`) all use it. `--only <group>` runs part of it while fixing (never recorded as a pass); `--list` shows the groups. Its own tests are in `scripts/tests` and run first.
- The user's rule (changed on 20/12/2026): **run the suite only when the user has authorized a push, right before pushing. Never run it on commit.** Commits do not run tests. Nothing is pushed unless the suite passes; `.githooks/pre-push` enforces it.
- The suite runs once per version of the code: a pass records the tested tree, and the push (and `scripts/release.sh`, which uploads to TestFlight) skip it when the code is unchanged since then (`--if-needed`). Never bypass the gate with `--no-verify` or by skipping or weakening tests unless the user explicitly says so.
- Every new feature or bug fix adds at least one regression test: a unit test for logic, an E2E test for anything done on screen. See `.claude/agents/e2e-regression-tester.md` for how the E2E tests work.
- Commit or push only when the user asks.

## Marina's data survives every update

The user's rule: no new version may lose any data. Data lives in the SwiftData store `OndeAnotarStore` inside the app's container on Marina's Mac.

- Never rename the store (`Persistence.storeName`), an entity or an attribute, and never delete store files. Build 1 used another store name, and build 2 opened empty: `LegacyStoreImporter` now brings build 1's data back.
- Changing a model means a new schema version: freeze the current models in `SchemaV<N>`, add `SchemaV<N+1>` and a `MigrationStage` in `OndeAnotar/Models/Schema/SchemaVersions.swift`, add the fixture of the build being replaced to `scripts/make-store-fixtures.sh` (generated from that build's commit, never from current code), and test in `DataSafetyTests` that it opens with every field. `DataSafetyTests.currentSchemaIsFrozen` fails on purpose when a model changes without this (it prints the new value for `OndeAnotarTests/Fixtures/CurrentSchema-hashes.json`).
- Build 4 introduced `SchemaV3` (responsible client of a prospect, "De onde veio"); builds 2 and 3 wrote `SchemaV2`. After build 4 ships, add its fixture to `scripts/make-store-fixtures.sh` from its commit.
- Before a new build opens the store, `StoreBackups` copies it to `Application Support/Cópias automáticas` (in Finder: `~/Library/Containers/com.diego-serrat.ondeanotar/Data/Library/Application Support/Cópias automáticas`; the Ajustes page no longer links to it).

## iCloud

- `CloudSync`: off by default, chosen in Ajustes, applied when the app opens; the store is copied before it is first opened with iCloud, and a failure opens the same store locally.
- Release signs with `OndeAnotar-iCloud.entitlements` from build 6 (build 5 shipped without iCloud). Debug, tests and CI (ad-hoc signed) must never carry those entitlements, or the app won't launch.
- The app links CloudKit.framework itself (`OTHER_LDFLAGS`): the App Sandbox only lets a binary that loads CloudKit reach `com.apple.cloudd`; SwiftData alone is not enough. `scripts/regression.py` checks both.
- CloudKit schema: created in Development and deployed to Production on 21/12/2026 (build 6 is the first with iCloud), with `-initialize-cloudkit-schema` (throwaway store, see `CloudSync.initializeSchema`). After any (additive) model change, run it again and deploy to Production in the CloudKit Console before that build reaches TestFlight.
- Once iCloud ships, model changes are additive only, and the CloudKit schema is deployed to Production before the build ships.
- Archiving with iCloud needs this Mac registered as a device in team J9L37XX4RB (see README).

## Conventions

- `UserDefaults` and `@AppStorage` go through `AppDefaults.store` so that tests never touch the real preferences.
- Controls used by tests have an `accessibilityIdentifier`.
- Alerts about contacts stay inside the app; the app sends no macOS notifications.
- The spreadsheet link is optional and added through a button, never prefilled.
