#!/usr/bin/env bash
# Leftover alert and Telegram buttons. No network; only sleep processes started here are signalled.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T=$(mktemp -d); trap 'kill -CONT $(jobs -p) 2>/dev/null; kill -KILL $(jobs -p) 2>/dev/null; rm -rf "$T"' EXIT
export HOME="$T/home" SNITCHD_STATE="$T/state" SNITCHD_CONFIG="$T/conf"
mkdir -p "$HOME"
. "$ROOT/bin/snitchd"
crontab() { [ "$1" = -l ] && return 0; cat > /dev/null; }
systemctl() { return 1; }
load_config; state_init
TELEGRAM_CHAT_ID=42 TELEGRAM_BOT_TOKEN=1:abc
pass=0; fail=0
check() { if [ "$2" = "$3" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL %s\n  expected: %q\n  actual:   %q\n' "$1" "$2" "$3"; fi; }
has() { case "$2" in *"$3"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); printf 'FAIL %s\n  missing: %q\n  in: %s\n' "$1" "$3" "$2" ;; esac; }
state() { kv_get state "$(proc_info "$1")"; }
tok() { local f; for f in "$STATE_DIR"/actions/*; do read -r _ _ a _ < "$f"; [ "$a" != "$1" ] || { basename "$f"; return; }; done; }
press() { bot_callback "${2:-42}" private "$(tok "$1")"; }

# leftover candidates from a fake /proc: own, has a tty, parent is init, not a shell
fake() { mkdir -p "$T/proc/$1"; printf '%s (%s) S %s 1 1 %s 0 0 0 0 0 0 %s 0 0 0 20 0 1 0 55\n' "$1" "$2" "$3" "$4" "$5" > "$T/proc/$1/stat"; printf 'Name:\t%s\nUid:\t%s\nVmRSS:\t%s kB\n' "$2" "$6" "$7" > "$T/proc/$1/status"; }
me=$(id -u)
fake 500 worker 1 34816 100 "$me" 512000
fake 501 bash 1 34816 0 "$me" 512000
fake 502 other 1 34816 0 99999 512000
fake 503 daemon 1 0 0 "$me" 512000
check "candidates: only the abandoned worker" 500 "$(PROC="$T/proc" SNITCHD_PROC="$T/proc" leftover_list | cut -f1 | tr '\n' ' ' | sed 's/ $//')"

SNITCHD_DRY_RUN=1
SAMPLE_LEFTOVER=$'500\t55\t100\t512000\tworker'
check "leftover: first sight is quiet" "" "$(rules_leftover)"
out=$(rules_leftover)
has "leftover: second sight alerts" "$out" "LEFTOVER PROCESS"
has "leftover: no bot, shows the command" "$out" "snitchd pause 500"
rm -rf "$STATE_DIR/cooldown"
SAMPLE_LEFTOVER=$'500\t55\t100\t1000\tworker'; check "leftover: small and idle is ignored" "" "$(rules_leftover)"

# buttons: record, one use, right chat only, start time checked
sleep 60 & p=$!; sleep 0.2
json=$(buttons "$p" Pause:pause Kill:kill Keep:keep)
has "buttons: markup" "$json" '"text":"Pause","callback_data":"'
check "buttons: data is a random token only" 0 "$(printf '%s' "$json" | grep -c "\"$p\"")"
t=$(tok pause)
check "wrong chat: ignored" "" "$(bot_callback 7 private "$t")"; check "wrong chat: not stopped" S "$(state "$p")"
out=$(press pause); sleep 0.1; check "pause button" T "$(state "$p")"
has "pause: offers Resume" "$out" '"text":"Resume"'
has "token works once" "$(bot_callback 42 private "$t")" "expired"
press resume >/dev/null; sleep 0.1; check "resume button" S "$(state "$p")"
out=$(press kill); check "kill: asks again first" S "$(state "$p")"; has "kill: confirm button" "$out" "Yes"
press term >/dev/null; sleep 0.3; check "confirmed: killed" no "$(proc_alive "$p" && echo yes || echo no)"
sleep 60 & q=$!; sleep 0.2
rm -rf "$STATE_DIR/actions"; buttons "$q" Pause:pause >/dev/null
f=$STATE_DIR/actions/$(tok pause); printf '%s 1 pause 9999999999\n' "$q" > "$f"
has "reused PID: refused" "$(press pause)" "changed"; check "reused PID: not stopped" S "$(state "$q")"
buttons "$q" Pause:pause >/dev/null; f=$STATE_DIR/actions/$(tok pause); printf '%s %s pause 1\n' "$q" "$(proc_start_time "$q")" > "$f"
has "expired: refused" "$(press pause)" "expired"; check "expired: not stopped" S "$(state "$q")"
rm -rf "$STATE_DIR/actions"; buttons "$q" Keep:keep >/dev/null; press keep >/dev/null
ignored "$q" "$(proc_start_time "$q")"; check "keep: remembered" 0 $?

# test-alert carries a button, so the round trip can be checked
buttons_work() { return 0; }
notify() { printf '%s\n%s\n' "$1" "${2:-}" > "$T/test_alert"; }
rm -rf "$STATE_DIR/actions"; cmd_test_alert >/dev/null
has "test alert: has a button" "$(cat "$T/test_alert")" '"text":"Test button"'
has "test button: answers" "$(press ping)" "Buttons work"
buttons_work() { return 1; }; cmd_test_alert >/dev/null
has "test alert: says why no button" "$(cat "$T/test_alert")" "snitchd bot install"
unset -f notify buttons_work; . "$ROOT/lib/notify.sh"; . "$ROOT/lib/buttons.sh"

# cron gives no XDG_RUNTIME_DIR, without it "systemctl --user" cannot see the bot
TELEGRAM_ENABLED=1
check "buttons work from cron" 0 "$(unset XDG_RUNTIME_DIR; systemctl() { [ -n "${XDG_RUNTIME_DIR:-}" ]; }; buttons_work; echo $?)"

# zombie alert: End parent points at the parent, Ignore at the zombie
rm -rf "$STATE_DIR/actions" "$STATE_DIR/cooldown"
buttons_work() { return 0; }
notify() { printf '%s\n' "${2:-}" > "$T/markup"; }
SAMPLE_ZOMBIES="999999"$'\t'"$q"$'\t'"z"$'\t'"sleep"; rules_zombies; rules_zombies
has "zombie: End parent" "$(cat "$T/markup")" '"text":"End parent"'
read -r zp _ < "$STATE_DIR/actions/$(tok kill)"; check "zombie: parent pid" "$q" "$zp"
read -r zp _ < "$STATE_DIR/actions/$(tok keep)"; check "zombie: ignore pid" 999999 "$zp"
unset -f notify; . "$ROOT/lib/notify.sh"

# the message carries the buttons to curl; the token stays off the command line
curl() { printf '%s\n' "$*" > "$T/args"; cat > /dev/null; printf 200; }
SNITCHD_DRY_RUN=0 TELEGRAM_ENABLED=1; notify "hi" '{"inline_keyboard":[]}'
has "send: reply_markup" "$(cat "$T/args")" 'reply_markup={"inline_keyboard":[]}'
check "send: token not an argument" 0 "$(grep -c '1:abc' "$T/args")"

printf 'button tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
