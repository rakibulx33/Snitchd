#!/usr/bin/env bash
# snitchd notifications: Telegram and email. Sourced by bin/snitchd; do not run directly.
set -uo pipefail

# A channel is used only when it is switched on AND has the details it needs.
notify_telegram_ready() {
  [ "${TELEGRAM_ENABLED:-0}" = 1 ] && [ -n "${TELEGRAM_BOT_TOKEN:-}" ] && [ -n "${TELEGRAM_CHAT_ID:-}" ]
}
notify_email_ready() {
  [ "${EMAIL_ENABLED:-0}" = 1 ] && [ -n "${EMAIL_TO:-}" ]
}

# notify_telegram "text" [reply_markup]: succeeds only when Telegram answers HTTP 200.
# The bot token is sent to curl through its config input (-K -), not as a command-line argument,
# because command-line arguments of a running program are visible to every user (ps, /proc/PID/cmdline).
notify_telegram() {
  local code
  code=$(printf 'url = "https://api.telegram.org/bot%s/sendMessage"\n' "$TELEGRAM_BOT_TOKEN" \
    | curl -s -K - --max-time 10 -o /dev/null -w '%{http_code}' \
        -d chat_id="$TELEGRAM_CHAT_ID" --data-urlencode text="${1:0:4000}" \
        ${2:+--data-urlencode "reply_markup=$2"} 2>/dev/null)
  [ "$code" = 200 ]
}

# notify_email "text": the first line of the text becomes the subject. Needs msmtp.
notify_email() {
  local body="$1" subj
  command -v msmtp >/dev/null 2>&1 || return 1
  subj=${body%%$'\n'*}
  subj=${subj//$'\r'/}
  subj=${subj:0:100}
  printf 'To: %s\nSubject: [snitchd] %s\n\n%s\n' "$EMAIL_TO" "$subj" "$body" \
    | msmtp -- "$EMAIL_TO" >/dev/null 2>&1
}

# notify "text": sends to every enabled channel.
# Returns 0 when at least one channel delivered it, 1 otherwise (so the caller can retry later).
# With SNITCHD_DRY_RUN=1 it prints the message instead of sending (tests and demos use this).
notify() {
  local text="${1:-}" tried=0 sent=0
  [ -n "$text" ] || return 1
  if [ "${SNITCHD_DRY_RUN:-0}" = 1 ]; then
    printf '[dry-run] %s\n' "$text"
    return 0
  fi
  if notify_telegram_ready; then
    tried=$((tried + 1))
    notify_telegram "$text" "${2:-}" && sent=$((sent + 1))
  fi
  if notify_email_ready; then
    tried=$((tried + 1))
    notify_email "$text" && sent=$((sent + 1))
  fi
  if [ "$tried" -eq 0 ]; then
    echo "snitchd: no notification channel is set up (see TELEGRAM_* / EMAIL_* in the config file)" >&2
    return 1
  fi
  [ "$sent" -gt 0 ]
}
