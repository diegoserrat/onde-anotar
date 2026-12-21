#!/bin/zsh
# Regression gate: runs every unit test (OndeAnotarTests) and every end-to-end
# test (OndeAnotarUITests) and fails if any of them fails.
# Called by .githooks/pre-push and scripts/release.sh, never on commit (the user's rule).
# Usage (repository root): scripts/regression.sh [--if-needed] [extra xcodebuild arguments]
#
# The suite runs once per version of the code: after a pass, the tree of the code that
# was tested is recorded in .git/regression-passed. With --if-needed (hooks, release),
# the suite is skipped when the code is exactly that tree, e.g. a push right after the
# commit that already ran it. Any change to a file runs it again.
set -uo pipefail

cd "$(git rev-parse --show-toplevel 2>/dev/null || dirname "$0"/..)"

RECORD="$(git rev-parse --git-dir)/regression-passed"

# Tree of the code on disk, or nothing when there are unstaged or untracked files
# (then what is tested is not a tree git knows, and nothing is recorded or skipped).
tested_tree() {
  git diff --quiet || return
  [[ -z "$(git ls-files --others --exclude-standard)" ]] || return
  git write-tree
}

if [[ "${1:-}" == "--if-needed" ]]; then
  shift
  TREE=$(tested_tree)
  if [[ -n "$TREE" && -f "$RECORD" && "$(cat "$RECORD")" == "$TREE" ]]; then
    echo "✓ Regressão já passou com este código; não precisa rodar de novo."
    exit 0
  fi
fi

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
TREE=$(tested_tree)
[[ -n "$TREE" ]] && echo "$TREE" > "$RECORD"
