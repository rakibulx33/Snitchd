#!/usr/bin/env bash
# snitchd Telegram control. Sourced by bin/snitchd; do not run directly.
# Message text is only compared and checked, never run as a command.
set -uo pipefail

BOT_SETTINGS="SAMPLE_INTERVAL_MIN MEM_AVAIL_MIN_PCT SWAP_USED_MAX_PCT CPU_MAX_PCT DISK_USED_MAX_PCT LEFTOVER_CPU_PCT LEFTOVER_RSS_MB PROC_RSS_MAX_MB ALERT_COOLDOWN_MIN DAILY_REPORT_HOUR"
BOT_MAX_AGE=60   # seconds: an older message or confirm code is ignored

bot_help() {
  cat <<'HELP'
/status  /top  /zombies  /report
/settings
/set KEY VALUE
/sampling on|off
/kill PID  then  /confirm CODE
HELP
}

# bot_ask PID STAGE: remember what is waiting for a confirm, and print the new random code.
bot_ask() {
  local code
  code=$(printf '%06d' $(( $(od -An -N4 -tu4 /dev/urandom) % 1000000 )))
  printf '%s %s %s %s %s\n' "$code" "$1" "$(proc_start_time "$1")" $(( $(date +%s) + BOT_MAX_AGE )) "$2" \
    > "$STATE_DIR/bot_pending"
  printf '%s' "$code"
}

bot_kill() {
  local pid="$1" comm code
  comm=$(kill_check "$pid" 2>&1) || { echo "$comm"; return; }
  code=$(bot_ask "$pid" TERM)
  echo "Send SIGTERM to $pid ($comm)? Reply within ${BOT_MAX_AGE}s: /confirm $code"
}

bot_confirm() {
  local given="$1" file="$STATE_DIR/bot_pending" code pid start expiry stage comm
  [ -f "$file" ] || { echo "nothing to confirm"; return; }
  read -r code pid start expiry stage < "$file"
  rm -f "$file"   # a code works once, and one wrong guess cancels it
  if [ "$given" != "$code" ] || [ "$(date +%s)" -gt "$expiry" ]; then
    echo "wrong or expired code. Nothing was done."; return
  fi
  comm=$(kill_check "$pid" 2>&1) || { echo "$comm"; return; }
  [ "$(proc_start_time "$pid")" = "$start" ] || { echo "pid $pid changed (another process now). Nothing was done."; return; }

  kill "-$stage" "$pid" 2>/dev/null || { echo "could not send SIG$stage to $pid"; return; }
  hold_wake "$pid"
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    proc_alive "$pid" || break
    sleep 0.5
  done
  if ! proc_alive "$pid"; then
    kill_log "$pid" "$comm" "SIG$stage (Telegram)"
    if [ "$stage" = TERM ]; then echo "pid $pid ($comm) is gone"; else echo "pid $pid ($comm) was killed"; fi
  elif [ "$stage" = TERM ]; then
    kill_log "$pid" "$comm" "SIGTERM ignored (Telegram)"
    echo "$pid ($comm) is still running. Send SIGKILL? Reply: /confirm $(bot_ask "$pid" KILL)"
  else
    kill_log "$pid" "$comm" "SIGKILL sent but still alive (Telegram)"
    echo "pid $pid is still alive after SIGKILL"
  fi
}

# bot_handle CHAT_ID CHAT_TYPE DATE TEXT: print the reply. Print nothing to ignore the message.
bot_handle() {
  local chat="$1" type="$2" sent="$3" text="$4" cmd a1 a2 k
  [ "$chat" = "$TELEGRAM_CHAT_ID" ] && [ "$type" = private ] || return 0
  [ $(( $(date +%s) - sent )) -le "$BOT_MAX_AGE" ] || return 0
  read -r cmd a1 a2 _ <<< "$text"
  case "${cmd%%@*}" in
    /help|/start) bot_help ;;
    /status)   (cmd_status) 2>&1 ;;
    /top)      (cmd_top --mem 5; cmd_top --cpu 5) 2>&1 ;;
    /zombies)  cmd_zombies ;;
    /report)   report_build ;;
    /settings) for k in $BOT_SETTINGS; do printf '%s=%s\n' "$k" "${!k}"; done ;;
    /set)
      if [[ " $BOT_SETTINGS " != *" $a1 "* ]] || [ -z "$a1" ]; then
        echo "that setting cannot be changed from Telegram. See /settings"
      else
        (printf '%s' "$a2" | cmd_config set "$a1") 2>&1
      fi ;;
    /sampling)
      case "$a1" in
        on)  (cmd_install) 2>&1 ;;
        off) (cmd_uninstall) 2>&1 ;;
        *)   echo "usage: /sampling on|off" ;;
      esac ;;
    /kill)    bot_kill "$a1" ;;
    /confirm) bot_confirm "$a1" ;;
    *)        echo "unknown command. Send /help" ;;
  esac
}

