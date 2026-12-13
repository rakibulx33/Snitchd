#!/usr/bin/env bash
# Regressions: quotes in names, kill after PID reuse, sampling by systemd timer or no crontab.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T=$(mktemp -d); trap 'kill -KILL $(jobs -p) 2>/dev/null; rm -rf "$T"' EXIT
export HOME="$T/home" SNITCHD_STATE="$T/state" SNITCHD_CONFIG="$T/conf" SNITCHD_DRY_RUN=1 T
mkdir -p "$HOME/.config/systemd/user"
. "$ROOT/bin/snitchd"
pass=0; fail=0
check() { if [ "$2" = "$3" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL %s\n  expected: %q\n  actual:   %q\n' "$1" "$2" "$3"; fi; }
alive() { if proc_alive "$1"; then echo yes; else echo no; fi; }
load_config

check "csv: a quote cannot open a quoted field" "'evil" "$(csv_clean '"evil')"

# proc_start_time answers 1 for the first $SAME calls, then 2: the PID now belongs to someone else
proc_start_time() { local c; c=$(<"$T/calls"); echo $((c + 1)) > "$T/calls"; if [ "$c" -lt "$SAME" ]; then echo 1; else echo 2; fi; }
sleep 60 & p=$!
echo 0 > "$T/calls"; SAME=1; (cmd_kill "$p") <<< y >/dev/null 2>&1
check "kill: reused PID is not sent SIGTERM" yes "$(alive "$p")"
bash -c 'trap "" TERM; exec sleep 60' & q=$!; sleep 0.3
echo 0 > "$T/calls"; SAME=2; (cmd_kill "$q") <<< $'y\ny' >/dev/null 2>&1
check "kill: reused PID is not sent SIGKILL" yes "$(alive "$q")"

crontab() { if [ "$1" = -l ]; then cat "$T/tab" 2>/dev/null; else cat > "$T/tab"; fi; }
systemctl() { echo "$*" >> "$T/systemctl.log"; case "$*" in *is-enabled*) [ -e "$T/timer-on" ] ;; *) : ;; esac; }
unit="$HOME/.config/systemd/user/snitchd.timer"
cp "$ROOT/systemd/snitchd.timer" "$unit"; : > "$T/timer-on"; : > "$T/tab"
SAMPLE_INTERVAL_MIN=7; (cmd_install) >/dev/null 2>&1
check "install: no cron job beside an enabled timer" "" "$(cat "$T/tab")"
check "install: the timer follows the interval" 1 "$(grep -c '^OnUnitActiveSec=7min' "$unit")"
check "sampling_on: true with the timer" 0 "$(sampling_on; echo $?)"
rm "$T/timer-on"
check "sampling_on: false with nothing" 1 "$(sampling_on; echo $?)"

# a machine with no crontab at all
check "uninstall: succeeds without crontab" 0 "$(unset -f crontab; command() { [ "$2" = crontab ] && return 1; builtin command "$@"; }; (cmd_uninstall) >/dev/null 2>&1; echo $?)"

printf 'fix tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
