#!/usr/bin/env bash
# config get/set: secrets are never printed, bad values are refused.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export SNITCHD_STATE="$T/state" SNITCHD_CONFIG="$T/conf"
pass=0; fail=0
check() { if [ "$2" = "$3" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL %s\n  expected: %q\n  actual:   %q\n' "$1" "$2" "$3"; fi; }
run() { bash "$ROOT/bin/snitchd" config "$@" 2>&1; }

printf '123:topsecret' | run set TELEGRAM_BOT_TOKEN >/dev/null
check "token: only says set" "TELEGRAM_BOT_TOKEN=set" "$(run get | grep ^TELEGRAM_BOT_TOKEN)"
check "token: never printed" 0 "$(run get | grep -c topsecret)"
printf 'a$(id)' | run set EMAIL_TO >/dev/null; check "shell code refused" 1 $?
printf 1 | run set PATH >/dev/null; check "unknown key refused" 1 $?
check "file is private" 600 "$(stat -c %a "$T/conf")"

printf 'config tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
