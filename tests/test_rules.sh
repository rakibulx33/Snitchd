#!/usr/bin/env bash
# Tests: config, CSV logging, notify, rules and cool-down, daily report, sample, kill, cron.
# Everything runs on a fake /proc and a temporary state folder, with SNITCHD_DRY_RUN=1 (nothing is sent).
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../lib/common.sh
. "$ROOT/lib/common.sh"
for m in mem proc cpu notify rules report; do
  # shellcheck disable=SC1090
  . "$ROOT/lib/$m.sh"
done
# shellcheck source=../bin/snitchd
. "$ROOT/bin/snitchd"      # only defines the functions (it does not run main when sourced)

pass=0
fail=0
assert_eq() {
  local name="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf 'FAIL %s\n  expected: %s\n  actual:   %s\n' "$name" "$expected" "$actual"
  fi
}
assert_has() {   # assert_has "name" "text" "must contain this"
  if [[ "$2" == *"$3"* ]]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf 'FAIL %s\n  missing: %s\n  in:      %s\n' "$1" "$3" "$2"
  fi
}
assert_not_has() {
  if [[ "$2" != *"$3"* ]]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf 'FAIL %s\n  should not contain: %s\n  in: %s\n' "$1" "$3" "$2"
  fi
}

T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

# a fresh state folder, default config, dry-run on
reset_state() {
  STATE_DIR="$T/state"
  rm -rf "$STATE_DIR"
  state_init
  config_defaults
  SNITCHD_DRY_RUN=1
  SAMPLE_MEM="" SAMPLE_TOP_MEM="" SAMPLE_TOP_CPU="" SAMPLE_ZOMBIES="" SAMPLE_CPU_PCT="" SAMPLE_PREV_CPU_PCT=""
}
healthy_mem() {
  SAMPLE_MEM=$'total_kb=1000000\nused_kb=500000\navail_kb=500000\navail_pct=50.0\nswap_total_kb=0\nswap_used_kb=0\nswap_used_pct=0.0'
}
events_count() {
  [ -s "$STATE_DIR/events.csv" ] || { echo 0; return; }
  awk 'END { print NR - 1 }' "$STATE_DIR/events.csv"
}
event_field() {   # event_field ROW FIELD: row 1 = first event
  awk -F, -v r="$(( $1 + 1 ))" -v f="$2" 'NR == r { print $f }' "$STATE_DIR/events.csv"
}

# a small fake /proc: init, a shell, a big process and a zombie
mk_proc_entry() {   # mk_proc_entry DIR PID COMM STATE PPID RSS_KB
  local base="$1" pid="$2" comm="$3" state="$4" ppid="$5" rss="$6"
  mkdir -p "$base/$pid"
  printf '%s (%s) %s %s %s %s 0 -1 0 0 0 0 0 10 5 0 0 20 0 1 0 100 0 0\n' "$pid" "$comm" "$state" "$ppid" "$pid" "$pid" > "$base/$pid/stat"
  {
    printf 'Name:\t%s\nState:\t%s\nPid:\t%s\nPPid:\t%s\n' "$comm" "$state" "$pid" "$ppid"
    printf 'Uid:\t%s\t%s\t%s\t%s\n' "$(id -u)" "$(id -u)" "$(id -u)" "$(id -u)"
    [ "$rss" -gt 0 ] && printf 'VmRSS:\t%s kB\n' "$rss"
  } > "$base/$pid/status"
}
mk_proc() {
  local p="$1"
  mkdir -p "$p"
  printf 'MemTotal:        1000000 kB\nMemFree:          300000 kB\nMemAvailable:     500000 kB\nBuffers:           10000 kB\nCached:           100000 kB\nSwapTotal:        200000 kB\nSwapFree:         100000 kB\n' > "$p/meminfo"
  printf 'cpu  100 0 50 800 50 0 0 0 0 0\ncpu0 100 0 50 800 50 0 0 0 0 0\nctxt 5000\n' > "$p/stat"
  printf '0.50 0.40 0.30 1/50 99\n' > "$p/loadavg"
  mk_proc_entry "$p" 1 init S 0 1000
  mk_proc_entry "$p" 10 bash S 1 2000
  mk_proc_entry "$p" 11 bigproc S 10 300000
  mk_proc_entry "$p" 12 zomb Z 10 0
}
mk_proc "$T/proc"

# ------------------------------------------------------------------ config

reset_state
CONFIG_FILE="$T/missing.conf"
out=$( (load_config; echo "$CPU_MAX_PCT $ALERT_COOLDOWN_MIN") 2>&1 )
assert_eq "config: no file means defaults" "90 60" "$out"

