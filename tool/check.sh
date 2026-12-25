#!/usr/bin/env bash
# Runs the same checks as CI, in order, and stops at the first failure:
# formatting, analysis (no issues, infos included) and both test suites.
#
#   tool/check.sh
#
# Needs Flutter on PATH (or FLUTTER_ROOT set).
set -o pipefail
if [ -n "${FLUTTER_ROOT:-}" ]; then export PATH="$FLUTTER_ROOT/bin:$PATH"; fi
cd "$(dirname "$0")/.." || exit 1
command -v flutter >/dev/null 2>&1 \
  || { echo "Flutter not found: put it on PATH or set FLUTTER_ROOT."; exit 1; }

step() { printf '%s… ' "$1"; }

step "Formatting"
dart format --output=none --set-exit-if-changed apps/kinfold packages/cognikit >/dev/null 2>&1 \
  || { echo "failed: run 'dart format apps/kinfold packages/cognikit'"; exit 1; }
echo ok

step "Analysis"
out=$(flutter analyze 2>&1)
echo "$out" | grep -q "No issues found" || { echo failed; echo "$out" | grep '•'; exit 1; }
echo ok

for pkg in packages/cognikit apps/kinfold; do
  step "Tests in $pkg"
  out=$(cd "$pkg" && flutter test 2>&1)
  echo "$out" | tail -1 | grep -q "All tests passed" \
    || { echo failed; echo "$out" | grep -E '\[E\]|Expected|Actual' | head -20; exit 1; }
  echo "ok ($(echo "$out" | tail -1 | grep -o '+[0-9]*' | tail -1 | tr -d +) tests)"
done

echo "All checks passed."
