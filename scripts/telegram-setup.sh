#!/usr/bin/env bash
# Connect snitchd to your Telegram bot. Run in your own terminal:  bash scripts/telegram-setup.sh
# The token is typed hidden, saved only in ~/.config/snitchd/snitchd.conf (permissions 600), never in git.
set -uo pipefail
umask 077

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONF="$HOME/.config/snitchd/snitchd.conf"

fail() { echo "telegram setup: $*" >&2; exit 1; }
[ -f "$REPO/bin/snitchd" ] || fail "cannot find $REPO/bin/snitchd"

echo "Before you start:"
echo "  1. In Telegram open @BotFather, send /newbot, and copy the token."
echo "  2. Open your new bot and send it any message (for example: hi)."
echo
read -rsp "Paste the bot token (it stays hidden), then press Enter: " token; echo
[[ "$token" =~ ^[0-9]+:[A-Za-z0-9_-]+$ ]] || fail "that does not look like a bot token"

# the running bot also reads getUpdates, so stop it while we do, and start it again at the end
if systemctl --user is-active -q snitchd-bot 2>/dev/null; then
  systemctl --user stop snitchd-bot
  trap 'systemctl --user start snitchd-bot' EXIT
fi

# the URL goes to curl through stdin, so the token is not visible in the process list
reply=$(printf 'url = "https://api.telegram.org/bot%s/getUpdates"\n' "$token" | curl -s -K - --max-time 15) \
  || fail "cannot reach Telegram. Check your internet."
case "$reply" in
  *'"ok":true'*) ;;
  *) fail "Telegram did not accept the token. Copy it again from @BotFather." ;;
esac
# take the newest private chat: that is the message you just sent to your bot
chat=$(printf '%s' "$reply" | python3 -I -c '
import json, sys
ids = []
for u in json.load(sys.stdin).get("result", []):
    c = (u.get("message") or {}).get("chat") or {}
    if c.get("type") == "private":
        ids.append((c["id"], c.get("first_name", "")))
if ids:
    print("%s\t%s" % ids[-1])
')
[ -n "$chat" ] || fail "no message found. Send any message to your bot, then run this again."
IFS=$'\t' read -r chat_id chat_name <<< "$chat"
read -rp "Send alerts to the chat with '$chat_name'? [y/N] " answer
case "$answer" in y|Y|yes) ;; *) fail "cancelled, nothing was saved" ;; esac

# keep every other setting; replace only the three Telegram lines
mkdir -p "$(dirname "$CONF")" || fail "cannot create the config folder"
[ -e "$CONF" ] || cp "$REPO/config/snitchd.conf.example" "$CONF" || fail "cannot create $CONF"
chmod 600 "$CONF"
new=$(grep -vE '^TELEGRAM_(ENABLED|BOT_TOKEN|CHAT_ID)=' "$CONF")
printf '%s\nTELEGRAM_ENABLED=1\nTELEGRAM_BOT_TOKEN="%s"\nTELEGRAM_CHAT_ID="%s"\n' "$new" "$token" "$chat_id" > "$CONF" \
  || fail "cannot write $CONF"
echo "saved: $CONF"

SNITCHD_DRY_RUN=0 bash "$REPO/bin/snitchd" test-alert && echo "Now check Telegram for the TEST ALERT message."