CONFIG_FILE="$T/test.conf"
printf 'CPU_MAX_PCT=75   # a comment\nTELEGRAM_BOT_TOKEN="abc"\n' > "$CONFIG_FILE"
chmod 600 "$CONFIG_FILE"
out=$( (load_config; echo "$CPU_MAX_PCT $TELEGRAM_BOT_TOKEN $MEM_AVAIL_MIN_PCT") 2>&1 )
assert_eq "config: file overrides defaults, others stay" "75 abc 10" "$out"

chmod 644 "$CONFIG_FILE"
out=$( (load_config) 2>&1 ); rc=$?
assert_eq "config: readable by others is refused (exit code)" "1" "$rc"
assert_has "config: readable by others is refused (message)" "$out" "chmod 600"
chmod 640 "$CONFIG_FILE"
out=$( (load_config) 2>&1 ); rc=$?
assert_eq "config: group-readable is refused too" "1" "$rc"

printf 'CPU_MAX_PCT=abc\n' > "$CONFIG_FILE"; chmod 600 "$CONFIG_FILE"
out=$( (load_config) 2>&1 ); rc=$?
assert_eq "config: bad number is refused" "1" "$rc"
assert_has "config: bad number message names the key" "$out" "CPU_MAX_PCT"

# ------------------------------------------------------------------ log_row

reset_state
log_row events.csv "t1,rule,high,1,x,d,1"
log_row events.csv "t2,rule,high,2,y,d,0"
assert_eq "log_row: header written once, then rows" "3" "$(awk 'END { print NR }' "$STATE_DIR/events.csv")"
assert_eq "log_row: header is the expected header" "timestamp,rule,severity,pid,comm,detail,notified" "$(awk 'NR == 1' "$STATE_DIR/events.csv")"
log_row memory.csv "t1,1,2,3,4,5,6,7,x,9"
assert_eq "log_row: each file has its own header" "timestamp,total_kb,used_kb,avail_kb,avail_pct,swap_used_kb,swap_used_pct,top_pid,top_comm,top_rss_kb" "$(awk 'NR == 1' "$STATE_DIR/memory.csv")"
assert_eq "csv_clean removes commas and newlines" "a b c" "$(csv_clean $'a,b\nc')"

# ------------------------------------------------------------------ notify

reset_state
out=$(notify "hello")
assert_eq "notify: dry run prints instead of sending" "[dry-run] hello" "$out"

SNITCHD_DRY_RUN=0
TELEGRAM_ENABLED=0; EMAIL_ENABLED=0
out=$(notify "hello" 2>&1); rc=$?
assert_eq "notify: no channel configured fails" "1" "$rc"
assert_has "notify: no channel message" "$out" "no notification channel"

# a fake curl records its input and answers with the HTTP code we choose
mkdir -p "$T/bin"
cat > "$T/bin/curl" <<'EOF'
#!/usr/bin/env bash
cat > "$FAKE_CURL_STDIN"
printf '%s\n' "$@" > "$FAKE_CURL_ARGS"
printf '%s' "${FAKE_CURL_CODE:-200}"
EOF
chmod +x "$T/bin/curl"
OLD_PATH="$PATH"
PATH="$T/bin:$PATH"
export FAKE_CURL_STDIN="$T/curl.stdin" FAKE_CURL_ARGS="$T/curl.args"
TELEGRAM_ENABLED=1; TELEGRAM_BOT_TOKEN="SECRET123"; TELEGRAM_CHAT_ID="42"
FAKE_CURL_CODE=200; export FAKE_CURL_CODE
notify "hi there" >/dev/null 2>&1; rc=$?
assert_eq "notify: telegram HTTP 200 means success" "0" "$rc"
assert_has "notify: chat id is sent" "$(cat "$FAKE_CURL_ARGS")" "chat_id=42"
assert_has "notify: text is sent" "$(cat "$FAKE_CURL_ARGS")" "text=hi there"
assert_not_has "notify: bot token is NOT on the command line" "$(cat "$FAKE_CURL_ARGS")" "SECRET123"
assert_has "notify: url with token is on stdin" "$(cat "$FAKE_CURL_STDIN")" "botSECRET123/sendMessage"
FAKE_CURL_CODE=500; export FAKE_CURL_CODE
notify "hi there" >/dev/null 2>&1; rc=$?
assert_eq "notify: telegram HTTP 500 means failure" "1" "$rc"

# a failed send keeps notified=0, does not start the cool-down, and is tried again next time
reset_state
SNITCHD_DRY_RUN=0; TELEGRAM_ENABLED=1; TELEGRAM_BOT_TOKEN="SECRET123"; TELEGRAM_CHAT_ID="42"
healthy_mem
SAMPLE_MEM=$'avail_pct=5.0\nswap_total_kb=0\nswap_used_pct=0.0'
SAMPLE_TOP_MEM=$'4120\t100000\tchrome'
FAKE_CURL_CODE=500; export FAKE_CURL_CODE
rules_check >/dev/null 2>&1
assert_eq "retry: failed send logs notified=0" "0" "$(event_field 1 7)"
assert_eq "retry: failed send does not start the cool-down" "no" "$([ -e "$STATE_DIR/cooldown/low_memory" ] && echo yes || echo no)"
FAKE_CURL_CODE=200; export FAKE_CURL_CODE
rules_check >/dev/null 2>&1
assert_eq "retry: next sample sends it" "1" "$(event_field 2 7)"
assert_eq "retry: cool-down starts after the successful send" "yes" "$([ -e "$STATE_DIR/cooldown/low_memory" ] && echo yes || echo no)"
PATH="$OLD_PATH"

