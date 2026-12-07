#!/usr/bin/env bash
# snitchd M5 live neon dashboard. Sourced by bin/snitchd and tests; do not run directly.
set -uo pipefail

_DASH_TMP=""

# dash_cols -> prints terminal width in columns (falls back to 112 when non-interactive)
dash_cols() {
  local cols="${SNITCHD_DASH_COLS:-}"
  if [ -z "$cols" ]; then
    cols=$(tput cols 2>/dev/null || true)
  fi
  if ! [[ "$cols" =~ ^[0-9]+$ ]] || [ "$cols" -lt 40 ]; then
    cols=112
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

# dash_c CODE -> emits ANSI SGR escape sequence when SNITCHD_DASH_COLOR!=0
dash_c() {
  [ "${SNITCHD_DASH_COLOR:-1}" = "0" ] && return 0
  printf '\033[%sm' "$1"
}

# dash_color_start LEVEL -> emits green/yellow/red color sequence
dash_color_start() {
  local level="$1"
  [ "${SNITCHD_DASH_COLOR:-1}" = "0" ] && return 0
  case "$level" in
    green)  printf '\033[92m' ;;
    yellow) printf '\033[93m' ;;
    red)    printf '\033[91m' ;;
  esac
}

# dash_color_reset -> resets terminal colors when color is enabled
dash_color_reset() {
  [ "${SNITCHD_DASH_COLOR:-1}" = "0" ] && return 0
  printf '\033[0m'
}

