#!/usr/bin/env bash
# snitchd M5 live dashboard. Sourced by bin/snitchd and tests; do not run directly.
set -uo pipefail

_DASH_TMP=""

# dash_cols -> prints terminal width in columns (falls back to 80 when non-interactive)
dash_cols() {
  local cols="${SNITCHD_DASH_COLS:-}"
  if [ -z "$cols" ]; then
    cols=$(tput cols 2>/dev/null || true)
  fi
  if ! [[ "$cols" =~ ^[0-9]+$ ]] || [ "$cols" -lt 20 ]; then
    cols=80
  fi
  printf '%s\n' "$cols"
}

# dash_color_level PCT -> prints green (<60), yellow (<85), or red (>=85)
dash_color_level() {
  local pct="${1:-0}"
  awk -v p="$pct" 'BEGIN {
    v = p + 0
    if (v < 60) print "green"
    else if (v < 85) print "yellow"
    else print "red"
  }'
}

# dash_color_start LEVEL -> emits tput setaf sequence when color is enabled
dash_color_start() {
  local level="$1"
  [ "${SNITCHD_DASH_COLOR:-1}" = "0" ] && return 0
  case "$level" in
    green)  tput setaf 2 2>/dev/null || true ;;
    yellow) tput setaf 3 2>/dev/null || true ;;
    red)    tput setaf 1 2>/dev/null || true ;;
  esac
}

# dash_color_reset -> emits tput sgr0 when color is enabled
dash_color_reset() {
  [ "${SNITCHD_DASH_COLOR:-1}" = "0" ] && return 0
  tput sgr0 2>/dev/null || true
}

# dash_bar PCT WIDTH -> prints a progress bar of WIDTH blocks using filled and empty cells
dash_bar() {
  local pct="${1:-0}" width="${2:-20}"
  [ "$width" -lt 4 ] 2>/dev/null && width=4
  awk -v p="$pct" -v w="$width" 'BEGIN {
    v = p + 0
    if (v < 0) v = 0
    if (v > 100) v = 100
    filled = int((v * w / 100) + 0.5)
    if (filled > w) filled = w
    out = ""
    for (i = 0; i < filled; i++) out = out "█"
    for (i = filled; i < w; i++) out = out "░"
    printf "%s\n", out
  }'
}

# dash_fmt_gib KB -> formats kB to GiB with one decimal place
dash_fmt_gib() {
  awk -v kb="${1:-0}" 'BEGIN { printf "%.1f", (kb + 0) / 1048576 }'
}

# dash_fmt_short_mem KB -> formats kB as 3.1G (>= 0.1 GiB) or 412M
dash_fmt_short_mem() {
  awk -v kb="${1:-0}" 'BEGIN {
    v = kb + 0
    if (v >= 104858) printf "%.1fG", v / 1048576
    else printf "%dM", int((v + 512) / 1024)
  }'
}

# dash_trunc TEXT MAXLEN -> trims TEXT to fit within MAXLEN characters
dash_trunc() {
  local text="$1" max="$2"
  if [ "$max" -le 0 ] 2>/dev/null; then
    return 0
  fi
  if [ "${#text}" -le "$max" ]; then
    printf '%s' "$text"
  elif [ "$max" -le 3 ]; then
    printf '%s' "${text:0:$max}"
  else
    printf '%s...' "${text:0:$((max - 3))}"
  fi
}

# dash_alert_line MEM TOP_MEM CPU_PCT ZOMBIES -> prints current alert summary or "none"
dash_alert_line() {
  local mem="$1" top_mem="$2" cpu_pct="$3" zombies="$4"
  local avail_pct swap_pct swap_total zpid zppid zcomm zpcomm
  local tpid tkb tcomm hog_kb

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
  hog_kb=$(( ${PROC_RSS_MAX_MB:-2048} * 1024 ))
  if [[ "${tkb:-}" =~ ^[0-9]+$ ]] && [ "$tkb" -gt "$hog_kb" ]; then
    printf 'ram hog: pid %s (%s) uses %s\n' "$tpid" "$tcomm" "$(dash_fmt_short_mem "$tkb")"
    return 0
  fi

  printf 'none\n'
}

# dash_collect DIR SECONDS -> runs all collectors into DIR in parallel
dash_collect() {
  local dir="$1" secs="${2:-1}"
  cpu_usage "$secs" > "$dir/usage" 2>/dev/null &
  cpu_top 3 "$secs" > "$dir/ctop" 2>/dev/null &
  mem_summary > "$dir/mem" 2>/dev/null
  mem_top 3 > "$dir/mtop" 2>/dev/null
  cpu_load > "$dir/load" 2>/dev/null
  proc_state_counts > "$dir/counts" 2>/dev/null
  proc_zombies > "$dir/zombies" 2>/dev/null
  wait
}