# ------------------------------------------------------------------ rules and cool-down

reset_state
healthy_mem
SAMPLE_TOP_MEM=$'4120\t100000\tchrome'; SAMPLE_CPU_PCT=10; SAMPLE_PREV_CPU_PCT=10
out=$(rules_check)
assert_eq "rules: a healthy machine makes no message" "" "$out"
assert_eq "rules: a healthy machine makes no event" "0" "$(events_count)"

# low_memory
reset_state
SAMPLE_MEM=$'avail_pct=5.0\nswap_total_kb=0\nswap_used_pct=0.0'
SAMPLE_TOP_MEM=$'4120\t1500000\tchrome'     # about 1.4 GiB: big, but under the ram_hog limit
out=$(rules_check)
assert_has "low_memory: message title" "$out" "LOW MEMORY"
assert_has "low_memory: names the biggest process" "$out" "chrome (pid 4120)"
assert_has "low_memory: tells the fix" "$out" "Fix: snitchd kill 4120"
assert_eq "low_memory: event rule" "low_memory" "$(event_field 1 2)"
assert_eq "low_memory: event severity" "high" "$(event_field 1 3)"
assert_eq "low_memory: event pid" "4120" "$(event_field 1 4)"
assert_eq "low_memory: first event was notified" "1" "$(event_field 1 7)"
out=$(rules_check)
assert_eq "cool-down: second run inside the window sends nothing" "" "$out"
assert_eq "cool-down: but the event is still logged" "2" "$(events_count)"
assert_eq "cool-down: suppressed event has notified=0" "0" "$(event_field 2 7)"
touch -d '2 hours ago' "$STATE_DIR/cooldown/low_memory"
out=$(rules_check)
assert_has "cool-down: after the window the alert is sent again" "$out" "LOW MEMORY"
assert_eq "cool-down: third event was notified" "1" "$(event_field 3 7)"
SAMPLE_MEM=$'avail_pct=10.0\nswap_total_kb=0\nswap_used_pct=0.0'
n=$(events_count)
rules_check >/dev/null
assert_eq "low_memory: exactly at the limit is not an alert" "$n" "$(events_count)"

# swap_pressure
reset_state
SAMPLE_MEM=$'avail_pct=50.0\nswap_total_kb=1000\nswap_used_pct=80.0'
SAMPLE_TOP_MEM=$'4120\t100000\tchrome'
out=$(rules_check)
assert_has "swap: message title" "$out" "SWAP PRESSURE"
assert_eq "swap: severity" "medium" "$(event_field 1 3)"
reset_state
SAMPLE_MEM=$'avail_pct=50.0\nswap_total_kb=0\nswap_used_pct=0.0'
out=$(rules_check)
assert_eq "swap: a machine without swap never alerts" "" "$out"

# cpu_high needs two samples in a row
reset_state
healthy_mem
SAMPLE_TOP_CPU=$'55\t99.0\tcpu_burner'
SAMPLE_CPU_PCT=95; SAMPLE_PREV_CPU_PCT=20
out=$(rules_check)
assert_eq "cpu_high: one high sample is not enough" "" "$out"
SAMPLE_PREV_CPU_PCT=""
out=$(rules_check)
assert_eq "cpu_high: no previous sample is not enough" "" "$out"
SAMPLE_PREV_CPU_PCT=96
out=$(rules_check)
assert_has "cpu_high: two high samples alert" "$out" "HIGH CPU"
assert_has "cpu_high: names the busiest process" "$out" "cpu_burner (pid 55) at 99.0%"
assert_eq "cpu_high: event rule" "cpu_high" "$(event_field 1 2)"
SAMPLE_CPU_PCT=90; SAMPLE_PREV_CPU_PCT=90
n=$(events_count)
rules_check >/dev/null
assert_eq "cpu_high: exactly at the limit is not an alert" "$n" "$(events_count)"

# ram_hog
reset_state
healthy_mem
SAMPLE_TOP_MEM=$'77\t3000000\thog'
out=$(rules_check)
assert_has "ram_hog: message title" "$out" "RAM HOG"
assert_eq "ram_hog: event rule" "ram_hog" "$(event_field 1 2)"
reset_state
healthy_mem
SAMPLE_TOP_MEM=$'77\t1000000\tbigish'
out=$(rules_check)
assert_eq "ram_hog: under the limit is fine" "" "$out"

