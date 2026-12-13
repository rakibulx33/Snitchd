#!/usr/bin/env bash
# Disk space alert, dead-watchdog check, heartbeat. Fake df, curl and crontab; no network.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export HOME="$T/home" SNITCHD_STATE="$T/state" SNITCHD_CONFIG="$T/conf"
mkdir -p "$HOME"
cat > "$T/df" <<'DF'
#!/bin/sh
echo 'Filesystem 1024-blocks Used Available Capacity Mounted on'
echo '/dev/a 100 40 60 40% /'
echo '/dev/b 100 95 5 95% /mnt/my disk'
DF
chmod +x "$T/df"
export SNITCHD_DF="$T/df"
. "$ROOT/bin/snitchd"
load_config; state_init
pass=0; fail=0
check() { if [ "$2" = "$3" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL %s\n  expected: %q\n  actual:   %q\n' "$1" "$2" "$3"; fi; }
has() { case "$2" in *"$3"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); printf 'FAIL %s\n  missing: %q\n  in: %s\n' "$1" "$3" "$2" ;; esac; }

# disk
check "disk: fullest first, mount with spaces" $'95\t5\t/mnt/my disk' "$(disk_list | head -n 1)"
SNITCHD_DRY_RUN=1
SAMPLE_DISK=$(disk_list); out=$(rules_check)
has "rule: disk alert" "$out" "DISK ALMOST FULL"
has "rule: logged" "$(cat "$STATE_DIR/events.csv")" "disk_full"
DISK_USED_MAX_PCT=99; rm -rf "$STATE_DIR/cooldown"; check "rule: quiet below the limit" "" "$(rules_check)"; DISK_USED_MAX_PCT=90

# health: stub "is sampling on"
sampling_on() { return 0; }
out=$(cmd_health); check "health: no sample yet fails" 1 $?
: > "$STATE_DIR/memory.csv"
out=$(cmd_health); check "health: fresh is ok" 0 $?
touch -d '1 hour ago' "$STATE_DIR/memory.csv"
out=$(cmd_health); check "health: old sample fails" 1 $?
has "health: says stale" "$out" "stale"
health_stale; check "stale: yes when sampling on" 0 $?
sampling_on() { return 1; }
health_stale; check "stale: never when sampling is off" 1 $?

# bot warning: only when still stale one interval later, and once per cool-down
sampling_on() { return 0; }
check "watch: first sight is quiet" "" "$(health_watch)"
touch -d '1 hour ago' "$STATE_DIR/stale_since"
has "watch: warns when still stale" "$(health_watch)" "stopped sampling"
check "watch: once per cool-down" "" "$(health_watch)"
touch "$STATE_DIR/memory.csv"; health_watch; check "watch: fresh sample forgets" no "$([ -e "$STATE_DIR/stale_since" ] && echo yes || echo no)"

# heartbeat: https only, never on the command line, never printed
config_check HEARTBEAT_URL 'http://x.test/a'; check "heartbeat: http refused" 1 $?
config_check HEARTBEAT_URL 'https://x.test/$(id)'; check "heartbeat: shell code refused" 1 $?
config_check HEARTBEAT_URL 'https://hc.test/ping/abc-123'; check "heartbeat: https ok" 0 $?
curl() { printf 'ARGS %s\n' "$*" > "$T/curl"; cat >> "$T/curl"; }
SNITCHD_DRY_RUN=0 HEARTBEAT_URL=https://hc.test/secret; heartbeat_ping
has "heartbeat: url on stdin" "$(sed 1d "$T/curl")" 'url = "https://hc.test/secret"'
check "heartbeat: url not an argument" 0 "$(head -n 1 "$T/curl" | grep -c secret)"
check "heartbeat: hidden by config get" "HEARTBEAT_URL=set" "$(config_get | grep ^HEARTBEAT_URL)"

printf 'health tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
