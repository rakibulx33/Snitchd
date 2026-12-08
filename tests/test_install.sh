#!/usr/bin/env bash
# install.sh and uninstall.sh in a throwaway HOME. crontab and systemctl are exported functions,
# not PATH stubs: bin/snitchd puts /usr/bin first, so a stub file would reach the real crontab.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export T
crontab() { if [ "$1" = -l ]; then cat "$T/tab" 2>/dev/null; else cat > "$T/tab.new" && mv "$T/tab.new" "$T/tab"; fi; }
systemctl() { echo "$*" >> "$T/systemctl.log"; }
export -f crontab systemctl
[ "$(bash -c 'type -t crontab')" = function ] || { echo "FAIL crontab stub not active; refusing to run"; exit 1; }

pass=0; fail=0
check() { if [ "$2" = "$3" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"; fi; }
there() { if [ -e "$1" ]; then echo yes; else echo no; fi; }
run() { env -u SNITCHD_PREFIX -u SNITCHD_BIN_DIR -u SNITCHD_STATE -u SNITCHD_CONFIG HOME="$T/home" bash "$@" >"$T/out" 2>&1; }

app="$T/home/.local/share/snitchd"
link="$T/home/.local/bin/snitchd"
conf="$T/home/.config/snitchd/snitchd.conf"
state="$T/home/.local/state/snitchd"
units="$T/home/.config/systemd/user"
printf '0 1 * * * backup.sh\n' > "$T/tab"

run "$ROOT/install.sh"; check "install: succeeds" 0 $?
check "install: command works" 0 "$(HOME="$T/home" "$link" --version >/dev/null 2>&1; echo $?)"
check "install: telegram setup is installed" yes "$(there "$app/scripts/telegram-setup.sh")"
check "install: cron job added" 1 "$(grep -c '# snitchd-sample' "$T/tab")"
mkdir -p "$units"; : > "$units/snitchd.timer"; : > "$units/snitchd.service"; : > "$units/snitchd-bot.service"

run "$ROOT/uninstall.sh"; check "uninstall: succeeds" 0 $?
check "uninstall: program removed" no "$(there "$app")"
check "uninstall: link removed" no "$(there "$link")"
check "uninstall: only our cron line removed" "0 1 * * * backup.sh" "$(cat "$T/tab")"
check "uninstall: unit files removed" "no no no" "$(there "$units/snitchd.timer") $(there "$units/snitchd.service") $(there "$units/snitchd-bot.service")"
check "uninstall: bot disabled" 1 "$(grep -c -- '--user disable --now snitchd-bot' "$T/systemctl.log")"
check "uninstall: config and logs kept" "yes yes" "$(there "$conf") $(there "$state")"

mkdir -p "$T/other"
SNITCHD_STATE="$T/other" HOME="$T/home" bash "$ROOT/uninstall.sh" --purge >"$T/out" 2>&1; check "purge: succeeds when already uninstalled" 0 $?
check "purge: config and logs removed" "no no" "$(there "$conf") $(there "$state")"
check "purge: a folder named by SNITCHD_STATE is left alone" yes "$(there "$T/other")"
run "$ROOT/uninstall.sh" --bogus; check "uninstall: unknown option fails" 1 $?

printf 'install tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