# zombie: the same PID in two samples in a row, one message per cool-down window
reset_state
healthy_mem
SAMPLE_ZOMBIES=$'4127\t4120\tzombie_maker\tbash'
out=$(rules_check)
assert_eq "zombie: first sighting makes no alert" "" "$out"
assert_eq "zombie: first sighting is remembered" "4127" "$(cat "$STATE_DIR/seen_zombies")"
out=$(rules_check)
assert_has "zombie: second sighting alerts" "$out" "ZOMBIE SPOTTED"
assert_has "zombie: names the zombie" "$out" "pid 4127 (zombie_maker)"
assert_has "zombie: names the parent" "$out" "pid 4120 (bash)"
assert_has "zombie: fix is to kill the parent" "$out" "Fix: snitchd kill 4120"
assert_eq "zombie: severity" "low" "$(event_field 1 3)"
out=$(rules_check)
assert_eq "zombie: third sighting inside the window sends nothing" "" "$out"
SAMPLE_ZOMBIES=""
rules_check >/dev/null
assert_eq "zombie: gone zombie clears the memory" "" "$(cat "$STATE_DIR/seen_zombies")"
SAMPLE_ZOMBIES=$'9000\t1\tbrief\tinit'
out=$(rules_check)
assert_eq "zombie: a different, brand-new zombie is not an alert yet" "" "$out"

# ------------------------------------------------------------------ daily report

reset_state
day=$(today)
{
  log_header memory.csv
  printf '%s\n' "1999-01-01T10:00:00,1000,990,10,1.0,0,0.0,1,old,100" \
    "${day}T10:00:00,1000,500,500,50.0,0,0.0,1,chrome,100" \
    "${day}T11:00:00,1000,900,100,10.0,0,0.0,1,chrome,100" \
    "${day}T12:00:00,1000,700,300,30.0,0,0.0,2,code,100"
} > "$STATE_DIR/memory.csv"
{
  log_header cpu.csv
  printf '%s\n' "${day}T10:00:00,10.0,0,0,0,0,1,x,1" "${day}T11:00:00,50.0,0,0,0,0,1,x,1" "${day}T12:00:00,30.0,0,0,0,0,1,x,1"
} > "$STATE_DIR/cpu.csv"
{
  log_header events.csv
  printf '%s\n' "${day}T11:00:00,zombie,low,4127,zombie_maker,parent 4120,1" \
    "${day}T11:05:00,zombie,low,4127,zombie_maker,parent 4120,0" \
    "${day}T11:00:00,low_memory,high,1,chrome,x,1"
} > "$STATE_DIR/events.csv"
out=$(report_build "$day")
assert_has "report: title" "$out" "snitchd daily report"
assert_has "report: memory average and peak (only today's rows)" "$out" "Memory       avg 70.0% used · peak 90.0% at 11:00"
assert_has "report: cpu average and peak" "$out" "CPU          avg 30.0% · peak 50.0% at 11:00"
assert_has "report: zombies are counted by distinct pid" "$out" "1 zombie seen"
assert_has "report: only sent alerts are counted" "$out" "2 sent (low_memory ×1, zombie ×1)"
assert_has "report: most wanted process" "$out" "chrome — top RAM user in 2 of 3 samples"
out=$(report_build "1980-01-01")
assert_has "report: a day without samples says so" "$out" "No samples"

# once per day, never before the report hour, and not marked when the send failed
DAILY_REPORT_HOUR=0
out=$(maybe_daily_report)
assert_has "daily: first call after the hour sends the report" "$out" "daily report"
maybe_daily_report >/dev/null
assert_eq "daily: last_report holds today's date" "$day" "$(cat "$STATE_DIR/last_report")"
out=$(maybe_daily_report)
assert_eq "daily: second call the same day sends nothing" "" "$out"
rm -f "$STATE_DIR/last_report"
DAILY_REPORT_HOUR=24
out=$(maybe_daily_report)
assert_eq "daily: before the report hour sends nothing" "" "$out"
DAILY_REPORT_HOUR=0; SNITCHD_DRY_RUN=0; TELEGRAM_ENABLED=0
maybe_daily_report >/dev/null 2>&1
assert_eq "daily: a failed send does not mark the day as done" "no" "$([ -e "$STATE_DIR/last_report" ] && echo yes || echo no)"
SNITCHD_DRY_RUN=1

# ------------------------------------------------------------------ snitchd sample on a fake /proc