# dash_bar PCT WIDTH -> prints a progress bar of WIDTH blocks
dash_bar() {
  local pct="${1:-0}" width="${2:-16}"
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

# dash_neon_bar PCT WIDTH [MODE] -> glowing 24-bit neon light bar (falls back to dash_bar when color=0)
dash_neon_bar() {
  local pct="${1:-0}" width="${2:-16}" mode="${3:-ram}"
  if [ "${SNITCHD_DASH_COLOR:-1}" = "0" ]; then
    dash_bar "$pct" "$width"
    return 0
  fi
  [ "$width" -lt 4 ] 2>/dev/null && width=4
  awk -v p="$pct" -v w="$width" -v m="$mode" 'BEGIN {
    v = p + 0
    if (v < 0) v = 0
    if (v > 100) v = 100
    filled = int((v * w / 100) + 0.5)
    if (filled > w) filled = w
    out = ""
    for (i = 0; i < filled; i++) {
      if (m == "ram") {
        # Neon light gradient across segmented cells + bright glowing leading edge
        t = (filled > 1) ? i / (filled - 1) : 1.0
        if (v < 60) {
          r = int(0 + t * 65); g = int(240 + t * 15); b = int(225 - t * 95)
          if (i == filled - 1) { r = 185; g = 255; b = 240 }
        } else if (v < 85) {
          r = int(130 + t * 125); g = int(255 - t * 30); b = int(25 + (1 - t) * 35)
          if (i == filled - 1) { r = 255; g = 250; b = 160 }
        } else {
          r = 255; g = int(125 - t * 90); b = int(45 + t * 80)
          if (i == filled - 1) { r = 255; g = 190; b = 220 }
        }
        out = out sprintf("\033[38;2;%d;%d;%dm▮", r, g, b)
      } else {
        if (v < 60)      { r = 45;  g = 245; b = 120; if (i == filled - 1) { r = 170; g = 255; b = 200 } }
        else if (v < 85) { r = 255; g = 215; b = 45;  if (i == filled - 1) { r = 255; g = 245; b = 155 } }
        else             { r = 255; g = 60;  b = 95;  if (i == filled - 1) { r = 255; g = 180; b = 200 } }
        out = out sprintf("\033[38;2;%d;%d;%dm▮", r, g, b)
      }
    }
    if (filled < w) {
      out = out "\033[38;2;65;78;105m"
      for (i = filled; i < w; i++) out = out "▯"
    }
    out = out "\033[0m"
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

# dash_trunc TEXT MAXLEN -> trims plain TEXT to MAXLEN characters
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

# dash_vis_len TEXT -> prints visible character count ignoring ANSI CSI sequences
dash_vis_len() {
  local stripped
  stripped=$(printf '%s' "$1" | sed $'s/\033\\[[0-9;]*m//g')
  printf '%d\n' "${#stripped}"
}

# dash_pad TEXT WIDTH -> pads TEXT with spaces on the right to visible WIDTH
dash_pad() {
  local text="$1" width="$2" vlen pad i
  vlen=$(dash_vis_len "$text")
  pad=$((width - vlen))
  printf '%s' "$text"
  if [ "$pad" -gt 0 ]; then
    for ((i = 0; i < pad; i++)); do printf ' '; done
  fi
}

# dash_uptime -> reads $PROC/uptime and formats as "3 days, 6 hours" or "12 mins"
dash_uptime() {
  local proc_root="${SNITCHD_PROC:-${PROC:-/proc}}"
  local up_file="$proc_root/uptime"
  if [ ! -r "$up_file" ]; then
    printf 'unknown\n'
    return 0
  fi
  awk '{
    s = int($1 + 0)
    d = int(s / 86400)
    h = int((s % 86400) / 3600)
    m = int((s % 3600) / 60)
    if (d > 0) {
      printf "%d day%s, %d hour%s\n", d, (d == 1 ? "" : "s"), h, (h == 1 ? "" : "s")
    } else if (h > 0) {
      printf "%d hour%s, %d min%s\n", h, (h == 1 ? "" : "s"), m, (m == 1 ? "" : "s")
    } else {
      printf "%d min%s\n", m, (m == 1 ? "" : "s")
    }
    exit
  }' "$up_file" 2>/dev/null || printf 'unknown\n'
}

# dash_timing_info -> prints last_check<TAB>next_check<TAB>cooldown_status from $STATE_DIR
dash_timing_info() {
  local last_ts="never" next_chk="manual" cd_stat="ready"
  local interval="${SAMPLE_INTERVAL_MIN:-5}" cd_min="${ALERT_COOLDOWN_MIN:-60}"
  local now_ep last_ep diff rem newest_cd=0 f mtime

  if [ -s "${STATE_DIR:-}/memory.csv" ]; then
    last_ts=$(awk -F, 'NR > 1 { v = $1 } END { print v }' "$STATE_DIR/memory.csv" 2>/dev/null)
    if [ -n "$last_ts" ]; then
      last_ep=$(date -d "$last_ts" '+%s' 2>/dev/null || true)
      now_ep=$(date '+%s')
      if [[ "$last_ep" =~ ^[0-9]+$ ]]; then
        diff=$(( last_ep + interval * 60 - now_ep ))
        if [ "$diff" -le 0 ]; then
          next_chk="due now"
        else
          next_chk=$(printf 'in %02d:%02d' $((diff / 60)) $((diff % 60)))
        fi
        last_ts=$(date -d "@$last_ep" '+%b %d, %Y %I:%M:%S %p' 2>/dev/null || printf '%s' "$last_ts")
      fi
    else
      last_ts="never"
    fi
  fi

  if [ -d "${STATE_DIR:-}/cooldown" ]; then
    now_ep=$(date '+%s')
    for f in "$STATE_DIR"/cooldown/*; do
      [ -e "$f" ] || continue
      mtime=$(stat -c '%Y' "$f" 2>/dev/null || true)
      if [[ "$mtime" =~ ^[0-9]+$ ]] && [ "$mtime" -gt "$newest_cd" ]; then
        newest_cd=$mtime
      fi
    done
    if [ "$newest_cd" -gt 0 ]; then
      rem=$(( (newest_cd + cd_min * 60 - now_ep + 59) / 60 ))
      if [ "$rem" -gt 0 ]; then
        cd_stat="${rem} min remaining"
      fi
    fi
  fi

  printf '%s\t%s\t%s\n' "$last_ts" "$next_chk" "$cd_stat"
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
  cpu_top 50 "$secs" > "$dir/ctop" 2>/dev/null &
  mem_summary > "$dir/mem" 2>/dev/null
  mem_top 12 > "$dir/mtop" 2>/dev/null
  cpu_load > "$dir/load" 2>/dev/null
  proc_list > "$dir/plist" 2>/dev/null
  proc_state_counts > "$dir/counts" 2>/dev/null
  proc_zombies > "$dir/zombies" 2>/dev/null
  proc_orphans > "$dir/orphans" 2>/dev/null
  wait
}

# dash_emit_line TEXT -> prints TEXT and clears to end of line on TTY
dash_emit_line() {
  local eol=""
  if [ "${SNITCHD_DASH_COLOR:-1}" != "0" ] && [ -t 1 ]; then
    eol=$(tput el 2>/dev/null || true)
  fi
  printf '%s%s\n' "$1" "$eol"
}

# dash_box TITLE WIDTH BODY [MIN_BODY_LINES] -> prints a neon-bordered card of exact outer WIDTH
dash_box() {
  local title="$1" width="$2" body="$3" min_lines="${4:-0}"
  local inner=$((width - 4))
  local bc tc rc i dashes="" line count=0
  bc=$(dash_c '38;2;130;110;255')
  tc=$(dash_c '38;2;0;235;255;1')
  rc=$(dash_color_reset)

  for ((i = 0; i < width - 2; i++)); do dashes+="─"; done
  printf '%s╭%s╮%s\n' "$bc" "$dashes" "$rc"
  printf '%s│%s %s %s│%s\n' "$bc" "$rc" "$(dash_pad "${tc}${title}${rc}" "$inner")" "$bc" "$rc"

  while IFS= read -r line || [ -n "$line" ]; do
    printf '%s│%s %s %s│%s\n' "$bc" "$rc" "$(dash_pad "$line" "$inner")" "$bc" "$rc"
    count=$((count + 1))
  done <<< "$body"

  while [ "$count" -lt "$min_lines" ]; do
    printf '%s│%s %s %s│%s\n' "$bc" "$rc" "$(dash_pad "" "$inner")" "$bc" "$rc"
    count=$((count + 1))
  done

  printf '%s╰%s╯%s\n' "$bc" "$dashes" "$rc"
}

# dash_zip_two BOX1 BOX2 GAP -> prints two multi-line boxes side-by-side
dash_zip_two() {
  local b1="$1" b2="$2" gap="${3:-1}"
  local -a a1 a2
  local n1 n2 max i sp=""
  mapfile -t a1 <<< "$b1"
  mapfile -t a2 <<< "$b2"
  n1=${#a1[@]}; n2=${#a2[@]}
  max=$n1; [ "$n2" -gt "$max" ] && max=$n2
  for ((i = 0; i < gap; i++)); do sp+=" "; done
  for ((i = 0; i < max; i++)); do
    dash_emit_line "${a1[$i]:-}$sp${a2[$i]:-}"
  done
}

# dash_zip_three BOX1 BOX2 BOX3 GAP -> prints three multi-line boxes side-by-side
dash_zip_three() {
  local b1="$1" b2="$2" b3="$3" gap="${4:-1}"
  local -a a1 a2 a3
  local n1 n2 n3 max i sp=""
  mapfile -t a1 <<< "$b1"
  mapfile -t a2 <<< "$b2"
  mapfile -t a3 <<< "$b3"
  n1=${#a1[@]}; n2=${#a2[@]}; n3=${#a3[@]}
  max=$n1; [ "$n2" -gt "$max" ] && max=$n2; [ "$n3" -gt "$max" ] && max=$n3
  for ((i = 0; i < gap; i++)); do sp+=" "; done
  for ((i = 0; i < max; i++)); do
    dash_emit_line "${a1[$i]:-}$sp${a2[$i]:-}$sp${a3[$i]:-}"
  done
}

# dash_render_header WIDTH [TAB] -> renders the neon SNITCHD header and tab bar
dash_render_header() {
  local w="$1" tab="${2:-1}"
  local c_c1 c_c2 c_p1 c_p2 c_grn c_wht c_sub c_dim c_rst
  c_c1=$(dash_c '38;2;0;245;255;1')
  c_c2=$(dash_c '38;2;75;185;255;1')
  c_p1=$(dash_c '38;2;145;110;255;1')
  c_p2=$(dash_c '38;2;195;90;255;1')
  c_grn=$(dash_c '38;2;57;255;135;1')
  c_wht=$(dash_c '97;1')
  c_sub=$(dash_c '38;2;150;165;195')
  c_dim=$(dash_c '38;2;95;110;140')
  c_rst=$(dash_color_reset)

  local tinfo last_chk next_chk cd_stat
  tinfo=$(dash_timing_info)
  IFS=$'\t' read -r last_chk next_chk cd_stat <<< "$tinfo"

  if [ "$w" -ge 104 ]; then
    local left_w=46 mid_w=35 right_w
    right_w=$(( w - left_w - mid_w - 4 ))
    [ "$right_w" -lt 24 ] && right_w=24

    local l1 l2 l3 l4 l5 m1 m2 m3 m4 m5 r1 r2 r3 r4 r5
    l1="          ${c_c1}____ _  _ _ _____ ____ _  _ ___${c_rst}"
    l2="  ${c_grn}/\\${c_rst}     ${c_c1}/ ___| \\| | |_   _/ ___| || |   \\${c_rst}"
    l3="${c_grn}─/  \\__${c_rst}  ${c_c2}\\___ \\ .\` | | | || |   | __ | |) |${c_rst}"
    l4="     ${c_grn}\\/${c_rst}   ${c_p1}___) | |\\  | | || |___| || |___/${c_rst}"
    l5="         ${c_p2}|____/|_| \\_| |_| \\____|_||_|___/${c_rst}"

    m1=""
    m2="${c_wht}Automated Process Watchdog${c_rst}"
    m3="${c_sub}Linux System Monitor & Alert Agent${c_rst}"
    m4="${c_grn}● Running${c_rst} ${c_sub}(snitchd)${c_rst}"
    m5=""

    r1=""
    r2="${c_sub}Last Check     :${c_rst} ${c_wht}${last_chk}${c_rst}"
    r3="${c_sub}Next Check     :${c_rst} ${c_wht}${next_chk}${c_rst}"
    r4="${c_sub}Alert Cooldown :${c_rst} ${c_wht}${cd_stat}${c_rst}"
    r5=""

    dash_emit_line "$(dash_pad "$l1" "$left_w") ${c_dim}│${c_rst}  $(dash_pad "$m1" "$mid_w") $(dash_pad "$r1" "$right_w")"
    dash_emit_line "$(dash_pad "$l2" "$left_w") ${c_dim}│${c_rst}  $(dash_pad "$m2" "$mid_w") $(dash_pad "$r2" "$right_w")"
    dash_emit_line "$(dash_pad "$l3" "$left_w") ${c_dim}│${c_rst}  $(dash_pad "$m3" "$mid_w") $(dash_pad "$r3" "$right_w")"
    dash_emit_line "$(dash_pad "$l4" "$left_w") ${c_dim}│${c_rst}  $(dash_pad "$m4" "$mid_w") $(dash_pad "$r4" "$right_w")"
    dash_emit_line "$(dash_pad "$l5" "$left_w") ${c_dim}│${c_rst}  $(dash_pad "$m5" "$mid_w") $(dash_pad "$r5" "$right_w")"
  else
    dash_emit_line "$(dash_trunc "${c_grn}/\\/${c_rst} ${c_c1}SNITCHD${c_rst}  ${c_wht}Automated Process Watchdog${c_rst}  ${c_grn}● Running${c_rst}" "$w")"
    dash_emit_line "$(dash_trunc "${c_sub}Last:${c_rst} $last_chk  ${c_sub}Next:${c_rst} $next_chk  ${c_sub}Cooldown:${c_rst} $cd_stat" "$w")"
  fi

  local -a labels=("[1] Dashboard" "[2] Processes" "[3] Alerts" "[4] Logs" "[5] Reports" "[6] Settings" "[q] Quit")
  local bc c_act bar="" idx lbl gap_w=2 gpad="" i
  bc=$(dash_c '38;2;130;110;255')
  c_act=$(dash_c '48;2;115;92;255;97;1')

  if [ "$w" -ge 96 ]; then
    # Spread the 7 tabs across the full inner width
    local total_txt=0 extra
    for lbl in "${labels[@]}"; do
      total_txt=$(( total_txt + ${#lbl} + 2 ))
    done
    extra=$(( w - 4 - total_txt ))
    if [ "$extra" -gt 6 ]; then
      gap_w=$(( extra / 6 ))
    fi
    for ((i = 0; i < gap_w; i++)); do gpad+=" "; done
    for ((idx = 0; idx < ${#labels[@]}; idx++)); do
      lbl="${labels[$idx]}"
      [ "$idx" -gt 0 ] && bar+="$gpad"
      if [ "$((idx + 1))" -eq "$tab" ]; then
        bar+="${c_act} ${lbl} ${c_rst}"
      else
        bar+="${c_wht} ${lbl} ${c_rst}"
      fi
    done
  else
    bar=$(dash_trunc "[1]Dash [2]Procs [3]Alerts [4]Logs [5]Rpt [6]Set [q]Quit" $((w - 4)))
  fi

  local dashes=""
  for ((i = 0; i < w - 2; i++)); do dashes+="─"; done
  dash_emit_line "${bc}╭${dashes}╮${c_rst}"
  dash_emit_line "${bc}│${c_rst} $(dash_pad "$bar" $((w - 4))) ${bc}│${c_rst}"
  dash_emit_line "${bc}╰${dashes}╯${c_rst}"
}

# dash_build_top_procs DIR TOTAL_KB MAX_ROWS -> formats PID USER COMMAND CPU% MEM% rows
dash_build_top_procs() {
  local dir="$1" total_kb="$2" max_rows="${3:-5}"
  local mtop ctop plist
  mtop=$(cat "$dir/mtop" 2>/dev/null || true)
  ctop=$(cat "$dir/ctop" 2>/dev/null || true)
  plist=$(cat "$dir/plist" 2>/dev/null || true)

  {
    printf '__PASSWD__\n'
    cat /etc/passwd 2>/dev/null || true
    printf '__PLIST__\n'
    printf '%s\n' "$plist"
    printf '__CTOP__\n'
    printf '%s\n' "$ctop"
    printf '__MTOP__\n'
    printf '%s\n' "$mtop"
  } | awk -v tot="$total_kb" -v maxr="$max_rows" -v use_color="${SNITCHD_DASH_COLOR:-1}" '
    $0 == "__PASSWD__" { sec = 1; next }
    $0 == "__PLIST__"  { sec = 2; next }
    $0 == "__CTOP__"   { sec = 3; next }
    $0 == "__MTOP__"   { sec = 4; next }
    sec == 1 {
      split($0, pw, ":")
      if (pw[3] != "") uname[pw[3]] = pw[1]
      next
    }
    sec == 2 {
      split($0, pl, "\t")
      if (pl[1] != "") uid_of[pl[1]] = pl[4]
      next
    }
    sec == 3 {
      split($0, ct, "\t")
      if (ct[1] != "") cpu_of[ct[1]] = ct[2]
      next
    }
    sec == 4 {
      if ($0 == "" || count >= maxr) next
      split($0, mt, "\t")
      pid = mt[1]; rss = mt[2] + 0; comm = mt[3]
      u = (pid in uid_of) ? uid_of[pid] : "-"
      if (u in uname) u = uname[u]
      if (length(u) > 9) u = substr(u, 1, 9)
      if (length(comm) > 13) comm = substr(comm, 1, 13)
      cpct = (pid in cpu_of) ? cpu_of[pid] + 0 : 0.0
      mpct = (tot > 0) ? (rss / tot) * 100 : 0.0
      c0 = ""; c1 = ""
      if (use_color != "0") {
        c1 = "\033[0m"
        if (mpct >= 15 || cpct >= 50) c0 = "\033[91m"
        else if (mpct >= 5 || cpct >= 20) c0 = "\033[93m"
        else c0 = "\033[92m"
      }
      printf "%-7s %-9s %-14s %5.1f  %s%5.1f%s\n", pid, u, comm, cpct, c0, mpct, c1
      count++
    }
  '
}

# dash_build_recent_alerts LIVE_ALERT -> formats last 5 events from $STATE_DIR/events.csv
dash_build_recent_alerts() {
  local live_alert="$1" max_w="${2:-50}"
  local ev_file="${STATE_DIR:-}/events.csv"
  local rows="" c_grn c_yel c_red c_cyn c_dim c_rst
  c_grn=$(dash_c '92')
  c_yel=$(dash_c '93')
  c_red=$(dash_c '91')
  c_cyn=$(dash_c '96')
  c_dim=$(dash_c '90')
  c_rst=$(dash_color_reset)

  if [ -s "$ev_file" ]; then
    rows=$(awk -F, 'NR > 1 { lines[++n] = $0 } END {
      start = (n > 5) ? n - 4 : 1
      for (i = n; i >= start; i--) print lines[i]
    }' "$ev_file" 2>/dev/null)
  fi

  local out="" count=0 ts rule sev pid comm detail icon badge hhmm msg
  if [ -n "$rows" ]; then
    while IFS=, read -r ts rule sev pid comm detail _; do
      [ -n "$rule" ] || continue
      hhmm="${ts#*T}"; hhmm="${hhmm:0:5}"
      hhmm=$(date -d "$ts" '+%I:%M %p' 2>/dev/null || printf '%s' "$hhmm")
      case "$sev" in
        high)   icon="${c_red}▲${c_rst}"; badge="${c_red}[HIGH]${c_rst}" ;;
        medium) icon="${c_yel}▲${c_rst}"; badge="${c_yel}[WARN]${c_rst}" ;;
        *)      icon="${c_cyn}ⓘ${c_rst}"; badge="${c_cyn}[INFO]${c_rst}" ;;
      esac
      local msg_w=$((max_w - 18))
      [ "$msg_w" -lt 8 ] && msg_w=8
      msg=$(dash_trunc "${rule}: ${detail}" "$msg_w")
      out="${out}${icon} ${badge} $(dash_pad "$msg" "$msg_w") ${c_dim}${hhmm}${c_rst}"$'\n'
      count=$((count + 1))
    done <<< "$rows"
  fi

  if [ "$count" -eq 0 ]; then
    if [ "$live_alert" != "none" ]; then
      local msg_w=$((max_w - 18))
      [ "$msg_w" -lt 8 ] && msg_w=8
      msg=$(dash_trunc "$live_alert" "$msg_w")
      out="${c_yel}▲${c_rst} ${c_yel}[WARN]${c_rst} $(dash_pad "$msg" "$msg_w") ${c_dim}$(date '+%I:%M %p')${c_rst}"$'\n'
      count=1
    else
      local ok_w=$((max_w - 18))
      [ "$ok_w" -lt 8 ] && ok_w=8
      out="${c_grn}✔${c_rst} ${c_grn}[OK]${c_rst}   $(dash_pad "System back to normal" "$ok_w") ${c_dim}$(date '+%I:%M %p')${c_rst}"$'\n'
      count=1
    fi
  fi

  while [ "$count" -lt 5 ]; do
    out="${out} "$'\n'
    count=$((count + 1))
  done
  printf '%s' "${out%$'\n'}"
}

# dash_render_tab_dashboard DIR W -> renders Tab 1 (the 5-card neon overview)
dash_render_tab_dashboard() {
  local dir="$1" w="$2"
  local mem mtop load usage counts zombies
  mem=$(cat "$dir/mem" 2>/dev/null || true)
  mtop=$(cat "$dir/mtop" 2>/dev/null || true)
  load=$(cat "$dir/load" 2>/dev/null || true)
  usage=$(cat "$dir/usage" 2>/dev/null || true)
  counts=$(cat "$dir/counts" 2>/dev/null || true)
  zombies=$(cat "$dir/zombies" 2>/dev/null || true)

  local total_kb used_kb avail_pct swap_total_kb swap_used_kb swap_pct mem_used_pct
  total_kb=$(kv_get total_kb "$mem"); total_kb=${total_kb:-0}
  used_kb=$(kv_get used_kb "$mem"); used_kb=${used_kb:-0}
  avail_pct=$(kv_get avail_pct "$mem"); avail_pct=${avail_pct:-100.0}
  swap_total_kb=$(kv_get swap_total_kb "$mem"); swap_total_kb=${swap_total_kb:-0}
  swap_used_kb=$(kv_get swap_used_kb "$mem"); swap_used_kb=${swap_used_kb:-0}
  swap_pct=$(kv_get swap_used_pct "$mem"); swap_pct=${swap_pct:-0.0}
  mem_used_pct=$(awk -v a="$avail_pct" 'BEGIN { u = 100 - (a + 0); if (u < 0) u = 0; if (u > 100) u = 100; printf "%.0f", u }')

  local cpu_pct cpu_int swap_int l1 l5 l15
  cpu_pct=$(kv_get cpu_pct "$usage"); cpu_pct=${cpu_pct:-0.0}
  cpu_int=$(awk -v c="$cpu_pct" 'BEGIN { printf "%.0f", c + 0 }')
  swap_int=$(awk -v s="$swap_pct" 'BEGIN { printf "%.0f", s + 0 }')
  l1=$(kv_get load1 "$load"); l1=${l1:-0.00}
  l5=$(kv_get load5 "$load"); l5=${l5:-0.00}
  l15=$(kv_get load15 "$load"); l15=${l15:-0.00}

  local c_dim c_grn c_wht c_cyn c_rst
  c_dim=$(dash_c '38;2;140;155;185')
  c_grn=$(dash_c '38;2;57;255;135;1')
  c_wht=$(dash_c '97')
  c_cyn=$(dash_c '38;2;0;235;255;1')
  c_rst=$(dash_color_reset)

  local host up kern
  host=$(host_name)
  up=$(dash_uptime)
  kern="${SNITCHD_DASH_KERNEL:-$(uname -r 2>/dev/null || echo unknown)}"

  local w1 w2 w3 sys_val_w
  if [ "$w" -ge 104 ]; then
    w1=$(( (w - 2) * 28 / 100 ))
    w2=$(( (w - 2) * 40 / 100 ))
    w3=$(( w - 2 - w1 - w2 ))
    sys_val_w=$(( w1 - 16 ))
  else
    sys_val_w=$(( w - 16 ))
  fi
  [ "$sys_val_w" -lt 8 ] && sys_val_w=8

  local body_sys
  body_sys=$(printf '\n%s\n%s\n%s\n%s' \
    "${c_dim}Hostname  :${c_rst} ${c_wht}$(dash_trunc "$host" "$sys_val_w")${c_rst}" \
    "${c_dim}Uptime    :${c_rst} ${c_wht}$(dash_trunc "$up" "$sys_val_w")${c_rst}" \
    "${c_dim}Kernel    :${c_rst} ${c_wht}$(dash_trunc "$kern" "$sys_val_w")${c_rst}" \
    "${c_dim}Load Avg  :${c_rst} ${c_wht}${l1} ${l5} ${l15}${c_rst}")

  local bar_w=14
  [ "$w" -lt 108 ] && bar_w=10
  local cpu_bar ram_bar sw_bar used_g tot_g sw_ug sw_tg
  cpu_bar=$(dash_neon_bar "$cpu_int" "$bar_w" cpu)
  ram_bar=$(dash_neon_bar "$mem_used_pct" "$bar_w" ram)
  sw_bar=$(dash_neon_bar "$swap_int" "$bar_w" swap)
  used_g=$(dash_fmt_gib "$used_kb"); tot_g=$(dash_fmt_gib "$total_kb")
  sw_ug=$(dash_fmt_gib "$swap_used_kb"); sw_tg=$(dash_fmt_gib "$swap_total_kb")

  local body_res
  if [ "$w" -ge 104 ]; then
    body_res=$(printf '\n%s\n%s\n%s\n' \
      "${c_wht}CPU  ${c_rst}[${cpu_bar}] ${c_wht}$(printf '%3d%%' "$cpu_int")${c_rst}" \
      "${c_wht}RAM  ${c_rst}[${ram_bar}] ${c_wht}$(printf '%3d%%' "$mem_used_pct")${c_rst} (${used_g} / ${tot_g} GB)" \
      "${c_wht}Swap ${c_rst}[${sw_bar}] ${c_wht}$(printf '%3d%%' "$swap_int")${c_rst} (${sw_ug} / ${sw_tg} GB)")
  else
    body_res=$(printf '%s\n%s\n%s\n%s\n%s' \
      "${c_wht}CPU  ${c_rst}[${cpu_bar}] ${c_wht}${cpu_int}%${c_rst}" \
      "${c_wht}RAM  ${c_rst}[${ram_bar}] ${c_wht}${mem_used_pct}%${c_rst} (${used_g}/${tot_g} GB)" \
      "${c_wht}Swap ${c_rst}[${sw_bar}] ${c_wht}${swap_int}%${c_rst} (${sw_ug}/${sw_tg} GB)" \
      "${c_dim}Avail RAM :${c_rst} ${c_wht}${avail_pct}%${c_rst}" \
      "${c_dim}Threads   :${c_rst} ${c_wht}$(kv_get running "$load")/$(kv_get total_threads "$load") runnable${c_rst}")
  fi

  local wd_chk
  if [ "${SNITCHD_DASH_COLOR:-1}" = "0" ]; then
    wd_chk="✔"
  else
    wd_chk=$'\033[48;2;55;220;90;38;2;8;18;12;1m✔\033[0m'
  fi

  local body_wd
  body_wd=$(printf '%s\n%s\n%s\n%s\n%s' \
    "${wd_chk} Low Memory Monitor     : ${c_grn}ON${c_rst}" \
    "${wd_chk} Swap Pressure Monitor  : ${c_grn}ON${c_rst}" \
    "${wd_chk} RAM Hog Detector       : ${c_grn}ON${c_rst}" \
    "${wd_chk} Zombie Process Detector: ${c_grn}ON${c_rst}" \
    "${wd_chk} High CPU Usage Monitor : ${c_grn}ON${c_rst}")

  local live_alert
  live_alert=$(dash_alert_line "$mem" "$mtop" "$cpu_pct" "$zombies")

  local body_alerts body_procs proc_rows
  if [ "$w" -ge 104 ]; then
    local wb1 wb2
    dash_zip_three \
      "$(dash_box "System Overview" "$w1" "$body_sys" 5)" \
      "$(dash_box "Resource Usage" "$w2" "$body_res" 5)" \
      "$(dash_box "Watchdog Status" "$w3" "$body_wd" 5)" 1

    wb1=$(( (w - 1) * 48 / 100 ))
    wb2=$(( w - 1 - wb1 ))
    body_alerts=$(dash_build_recent_alerts "$live_alert" $((wb1 - 4)))
    proc_rows=$(dash_build_top_procs "$dir" "$total_kb" 5)
    body_procs="${c_cyn}PID     USER      COMMAND        CPU%   MEM%${c_rst}"$'\n'"${proc_rows:-none}"
    dash_zip_two \
      "$(dash_box "Recent Alerts (Last 5)" "$wb1" "$body_alerts" 6)" \
      "$(dash_box "Top Processes (by Memory)" "$wb2" "$body_procs" 6)" 1
  else
    dash_emit_line "$(dash_box "System Overview" "$w" "$body_sys")"
    dash_emit_line "$(dash_box "Resource Usage" "$w" "$body_res")"
    dash_emit_line "$(dash_box "Watchdog Status" "$w" "$body_wd")"
    body_alerts=$(dash_build_recent_alerts "$live_alert" $((w - 4)))
    dash_emit_line "$(dash_box "Recent Alerts (Last 5)" "$w" "$body_alerts")"
    proc_rows=$(dash_build_top_procs "$dir" "$total_kb" 5)
    body_procs="${c_cyn}PID     USER      COMMAND        CPU%   MEM%${c_rst}"$'\n'"${proc_rows:-none}"
    dash_emit_line "$(dash_box "Top Processes (by Memory)" "$w" "$body_procs")"
  fi

  local b_col b_ico b_msg b_right b_right_plain dashes="" i
  if [ "$live_alert" = "none" ]; then
    b_col=$(dash_c '38;2;40;235;120')
    b_ico="✔"
    b_msg="System Healthy -- No critical alerts."
  else
    b_col=$(dash_c '38;2;255;70;95')
    b_ico="▲"
    b_msg="Alert: $live_alert"
  fi
  b_right_plain="| CPU: ${cpu_int}% | RAM: ${mem_used_pct}% | SWAP: ${swap_int}%"
  b_right="| ${c_wht}CPU:${c_rst} ${c_cyn}${cpu_int}%${c_rst} ${c_wht}| RAM:${c_rst} ${c_cyn}${mem_used_pct}%${c_rst} ${c_wht}| SWAP:${c_rst} ${c_cyn}${swap_int}%${c_rst}"
  local left_total=$(( w - 5 - ${#b_right_plain} ))
  [ "$left_total" -lt 1 ] && left_total=1
  local msg_max=$(( left_total - 2 ))
  local left_part
  if [ "$msg_max" -gt 0 ]; then
    left_part="${b_ico} $(dash_trunc "$b_msg" "$msg_max")"
  else
    left_part="$b_ico"
  fi
  local full_status
  full_status="$(dash_pad "${b_col}${left_part}${c_rst}" "$left_total") ${b_right}"
  for ((i = 0; i < w - 2; i++)); do dashes+="─"; done
  dash_emit_line "${b_col}╭${dashes}╮${c_rst}"
  dash_emit_line "${b_col}│${c_rst} $(dash_pad "$full_status" $((w - 4))) ${b_col}│${c_rst}"
  dash_emit_line "${b_col}╰${dashes}╯${c_rst}"
}

# dash_render_tab_other DIR W TAB -> renders tabs 2..6
dash_render_tab_other() {
  local dir="$1" w="$2" tab="$3"
  local c_cyn c_rst body="" title=""
  c_cyn=$(dash_c '96')
  c_rst=$(dash_color_reset)

  case "$tab" in
    2)
      title="Processes & Problems"
      local mem total_kb counts zmb orp procs
      mem=$(cat "$dir/mem" 2>/dev/null || true)
      total_kb=$(kv_get total_kb "$mem"); total_kb=${total_kb:-0}
      counts=$(cat "$dir/counts" 2>/dev/null || true)
      zmb=$(cat "$dir/zombies" 2>/dev/null || true)
      orp=$(cat "$dir/orphans" 2>/dev/null || true)
      procs=$(dash_build_top_procs "$dir" "$total_kb" 8)
      body="States : total=$(kv_get total "$counts") R=$(kv_get R "$counts") S=$(kv_get S "$counts") D=$(kv_get D "$counts") T=$(kv_get T "$counts") Z=$(kv_get Z "$counts") I=$(kv_get I "$counts")"$'\n'
      body+="Zombies: ${zmb:-none}"$'\n'
      body+="Orphans: ${orp:-none}"$'\n'
      body+="${c_cyn}PID     USER      COMMAND        CPU%   MEM%${c_rst}"$'\n'"${procs:-none}"
      ;;
    3)
      title="Alert History & Cooldowns"
      local ev_file="${STATE_DIR:-}/events.csv"
      if [ -s "$ev_file" ]; then
        body=$(tail -n 10 "$ev_file" 2>/dev/null)
      else
        body="No events logged yet in ${STATE_DIR:-~/.local/state/snitchd}/events.csv."
      fi
      ;;
    4)
      title="Recent Sample Logs (CSV)"
      local csv_f
      for csv_f in memory.csv cpu.csv procs.csv; do
        body+="[${csv_f}]"$'\n'
        if [ -s "${STATE_DIR:-}/$csv_f" ]; then
          body+="$(tail -n 3 "$STATE_DIR/$csv_f" 2>/dev/null)"$'\n'
        else
          body+="  (no rows yet)"$'\n'
        fi
      done
      ;;
    5)
      title="Daily Report Preview"
      if declare -F report_build >/dev/null; then
        body=$(report_build 2>/dev/null || printf 'No daily report data yet.')
      else
        body="Daily report builder is available via snitchd report --dry-run."
      fi
      ;;
    6)
      title="Watchdog Settings (Secrets Hidden)"
      body=$(printf '%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s' \
        "SAMPLE_INTERVAL_MIN = ${SAMPLE_INTERVAL_MIN:-5}" \
        "MEM_AVAIL_MIN_PCT   = ${MEM_AVAIL_MIN_PCT:-10}%" \
        "SWAP_USED_MAX_PCT   = ${SWAP_USED_MAX_PCT:-50}%" \
        "CPU_MAX_PCT         = ${CPU_MAX_PCT:-90}%" \
        "PROC_RSS_MAX_MB     = ${PROC_RSS_MAX_MB:-2048} MB" \
        "ALERT_COOLDOWN_MIN  = ${ALERT_COOLDOWN_MIN:-60} min" \
        "DAILY_REPORT_HOUR   = ${DAILY_REPORT_HOUR:-21}:00" \
        "TELEGRAM_ENABLED    = ${TELEGRAM_ENABLED:-1}  |  EMAIL_ENABLED = ${EMAIL_ENABLED:-0}")
      ;;
  esac

  dash_emit_line "$(dash_box "$title" "$w" "$body")"
}

# dash_render DIR [COLS] [TAB] -> renders header + active tab
dash_render() {
  local dir="$1" cols="${2:-$(dash_cols)}" tab="${3:-1}"
  [ "$cols" -gt 132 ] && cols=132
  dash_render_header "$cols" "$tab"
  if [ "$tab" -eq 1 ]; then
    dash_render_tab_dashboard "$dir" "$cols"
  else
    dash_render_tab_other "$dir" "$cols" "$tab"
  fi
}

# dash_cleanup -> restores cursor, resets colors, removes temporary directory
dash_cleanup() {
  if { true >&7; } 2>/dev/null; then
    tput cnorm >&7 2>/dev/null || true
    tput sgr0 >&7 2>/dev/null || true
  else
    tput cnorm 2>/dev/null || true
    tput sgr0 2>/dev/null || true
  fi
  if [ -n "${_DASH_TMP:-}" ] && [ -d "$_DASH_TMP" ]; then
    rm -rf "$_DASH_TMP"
  fi
  _DASH_TMP=""
}

# dash_terminal_main -> interactive live terminal dashboard (1-6 switch tabs, q/Ctrl+C quit)
dash_terminal_main() {
  local secs="${SNITCHD_DASH_SECS:-1}"
  local wait_s="${SNITCHD_DASH_WAIT:-1}"
  local max_frames="${SNITCHD_DASH_MAX_FRAMES:-0}"
  local frame=0 key="" first=1 tab=1

  _DASH_TMP=$(mktemp -d "${TMPDIR:-/tmp}/snitchd-dash.XXXXXX") || return 1
  exec 7>&1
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
    dash_render "$_DASH_TMP" "$(dash_cols)" "$tab"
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
        1|2|3|4|5|6)
          tab="$key"
          if [ -t 1 ]; then tput clear 2>/dev/null || true; fi
          ;;
      esac
    fi
  done

  dash_cleanup
  trap - INT TERM EXIT
  if [ -t 1 ]; then
    clear >&7 2>/dev/null || clear 2>/dev/null || true
  fi
  exec 7>&-
  return 0
}

# dash_main [ARGS] -> launches web dashboard by default, or terminal UI with --terminal
dash_main() {
  case "${1:-}" in
    --terminal|-t)
      shift
      dash_terminal_main "$@"
      return $?
      ;;
    -h|--help)
      printf 'usage: snitchd dashboard [--terminal] [--no-browser] [--port PORT]\n'
      return 0
      ;;
  esac

  local dash_dir
  dash_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  if [ ! -f "$dash_dir/web.py" ]; then
    printf 'snitchd: web dashboard (lib/web.py) not found; use --terminal\n' >&2
    return 1
  fi
  command -v python3 >/dev/null 2>&1 || {
    printf 'snitchd: python3 is required for the web dashboard; use --terminal\n' >&2
    return 1
  }
  SNITCHD_ROOT="${ROOT:-$(cd "$dash_dir/.." && pwd)}" python3 "$dash_dir/web.py" "$@"
}

# dash_web_snapshot [SECONDS] -> collects live metrics using snitchd Bash collectors for lib/web.py
dash_web_snapshot() {
  local secs="${1:-0.5}"
  local tmp mem mtop usage ctop load counts zombies orphans plist alert_str
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/snitchd-web.XXXXXX") || return 1
  dash_collect "$tmp" "$secs"
  mem=$(cat "$tmp/mem" 2>/dev/null || true)
  mtop=$(cat "$tmp/mtop" 2>/dev/null || true)
  usage=$(cat "$tmp/usage" 2>/dev/null || true)
  ctop=$(cat "$tmp/ctop" 2>/dev/null || true)
  load=$(cat "$tmp/load" 2>/dev/null || true)
  counts=$(cat "$tmp/counts" 2>/dev/null || true)
  zombies=$(cat "$tmp/zombies" 2>/dev/null || true)
  orphans=$(cat "$tmp/orphans" 2>/dev/null || true)
  plist=$(cat "$tmp/plist" 2>/dev/null || true)
  rm -rf "$tmp"

  local cpu_pct
  cpu_pct=$(kv_get cpu_pct "$usage"); cpu_pct=${cpu_pct:-0.0}
  alert_str=$(dash_alert_line "$mem" "$mtop" "$cpu_pct" "$zombies")

  printf '__HOST__\n%s\n' "$(host_name)"
  printf '__UPTIME__\n%s\n' "$(dash_uptime)"
  printf '__KERNEL__\n%s\n' "${SNITCHD_DASH_KERNEL:-$(uname -r 2>/dev/null || echo unknown)}"
  printf '__MEM__\n%s\n' "$mem"
  printf '__USAGE__\n%s\n' "$usage"
  printf '__LOAD__\n%s\n' "$load"
  printf '__COUNTS__\n%s\n' "$counts"
  printf '__MTOP__\n%s\n' "$mtop"
  printf '__CTOP__\n%s\n' "$ctop"
  printf '__ZOMBIES__\n%s\n' "$zombies"
  printf '__ORPHANS__\n%s\n' "$orphans"
  printf '__PLIST__\n%s\n' "$plist"
  printf '__ALERT__\n%s\n' "$alert_str"
}

if [ "${BASH_SOURCE[0]}" = "$0" ] && [ "${1:-}" = "--snapshot" ]; then
  _DASH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  # shellcheck source=lib/common.sh
  . "$_DASH_DIR/common.sh"
  # shellcheck source=lib/mem.sh
  . "$_DASH_DIR/mem.sh"
  # shellcheck source=lib/proc.sh
  . "$_DASH_DIR/proc.sh"
  # shellcheck source=lib/cpu.sh
  . "$_DASH_DIR/cpu.sh"
  load_config
  dash_web_snapshot "${2:-0.5}"
fi
