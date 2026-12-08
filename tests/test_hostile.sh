#!/usr/bin/env bash
# Hostile input: a process may name itself anything, and install paths may be set wrong.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export SNITCHD_PROC="$T/proc"
. "$ROOT/lib/mem.sh"; . "$ROOT/lib/proc.sh"; . "$ROOT/lib/cpu.sh"

pass=0; fail=0
check() { if [ "$2" = "$3" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL %s\n  expected: %q\n  actual:   %q\n' "$1" "$2" "$3"; fi; }

mkdir -p "$T/proc/7"
printf '7 (a\nb\033[2Jc) S 1 7 7 0 -1 0 0 0 0 0 5 5 0 0 20 0 1 0 100 0 0\n' > "$T/proc/7/stat"
printf 'Name:\ta\033[2Jb\nUid:\t1000 1000 1000 1000\nVmRSS:\t100 kB\n' > "$T/proc/7/status"
check "proc_list: control characters become spaces" $'7\t1\tS\t1000\t0\ta b [2Jc' "$(proc_list)"
check "cpu snapshot: one process stays one row" $'7\t10\ta b [2Jc' "$(cpu_snapshot_procs "$T/proc")"
check "mem_top: no escape codes" $'7\t100\ta [2Jb' "$(mem_top 5)"

# a prefix that is the source folder must never delete it (run on a copy)
crontab() { :; }
export -f crontab
mkdir -p "$T/src" "$T/home"
cp -r "$ROOT"/{bin,lib,c,config,systemd,scripts,install.sh,uninstall.sh} "$T/src/"
for s in install.sh uninstall.sh; do
  HOME="$T/home" SNITCHD_PREFIX="$T/src/" bash "$T/src/$s" >/dev/null 2>&1; rc=$?
  check "$s: refuses its own folder as prefix" 1 "$rc"
  check "$s: source is still there" yes "$([ -f "$T/src/bin/snitchd" ] && [ -f "$T/src/lib/common.sh" ] && echo yes || echo no)"
done

printf 'hostile input tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