run_snitchd() {   # run_snitchd ARGS...  (real process, fake /proc, test state folder)
  SNITCHD_PROC="$T/proc" SNITCHD_STATE="$T/state" SNITCHD_CONFIG="$T/none.conf" \
    SNITCHD_DRY_RUN=1 SNITCHD_SAMPLE_SECS="${SECS:-0}" bash "$ROOT/bin/snitchd" "$@"
}
reset_state
run_snitchd sample >/dev/null 2>&1; rc=$?
assert_eq "sample: exit code 0" "0" "$rc"
assert_eq "sample: memory.csv has header + 1 row" "2" "$(awk 'END { print NR }' "$STATE_DIR/memory.csv")"
assert_eq "sample: memory.csv row values (avail 50%, swap 50%, top = bigproc)" "1000000,500000,500000,50.0,100000,50.0,11,bigproc,300000" \
  "$(awk -F, 'NR == 2 { print $2 "," $3 "," $4 "," $5 "," $6 "," $7 "," $8 "," $9 "," $10 }' "$STATE_DIR/memory.csv")"
assert_eq "sample: procs.csv (4 procs, 3 sleeping, 1 zombie)" "4,0,3,0,0,1" \
  "$(awk -F, 'NR == 2 { print $2 "," $3 "," $4 "," $5 "," $6 "," $7 }' "$STATE_DIR/procs.csv")"
assert_eq "sample: cpu.csv has 9 columns and the load values" "9 0.50,0.40,0.30" \
  "$(awk -F, 'NR == 2 { print NF " " $3 "," $4 "," $5 }' "$STATE_DIR/cpu.csv")"
assert_eq "sample: first sample, no alert events" "0" "$(events_count)"
out=$(run_snitchd sample 2>&1)
assert_has "sample: zombie seen in two samples in a row sends the alert" "$out" "ZOMBIE SPOTTED"
assert_eq "sample: second sample adds a row" "3" "$(awk 'END { print NR }' "$STATE_DIR/memory.csv")"
assert_eq "sample: the headers are written only once" "1" "$(grep -c '^timestamp' "$STATE_DIR/memory.csv")"

# two overlapping runs must never corrupt the CSV files (flock)
reset_state
SECS=1 run_snitchd sample >/dev/null 2>&1 &
SECS=1 run_snitchd sample >/dev/null 2>&1 &
SECS=1 run_snitchd sample >/dev/null 2>&1 &
wait
assert_eq "flock: three overlapping samples write exactly one row" "2" "$(awk 'END { print NR }' "$STATE_DIR/memory.csv")"
assert_eq "flock: cpu.csv also has exactly one row" "2" "$(awk 'END { print NR }' "$STATE_DIR/cpu.csv")"

# the commands that read only
reset_state
out=$(run_snitchd status 2>&1)
assert_has "status: memory line" "$out" "memory    "
assert_has "status: zombie line" "$out" "zombie    pid 12 (zomb) parent 10 (bash)"
assert_has "status: top ram" "$out" "bigproc"
out=$(run_snitchd zombies 2>&1)
assert_has "zombies: lists the zombie and its parent" "$out" "zomb"
out=$(run_snitchd top --mem 2 2>&1)
assert_has "top --mem: biggest first" "$(printf '%s\n' "$out" | awk 'NR == 2')" "bigproc"
out=$(run_snitchd bogus 2>&1); rc=$?
assert_eq "unknown command fails" "1" "$rc"
out=$(run_snitchd 2>&1); rc=$?
assert_eq "no command prints the usage and succeeds" "0" "$rc"
# a copy without lib/dash.sh, so the real dashboard (it waits for a key) never starts in a test
mkdir -p "$T/nodash/lib"; cp -r "$ROOT/bin" "$T/nodash/"
for f in "$ROOT"/lib/*.sh; do [ "${f##*/}" = dash.sh ] || cp "$f" "$T/nodash/lib/"; done
out=$(ROOT="$T/nodash" run_snitchd dashboard 2>&1); rc=$?
assert_eq "dashboard without lib/dash.sh fails" "1" "$rc"
assert_has "dashboard without lib/dash.sh says why" "$out" "not available"

# a config that other users can read stops snitchd
printf 'CPU_MAX_PCT=80\n' > "$T/loose.conf"; chmod 644 "$T/loose.conf"
out=$(SNITCHD_CONFIG="$T/loose.conf" SNITCHD_PROC="$T/proc" SNITCHD_STATE="$T/state" bash "$ROOT/bin/snitchd" sample 2>&1); rc=$?
assert_eq "snitchd refuses to start with a world-readable config" "1" "$rc"

# ------------------------------------------------------------------ snitchd kill

