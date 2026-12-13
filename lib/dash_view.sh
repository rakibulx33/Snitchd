#!/usr/bin/env bash
# snitchd terminal dashboard drawing. Builds D_FRAME with bash only, so a redraw is instant.
# shellcheck disable=SC2034,SC2153  # the D_* state is set in dash.sh
set -uo pipefail

dash_view_init() {
  local utf=0
  case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in *[Uu][Tt][Ff]-8*|*[Uu][Tt][Ff]8*) utf=1 ;; esac
  if [ "$utf" = 1 ]; then D_FULL="█" D_EMPTY="░" D_SPARKS="▁ ▂ ▃ ▄ ▅ ▆ ▇ █" D_ARROWS="↑↓"
  else D_FULL="#" D_EMPTY="." D_SPARKS="_ . - = + * % #" D_ARROWS="up/down"; fi
  if [ "${SNITCHD_DASH_COLOR:-1}" = 0 ] || [ -n "${NO_COLOR:-}" ]; then
    C_0="" C_T="" C_DIM="" C_OK="" C_WARN="" C_BAD="" C_SEL=""
  else
    C_0=$'\e[0m' C_T=$'\e[1;36m' C_DIM=$'\e[90m' C_OK=$'\e[32m' C_WARN=$'\e[33m' C_BAD=$'\e[1;31m' C_SEL=$'\e[7m'
  fi
}

# line TEXT [COLOR]: one screen line, cut to the width
line() {
  [ "$D_LINES" -lt $((D_H - 1)) ] || return 0
  D_FRAME+="${2:-}${1:0:D_W}${2:+$C_0}"$'\e[K\n'
  D_LINES=$((D_LINES + 1))
}

# meter LABEL PERCENT "extra text"
meter() {
  local pct=${2%.*} width=20 fill bar="" i color=$C_OK
  [[ "$pct" =~ ^[0-9]+$ ]] || pct=0
  [ "$pct" -le 100 ] || pct=100
  [ "$D_W" -ge 80 ] || width=10
  fill=$(((pct * width + 50) / 100))
  for ((i = 0; i < width; i++)); do if [ "$i" -lt "$fill" ]; then bar+=$D_FULL; else bar+=$D_EMPTY; fi; done
  [ "$pct" -lt 60 ] || color=$C_WARN
  [ "$pct" -lt 85 ] || color=$C_BAD
  local head tail
  printf -v head '%-5s' "$1"
  printf -v tail ' %3d%%  %s' "$pct" "$3"
  D_FRAME+="$head$color$bar$C_0${tail:0:$((D_W - width - 5))}"$'\e[K\n'
  D_LINES=$((D_LINES + 1))
}

gib() { local v=$(( (${1:-0} * 10 + 524288) / 1048576 )); printf -v "$2" '%d.%d' $((v / 10)) $((v % 10)); }

dash_is_secret() { case "$1" in TELEGRAM_BOT_TOKEN|HEARTBEAT_URL) return 0 ;; esac; return 1; }

