#!/usr/bin/env bash
# snitchd installer: copy the files, link the command, create the config, add the cron job.
# Usage: ./install.sh        (run it again any time to update; it never overwrites your config)
set -uo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)"
DEST="${SNITCHD_PREFIX:-$HOME/.local/share/snitchd}"
BIN_DIR="${SNITCHD_BIN_DIR:-$HOME/.local/bin}"
CONF_DIR="$HOME/.config/snitchd"   # the same place lib/common.sh reads (cron has no XDG variables)
CONF="$CONF_DIR/snitchd.conf"

say() { printf 'snitchd install: %s\n' "$*"; }
fail() { printf 'snitchd install: %s\n' "$*" >&2; exit 1; }
[ ! "$DEST" -ef "$SRC" ] || fail "SNITCHD_PREFIX is the source folder itself: choose another folder"

# 1. the tools snitchd needs. Missing ones are named so you can install them.
missing=""
for tool in awk sed grep sort head date flock curl find; do
  command -v "$tool" >/dev/null 2>&1 || missing="$missing $tool"
done
[ -z "$missing" ] || fail "missing tools:$missing (on Ubuntu: sudo apt install util-linux curl gawk findutils)"
command -v crontab >/dev/null 2>&1 || say "warning: crontab not found. Install cron (sudo apt install cron) or use the systemd timer in systemd/."

command -v python3 >/dev/null 2>&1 || say "warning: python3 not found. Telegram control needs it."

# 2. copy the program (never the .git folder or tests)
mkdir -p "$DEST" "$BIN_DIR" || fail "cannot create $DEST or $BIN_DIR"
for d in bin lib c config systemd scripts; do
  rm -rf "${DEST:?}/$d"
  cp -r "$SRC/$d" "$DEST/$d" || fail "could not copy $d"
done
chmod +x "$DEST/bin/snitchd"
ln -sf "$DEST/bin/snitchd" "$BIN_DIR/snitchd" || fail "could not link $BIN_DIR/snitchd"
say "program copied to $DEST, command linked at $BIN_DIR/snitchd"

# 3. the demo programs (zombie_maker, orphan_maker, cpu_burner) if a C compiler is there
if command -v gcc >/dev/null 2>&1; then
  for c in "$DEST"/c/*.c; do
    [ -e "$c" ] || continue
    gcc -O2 -Wall -o "${c%.c}" "$c" 2>/dev/null && say "built demo $(basename "${c%.c}")"
  done
else
  say "no gcc found: demo programs in c/ were not built (sudo apt install gcc)"
fi

# 4. the config file with permissions 600 (it will hold the Telegram token)
mkdir -p "$CONF_DIR" || fail "cannot create $CONF_DIR"
if [ -e "$CONF" ]; then
  say "config kept as it is: $CONF"
else
  cp "$SRC/config/snitchd.conf.example" "$CONF" || fail "could not create $CONF"
  say "config created: $CONF"
fi
chmod 600 "$CONF"

# 5. sampling: a cron job, unless you already use the systemd timer
if command -v crontab >/dev/null 2>&1 || [ -e "$HOME/.config/systemd/user/snitchd.timer" ]; then
  "$BIN_DIR/snitchd" install || fail "could not switch sampling on"
fi
# a running bot still has the old code loaded
if [ -e "$HOME/.config/systemd/user/snitchd-bot.service" ]; then
  systemctl --user try-restart snitchd-bot 2>/dev/null || say "warning: restart the bot: systemctl --user restart snitchd-bot"
fi

case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *) say "note: $BIN_DIR is not in your PATH. Add this line to ~/.bashrc:  export PATH=\"$BIN_DIR:\$PATH\"" ;;
esac
if grep -q '^TELEGRAM_BOT_TOKEN=""' "$CONF"; then
  say "done. Next: put your Telegram token and chat id in $CONF, then run: snitchd test-alert"
else
  say "done."
fi