out=$( (cmd_kill 1) 2>&1 ); rc=$?
assert_eq "kill: refuses pid 1 (exit)" "1" "$rc"
assert_has "kill: refuses pid 1 (message)" "$out" "refusing"
out=$( (cmd_kill 0) 2>&1 ); rc=$?
assert_eq "kill: refuses pid 0 (a whole process group)" "1" "$rc"
out=$( (cmd_kill abc) 2>&1 ); rc=$?
assert_eq "kill: refuses a non-number" "1" "$rc"
out=$( (cmd_kill 999999) 2>&1 ); rc=$?
assert_eq "kill: refuses a pid that does not exist" "1" "$rc"
out=$( (SNITCHD_PROC="$T/proc"; cmd_kill 12) 2>&1 </dev/null ); rc=$?
assert_eq "kill: refuses a zombie (exit)" "1" "$rc"
assert_has "kill: zombie message says it is a zombie" "$out" "is a zombie"
assert_has "kill: zombie message points to the parent" "$out" "pid 10 (bash)"
out=$( (cmd_kill "$$") 2>&1 ); rc=$?
assert_eq "kill: refuses snitchd itself" "1" "$rc"

# a real process: answering n keeps it alive, answering y ends it with SIGTERM
reset_state
sleep 300 & spid=$!
out=$( (unset SNITCHD_PROC; PROC=/proc; printf 'n\n' | cmd_kill "$spid") 2>&1 ); rc=$?
assert_eq "kill: answering n cancels (exit 1)" "1" "$rc"
assert_eq "kill: answering n leaves the process running" "yes" "$(kill -0 "$spid" 2>/dev/null && echo yes || echo no)"
out=$( (unset SNITCHD_PROC; PROC=/proc; printf 'y\n' | cmd_kill "$spid") 2>&1 ); rc=$?
assert_eq "kill: answering y succeeds" "0" "$rc"
assert_has "kill: says the process is gone" "$out" "is gone"
wait "$spid" 2>/dev/null; wrc=$?
assert_eq "kill: the process ended by SIGTERM (exit status 143)" "143" "$wrc"
assert_has "kill: the actions are logged in events.csv" "$(cat "$STATE_DIR/events.csv")" ",kill,info,$spid,sleep,SIGTERM,0"

# ------------------------------------------------------------------ cron lines

line=$( (SAMPLE_INTERVAL_MIN=5; STATE_DIR=/var/s; ROOT=/opt/snitchd; cron_line) )
assert_has "cron: runs every N minutes" "$line" "*/5 * * * *"
assert_has "cron: uses the absolute path of snitchd" "$line" '"/opt/snitchd/bin/snitchd" sample'
assert_has "cron: carries the tag used to remove it again" "$line" "# snitchd-sample"
kept=$(printf '0 1 * * * backup.sh\n%s\n' "$line" | cron_strip)
assert_eq "cron: strip removes only our line" "0 1 * * * backup.sh" "$kept"
assert_eq "cron: strip on an empty crontab does not fail" "" "$(printf '' | cron_strip)"

# ------------------------------------------------------------------ regressions

# several zombies share one message, so only one event row may count as a sent alert
reset_state
healthy_mem
SAMPLE_ZOMBIES=$'101\t50\ta\tp\n102\t50\tb\tp\n103\t50\tc\tp'
rules_check >/dev/null
rules_check >/dev/null
assert_eq "zombies: every zombie still gets an event row" "3" "$(events_count)"
assert_eq "zombies: one message counts as one sent alert" "1" "$(awk -F, 'NR > 1 && $7 == 1 { n++ } END { print n + 0 }' "$STATE_DIR/events.csv")"
log_row memory.csv "$(now_iso),1,1,1,50.0,0,0.0,1,x,1"
out=$(report_build)
assert_has "zombies: report counts one alert" "$out" "1 sent (zombie ×1)"
assert_has "zombies: report still counts three zombies" "$out" "3 zombies seen"

# a leading zero must not be read as an octal number
CONFIG_FILE="$T/zero.conf"
printf 'PROC_RSS_MAX_MB=0900\nDAILY_REPORT_HOUR=08\nALERT_COOLDOWN_MIN=009\n' > "$CONFIG_FILE"; chmod 600 "$CONFIG_FILE"
out=$( (load_config; echo "$PROC_RSS_MAX_MB $DAILY_REPORT_HOUR $ALERT_COOLDOWN_MIN") 2>&1 )
assert_eq "config: leading zeros are read as decimal" "900 8 9" "$out"
reset_state
healthy_mem
SAMPLE_TOP_MEM=$'77\t3000000\thog'
out=$( (load_config; rules_check) 2>&1 )
assert_has "config: ram_hog works with a leading zero limit" "$out" "RAM HOG"

# the installer must create the config where snitchd reads it, even with XDG_CONFIG_HOME set
# (only the CONF_DIR line is evaluated: running install.sh here could change the real crontab)
installed=$(HOME=/h XDG_CONFIG_HOME=/x bash -c "$(grep '^CONF_DIR=' "$ROOT/install.sh")"$'\n''echo "$CONF_DIR/snitchd.conf"')
read_from=$(HOME=/h XDG_CONFIG_HOME=/x SNITCHD_CONFIG="" bash -c '. "$1"; echo "$CONFIG_FILE"' _ "$ROOT/lib/common.sh")
assert_eq "install: config goes where snitchd reads it" "$read_from" "$installed"