# dash_emit_line TEXT -> prints TEXT and clears to end of line when in a terminal
dash_emit_line() {
  local eol=""
  if [ "${SNITCHD_DASH_COLOR:-1}" != "0" ] && [ -t 1 ]; then
    eol=$(tput el 2>/dev/null || true)
  fi
  printf '%s%s\n' "$1" "$eol"
}

# dash_render DIR [COLS] -> formats and prints one dashboard frame from collected files in DIR
dash_render() {
  local dir="$1" cols="${2:-$(dash_cols)}"
  local mem mtop ctop load usage counts zombies
  mem=$(cat "$dir/mem" 2>/dev/null || true)
  mtop=$(cat "$dir/mtop" 2>/dev/null || true)
  ctop=$(cat "$dir/ctop" 2>/dev/null || true)
  load=$(cat "$dir/load" 2>/dev/null || true)
  usage=$(cat "$dir/usage" 2>/dev/null || true)
  counts=$(cat "$dir/counts" 2>/dev/null || true)
  zombies=$(cat "$dir/zombies" 2>/dev/null || true)

  local total_kb used_kb avail_pct swap_pct mem_used_pct
  total_kb=$(kv_get total_kb "$mem"); total_kb=${total_kb:-0}
  used_kb=$(kv_get used_kb "$mem"); used_kb=${used_kb:-0}
  avail_pct=$(kv_get avail_pct "$mem"); avail_pct=${avail_pct:-100.0}
  swap_pct=$(kv_get swap_used_pct "$mem"); swap_pct=${swap_pct:-0.0}
  mem_used_pct=$(awk -v a="$avail_pct" 'BEGIN { u = 100 - (a + 0); if (u < 0) u = 0; if (u > 100) u = 100; printf "%.0f", u }')

  local cpu_pct cpu_int l1 l5 l15
  cpu_pct=$(kv_get cpu_pct "$usage"); cpu_pct=${cpu_pct:-0.0}
  cpu_int=$(awk -v c="$cpu_pct" 'BEGIN { printf "%.0f", c + 0 }')
  l1=$(kv_get load1 "$load"); l1=${l1:-0.00}
  l5=$(kv_get load5 "$load"); l5=${l5:-0.00}
  l15=$(kv_get load15 "$load"); l15=${l15:-0.00}

  local p_total p_r p_s p_d p_t p_z
  p_total=$(kv_get total "$counts"); p_total=${p_total:-0}
  p_r=$(kv_get R "$counts"); p_r=${p_r:-0}
  p_s=$(kv_get S "$counts"); p_s=${p_s:-0}
  p_d=$(kv_get D "$counts"); p_d=${p_d:-0}
  p_t=$(kv_get T "$counts"); p_t=${p_t:-0}
  p_z=$(kv_get Z "$counts"); p_z=${p_z:-0}

  local bar_w=20
  if [ "$cols" -lt 48 ]; then
    bar_w=8
  elif [ "$cols" -lt 68 ]; then
    bar_w=12
  fi

  local host now left right pad_len dashes="" i
  host=$(host_name)
  now=$(date '+%H:%M:%S')
  left="┌ snitchd ── ${host} ── ${now} "
  right=" q to quit ┐"
  pad_len=$(( cols - ${#left} - ${#right} ))
  if [ "$pad_len" -lt 2 ]; then
    pad_len=2
  fi
  for ((i = 0; i < pad_len; i++)); do dashes+="─"; done
  dash_emit_line "$(dash_trunc "${left}${dashes}${right}" "$cols")"

  local mem_bar mem_lvl mem_c0 mem_c1 used_g total_g mem_tail
  mem_bar=$(dash_bar "$mem_used_pct" "$bar_w")
  mem_lvl=$(dash_color_level "$mem_used_pct")
  mem_c0=$(dash_color_start "$mem_lvl")
  mem_c1=$(dash_color_reset)
  used_g=$(dash_fmt_gib "$used_kb")
  total_g=$(dash_fmt_gib "$total_kb")
  if [ "$cols" -lt 60 ]; then
    mem_tail=" ${used_g}/${total_g}G sw ${swap_pct}%"
  else
    mem_tail="   ${used_g} / ${total_g} GiB   swap ${swap_pct}%"
  fi
  dash_emit_line " MEMORY  ${mem_c0}${mem_bar} ${mem_used_pct}%${mem_c1}${mem_tail}"

  local cpu_bar cpu_lvl cpu_c0 cpu_c1 cpu_tail
  cpu_bar=$(dash_bar "$cpu_int" "$bar_w")
  cpu_lvl=$(dash_color_level "$cpu_int")
  cpu_c0=$(dash_color_start "$cpu_lvl")
  cpu_c1=$(dash_color_reset)
  if [ "$cols" -lt 60 ]; then
    cpu_tail=" ld ${l1} ${l5}"
  else
    cpu_tail="   load ${l1} ${l5} ${l15}"
  fi
  dash_emit_line " CPU     ${cpu_c0}${cpu_bar} ${cpu_int}%${cpu_c1}${cpu_tail}"

  dash_emit_line "$(dash_trunc " PROCS   ${p_total} total · R ${p_r} S ${p_s} D ${p_d} T ${p_t} Z ${p_z}" "$cols")"

  local top_ram="" pid val comm sep=""
  while IFS=$'\t' read -r pid val comm; do
    [ -n "$pid" ] || continue
    top_ram="${top_ram}${sep}${comm} $(dash_fmt_short_mem "$val")"
    sep=" · "
  done <<< "$mtop"
  dash_emit_line "$(dash_trunc " TOP RAM ${top_ram:-none}" "$cols")"

  local top_cpu=""
  sep=""
  while IFS=$'\t' read -r pid val comm; do
    [ -n "$pid" ] || continue
    top_cpu="${top_cpu}${sep}${comm} ${val}%"
    sep=" · "
  done <<< "$ctop"
  dash_emit_line "$(dash_trunc " TOP CPU ${top_cpu:-none}" "$cols")"

  local alert alert_c0="" alert_c1=""
  alert=$(dash_alert_line "$mem" "$mtop" "$cpu_pct" "$zombies")
  if [ "$alert" != "none" ]; then
    alert_c0=$(dash_color_start "red")
    alert_c1=$(dash_color_reset)
  else
    alert_c0=$(dash_color_start "green")
    alert_c1=$(dash_color_reset)
  fi
  dash_emit_line " ALERT   ${alert_c0}$(dash_trunc "$alert" $((cols - 9)))${alert_c1}"
}

# dash_cleanup -> restores cursor, resets colors, and removes temporary directory
dash_cleanup() {
  tput cnorm 2>/dev/null || true
  tput sgr0 2>/dev/null || true
  if [ -n "${_DASH_TMP:-}" ] && [ -d "$_DASH_TMP" ]; then
    rm -rf "$_DASH_TMP"
  fi
  _DASH_TMP=""
}

# dash_main -> live terminal dashboard loop (q to quit, Ctrl+C restores terminal)
dash_main() {
  local secs="${SNITCHD_DASH_SECS:-1}"
  local wait_s="${SNITCHD_DASH_WAIT:-1}"
  local max_frames="${SNITCHD_DASH_MAX_FRAMES:-0}"
  local frame=0 key="" first=1

  _DASH_TMP=$(mktemp -d "${TMPDIR:-/tmp}/snitchd-dash.XXXXXX") || return 1
  trap 'dash_cleanup; exit 0' INT TERM
  trap 'dash_cleanup' EXIT

  if [ -t 1 ]; then
    tput civis 2>/dev/null || true
    tput clear 2>/dev/null || true
  fi

  while :; do
    if [ "$first" -eq 1 ] && [ "${SNITCHD_DASH_SECS:-}" = "" ]; then
      dash_collect "$_DASH_TMP" "0.2"
      first=0
    else
      dash_collect "$_DASH_TMP" "$secs"
    fi

    if [ -t 1 ]; then
      tput cup 0 0 2>/dev/null || true
    fi
    dash_render "$_DASH_TMP" "$(dash_cols)"
    if [ -t 1 ]; then
      tput ed 2>/dev/null || true
    fi

    frame=$((frame + 1))
    if [ "$max_frames" -gt 0 ] 2>/dev/null && [ "$frame" -ge "$max_frames" ]; then
      break
    fi

    key=""
    if read -rsn1 -t "$wait_s" key 2>/dev/null; then
      case "$key" in
        q|Q) break ;;
      esac
    fi
  done

  dash_cleanup
  trap - INT TERM EXIT
  if [ -t 1 ]; then
    clear 2>/dev/null || true
  fi
  return 0
}
