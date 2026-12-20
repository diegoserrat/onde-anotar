#!/bin/zsh
# Builds real store files with the models each shipped build used, compiled straight
# from git, and saves them in OndeAnotarTests/Fixtures. DataSafetyTests opens them
# with the current app to prove an update never loses data.
#
# When a build changes the models (new SchemaV<N>), add its commit and its generator
# here, run this script once and commit the new fixture. Never regenerate an old
# fixture from current code: it has to be what that build really wrote.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
OUT=OndeAnotarTests/Fixtures

make_fixture() {   # build-name commit "model files" generator output-name
  local name=$1 commit=$2 files=$3 generator=$4 output=$5
  mkdir -p "$WORK/$name"
  for f in ${(z)files}; do git show "$commit:$f" > "$WORK/$name/${f:t}"; done
  cp "$generator" "$WORK/$name/main.swift"
  xcrun swiftc -swift-version 5 -O -o "$WORK/$name/generate" "$WORK/$name"/*.swift
  "$WORK/$name/generate" "$WORK/$name/store.sqlite"
  # Fold the write-ahead log into the main file so a single file holds everything.
  sqlite3 "$WORK/$name/store.sqlite" "PRAGMA wal_checkpoint(TRUNCATE); PRAGMA journal_mode=DELETE;" > /dev/null
  cp "$WORK/$name/store.sqlite" "$OUT/$output"
  echo "✓ $OUT/$output"
}

make_fixture build1 6eba457 "OndeAnotar/Models/Cliente.swift OndeAnotar/Models/Enums.swift" \
  scripts/store-fixtures/build1.swift Build1-OndeAnotar.store
make_fixture build2 6aa5038 "OndeAnotar/Models/Client.swift OndeAnotar/Models/Enums.swift" \
  scripts/store-fixtures/build2.swift Build2-OndeAnotarStore.store
