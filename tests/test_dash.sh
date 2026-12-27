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
# the kernel can report a little less busy or idle time than before (often on virtual machines)
cp -r "$PROC" "$T/cpu"
cpu_after() {   # cpu_after "SECOND cpu LINE": the CPU percent the dashboard shows after two reads
  (
    PROC="$T/cpu" SNITCHD_PROC="$T/cpu" D_CPU_STAT=""
    echo "cpu  1000 0 500 8500 0 0 0 0 0 0" > "$PROC/stat"; dash_collect
    echo "$1" > "$PROC/stat"; dash_collect
    echo "$D_CPU"
  ) 2>&1
}
check "cpu: normal reading" 50 "$(cpu_after "cpu  1100 0 500 8600 0 0 0 0 0 0")"
check "cpu: busy time going backwards shows 0, the dashboard stays open" 0 "$(cpu_after "cpu  900 0 500 8800 0 0 0 0 0 0")"
check "cpu: idle time going backwards shows 100" 100 "$(cpu_after "cpu  1300 0 500 8400 0 0 0 0 0 0")"
D_FILTER=zombie; dash_view; check "filter: zombies only" 4127 "$(pids)"
D_FILTER=all; D_SEARCH=ZOMBIE_M; dash_view; check "search: by name, any case" 2 "${#D_ROWS[@]}"
D_SEARCH=""; dash_view

frame=$(draw 24 80)
has "draw: title" "$frame" "SNITCHD"
has "draw: table head" "$frame" "COMMAND"
has "draw: zombie warning" "$frame" "zombie pid 4127"
has "draw: key help" "$frame" "[q] Quit"
has "draw: tabs" "$frame" "F4 Settings"
check "draw: fits the width" yes "$([ "$(widest "$frame")" -le 80 ] && echo yes || echo no)"
check "draw: fits the height" yes "$([ "$(printf '%s' "$frame" | wc -l)" -lt 24 ] && echo yes || echo no)"
has "draw: small window says so" "$(draw 10 40)" "too small"

