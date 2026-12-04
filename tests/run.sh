#!/usr/bin/env bash
# Placeholder runner (M5 will replace this). Passes while there are no tests yet.
set -uo pipefail
cd "$(dirname "$0")" || exit 1
fail=0; ran=0
for t in test_*.sh; do
  [ -e "$t" ] || continue
  ran=$((ran+1))
  if bash "$t"; then echo "PASS $t"; else echo "FAIL $t"; fail=$((fail+1)); fi
done
echo "ran $ran test file(s), $fail failed"
exit $fail
