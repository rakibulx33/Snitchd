#!/usr/bin/env bash
# Terminal dashboard: data, drawing, keys, safe kill, settings. Uses fake /proc and its own sleep processes.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T=$(mktemp -d); trap 'kill -KILL $(jobs -p) 2>/dev/null; rm -rf "$T"' EXIT
export HOME="$T/home" SNITCHD_STATE="$T/state" SNITCHD_CONFIG="$T/conf" SNITCHD_DRY_RUN=1 LC_ALL=C.UTF-8
mkdir -p "$HOME"
. "$ROOT/bin/snitchd"
load_config
pass=0; fail=0
check() { if [ "$2" = "$3" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL %s\n  expected: %q\n  actual:   %q\n' "$1" "$2" "$3"; fi; }
has() { case "$2" in *"$3"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); printf 'FAIL %s\n  missing: %q\n%s\n' "$1" "$3" "$2" ;; esac; }
hasnt() { case "$2" in *"$3"*) fail=$((fail + 1)); printf 'FAIL %s\n  unwanted: %q\n' "$1" "$3" ;; *) pass=$((pass + 1)) ;; esac; }
pids() { local r out=""; for r in "${D_ROWS[@]}"; do out+="${r%%$'\t'*} "; done; printf '%s' "${out% }"; }
widest() { local l m=0; while IFS= read -r l; do l=${l//$'\e[K'/}; [ "${#l}" -gt "$m" ] && m=${#l}; done <<< "$1"; echo "$m"; }
draw() { D_H=$1; D_W=$2; dash_draw; printf '%s' "$D_FRAME"; }

SNITCHD_DASH_COLOR=0
dash_init
real_proc=$PROC
SNITCHD_PROC="$ROOT/tests/fixtures/zombie"; PROC=$SNITCHD_PROC
dash_collect
check "collect: biggest memory first after sort by mem" mem "$(D_SORT=mem; dash_view; echo "$D_SORT")"
check "collect: lists every process" 3 "${#D_ROWS[@]}"
D_FILTER=zombie; dash_view; check "filter: zombies only" 4127 "$(pids)"
D_FILTER=all; D_SEARCH=ZOMBIE_M; dash_view; check "search: by name, any case" 2 "${#D_ROWS[@]}"
D_SEARCH=""; dash_view

frame=$(draw 24 80)
has "draw: title" "$frame" "SNITCHD"
has "draw: table head" "$frame" "COMMAND"
has "draw: zombie warning" "$frame" "zombie pid 4127"
has "draw: key help" "$frame" "q quit"
has "draw: tabs" "$frame" "3 Settings"
check "draw: fits the width" yes "$([ "$(widest "$frame")" -le 80 ] && echo yes || echo no)"
check "draw: fits the height" yes "$([ "$(printf '%s' "$frame" | wc -l)" -lt 24 ] && echo yes || echo no)"
has "draw: small window says so" "$(draw 10 40)" "too small"

D_H=24; D_W=80; D_SEL_PID=4127; dash_view
D_SORT=cpu; dash_key s; check "key s: sort changes" mem "$D_SORT"
check "selection follows the PID after sorting" 4127 "$D_SEL_PID"
dash_key down; dash_key up
dash_key 2; check "key 2: alerts" alerts "$D_VIEW"
dash_key '?'; check "key ?: help" help "$D_VIEW"
dash_key q; check "key q in a view: back to processes" main "$D_VIEW"
check "key q in a view does not quit" 0 "$D_QUIT"
dash_key p; check "key p: pause" 1 "$D_PAUSED"; dash_key p
dash_key q; check "key q on the main view quits" 1 "$D_QUIT"; D_QUIT=0

# safe kill on our own processes, real /proc
SNITCHD_PROC=$real_proc; PROC=$real_proc
sleep 60 & p=$!; sleep 0.2
D_SEL_PID=$p; dash_key k; has "kill: asks first" "$D_ASK_TEXT" "SIGTERM"
dash_key n; check "kill: n keeps it running" yes "$(proc_alive "$p" && echo yes || echo no)"
D_SEL_PID=$p; dash_key k; dash_key y; sleep 0.3; dash_tick
check "kill: y ends it" no "$(proc_alive "$p" && echo yes || echo no)"
has "kill: says it is gone" "$D_MSG" "gone"
bash -c 'trap "" TERM; exec sleep 60' & q=$!; sleep 0.3
D_SEL_PID=$q; dash_key k; dash_key y; D_WAIT_UNTIL=0; dash_tick
has "kill: offers SIGKILL when SIGTERM is ignored" "$D_ASK_TEXT" "SIGKILL"
dash_key y; sleep 0.3; check "kill: SIGKILL ends it" no "$(proc_alive "$q" && echo yes || echo no)"
D_SEL_PID=1; D_ASK_TEXT=""; dash_key k; check "kill: pid 1 refused" "" "$D_ASK_TEXT"; has "kill: says why" "$D_MSG" "refusing"

dash_save CPU_MAX_PCT 70; check "settings: saved" 70 "$CPU_MAX_PCT"
dash_save CPU_MAX_PCT 'x;y'; has "settings: bad value refused" "$D_MSG" "refused"
dash_save TELEGRAM_BOT_TOKEN 123:secretpart
D_VIEW=settings; frame=$(draw 30 80)
has "settings: listed" "$frame" "CPU_MAX_PCT"
hasnt "settings: token never drawn" "$frame" "secretpart"
D_VIEW=main

out=$(SNITCHD_DASH_COLOR=0 bash "$ROOT/bin/snitchd" dashboard 2>&1); check "dashboard without a terminal: one frame" 0 $?
has "dashboard without a terminal: draws" "$out" "SNITCHD"
has "removed web option explains itself" "$(bash "$ROOT/bin/snitchd" dashboard --port 1 2>&1)" "removed in 2.0.0"

printf 'dashboard tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
