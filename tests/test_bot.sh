#!/usr/bin/env bash
# M4 tests for Telegram control. No network: curl is replaced by a function.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../bin/snitchd
. "$ROOT/bin/snitchd"      # only defines the functions

pass=0
fail=0
assert_eq() {
  if [ "$2" = "$3" ]; then pass=$((pass + 1))
  else fail=$((fail + 1)); printf 'FAIL %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"; fi
}
assert_has() {
  if [[ "$2" == *"$3"* ]]; then pass=$((pass + 1))
  else fail=$((fail + 1)); printf 'FAIL %s\n  missing: %s\n  in: %s\n' "$1" "$3" "$2"; fi
}

T=$(mktemp -d)
spid=""
trap 'rm -rf "$T"; [ -n "$spid" ] && kill -KILL "$spid" 2>/dev/null' EXIT

STATE_DIR="$T/state"
CONFIG_FILE="$T/snitchd.conf"
state_init
config_defaults
config_set TELEGRAM_BOT_TOKEN "1:abc"
config_set TELEGRAM_CHAT_ID 42
load_config

say() { bot_handle 42 private "$(date +%s)" "$1" 2>&1; }   # a fresh message from the owner
code_in() { grep -o '/confirm [0-9]*' <<< "$1" | awk '{ print $2 }'; }
alive() { kill -0 "$1" 2>/dev/null && echo yes || echo no; }

# who is obeyed
assert_has "help for the owner" "$(say /help)" "/status"
assert_eq "another chat gets nothing" "" "$(bot_handle 43 private "$(date +%s)" /help 2>&1)"
assert_eq "a group chat gets nothing" "" "$(bot_handle 42 group "$(date +%s)" /help 2>&1)"
assert_eq "an old message is ignored" "" "$(bot_handle 42 private "$(($(date +%s) - 120))" /help 2>&1)"
assert_has "@botname after a command is fine" "$(say /help@snitch_bot)" "/status"
assert_has "unknown text points to help" "$(say hello)" "/help"

# settings
assert_has "set an allowed limit" "$(say '/set CPU_MAX_PCT 70')" "saved CPU_MAX_PCT"
load_config
assert_eq "the limit changed" "70" "$CPU_MAX_PCT"
assert_has "token cannot be set" "$(say '/set TELEGRAM_BOT_TOKEN 2:zzz')" "cannot be changed"
assert_has "chat id cannot be set" "$(say '/set TELEGRAM_CHAT_ID 99')" "cannot be changed"
assert_has "bad value is refused" "$(say '/set CPU_MAX_PCT 500')" "refused"
say "/set CPU_MAX_PCT 1;touch $T/pwned" >/dev/null
say "\$(touch $T/pwned)" >/dev/null
assert_eq "message text is never run" "no" "$([ -e "$T/pwned" ] && echo yes || echo no)"
out=$(say /settings)
assert_has "settings lists limits" "$out" "CPU_MAX_PCT=70"
assert_eq "settings hides token, chat and email" "0" "$(grep -c 'TELEGRAM\|EMAIL' <<< "$out")"

# kill: refusals
assert_has "pid 1 is refused" "$(say '/kill 1')" "refusing"
assert_has "no pid is refused" "$(say '/kill')" "usage"
assert_has "confirm with nothing waiting" "$(say '/confirm 123456')" "nothing to confirm"

# kill: wrong code, then it cannot be retried
sleep 60 & spid=$!
out=$(say "/kill $spid"); code=$(code_in "$out")
assert_has "kill asks for a confirm code" "$out" "/confirm "
assert_has "wrong code is refused" "$(say '/confirm 000000x')" "wrong or expired"
assert_has "the right code no longer works after a wrong one" "$(say "/confirm $code")" "nothing to confirm"
assert_eq "process still running" "yes" "$(alive "$spid")"

# kill: expired code
code=$(code_in "$(say "/kill $spid")")
read -r c p s _ stage < "$STATE_DIR/bot_pending"
echo "$c $p $s 1 $stage" > "$STATE_DIR/bot_pending"
assert_has "expired code is refused" "$(say "/confirm $code")" "wrong or expired"

# kill: another process now has the same pid (different start time)
code=$(code_in "$(say "/kill $spid")")
read -r c p _ e stage < "$STATE_DIR/bot_pending"
echo "$c $p 1 $e $stage" > "$STATE_DIR/bot_pending"
assert_has "reused pid is not killed" "$(say "/confirm $code")" "changed"
assert_eq "process still running after that" "yes" "$(alive "$spid")"

# kill: the good path
code=$(code_in "$(say "/kill $spid")")
assert_has "confirm kills" "$(say "/confirm $code")" "is gone"
wait "$spid" 2>/dev/null
assert_eq "process is gone" "no" "$(alive "$spid")"
assert_has "the kill is logged" "$(cat "$STATE_DIR/events.csv")" ",kill,info,$spid,sleep,SIGTERM"

# kill: a process that ignores SIGTERM needs a second confirm
bash -c 'trap "" TERM; exec sleep 60' & spid=$!
sleep 0.3
code=$(code_in "$(say "/kill $spid")")
out=$(say "/confirm $code"); code2=$(code_in "$out")
assert_has "SIGKILL is asked separately" "$out" "SIGKILL"
assert_eq "not killed before the second confirm" "yes" "$(alive "$spid")"
assert_has "second confirm kills" "$(say "/confirm $code2")" "was killed"
wait "$spid" 2>/dev/null
spid=""

# one poll: fake Telegram answers with a stranger's message, the owner's message and a sticker
now=$(date +%s)
curl() {
  local a
  for a in "$@"; do
    case "$a" in
      text=*) printf '%s\n' "${a#text=}" >> "$T/sent"; printf 200; return 0 ;;
    esac
  done
  cat >/dev/null
  printf '{"ok":true,"result":[{"update_id":7,"message":{"chat":{"id":43,"type":"private"},"date":%s,"text":"/help"}},{"update_id":8,"message":{"chat":{"id":42,"type":"private"},"date":%s,"text":"/help"}},{"update_id":9,"message":{"chat":{"id":42,"type":"private"},"date":%s}}]}' "$now" "$now" "$now"
}
: > "$T/sent"
bot_poll_once
assert_eq "poll: next offset saved" "10" "$(cat "$STATE_DIR/bot_offset")"
assert_eq "poll: only the owner's command is answered" "1" "$(grep -c '^/status' "$T/sent")"
curl() { cat >/dev/null; printf '{"ok":false}'; }
bot_poll_once; assert_eq "poll: a Telegram error is reported" "1" "$?"

printf 'bot tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