# bot_poll_once: wait up to 30 s for messages and answer them.
bot_poll_once() {
  local offset json rows id chat type sent press text reply markup
  offset=$(cat "$STATE_DIR/bot_offset" 2>/dev/null)
  # the token goes to curl through stdin, as in notify_telegram
  json=$(printf 'url = "https://api.telegram.org/bot%s/getUpdates"\n' "$TELEGRAM_BOT_TOKEN" \
    | curl -s -K - --max-time 40 -d timeout=30 -d offset="${offset:-0}" 2>/dev/null) || return 1
  # one line per update; fields are split by the "unit separator" character, which cannot be in the text
  rows=$(printf '%s' "$json" | python3 -I -c '
import json, sys
data = json.load(sys.stdin)
if not data.get("ok"):
    print("snitchd bot: Telegram rejected the request (check TELEGRAM_BOT_TOKEN):", data.get("description"), file=sys.stderr)
    sys.exit(1)
def clean(v):
    return "".join(ch for ch in str(v) if ch.isalnum() or ch in "-_")[:64]
for u in data["result"]:
    q = u.get("callback_query")
    m = (q.get("message") if q else u.get("message")) or {}
    c = m.get("chat") or {}
    if q:
        text = clean(q.get("data", ""))
        kind = clean(q.get("id", ""))
    else:
        text = "".join(ch if ch.isprintable() else " " for ch in str(m.get("text", "")))[:200]
        kind = ""
    print(u["update_id"], c.get("id", ""), c.get("type", ""), m.get("date", 0), kind, text, sep="\x1f")
') || return 1
  while IFS=$'\x1f' read -r id chat type sent press text; do
    [ -n "$id" ] || continue
    echo $((id + 1)) > "$STATE_DIR/bot_offset"   # saved before acting, so a command never runs twice
    markup=""
    if [ -n "$press" ]; then
      # tell Telegram the press arrived, so the button stops spinning
      printf 'url = "https://api.telegram.org/bot%s/answerCallbackQuery"\n' "$TELEGRAM_BOT_TOKEN" \
        | curl -s -K - --max-time 10 -o /dev/null -d callback_query_id="$press" 2>/dev/null
      reply=$(bot_callback "$chat" "$type" "$text" < /dev/null)
      case "$reply" in *$'\036'*) markup=${reply#*$'\036'} reply=${reply%%$'\036'*} ;; esac
    else
      reply=$(bot_handle "$chat" "$type" "$sent" "$text" < /dev/null)
    fi
    [ -z "$reply" ] || notify_telegram "$reply" "$markup"
  done <<< "$rows"
  return 0
}

bot_run() {
  state_init
  exec 6> "$STATE_DIR/bot.lock"
  flock -n 6 || die "the bot is already running"
  local warning
  while :; do
    # pick up new settings; a broken file keeps the last good ones, with one warning
    if (load_config) >/dev/null 2>&1; then load_config; rm -f "$STATE_DIR/bad_config"
    elif [ ! -e "$STATE_DIR/bad_config" ]; then
      : > "$STATE_DIR/bad_config"
      notify_telegram "snitchd: the config file is broken. The last good settings are still used."
    fi
    warning=$(health_watch)
    [ -z "$warning" ] || notify_telegram "$warning"
    if notify_telegram_ready; then bot_poll_once || sleep 5; else sleep 30; fi
  done
}

bot_install() {
  local dir="$HOME/.config/systemd/user"
  command -v systemctl >/dev/null 2>&1 || die "systemctl not found"
  # shellcheck disable=SC2015  # "die" must run when either step fails
  mkdir -p "$dir" && cp "$ROOT/systemd/snitchd-bot.service" "$dir/" || die "could not copy the service file"
  # shellcheck disable=SC2015
  systemctl --user daemon-reload && systemctl --user enable snitchd-bot && systemctl --user restart snitchd-bot \
    || die "could not start the service"
  echo "Telegram control is on. Send /help to your bot."
  echo "On a server, also run: loginctl enable-linger   (otherwise the bot stops when you log out)"
}

bot_uninstall() {
  command -v systemctl >/dev/null 2>&1 || die "systemctl not found"
  systemctl --user disable --now snitchd-bot 2>/dev/null
  rm -f "$HOME/.config/systemd/user/snitchd-bot.service"
  systemctl --user daemon-reload
  echo "Telegram control is off"
}