# ------------------------------------------------------------------ snitchd config get / set (version 2)

CF="$T/cfg/snitchd.conf"
cfg() { SNITCHD_CONFIG="$CF" SNITCHD_STATE="$T/state" bash "$ROOT/bin/snitchd" config "$@" 2>&1; }
cfg_set() { printf '%s' "$2" | cfg set "$1"; }
cfg_value() { cfg get | grep "^$1=" ; }

cfg_set CPU_MAX_PCT 75.5 >/dev/null; rc=$?
assert_eq "config set: a good value is accepted" "0" "$rc"
assert_eq "config set: and read back" "CPU_MAX_PCT=75.5" "$(cfg_value CPU_MAX_PCT)"
assert_eq "config set: the file is private" "600" "$(stat -c %a "$CF")"
cfg_set CPU_MAX_PCT 80 >/dev/null
assert_eq "config set: one line per key" "1" "$(grep -c '^CPU_MAX_PCT=' "$CF")"
before=$(cat "$CF")
for bad in "CPU_MAX_PCT|101" "CPU_MAX_PCT|abc" "CPU_MAX_PCT|1; touch $T/pwned" "CPU_MAX_PCT|"$'80\ntouch '"$T/pwned" \
           "SAMPLE_INTERVAL_MIN|0" "SAMPLE_INTERVAL_MIN|60" "DAILY_REPORT_HOUR|24" "TELEGRAM_ENABLED|2" \
           "TELEGRAM_BOT_TOKEN|\$(touch $T/pwned)" "EMAIL_TO|a@b.com\"; touch $T/pwned; \"" "PATH|/tmp" "NOPE|1"; do
  cfg_set "${bad%%|*}" "${bad#*|}" >/dev/null; rc=$?
  assert_eq "config set refuses $bad" "1" "$rc"
done
assert_eq "config set: refused values leave the file unchanged" "$before" "$(cat "$CF")"
assert_eq "config set: nothing was run" "no" "$([ -e "$T/pwned" ] && echo yes || echo no)"
assert_eq "config get: token not set" "TELEGRAM_BOT_TOKEN=not set" "$(cfg_value TELEGRAM_BOT_TOKEN)"
cfg_set TELEGRAM_BOT_TOKEN "123456:secret_Part-1" >/dev/null
assert_eq "config get: token only as set" "TELEGRAM_BOT_TOKEN=set" "$(cfg_value TELEGRAM_BOT_TOKEN)"
assert_not_has "config get: the token is never printed" "$(cfg get)" "secret_Part"
assert_eq "config set: a negative chat id is fine" "0" "$(cfg_set TELEGRAM_CHAT_ID -100123 >/dev/null; echo $?)"
assert_eq "config: unknown action fails" "1" "$(cfg bogus >/dev/null; echo $?)"

# a new interval rewrites the cron line (crontab is replaced by a function: the real one is never touched)
printf '*/5 * * * * old sample # snitchd-sample\n' > "$T/tab"
( CONFIG_FILE="$CF"; STATE_DIR="$T/state"
  crontab() { if [ "$1" = -l ]; then cat "$T/tab"; else cat > "$T/tab.new" && mv "$T/tab.new" "$T/tab"; fi; }
  printf '7' | cmd_config set SAMPLE_INTERVAL_MIN >/dev/null 2>&1 )
assert_has "config set: new interval goes into the cron line" "$(cat "$T/tab")" "*/7 * * * *"

# ------------------------------------------------------------------ bugs 4 to 9

# bug 4: zombie memory from long ago (before a reboot) must not count as "the previous sample"
reset_state
healthy_mem
SAMPLE_ZOMBIES=$'4127\t4120\tzombie_maker\tbash'
echo 4127 > "$STATE_DIR/seen_zombies"; touch -d '3 days ago' "$STATE_DIR/seen_zombies"
assert_eq "bug 4: old zombie memory makes no alert" "" "$(rules_check)"
assert_has "bug 4: the next sample alerts" "$(rules_check)" "ZOMBIE SPOTTED"

# bug 7: the previous CPU value counts only when it is recent
reset_state
{ log_header cpu.csv; echo "2000-01-01T00:00:00,96.0,0,0,0,0,1,x,1"; } > "$STATE_DIR/cpu.csv"
assert_eq "bug 7: a fresh row gives the previous value" "96.0" "$(prev_cpu_pct)"
touch -d '1 day ago' "$STATE_DIR/cpu.csv"
assert_eq "bug 7: an old row is ignored" "" "$(prev_cpu_pct)"

