#!/usr/bin/env bash
# snitchd test runner: runs each test_*.sh in its own bash.
set -uo pipefail

cd "$(dirname "$0")" || exit 1
fail=0
ran=0

# safety net: a test that forgets its own stub must not reach the real crontab or systemd
crontab() { return 1; }
systemctl() { return 1; }
export -f crontab systemctl

for t in test_*.sh; do
  ran=$((ran + 1))
  if bash "$t"; then
    echo "PASS $t"
  else
    echo "FAIL $t"
    fail=$((fail + 1))
  fi
done

echo "ran $ran test suite(s), $fail failed"
exit "$fail"
