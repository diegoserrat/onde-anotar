#!/bin/zsh
# Regression gate: runs every unit test (OndeAnotarTests) and every end-to-end
# test (OndeAnotarUITests) and fails if any of them fails.
# Called by .githooks/pre-commit, .githooks/pre-push and scripts/release.sh.
# Usage (repository root): scripts/regression.sh [extra xcodebuild arguments]
set -uo pipefail

cd "$(git rev-parse --show-toplevel 2>/dev/null || dirname "$0"/..)"

RESULT="build/regression.xcresult"
LOG="build/regression.log"
mkdir -p build
rm -rf "$RESULT"

echo "▶︎ Regressão: testes de unidade + E2E (o app vai abrir algumas vezes; não mexa no mouse)…"
xcodebuild -project OndeAnotar.xcodeproj -scheme OndeAnotar -destination 'platform=macOS' \
  -resultBundlePath "$RESULT" "$@" test > "$LOG" 2>&1
STATUS=$?

SUMMARY=$(xcrun xcresulttool get test-results summary --path "$RESULT" --compact 2>/dev/null)
if [[ -n "$SUMMARY" ]]; then
  /usr/bin/python3 - "$SUMMARY" <<'PY'
import json, sys
s = json.loads(sys.argv[1])
runs = s.get("devicesAndConfigurations") or [s]
count = lambda key: sum(r.get(key, 0) for r in runs)
print(f"  passaram: {count('passedTests')}  falharam: {count('failedTests')}  pulados: {count('skippedTests')}")
for f in s.get("testFailures", []):
    print(f"  ✗ {f.get('testIdentifierString', f.get('testName'))}: {f.get('failureText', '').strip()}")
PY
fi

if [[ $STATUS -ne 0 ]]; then
  echo "✗ Regressão falhou (log completo em $LOG). Nada de commit, push ou TestFlight até passar."
  grep -E "error:|failed|FAILED" "$LOG" | tail -20
  exit 1
fi
echo "✓ Regressão passou."