# bug 8: a report that was not sent before midnight is sent for that day later
reset_state
yday=$(date -d yesterday '+%Y-%m-%d')
{ log_header memory.csv; echo "${yday}T10:00:00,1000,500,500,50.0,0,0.0,1,chrome,100"; } > "$STATE_DIR/memory.csv"
date -d '2 days ago' '+%Y-%m-%d' > "$STATE_DIR/last_report"
DAILY_REPORT_HOUR=24
out=$(maybe_daily_report)
assert_has "bug 8: yesterday's missed report is sent" "$out" "$(date -d yesterday '+%d %b %Y')"
maybe_daily_report >/dev/null
assert_eq "bug 8: yesterday is marked as sent" "$yday" "$(cat "$STATE_DIR/last_report")"
assert_eq "bug 8: it is sent only once" "" "$(maybe_daily_report)"

# bug 5: unreadable CPU data is "unavailable", not 0%
mkdir -p "$T/nocpu"; cp -r "$T/proc/." "$T/nocpu/"; rm "$T/nocpu/stat"
out=$(SNITCHD_PROC="$T/nocpu" SNITCHD_STATE="$T/state" SNITCHD_CONFIG="$T/none.conf" SNITCHD_SAMPLE_SECS=0 bash "$ROOT/bin/snitchd" status 2>&1)
assert_has "bug 5: status says cpu unavailable" "$out" "cpu       unavailable"

# bug 6: a symlink to a private config is fine, and config set keeps the link
printf 'CPU_MAX_PCT=61\n' > "$T/real.conf"; chmod 600 "$T/real.conf"; ln -sf "$T/real.conf" "$T/link.conf"
lnk() { SNITCHD_CONFIG="$T/link.conf" SNITCHD_STATE="$T/state" bash "$ROOT/bin/snitchd" config "$@" 2>&1; }
assert_has "bug 6: symlinked private config is read" "$(lnk get)" "CPU_MAX_PCT=61"
printf 62 | lnk set CPU_MAX_PCT >/dev/null
assert_eq "bug 6: still a symlink after config set" "yes" "$([ -L "$T/link.conf" ] && echo yes || echo no)"
assert_has "bug 6: the real file got the value" "$(cat "$T/real.conf")" 'CPU_MAX_PCT="62"'
chmod 644 "$T/real.conf"
assert_has "bug 6: a readable target is still refused" "$(lnk get)" "can be read by other users"

# bug 9: uninstall also switches off the systemd timer
mkdir -p "$T/home/.config/systemd/user"; : > "$T/home/.config/systemd/user/snitchd.timer"; : > "$T/systemctl.log"
( HOME="$T/home"; STATE_DIR="$T/state"
  systemctl() { echo "$*" >> "$T/systemctl.log"; }
  crontab() { if [ "$1" = -l ]; then true; else cat >/dev/null; fi; }
  cmd_uninstall >/dev/null )
assert_has "bug 9: the timer is disabled" "$(cat "$T/systemctl.log")" "--user disable --now snitchd.timer"

# ------------------------------------------------------------------ log retention and version

reset_state
for i in 1 2 3 4 5; do log_row memory.csv "row$i"; printf 'line%s\n' "$i" >> "$STATE_DIR/cron.log"; done
SNITCHD_LOG_MAX_ROWS=3 log_trim "$STATE_DIR/memory.csv"
SNITCHD_LOG_MAX_ROWS=3 log_trim "$STATE_DIR/cron.log"
assert_eq "trim: csv keeps the header and the newest rows" "$(log_header memory.csv; printf 'row3\nrow4\nrow5')" "$(cat "$STATE_DIR/memory.csv")"
assert_eq "trim: a plain log keeps the newest lines" $'line3\nline4\nline5' "$(cat "$STATE_DIR/cron.log")"
before=$(cat "$STATE_DIR/memory.csv")
SNITCHD_LOG_MAX_ROWS=abc log_trim "$STATE_DIR/memory.csv"
assert_eq "trim: a bad limit uses the default" "$before" "$(cat "$STATE_DIR/memory.csv")"
SNITCHD_LOG_MAX_ROWS=3 log_trim "$STATE_DIR/missing.csv"
assert_eq "trim: a missing file is not created" "no" "$([ -e "$STATE_DIR/missing.csv" ] && echo yes || echo no)"
reset_state
for i in 1 2 3 4 5; do log_row procs.csv "old$i"; done
SNITCHD_LOG_MAX_ROWS=2 run_snitchd sample >/dev/null 2>&1
assert_eq "trim: sample trims the logs" "3" "$(awk 'END { print NR }' "$STATE_DIR/procs.csv")"

out=$(run_snitchd --version 2>&1); rc=$?
assert_eq "version: exit code" "0" "$rc"
assert_eq "version: matches the changelog" "snitchd $(sed -n 's/^## \([0-9][0-9.]*\).*/\1/p' "$ROOT/CHANGELOG.md" | head -n 1)" "$out"

printf 'rules tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
