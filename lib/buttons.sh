#!/usr/bin/env bash
# snitchd Telegram action buttons and the leftover-process list. Sourced by bin/snitchd; do not run directly.
# A button carries only a random one-time token. What it does is in $STATE_DIR/actions/<token>:
# pid start_time action expiry
set -uo pipefail

BUTTON_MAX_AGE=3600

# action_new PID ACTION -> token
action_new() {
  local token
  token=$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')
  mkdir -p "$STATE_DIR/actions" || return 1
  find "$STATE_DIR/actions" -type f -mmin +$((BUTTON_MAX_AGE / 60)) -delete 2>/dev/null
  local start
  start=$(proc_start_time "$1") || start=-   # never an empty field: it would shift the others
  printf '%s %s %s %s\n' "$1" "$start" "$2" $(($(date +%s) + BUTTON_MAX_AGE)) > "$STATE_DIR/actions/$token"
  printf '%s' "$token"
}

# buttons PID "Label:action[:other_pid]"... -> Telegram reply_markup JSON (labels are ours, never process names)
buttons() {
  local pid=$1 b label action other json="" sep=""
  shift
  for b in "$@"; do
    IFS=: read -r label action other <<< "$b"
    json+="$sep{\"text\":\"$label\",\"callback_data\":\"$(action_new "${other:-$pid}" "$action")\"}"
    sep=,
  done
  printf '{"inline_keyboard":[[%s]]}' "$json"
}

# buttons_work: only the bot service can receive a press
# cron gives no XDG_RUNTIME_DIR, and "systemctl --user" needs it
buttons_work() {
  notify_telegram_ready && XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)} systemctl --user is-active -q snitchd-bot 2>/dev/null
}

# ignored PID START: the user pressed Keep or Ignore for this process
ignored() { grep -qx -- "$1 $2" "$STATE_DIR/ignored" 2>/dev/null; }

# bot_reply TEXT [MARKUP]: a reply for bot_poll_once; the two parts are split by the "record separator"
bot_reply() { printf '%s' "$1"; [ -z "${2:-}" ] || printf '\036%s' "$2"; }

# bot_callback CHAT_ID CHAT_TYPE TOKEN: a button was pressed
bot_callback() {
  local chat="$1" type="$2" token="$3" file pid start action expiry comm out
  [ "$chat" = "$TELEGRAM_CHAT_ID" ] && [ "$type" = private ] || return 0
  file="$STATE_DIR/actions/$token"
  if [[ ! "$token" =~ ^[0-9a-f]{16}$ ]] || [ ! -f "$file" ]; then
    bot_reply "That button has expired or was already used."
    return
  fi
  read -r pid start action expiry < "$file"
  rm -f "$file"
  [ "$(date +%s)" -le "$expiry" ] || { bot_reply "That button has expired."; return; }
  [ "$action" != no ] || { bot_reply "Nothing was done."; return; }
  [ "$action" != ping ] || { bot_reply "Buttons work."; return; }
  [ "$(proc_start_time "$pid")" = "$start" ] || { bot_reply "pid $pid is gone or changed. Nothing was done."; return; }
  case "$action" in
    pause)
      if out=$( (cmd_pause "$pid") 2>&1); then bot_reply "$out" "$(buttons "$pid" Resume:resume)"; else bot_reply "$out"; fi ;;
    resume) bot_reply "$( (cmd_resume "$pid") 2>&1)" ;;
    keep) printf '%s %s\n' "$pid" "$start" >> "$STATE_DIR/ignored"; bot_reply "Kept. No more alerts for pid $pid." ;;
    kill)
      comm=$(kill_check "$pid" 2>&1) || { bot_reply "$comm"; return; }
      bot_reply "Really kill $pid ($comm)?" "$(buttons "$pid" Yes:term No:no)" ;;
    term|force)
      comm=$(kill_check "$pid" 2>&1) || { bot_reply "$comm"; return; }
      local sig=TERM
      [ "$action" = term ] || sig=KILL
      kill "-$sig" "$pid" 2>/dev/null || { bot_reply "could not send SIG$sig to $pid"; return; }
      hold_wake "$pid"
      kill_log "$pid" "$comm" "SIG$sig (Telegram button)"
      for _ in 1 2 3 4 5 6 7 8 9 10; do proc_alive "$pid" || break; sleep 0.5; done
      if ! proc_alive "$pid"; then bot_reply "pid $pid ($comm) is gone"
      elif [ "$sig" = TERM ]; then bot_reply "$pid ($comm) is still running." "$(buttons "$pid" "Force kill:force" No:no)"
      else bot_reply "pid $pid is still alive after SIGKILL"; fi ;;
  esac
}

# leftover_list -> pid start ticks rss_kb comm: your programs whose terminal was closed or abandoned.
# Shells and anything that could lock you out are never listed.
leftover_list() {
  proc_scan | awk -F'\t' -v OFS='\t' -v me="$(id -u)" '
    { name[$1] = $11; row[NR] = $0 }
    END {
      for (i = 1; i <= NR; i++) {
        split(row[i], f, "\t")
        if (f[1] == 1 || f[4] != me || f[5] == 0 || f[3] == "Z" || f[3] == "T") continue
        if (f[2] != 1 && name[f[2]] != "systemd") continue
        if (f[11] ~ /^((systemd|sshd|tmux|screen|dbus|kwin|snitchd).*|bash|zsh|fish|sh|dash|gnome-shell|Xorg|Xwayland|sway)$/) continue
        print f[1], f[10], f[9], f[8], f[11]
      }
    }'
}