# text_lines "text" ROOM: a scrollable block of plain lines
text_lines() {
  local -a all
  local i
  mapfile -t all <<< "$1"
  [ "$D_TOP" -lt "${#all[@]}" ] || D_TOP=$((${#all[@]} - 1))
  for ((i = D_TOP; i < ${#all[@]} && i < D_TOP + $2; i++)); do line "${all[i]}"; done
}

draw_processes() {
  local room=$((D_H - D_LINES - 4)) i first=0 pid uid cpu mem state comm row user head
  printf -v head '  %-7s %-10s %6s %6s %-2s %s' PID USER CPU% MEM% S COMMAND
  line "$head" "$C_T"
  [ "$D_SEL" -lt "$room" ] || first=$((D_SEL - room + 1))
  for ((i = first; i < ${#D_ROWS[@]} && i < first + room; i++)); do
    IFS=$'\t' read -r pid uid cpu mem state comm <<< "${D_ROWS[i]}"
    user=${D_USER[$uid]:-$uid}
    printf -v row '%-7s %-10.10s %6s %6s %-2s %s' "$pid" "$user" "$cpu" "$mem" "$state" "$comm"
    declare -F hold_is >/dev/null && hold_is "$pid" && row+="  [paused]"
    if [ "$i" = "$D_SEL" ]; then line "> $row" "$C_SEL"
    elif [ "$state" = Z ]; then line "  $row" "$C_BAD"
    else line "  $row"; fi
  done
  [ "${#D_ROWS[@]}" -gt 0 ] || line "  no process matches (Esc clears the search and filter)" "$C_DIM"
}

draw_settings() {
  local -a keys
  local i key val
  read -r -d '' -a keys <<< "$CONFIG_KEYS"
  line "Settings   Enter edits the selected line" "$C_T"
  for ((i = 0; i < ${#keys[@]}; i++)); do
    key=${keys[i]} val=${!key}
    if dash_is_secret "$key"; then if [ -n "$val" ]; then val="set (hidden)"; else val="not set"; fi; fi
    printf -v val '%-22s %s' "$key" "$val"
    if [ "$i" = "$D_SET" ]; then line "> $val" "$C_SEL"; else line "  $val"; fi
  done
}

DASH_HELP="Processes
  up/down, PgUp/PgDn  choose a process
  k      kill it (asks first; SIGTERM, then SIGKILL only if you agree)
  h      pause it, or resume it
  Enter  show its process tree
  s      sort by CPU or memory
  f      show all / zombies / orphans
  /      search by name or PID      Esc clears
Everywhere
  1-5    Processes, Alerts, Settings, Report, Actions
  p      freeze the screen          q  back, or quit"

dash_draw() {
  D_FRAME="" D_LINES=0
  if [ "$D_W" -lt 60 ] || [ "$D_H" -lt 15 ]; then
    line "window too small: make it at least 60x15 (q quits)"
    return 0
  fi
  local total used avail swt swu swp up=${D_UP%.*} head right alert
  total=$(kv_get total_kb "$D_MEM"); used=$(kv_get used_kb "$D_MEM"); avail=$(kv_get avail_pct "$D_MEM")
  swt=$(kv_get swap_total_kb "$D_MEM"); swu=$(kv_get swap_used_kb "$D_MEM"); swp=$(kv_get swap_used_pct "$D_MEM")
  up=${up:-0}
  right="sampling $D_SAMPLING"
  [ "$D_PAUSED" = 0 ] || right="FROZEN  $right"
  printf -v head 'SNITCHD  %s  up %dd %dh  load %s' "$D_HOST" $((up / 86400)) $((up % 86400 / 3600)) "$D_LOAD"
  printf -v head '%-*.*s%s' $((D_W - ${#right})) $((D_W - ${#right} - 1)) "$head" "$right"
  line "$head" "$C_T"
  local g1 g2 s1 s2
  gib "$used" g1; gib "$total" g2; gib "$swu" s1; gib "$swt" s2
  meter CPU "$D_CPU" "$D_SPARK_CPU"
  meter RAM "$((100 - ${avail%.*}))" "$g1/$g2 GiB  $D_SPARK_RAM"
  meter Swap "${swp:-0}" "$s1/$s2 GiB"
  [ -z "$D_EXTRA" ] || line "$D_EXTRA"
  alert=$(dash_alert_line "$D_MEM" "" "$D_CPU" "${D_ZOMBIES%$'\n'}")
  if [ "$alert" = none ]; then line "ok: no problem found" "$C_OK"; else line "! $alert" "$C_BAD"; fi

  local room=$((D_H - D_LINES - 3))
  case "$D_VIEW" in
    main) draw_processes ;;
    tree) line "Process tree of $D_SEL_PID" "$C_T"; text_lines "$D_TREE" $((room - 1)) ;;
    alerts)
      line "Recent alerts, newest first" "$C_T"
      local ev="no alerts yet"
      [ -s "$STATE_DIR/events.csv" ] && ev=$(tail -n +2 "$STATE_DIR/events.csv" | tail -n 100 | tac | awk -F, '{ printf "%s  %-14s %-6s %s %s\n", $1, $2, $3, $5, $6 }')
      text_lines "$ev" $((room - 1)) ;;
    settings) draw_settings ;;
    report) line "Today's report   r sends it" "$C_T"; text_lines "$(report_build 2>/dev/null)" $((room - 1)) ;;
    actions)
      line "Actions" "$C_T"
      line "  o  switch sampling on"
      line "  x  switch sampling off"
      line "  t  send a test alert"
      line "  r  send today's report" ;;
    help) text_lines "$DASH_HELP" "$room" ;;
  esac
  while [ "$D_LINES" -lt $((D_H - 4)) ]; do line ""; done
  if [ -n "$D_ASK" ]; then line "$D_ASK_TEXT" "$C_WARN"
  else line "${D_MSG:-${D_SEARCH:+search: $D_SEARCH}${D_MSG:-}}" "$C_WARN"; fi
  if [ "$D_VIEW" = main ]; then line "$D_ARROWS select  k kill  h hold  s sort  / search  f filter  ? help  q quit" "$C_DIM"
  else line "$D_ARROWS move  q back  ? help" "$C_DIM"; fi
  local tabs="1 Processes  2 Alerts  3 Settings  4 Report  5 Actions"
  [ "$D_FILTER" = all ] || tabs+="   [filter: $D_FILTER]"
  line "$tabs" "$C_T"
}

# dash_alert_line MEM TOP_MEM CPU_PCT ZOMBIES -> one-line summary of the current problem, or "none"
dash_alert_line() {
  local mem="$1" top_mem="$2" cpu_pct="$3" zombies="$4"
  local avail_pct swap_pct swap_total zpid zppid zcomm zpcomm tpid tkb tcomm
  if [ -n "$zombies" ]; then
    IFS=$'\t' read -r zpid zppid zcomm zpcomm <<< "${zombies%%$'\n'*}"
    printf 'zombie pid %s (%s), parent %s (%s)\n' "$zpid" "$zcomm" "$zppid" "$zpcomm"
    return 0
  fi
  avail_pct=$(kv_get avail_pct "$mem")
  if [ -n "$avail_pct" ] && num_lt "$avail_pct" "${MEM_AVAIL_MIN_PCT:-10}"; then
    printf 'low memory: %s%% available (below %s%%)\n' "$avail_pct" "${MEM_AVAIL_MIN_PCT:-10}"
    return 0
  fi
  swap_total=$(kv_get swap_total_kb "$mem")
  swap_pct=$(kv_get swap_used_pct "$mem")
  if [ "${swap_total:-0}" -gt 0 ] 2>/dev/null && [ -n "$swap_pct" ] && num_gt "$swap_pct" "${SWAP_USED_MAX_PCT:-50}"; then
    printf 'swap pressure: %s%% used (above %s%%)\n' "$swap_pct" "${SWAP_USED_MAX_PCT:-50}"
    return 0
  fi
  if [ -n "$cpu_pct" ] && num_gt "$cpu_pct" "${CPU_MAX_PCT:-90}"; then
    printf 'high cpu: %s%% (above %s%%)\n' "$cpu_pct" "${CPU_MAX_PCT:-90}"
    return 0
  fi
  IFS=$'\t' read -r tpid tkb tcomm <<< "${top_mem%%$'\n'*}"
  if [[ "${tkb:-}" =~ ^[0-9]+$ ]] && [ "$tkb" -gt $((${PROC_RSS_MAX_MB:-2048} * 1024)) ]; then
    printf 'ram hog: pid %s (%s) uses %d MiB\n' "$tpid" "$tcomm" $((tkb / 1024))
    return 0
  fi
  printf 'none\n'
}
