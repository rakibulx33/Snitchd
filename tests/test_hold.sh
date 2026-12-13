#!/usr/bin/env bash
# Pause and resume. Only sleep processes started here are ever signalled.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T=$(mktemp -d); trap 'kill -CONT $(jobs -p) 2>/dev/null; kill -KILL $(jobs -p) 2>/dev/null; rm -rf "$T"' EXIT
export HOME="$T/home" SNITCHD_STATE="$T/state" SNITCHD_CONFIG="$T/conf" SNITCHD_DRY_RUN=1
mkdir -p "$HOME"
. "$ROOT/bin/snitchd"
load_config; state_init
# never touch the real crontab or systemd
crontab() { [ "$1" = -l ] && return 0; cat > "$T/crontab"; }
systemctl() { return 1; }
pass=0; fail=0
check() { if [ "$2" = "$3" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL %s\n  expected: %q\n  actual:   %q\n' "$1" "$2" "$3"; fi; }
has() { case "$2" in *"$3"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); printf 'FAIL %s\n  missing: %q\n  in: %s\n' "$1" "$3" "$2" ;; esac; }
state() { kv_get state "$(proc_info "$1")"; }

sleep 60 & p=$!; sleep 0.2
out=$( (cmd_pause "$p") 2>&1); check "pause: ok" 0 $?; sleep 0.1
check "pause: process is stopped" T "$(state "$p")"
hold_is "$p"; check "held: remembered" 0 $?
has "held: listed" "$(cmd_held)" "sleep"
out=$( (cmd_resume "$p") 2>&1); check "resume: ok" 0 $?; sleep 0.1
check "resume: runs again" S "$(state "$p")"
hold_is "$p"; check "resume: forgotten" 1 $?

# a reused PID: the list says another start time, so nothing is signalled
kill -STOP "$p"; printf '%s 1 sleep\n' "$p" > "$STATE_DIR/held"
(cmd_resume "$p") >/dev/null 2>&1; sleep 0.1; check "stale entry: not signalled" T "$(state "$p")"
kill -CONT "$p"; rm -f "$STATE_DIR/held"

out=$( (cmd_pause 1) 2>&1); check "pause: pid 1 refused" 1 $?
out=$( (cmd_pause "$$") 2>&1); check "pause: itself refused" 1 $?
bash -c 'echo sshd > /proc/$$/comm; exec 3<> <(:); read -rt 60 -u 3' & s=$!; sleep 0.3
out=$( (cmd_pause "$s") 2>&1); check "pause: sshd refused" 1 $?
has "pause: says why" "$out" "lock you out"

(cmd_pause "$p") >/dev/null; (cmd_resume all) >/dev/null; sleep 0.1; check "resume all" S "$(state "$p")"
(cmd_pause "$p") >/dev/null; (cmd_uninstall) >/dev/null 2>&1; sleep 0.1; check "uninstall: nothing stays frozen" S "$(state "$p")"

printf 'hold tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
