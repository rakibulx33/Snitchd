#!/usr/bin/env bash
# Terminal dashboard: data, drawing, keys, safe kill, settings. Uses fake /proc and its own sleep processes.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T=$(mktemp -d); trap 'kill -KILL $(jobs -p) 2>/dev/null; rm -rf "$T"' EXIT
export HOME="$T/home" SNITCHD_STATE="$T/state" SNITCHD_CONFIG="$T/conf" SNITCHD_DRY_RUN=1 LC_ALL=C.UTF-8
mkdir -p "$HOME"
. "$ROOT/bin/snitchd"
load_config
# never touch the real crontab or systemd
crontab() { [ "$1" = -l ] && return 0; cat > "$T/crontab"; }
systemctl() { return 1; }
pass=0; fail=0
check() { if [ "$2" = "$3" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL %s\n  expected: %q\n  actual:   %q\n' "$1" "$2" "$3"; fi; }
has() { case "$2" in *"$3"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); printf 'FAIL %s\n  missing: %q\n%s\n' "$1" "$3" "$2" ;; esac; }
hasnt() { case "$2" in *"$3"*) fail=$((fail + 1)); printf 'FAIL %s\n  unwanted: %q\n' "$1" "$3" ;; *) pass=$((pass + 1)) ;; esac; }
pids() { local r out=""; for r in "${D_ROWS[@]}"; do out+="${r%%$'\t'*} "; done; printf '%s' "${out% }"; }
widest() { local l m=0; while IFS= read -r l; do l=${l//$'\e[K'/}; [ "${#l}" -gt "$m" ] && m=${#l}; done <<< "$1"; echo "$m"; }
draw() { D_H=$1; D_W=$2; dash_draw; printf '%s' "$D_FRAME"; }

SNITCHD_DASH_COLOR=0
dash_init
D_MOVED=1   # the tests pick processes by PID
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
has "draw: key help" "$frame" "[q] Quit"
has "draw: tabs" "$frame" "[F4 Settings]"
check "draw: fits the width" yes "$([ "$(widest "$frame")" -le 80 ] && echo yes || echo no)"
check "draw: fits the height" yes "$([ "$(printf '%s' "$frame" | wc -l)" -lt 24 ] && echo yes || echo no)"
has "draw: small window says so" "$(draw 10 40)" "too small"

wide_frame=$(draw 36 126)
has "wide: big banner" "$wide_frame" "███████╗"
has "wide: system overview card" "$wide_frame" "SYSTEM OVERVIEW"
has "wide: memory & swap card" "$wide_frame" "MEMORY & SWAP"
has "wide: cpu & process states card" "$wide_frame" "CPU & PROCESS STATES"
has "wide: top memory table" "$wide_frame" "TOP MEMORY CONSUMERS"
has "wide: top cpu table" "$wide_frame" "TOP CPU CONSUMERS"
has "wide: kill badge" "$wide_frame" "[KILL]"
has "wide: sleep badge" "$wide_frame" "[SLEEP]"
check "wide: fits the width" yes "$([ "$(widest "$wide_frame")" -le 126 ] && echo yes || echo no)"
check "wide: fits the height" yes "$([ "$(printf '%s' "$wide_frame" | wc -l)" -lt 36 ] && echo yes || echo no)"

D_H=24; D_W=80; D_SEL_PID=4127; dash_view
D_SORT=cpu; dash_key s; check "key s: sort changes" mem "$D_SORT"
check "selection follows the PID after sorting" 4127 "$D_SEL_PID"
dash_key down; dash_key up
dash_key 2; check "key 2: alerts" alerts "$D_VIEW"
dash_key '?'; check "key ?: help" help "$D_VIEW"
dash_key q; check "key q in a view: back to live" main "$D_VIEW"
dash_key h; check "key h: help" help "$D_VIEW"
dash_key q; check "key q from help: back to live" main "$D_VIEW"
check "key q in a view does not quit" 0 "$D_QUIT"
dash_key f3; check "key f3: processes" processes "$D_VIEW"
dash_key f4; check "key f4: settings" settings "$D_VIEW"
dash_key f5; check "key f5: control" actions "$D_VIEW"
dash_key f1; check "key f1: live" main "$D_VIEW"
dash_key f6; check "key f6: pause" 1 "$D_PAUSED"; dash_key f6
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
has "settings: listed" "$frame" "CPU above"
hasnt "settings: token never drawn" "$frame" "secretpart"
D_VIEW=main

# every setting can be changed from the dashboard
missing=""; for k in $CONFIG_KEYS; do printf '%s\n' "${DASH_SETTINGS[@]}" | grep -q "^$k|" || missing+="$k "; done
check "settings: none is missing" "" "$missing"
pick() { local i; for ((i = 0; i < ${#DASH_SETTINGS[@]}; i++)); do [ "${DASH_SETTINGS[i]%%|*}" != "$1" ] || D_SET=$i; done; }
D_VIEW=settings; pick CPU_MAX_PCT
# Enter opens a number, arrows change it, Enter saves
dash_key enter; dash_key right; check "settings: not saved while choosing" 70 "$CPU_MAX_PCT"
dash_key enter; check "settings: right raises, Enter saves" 75 "$CPU_MAX_PCT"
dash_key enter; dash_key left; dash_key esc; check "settings: Esc keeps the old value" 75 "$CPU_MAX_PCT"
dash_key enter; dash_key 8; dash_key 5; dash_key back; dash_key 0; dash_key enter; check "settings: typed number" 80 "$CPU_MAX_PCT"
dash_key '-'; check "settings: minus key lowers" 75 "$CPU_MAX_PCT"
dash_key down; check "settings: down moves" DISK_USED_MAX_PCT "${DASH_SETTINGS[D_SET]%%|*}"; dash_key up
dash_key right; check "arrows: right changes screen, also from settings" actions "$D_VIEW"
dash_key left; check "arrows: left comes back" settings "$D_VIEW"
dash_key r; check "settings: r restores the default" 90 "$CPU_MAX_PCT"
pick EMAIL_ENABLED; dash_key space; check "settings: space switches on" 1 "$EMAIL_ENABLED"
dash_key space; check "settings: space switches off" 0 "$EMAIL_ENABLED"
has "settings: friendly names" "$(draw 40 80)" "CPU above"
D_VIEW=main

# an untouched cursor stays on the top row; after moving it follows the process
D_MOVED=0 D_SEL_PID=4127; dash_view; check "cursor: top row until moved" 0 "$D_SEL"
D_MOVED=0; dash_key down; check "cursor: moving pins it" 1 "$D_MOVED"; D_MOVED=1
has "narrow: every tab visible" "$(draw 20 60)" "[F5 Control]"

# tabs, sort, details, sleep
has "tabs: the open one is marked" "$(draw 24 80)" "[F1 Live]"
has "meters: disk" "$(D_DISK=$'62\t5000000\t/'; draw 24 80)" "DISK"
dash_key tab; check "tab: next view" alerts "$D_VIEW"; dash_key btab; check "shift-tab: back" main "$D_VIEW"
D_SORT=cpu; for want in mem pid name cpu; do dash_key s; check "sort cycles to $want" "$want" "$D_SORT"; done
sleep 60 & h=$!; sleep 0.2
D_FILTER=all; dash_collect; D_SEL_PID=$h; dash_view
[ "$D_SEL_PID" = "$h" ] || { echo "FAIL: cursor is not on the test process, stopping before any signal"; exit 1; }
dash_key enter; frame=$(draw 30 80)
has "details: command line" "$frame" "sleep 60"
has "details: parent" "$frame" "Parent"
dash_key z; has "sleep: asks first" "$D_ASK_TEXT" "Sleep"
dash_key y; sleep 0.1; check "sleep: stopped" T "$(kv_get state "$(proc_info "$h")")"
has "sleep: grid shows [RESUME] badge" "$(D_VIEW=processes; D_PROC_MODE=grid; dash_collect; draw 36 126)" "[RESUME]"
has "sleep: table shows [WAKE ] badge" "$(D_VIEW=processes; D_PROC_MODE=table; dash_collect; draw 30 120)" "[WAKE ]"
dash_key z; sleep 0.1; check "sleep: z again wakes" S "$(kv_get state "$(proc_info "$h")")"
dash_key q

# F3 Processes State Box Grid: quadrants, Tab box switch, arrow navigation, v view toggle, zombie [REAP]
D_VIEW=processes; D_PROC_MODE=grid; D_H=36; D_W=126
SNITCHD_PROC="$ROOT/tests/fixtures/zombie"; PROC=$SNITCHD_PROC
dash_collect
pgrid=$(draw 36 126)
has "grid: running quadrant" "$pgrid" "RUNNING / ACTIVE (R)"
has "grid: sleeping quadrant" "$pgrid" "SLEEPING (S)"
has "grid: idle quadrant" "$pgrid" "IDLE / KERNEL (I)"
has "grid: stopped/zombie quadrant" "$pgrid" "STOPPED / ZOMBIE / ALERT (T/Z)"
has "grid: zombie [REAP] badge" "$pgrid" "[REAP]"
has "grid: context shows mode" "$pgrid" "View: State Box Grid"
D_QBOX=R; dash_key tab; check "grid: tab switches box to S" S "$D_QBOX"
dash_key btab; check "grid: shift-tab switches back to R" R "$D_QBOX"
dash_key tab; dash_key tab; dash_key tab; check "grid: tab cycles to TZ" TZ "$D_QBOX"
dash_key v; check "grid: v toggles to table" table "$D_PROC_MODE"
has "grid: table mode context" "$(draw 36 126)" "View: Table"
dash_key v; check "grid: v toggles back to grid" grid "$D_PROC_MODE"
SNITCHD_PROC=$real_proc; PROC=$real_proc; dash_collect

# mouse click on tab and [KILL]/[SLEEP] badges
D_VIEW=main; D_H=36; D_W=126; dash_collect; dash_draw
tab_hit="" k_hit="" z_hit=""
for hit in "${D_HITS[@]}"; do
  case "$hit" in
    *:tab:f2) tab_hit=$hit ;;
    *:kill:*) [ -n "$k_hit" ] || k_hit=$hit ;;
    *:sleep:*) [ -n "$z_hit" ] || z_hit=$hit ;;
  esac
done
check "mouse: tab hitbox recorded" yes "$([ -n "$tab_hit" ] && echo yes || echo no)"
check "mouse: kill hitbox recorded" yes "$([ -n "$k_hit" ] && echo yes || echo no)"
check "mouse: sleep hitbox recorded" yes "$([ -n "$z_hit" ] && echo yes || echo no)"
if [ -n "$tab_hit" ]; then
  IFS=':' read -r hr hc1 _ <<< "$tab_hit"
  D_MOUSE="0;$hc1;$hr;M"; dash_key mouse
  check "mouse click [F2 History]: opens alerts" alerts "$D_VIEW"
  dash_key f1
fi
sleep 60 & mpid=$!; sleep 0.2
D_VIEW=processes; D_PROC_MODE=table; D_H=30; D_W=126; D_FILTER=all; D_SEARCH="$mpid"; dash_collect; dash_draw
mk_hit="" mz_hit=""
for hit in "${D_HITS[@]}"; do
  case "$hit" in
    *:kill:"$mpid") mk_hit=$hit ;;
    *:sleep:"$mpid") mz_hit=$hit ;;
  esac
done
check "mouse: processes kill hitbox recorded" yes "$([ -n "$mk_hit" ] && echo yes || echo no)"
check "mouse: processes sleep hitbox recorded" yes "$([ -n "$mz_hit" ] && echo yes || echo no)"
if [ -n "$mz_hit" ]; then
  IFS=':' read -r hr hc1 _ <<< "$mz_hit"
  D_MOUSE="0;$hc1;$hr;M"; dash_key mouse
  has "mouse click [SLEEP]: asks confirmation" "$D_ASK_TEXT" "Sleep"
  dash_key n
fi
if [ -n "$mk_hit" ]; then
  IFS=':' read -r hr hc1 _ <<< "$mk_hit"
  D_MOUSE="0;$hc1;$hr;M"; dash_key mouse
  has "mouse click [KILL]: asks confirmation" "$D_ASK_TEXT" "SIGTERM"
  dash_key y; sleep 0.3; dash_tick
  check "mouse click [KILL]: ends process" no "$(proc_alive "$mpid" && echo yes || echo no)"
fi
D_SEARCH=""; D_PROC_MODE=grid; D_VIEW=main; dash_collect

# Yes/No dialogs work with arrows
D_SEL_PID=$h; dash_view; dash_key k; check "dialog: No is preselected" 0 "$D_CHOICE"
has "dialog: buttons drawn" "$(draw 24 80)" "[ No ]"
dash_key enter; check "dialog: Enter on No cancels" yes "$(proc_alive "$h" && echo yes || echo no)"
D_SEL_PID=$h; dash_key k; dash_key left; check "dialog: arrow picks Yes" 1 "$D_CHOICE"; dash_key enter; sleep 0.3; dash_tick
check "dialog: Enter on Yes kills" no "$(proc_alive "$h" && echo yes || echo no)"

# actions menu
D_VIEW=actions D_ACT=0; frame=$(draw 30 80)
for item in Sampling "sample now" "test alert" report "Telegram control" Resume; do has "actions: $item" "$frame" "$item"; done
cmd_test_alert() { echo "test alert sent"; }
dash_key t; check "actions: hotkey runs" "test alert sent" "$D_MSG"

# every view fits a small and a large screen
for v in main alerts processes details settings report actions help; do
  D_VIEW=$v
  for size in "16 60" "36 126" "50 200"; do
    frame=$(draw $size)
    check "$v $size: width" yes "$([ "$(widest "$frame")" -le "${size#* }" ] && echo yes || echo no)"
    check "$v $size: height" yes "$([ "$(printf '%s' "$frame" | wc -l)" -lt "${size% *}" ] && echo yes || echo no)"
  done
done
D_VIEW=main

# smooth animation easing & transition reveal
D_DISP_CPU=0 D_TGT_CPU=600 D_DISP_RAM=500 D_TGT_RAM=500 D_DISP_SWAP=0 D_TGT_SWAP=0 D_TRANS=3
dash_anim_step
check "anim: easing advances toward target" yes "$([ "$D_DISP_CPU" -gt 0 ] && [ "$D_DISP_CPU" -lt 600 ] && echo yes || echo no)"
check "anim: transition steps down" 2 "$D_TRANS"
check "anim: active while easing" 1 "$D_ANIMATING"
for _ in {1..16}; do dash_anim_step; done
check "anim: reaches target and settles" "600:0:0" "$D_DISP_CPU:$D_TRANS:$D_ANIMATING"

out=$(SNITCHD_DASH_COLOR=0 bash "$ROOT/bin/snitchd" dashboard 2>&1); check "dashboard without a terminal: one frame" 0 $?
has "dashboard without a terminal: draws" "$out" "SNITCHD"
has "removed web option explains itself" "$(bash "$ROOT/bin/snitchd" dashboard --port 1 2>&1)" "removed in 2.0.0"

printf 'dashboard tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
