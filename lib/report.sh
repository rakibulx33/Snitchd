#!/usr/bin/env bash
# snitchd daily report. Sourced by bin/snitchd; do not run directly.
set -uo pipefail

# A light closing line, in the spirit of ram-altman. One is picked by the day of the year so it rotates.
report_closing() {
  local -a lines=(
    'Your PC says: "I'"'"'m fine. Mostly."'
    'Your PC says: "Nothing to see here. Probably."'
    'Your PC says: "Swap and I are not on speaking terms."'
    'Your PC says: "Please do not open another tab."'
  )
  printf '%s' "${lines[$((10#$(date '+%j') % ${#lines[@]}))]}"
}

# report_build [YYYY-MM-DD]: print the report for that day (default today), built only from that day's CSV rows.
report_build() {
  local day="${1:-$(today)}" memf="$STATE_DIR/memory.csv" cpuf="$STATE_DIR/cpu.csv" evf="$STATE_DIR/events.csv"
  local nice_day samples mem_line cpu_line top_line zombies alerts by_rule

  nice_day=$(date -d "$day" '+%d %b %Y' 2>/dev/null || echo "$day")
  samples=$(awk -F, -v d="$day" 'NR > 1 && index($1, d) == 1 { n++ } END { print n + 0 }' "$memf" 2>/dev/null)
  samples=${samples:-0}

  printf 'snitchd daily report · %s · %s\n\n' "$(host_name)" "$nice_day"
  if [ "$samples" -eq 0 ]; then
    printf 'No samples were recorded on this day. Is snitchd installed? (snitchd install)\n'
    return 0
  fi

  # memory: used% = 100 - available%, so the peak is the lowest available% of the day
  mem_line=$(awk -F, -v d="$day" '
    NR > 1 && index($1, d) == 1 && $5 != "" {
      n++; sum += $5
      if (n == 1 || $5 + 0 < min + 0) { min = $5; at = substr($1, 12, 5) }
    }
    END { if (n) printf "avg %.1f%% used · peak %.1f%% at %s", 100 - sum / n, 100 - min, at }' "$memf")
  cpu_line=$(awk -F, -v d="$day" '
    NR > 1 && index($1, d) == 1 && $2 != "" {
      n++; sum += $2
      if (n == 1 || $2 + 0 > max + 0) { max = $2; at = substr($1, 12, 5) }
    }
    END { if (n) printf "avg %.1f%% · peak %.1f%% at %s", sum / n, max, at }' "$cpuf" 2>/dev/null)

  # the process that was the biggest RAM user most often (ties go to the smaller name, so it is stable)
  top_line=$(awk -F, -v d="$day" -v total="$samples" '
    NR > 1 && index($1, d) == 1 && $9 != "" && $9 != "-" { c[$9]++ }
    END {
      for (k in c) if (c[k] > m || (c[k] == m && k < best)) { m = c[k]; best = k }
      if (m) printf "%s — top RAM user in %d of %d samples", best, m, total
    }' "$memf")

  zombies=$(awk -F, -v d="$day" '
    NR > 1 && index($1, d) == 1 && $2 == "zombie" && !($4 in z) { z[$4] = 1; n++ }
    END { print n + 0 }' "$evf" 2>/dev/null)
  alerts=$(awk -F, -v d="$day" 'NR > 1 && index($1, d) == 1 && $7 == 1 { n++ } END { print n + 0 }' "$evf" 2>/dev/null)
  by_rule=$(awk -F, -v d="$day" '
    NR > 1 && index($1, d) == 1 && $7 == 1 { c[$2]++ }
    END { for (k in c) printf "%s ×%d\n", k, c[k] }' "$evf" 2>/dev/null | sort | paste -sd, - | sed 's/,/, /g')

  printf 'Memory       %s\n' "${mem_line:-no data}"
  printf 'CPU          %s\n' "${cpu_line:-no data}"
  if [ "${zombies:-0}" -eq 1 ]; then
    printf 'Procs        1 zombie seen\n'
  else
    printf 'Procs        %s zombies seen\n' "${zombies:-0}"
  fi
  if [ "${alerts:-0}" -gt 0 ]; then
    printf 'Alerts       %s sent (%s)\n' "$alerts" "$by_rule"
  else
    printf 'Alerts       0 sent\n'
  fi
  [ ! -s "$STATE_DIR/held" ] || printf 'Paused       %s\n' "$(awk '{ printf "%s%s (%s)", (NR > 1 ? ", " : ""), $1, $3 }' "$STATE_DIR/held")"
  printf '\n'
  [ -n "$top_line" ] && printf 'Most wanted: %s.\n' "$top_line"
  report_closing
  printf '\n'
}

# maybe_daily_report: at the end of every sample. Sends the report once per day, after DAILY_REPORT_HOUR.
# last_report holds the date of the last report. It is written only after a successful send,
# so a failed send (no internet) is tried again on the next sample.
maybe_daily_report() {
  local day hour yday last
  # yesterday's report was never sent (no internet, or the laptop was off before midnight): send it now
  yday=$(date -d yesterday '+%Y-%m-%d')
  last=$(cat "$STATE_DIR/last_report" 2>/dev/null)
  if [[ "$last" < "$yday" ]] && grep -q "^${yday}T" "$STATE_DIR/memory.csv" 2>/dev/null; then
    if notify "$(report_build "$yday")"; then printf '%s\n' "$yday" > "$STATE_DIR/last_report"; fi
  fi
  day=$(today)
  hour=$((10#$(date '+%H')))
  [ "$hour" -ge "${DAILY_REPORT_HOUR:-21}" ] || return 0
  [ "$(cat "$STATE_DIR/last_report" 2>/dev/null)" = "$day" ] && return 0
  if notify "$(report_build "$day")"; then
    printf '%s\n' "$day" > "$STATE_DIR/last_report"
  fi
  return 0
}
