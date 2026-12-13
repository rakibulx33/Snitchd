#!/usr/bin/env bash
# snitchd disk space and dead-watchdog checks. Sourced by bin/snitchd; do not run directly.
set -uo pipefail

# disk_list -> used_pct<TAB>avail_kb<TAB>mount, fullest first. timeout: a dead network disk can hang df.
disk_list() {
  timeout 5 "${SNITCHD_DF:-df}" -P -l -x tmpfs -x devtmpfs -x squashfs -x overlay -x efivarfs 2>/dev/null |
    LC_ALL=C awk 'NR > 1 && $2 > 0 {
      mount = $6; for (i = 7; i <= NF; i++) mount = mount " " $i
      gsub(/[\001-\037\177]/, " ", mount)
      printf "%d\t%d\t%s\n", $5, $4, mount
    }' | sort -t$'\t' -k1,1nr
}

# health_age -> seconds since the last sample; fails when there was none
health_age() {
  local m
  m=$(stat -c %Y "$STATE_DIR/memory.csv" 2>/dev/null) || return 1
  echo $(($(date +%s) - m))
}

# health_stale: sampling should be running, but the last sample is older than 3 intervals
health_stale() {
  local age
  sampling_on || return 1
  age=$(health_age) || return 1
  [ "$age" -gt $((3 * SAMPLE_INTERVAL_MIN * 60)) ]
}

# health_watch: called by the bot. Prints a warning when samples are still stale one interval after
# first being seen stale (so a laptop waking up is not an alarm), once per cool-down.
health_watch() {
  local since="$STATE_DIR/stale_since"
  health_stale || { rm -f "$since"; return 0; }
  if [ ! -e "$since" ]; then : > "$since"; return 0; fi
  [ $(($(date +%s) - $(stat -c %Y "$since"))) -ge $((SAMPLE_INTERVAL_MIN * 60)) ] || return 0
  rule_cooldown_ok watchdog || return 0
  mkdir -p "$STATE_DIR/cooldown"; : > "$STATE_DIR/cooldown/watchdog"
  printf '%s\nsnitchd stopped sampling: the last sample is %d minutes old.\nCheck: snitchd status\n' \
    "$(alert_head)" $(($(health_age) / 60))
}

cmd_health() {
  local age
  sampling_on || { echo "stale: sampling is off (snitchd install)"; return 1; }
  age=$(health_age) || { echo "stale: no sample yet"; return 1; }
  if health_stale; then echo "stale: last sample $((age / 60)) minutes ago"; return 1; fi
  echo "ok: last sample $age seconds ago"
}

# heartbeat_ping: tell an outside service a sample worked. The URL is secret, so curl reads it from stdin.
heartbeat_ping() {
  [ -n "${HEARTBEAT_URL:-}" ] && [ "${SNITCHD_DRY_RUN:-0}" != 1 ] || return 0
  printf 'url = "%s"\n' "$HEARTBEAT_URL" | curl -s -K - --max-time 10 -o /dev/null >/dev/null 2>&1 || true
}