wide_frame=$(draw 36 126)
has "wide: watchdog logo, the prompt is its eye" "$wide_frame" "██▄ ▀███████▄▄"
has "wide: wordmark" "$wide_frame" "▀█▄▄  ██▀▄██ ██   ██   ██    ██▄▄██ ██ ██"
has "wide: tagline under the name" "$wide_frame" "Automated process watchdog for Linux"
has "wide: the logo panel is closed at the bottom" "$(printf '%s' "$wide_frame" | sed -n 10p)" "${D_BL}${D_HR}"
has "wide: the logo panel has walls" "$(printf '%s' "$wide_frame" | sed -n 5p)" "${D_VL}"
logo_line=$(printf '%s' "$wide_frame" | grep -aF "▀█▄▄  ██▀▄██"); logo_line=${logo_line%%▀█▄▄*}
check "wide: the logo is in the middle" yes "$([ "${#logo_line}" -gt 30 ] && echo yes || echo no)"
has "wide: system overview card" "$wide_frame" "System overview"
has "wide: memory & swap card" "$wide_frame" "Memory and swap"
has "wide: cpu & process states card" "$wide_frame" "CPU and processes"
has "wide: top memory table" "$wide_frame" "Top memory"
has "wide: top cpu table" "$wide_frame" "Top CPU"
has "wide: kill badge" "$wide_frame" "[KILL]"
has "wide: pause badge" "$wide_frame" "[PAUSE]"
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
has "narrow: every tab visible" "$(draw 20 60)" "F5 Control"

# tabs, sort, details, sleep
has "tabs: the open one is marked" "$(draw 24 80)" "[F1 Live]"
hasnt "tabs: only the open one is marked" "$(draw 24 80)" "[F2 History]"
has "meters: disk" "$(D_DISK=$'62\t5000000\t/'; draw 24 80)" "DISK"
dash_key tab; check "tab: next view" alerts "$D_VIEW"; dash_key btab; check "shift-tab: back" main "$D_VIEW"
D_SORT=cpu; for want in mem pid name cpu; do dash_key s; check "sort cycles to $want" "$want" "$D_SORT"; done
sleep 60 & h=$!; sleep 0.2
D_FILTER=all; dash_collect; D_SEL_PID=$h; dash_view
[ "$D_SEL_PID" = "$h" ] || { echo "FAIL: cursor is not on the test process, stopping before any signal"; exit 1; }
dash_key enter; frame=$(draw 30 80)
has "details: command line" "$frame" "sleep 60"
has "details: parent" "$frame" "Parent"
dash_key z; has "pause: asks first" "$D_ASK_TEXT" "Pause"
dash_key y; sleep 0.1; check "sleep: stopped" T "$(kv_get state "$(proc_info "$h")")"
has "sleep: grid shows [RESUME] badge" "$(D_VIEW=processes; D_PROC_MODE=grid; dash_collect; draw 36 126)" "[RESUME]"
has "sleep: table shows [RESUME] badge" "$(D_VIEW=processes; D_PROC_MODE=table; dash_collect; draw 30 120)" "[RESUME]"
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
  has "mouse click [PAUSE]: asks confirmation" "$D_ASK_TEXT" "Pause"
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

# ---- what is highlighted is what gets acted on, and what is shown is true
SNITCHD_PROC="$ROOT/tests/fixtures/zombie"; PROC=$SNITCHD_PROC
D_PAUSED=0 D_FILTER=all D_SEARCH="" D_MOVED=1; D_H=36; D_W=126
card() { local -n a="D_Q_$D_QBOX" i="D_Q_IDX_$D_QBOX"; printf '%s' "${a[i]%%$'\t'*}"; }
D_VIEW=processes D_PROC_MODE=grid D_SORT=cpu; dash_collect
D_QBOX=S D_Q_IDX_S=1; dash_quad_sync; sel=$D_SEL_PID
for D_SORT in name pid mem; do dash_view; check "grid: highlight stays on the selected PID ($D_SORT)" "$sel" "$(card)"; done
for box in R I; do n="D_Q_$box[@]"; a=("${!n}"); [ "${#a[@]}" -gt 0 ] || break; done
D_QBOX=S; while [ "$D_QBOX" != "$box" ]; do dash_quad_switch 1; done
dash_view; check "grid: an empty box selects nothing" "" "$D_SEL_PID"
D_VIEW=details D_SEL_PID=999999999; dash_collect
check "details: a gone process stays selected" 999999999 "$D_SEL_PID"
has "details: says it is gone" "$D_DETAIL" "gone"

D_VIEW=main; dash_collect
has "banner: ram hog" "$(D_ZOMBIES=""; PROC_RSS_MAX_MB=0; dash_alert; echo "$D_ALERT")" "ram hog"
has "banner: full disk" "$(D_ZOMBIES=""; D_DISK=$'97\t1000\t/data'; dash_alert; echo "$D_ALERT")" "/data"
has "banner: sampling off is not healthy" "$(D_ALERT=none D_SAMPLING=off D_STALE=0; draw 30 80)" "sampling is off"

D_H=20 D_W=140 D_SEL=0; D_SEL_PID=${D_ROWS[0]%%$'\t'*}; dash_key down
check "short and wide: arrows move the table" "${D_ROWS[1]%%$'\t'*}" "$D_SEL_PID"

D_H=36 D_W=126; wide_frame=$(draw 36 126)
has "cards: disk wait" "$wide_frame" "Disk wait:"
has "cards: stopped" "$wide_frame" "Stopped:"
hasnt "cards: no 'Dead'" "$wide_frame" "Dead"
state_word T w; check "state: stopped reads paused" paused "$w"

SNITCHD_PROC=$real_proc; PROC=$real_proc
sleep 60 & w1=$!; sleep 0.2
D_SEL_PID=$w1; D_PAUSED=1; dash_key k; dash_key y; sleep 0.3; dash_refresh
check "frozen screen: still sees the process end" "pid $w1 (sleep) is gone" "$D_MSG"
bash -c 'trap "" TERM; exec sleep 60' & w2=$!; sleep 60 & w3=$!; sleep 0.3
D_SEL_PID=$w2; dash_key k; dash_key y; D_SEL_PID=$w3; dash_key k; dash_key n; D_WAIT_UNTIL=0; dash_refresh
has "cancelling another dialog keeps the SIGKILL follow-up" "$D_ASK_TEXT" "$w2"
dash_key y; D_PAUSED=0

# layout: nothing is cut off
D_ASK="" D_ALERT=none D_FILTER=all D_VIEW=main; dash_collect
for size in "24 80" "30 100" "30 112" "40 130"; do
  f=$(D_SNAP=1 SNITCHD_DASH_TIME="12:34:56 PM" draw $size)
  has "$size: whole clock" "$f" "12:34:56 PM"
  has "$size: footer keeps Quit" "$f" "[q] Quit"
  has "$size: footer keeps Help" "$f" "[h] Help"
done
has "80: tabs whole" "$(draw 24 80)" "F6 Freeze"
hasnt "80: no half tab" "$(draw 24 80)" "Refres"
D_COUNTS="405 1 298 0 0 0 106"
for size in "30 112" "40 130"; do f=$(draw $size)
  has "$size: whole sleep count" "$f" "Sleep: 298"
  has "$size: whole idle count" "$f" "Idle: 106"
  has "$size: whole badge" "$f" "[KILL][PAUSE]"
  has "$size: cpu bar closed" "$(printf '%s' "$f" | grep -a "CPU use")" "] "
done
hasnt "30 rows: no big logo" "$(draw 30 126)" "▀█▄▄  ██▀▄██"
has "30 rows: the small logo" "$(draw 30 126)" "▀▄▄  █▀▄█  █"
hasnt "24 rows: no logo panel" "$(draw 24 126)" "▀▄▄  █▀▄█  █"
has "24 rows: host and kernel on one line" "$(draw 24 126)" "Linux $D_KERNEL"
hasnt "24 rows: the top line has no open corner" "$(draw 24 126 | head -1)" "$D_TL"
hasnt "other screens: no logo" "$(D_VIEW=settings; draw 40 126)" "▀█▄▄  ██▀▄██"
hasnt "plain ASCII terminal: no block logo" "$(D_UTF=0; draw 40 126)" "▀█▄▄"
for size in "36 74" "30 60"; do
  check "logo fits $size" yes "$([ "$(widest "$(draw $size)")" -le "${size#* }" ] && echo yes || echo no)"
done
live_at() { local D_ANIM_TICK=$1 l; l=$(draw 24 100 | head -1); l=${l%%LIVE*}; echo "${#l}"; }
check "header: the LIVE badge does not move while it pulses" "$(live_at 0)" "$(live_at 2)"

# filter and search stay visible, even with no match
D_H=36 D_W=126 D_SEARCH=zzzznomatch; dash_view
has "live: empty search explains itself" "$(draw 36 126)" "no process matches"
hasnt "live wide: no sort key that does nothing" "$(D_SEARCH=""; dash_view; draw 36 126)" "[s] Sort"
D_SEARCH=old; dash_search <<< $'zz\e' >/dev/null; check "search: Esc keeps what was there" old "$D_SEARCH"
dash_search <<< abc >/dev/null; check "search: Enter takes the text" abc "$D_SEARCH"
D_SEARCH=""; dash_view

# table rows can be clicked
D_VIEW=processes D_PROC_MODE=table D_H=30 D_W=100; dash_draw
pick_hit=""; n=0; for hit in "${D_HITS[@]}"; do case "$hit" in *:pick:*) n=$((n + 1)); [ "$n" != 2 ] || pick_hit=$hit ;; esac; done
IFS=':' read -r hr hc1 _ _ want <<< "$pick_hit"; D_MOUSE="0;$hc1;$hr;M"; dash_key mouse
check "mouse: a table row selects it" "$want" "$D_SEL_PID"

# history: repeats are one line, scrolling stops at the last row
mkdir -p "$STATE_DIR"; { log_header events.csv; for m in 01 02 03; do echo "2026-01-01T10:$m:00,ram_hog,medium,42,java,rss big,0"; done; } > "$STATE_DIR/events.csv"
D_VIEW=alerts D_TOP=0; has "history: repeats merged" "$(draw 24 100)" "(x3; sent 0)"
D_TOP=500; D_H=24 D_W=100; dash_draw; check "history: scroll is clamped" 0 "$D_TOP"
printf '123 1 Web Content\n' > "$STATE_DIR/held"
has "paused names keep their spaces" "$(held_text)" "123 (Web Content)"
has "history: paused list" "$(draw 24 100)" "Paused by you: 123 (Web Content)"
rm -f "$STATE_DIR/held"; D_VIEW=main

# leftovers: only real shells are skipped
mkdir -p "$T/fp/500"
echo "500 (shotwell) S 1 500 500 34816 0 0 0 0 0 0 7 7 0 0 20 0 1 0 999" > "$T/fp/500/stat"
printf 'Name:\tshotwell\nUid:\t%s\nVmRSS:\t9 kB\n' "$(id -u)" > "$T/fp/500/status"
has "leftover: shotwell is not a shell" "$(SNITCHD_PROC="$T/fp" leftover_list)" "shotwell"

# ---- navigation: the cursor is always on screen, grid arrows cross boxes
SNITCHD_PROC=$real_proc; PROC=$real_proc
D_ASK="" D_VIEW=main D_FILTER=all D_SEARCH="" D_MOVED=1 D_H=36 D_W=126; dash_collect; dash_draw
D_PANE=cpu D_PANE_IDX=0; D_SEL_PID=${D_CPU_ROWS[$((${#D_CPU_ROWS[@]} - 1))]%%$'\t'*}; dash_reselect; dash_draw
has "live: cursor visible below the fold" "$D_FRAME" "$D_PTR$D_SEL_PID"
D_VIEW=processes D_PROC_MODE=grid D_GRID_COLS=3
D_Q_R=($'11\t') D_Q_S=($'21\t' $'22\t') D_Q_I=($'31\t') D_Q_TZ=()
D_QBOX=R D_Q_IDX_R=0 D_Q_IDX_S=0 D_Q_IDX_I=0; dash_quad_sync
walk=""; for _ in 1 2 3 4; do dash_key down; walk+="$D_QBOX:$D_SEL_PID "; done
check "grid: down walks every card, box after box" "S:21 S:22 I:31 I:31 " "$walk"
walk=""; for _ in 1 2 3; do dash_key up; walk+="$D_QBOX:$D_SEL_PID "; done
check "grid: up walks back" "S:22 S:21 R:11 " "$walk"
dash_key right; check "grid: right changes screen" settings "$D_VIEW"
dash_key left; dash_key left; check "left: previous screen" alerts "$D_VIEW"
D_VIEW=actions; dash_key right; check "right: tabs wrap, skipping report and help" main "$D_VIEW"
D_VIEW=help; dash_key left; check "left from help: back into the tabs" actions "$D_VIEW"

# ---- hardening
config_check EMAIL_TO '-Cfoo@bar.com'; check "email: leading dash refused" 1 $?
msmtp() { printf '%s|' "$@" > "$T/msmtp.args"; cat > /dev/null; }
EMAIL_TO=a@b.com; notify_email "x"; check "email: address cannot be read as an option" "--|a@b.com|" "$(cat "$T/msmtp.args")"
for f in "kill_log 1 x y" "hold_edit 1"; do
  check "state folder private after ${f%% *}" 700 "$(umask 022; STATE_DIR="$T/s-${f%% *}"; $f >/dev/null 2>&1; stat -c %a "$STATE_DIR")"
done
bash -c 'trap "" TERM; exec sleep 60' & w4=$!; sleep 0.3
D_ASK="" D_PAUSED=1 D_WAIT="$w4 $(proc_start_time "$w4") sleep" D_WAIT_SIG=TERM D_WAIT_UNTIL=0
{ dash_refresh; IFS= read -r left || left=""; } <<< yyy
has "a question that pops up by itself is asked" "$D_ASK_TEXT" "SIGKILL"
check "keys typed before it are thrown away" "" "$left"
D_ASK="" D_ASK_TEXT="" D_PAUSED=0; kill -KILL "$w4" 2>/dev/null; wait "$w4" 2>/dev/null

# ---- history charts
printf 'timestamp,cpu_pct\na,0\nb,50\nc,100\n' > "$T/spark.csv"
check "sparkline: draws from a log, no awk error" "▁▅█" "$(dash_spark "$T/spark.csv" 2 2>&1)"

# ---- card and history fit
D_VIEW=main D_ASK="" D_EDIT=0 D_TRANS=0 D_LIVE=0 D_SPARK_CPU="▁▅█▁▅▇▅▂"
D_MEM=$'total_kb=16384000\nused_kb=11796480\navail_kb=4587520\navail_pct=28\nswap_total_kb=4194304\nswap_used_kb=943718\nswap_used_pct=22'
frame=$(draw 40 132); gib 11796480 g
has "wide: used RAM keeps its unit" "$frame" " ${g}G"
hasnt "wide: no CPU chart beside disk wait" "$(grep -F 'Disk wait' <<< "$frame")" "▇"
mkdir -p "$STATE_DIR"; printf 'timestamp,rule,severity,pid,comm,detail,notified\n2026-01-01T00:00:00,zombie,medium,7,thumbnailer,x,1\n' > "$STATE_DIR/events.csv"
D_VIEW=alerts
has "history: full process name when there is room" "$(draw 40 132)" "thumbnailer"
check "history: still fits 80 columns" yes "$([ "$(widest "$(draw 24 80)")" -le 80 ] && echo yes || echo no)"
D_VIEW=main D_SPARK_CPU=""

# ---- themes
themes=""; for t in "${DASH_THEMES[@]}"; do themes+="${t%% *} "; done
check "themes: the config accepts exactly the ones that exist" "" \
  "$(for t in $themes; do config_check DASH_THEME "$t" || echo "$t refused"; done; for t in "" nope 'nord;id' Nord; do ! config_check DASH_THEME "$t" || echo "$t accepted"; done)"
check "themes: every one has all its colours" "" \
  "$(for t in "${DASH_THEMES[@]}"; do read -r -a a <<< "$t"; [ "${#a[@]}" = 12 ] || echo "${a[0]}: ${#a[@]}"; done)"
theme_as() { DASH_THEME=$1 COLORTERM=${2:-} NO_COLOR="" SNITCHD_DASH_COLOR=1; dash_theme; }
check "themes: 24-bit colour when the terminal has it" $'\e[0;38;2;236;239;244;48;2;46;52;64m' "$(theme_as nord truecolor; printf '%s' "$C_0")"
check "themes: nearest of 256 colours otherwise" $'\e[0;38;5;255;48;5;237m' "$(theme_as nord; printf '%s' "$C_0")"
check "themes: an unknown name in the file falls back" "$(theme_as snitchd truecolor; printf '%s' "$C_0$C_T")" "$(theme_as bogus truecolor; printf '%s' "$C_0$C_T")"
check "themes: NO_COLOR stays plain" "" "$(theme_as nord truecolor; NO_COLOR=1; dash_theme; printf '%s' "$C_0$C_T$C_SEL$C_TAB")"
check "themes: a bad name never stops sampling" 0 "$(printf 'DASH_THEME=bogus\n' > "$T/badconf"; chmod 600 "$T/badconf"; (CONFIG_FILE="$T/badconf"; load_config) >/dev/null 2>&1; echo $?)"
has "themes: the screen starts in the theme's own colours" "$(theme_as nord truecolor; draw 24 80)" $'48;2;46;52;64m'
has "themes: the logo's eye is the theme's accent" "$(theme_as nord truecolor; draw 40 126)" $'48;2;136;192;208m'
has "themes: the logo is the theme's brand colour" "$(theme_as nord truecolor; draw 40 126)" $'38;2;180;142;173m'
row=$(theme_as nord truecolor; D_VIEW=processes D_PROC_MODE=table D_SEL=0; dash_collect; D_SEL=0; draw 30 100 | grep -aF '[KILL]')
check "themes: only the selected row has a loud kill button" 1 "$(grep -acF "$(theme_as nord truecolor; printf '%s' "$C_KILL")[KILL]" <<< "$row")"
D_VIEW=main; dash_save DASH_THEME snitchd
dash_key T; check "key T: next theme, saved" dracula "$(load_config; echo "$DASH_THEME")"
D_VIEW=settings; pick DASH_THEME
has "settings: theme by name" "$(draw 40 80)" "dracula"
dash_key space; check "settings: space picks the next theme" nord "$DASH_THEME"
dash_key '-'; check "settings: minus goes back" dracula "$DASH_THEME"
dash_key enter; check "settings: Enter picks the next theme" nord "$DASH_THEME"
dash_key r; check "settings: r restores the default theme" snitchd "$DASH_THEME"
dash_key '-'; check "themes: the list wraps around" "${DASH_THEMES[-1]%% *}" "$DASH_THEME"; dash_key r
D_VIEW=main

printf 'dashboard tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
