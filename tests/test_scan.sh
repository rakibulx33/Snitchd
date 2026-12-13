#!/usr/bin/env bash
# proc_scan: one pass over /proc, hostile names, and speed with many processes.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
. "$ROOT/lib/common.sh"; . "$ROOT/lib/mem.sh"; . "$ROOT/lib/proc.sh"
pass=0; fail=0
check() { if [ "$2" = "$3" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL %s\n  expected: %q\n  actual:   %q\n' "$1" "$2" "$3"; fi; }

fake() { # base pid name
  mkdir -p "$1/$2"
  printf '%s (%s) S 1 %s %s 34816 0 0 0 0 0 0 30 12 0 0 20 0 3 0 777 0 0\n' "$2" "$3" "$2" "$2" > "$1/$2/stat"
  printf 'Name:\t%s\nUid:\t1000 1000 1000 1000\nVmRSS:\t2048 kB\n' "$3" > "$1/$2/status"
}

fake "$T/a" 7 $'x\302\233y'
export SNITCHD_PROC="$T/a"
check "scan: all fields, C1 control blanked" $'7\t1\tS\t1000\t34816\t0\t3\t2048\t42\t777\tx y' "$(proc_scan)"
check "scan: vanished process skipped" "" "$(proc_scan "$T/a/999")"
check "start time of a process" 777 "$(proc_start_time 7)"

for i in $(seq 100 1099); do fake "$T/many" "$i" "p$i"; done
export SNITCHD_PROC="$T/many"
t0=${EPOCHREALTIME/./}
n=$(proc_list | wc -l); mem_top 5 >/dev/null
ms=$(( (${EPOCHREALTIME/./} - t0) / 1000 ))
check "scan: 1000 processes listed" 1000 "$n"
check "scan: 1000 processes under 3 s (took ${ms} ms)" yes "$([ "$ms" -lt 3000 ] && echo yes || echo no)"

printf 'scan tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
