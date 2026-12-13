#!/usr/bin/env bash
# snitchd uninstaller: stop the cron job, timer and bot, then remove what install.sh added.
# Usage: ./uninstall.sh           keeps your config and logs
#        ./uninstall.sh --purge   removes them too
set -uo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)"
DEST="${SNITCHD_PREFIX:-$HOME/.local/share/snitchd}"
BIN_DIR="${SNITCHD_BIN_DIR:-$HOME/.local/bin}"
CONF_DIR="$HOME/.config/snitchd"
STATE_DIR="$HOME/.local/state/snitchd"   # fixed on purpose: --purge never deletes a folder named by a variable
UNIT_DIR="$HOME/.config/systemd/user"

say() { printf 'snitchd uninstall: %s\n' "$*"; }
fail() { printf 'snitchd uninstall: %s\n' "$*" >&2; exit 1; }

[ ! "$DEST" -ef "$SRC" ] || fail "SNITCHD_PREFIX is the source folder itself: choose another folder"

case "${1:-}" in
  ""|--purge) ;;
  *) fail "usage: ./uninstall.sh [--purge]" ;;
esac

snitchd="$DEST/bin/snitchd"
[ -f "$snitchd" ] || snitchd="$SRC/bin/snitchd"

# stop everything first, so nothing keeps running a removed program
if [ -e "$UNIT_DIR/snitchd-bot.service" ]; then
  bash "$snitchd" bot uninstall || fail "could not stop the Telegram bot service"
fi
bash "$snitchd" resume all >/dev/null 2>&1   # never leave a process frozen
if command -v crontab >/dev/null 2>&1; then
  bash "$snitchd" uninstall || fail "could not remove the cron job; nothing else was removed"
elif [ -e "$UNIT_DIR/snitchd.timer" ]; then
  systemctl --user disable --now snitchd.timer || fail "could not stop the systemd timer"
fi
rm -f "$UNIT_DIR/snitchd.timer" "$UNIT_DIR/snitchd.service"

# remove only what install.sh put there: DEST may be a folder with other things in it
if [ "$(readlink "$BIN_DIR/snitchd" 2>/dev/null)" = "$DEST/bin/snitchd" ]; then
  rm -f "$BIN_DIR/snitchd"
fi
for d in bin lib c config systemd scripts; do rm -rf "${DEST:?}/$d"; done
rmdir "$DEST" 2>/dev/null
say "program removed"

if [ "${1:-}" = --purge ]; then
  rm -rf "${CONF_DIR:?}" "${STATE_DIR:?}"
  say "config and logs removed"
else
  say "kept your config ($CONF_DIR) and logs ($STATE_DIR). Remove them with: ./uninstall.sh --purge"
fi
