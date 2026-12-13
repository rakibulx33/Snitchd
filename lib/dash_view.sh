#!/usr/bin/env bash
# snitchd terminal dashboard drawing. Builds D_FRAME with bash only, so a redraw is instant.
# shellcheck disable=SC2034,SC2153  # the D_* state is set in dash.sh
set -uo pipefail

# KEY|group|label|unit|step|help     unit "toggle" = on/off, "secret" = never shown, "text" = typed
DASH_SETTINGS=(
  "MEM_AVAIL_MIN_PCT|Alert limits|Free RAM below|%|1|Alert when less than this much of the RAM is free."
  "SWAP_USED_MAX_PCT|Alert limits|Swap above|%|5|Alert when swap is fuller than this."
  "CPU_MAX_PCT|Alert limits|CPU above|%|5|Alert when the CPU stays above this for two samples."
  "DISK_USED_MAX_PCT|Alert limits|Disk above|%|1|Alert when a local disk is fuller than this."
  "PROC_RSS_MAX_MB|Alert limits|One process above|MiB|256|Alert when a single process uses more RAM than this."
  "LEFTOVER_CPU_PCT|Alert limits|Leftover CPU above|%|1|A program left by a closed terminal is reported above this."
  "LEFTOVER_RSS_MB|Alert limits|Leftover RAM above|MiB|50|...or when it holds more memory than this."
  "SAMPLE_INTERVAL_MIN|Timing|Check every|min|1|How often a sample is taken (1-59). Updates cron or the timer."
  "ALERT_COOLDOWN_MIN|Timing|Repeat an alert after|min|15|The same alert is not sent again before this."
  "DAILY_REPORT_HOUR|Timing|Daily report after|h|1|Hour of the day (0-23) for the summary."
  "TELEGRAM_ENABLED|Telegram|Send to Telegram|toggle||Send alerts to your Telegram bot."
  "TELEGRAM_BOT_TOKEN|Telegram|Bot token|secret||From @BotFather. Typed hidden. Enter - to remove."
  "TELEGRAM_CHAT_ID|Telegram|Chat id|text||The number after \"chat\":{\"id\": in getUpdates."
  "EMAIL_ENABLED|Email|Send email|toggle||Also send alerts by email (needs msmtp)."
  "EMAIL_TO|Email|Email address|text||Where the email goes."
  "HEARTBEAT_URL|Watchdog|Heartbeat URL|secret||https address pinged after each sample. Enter - to remove."
)
DASH_TABS=(Processes Alerts Settings Report Actions Help)
DASH_VIEWS=(main alerts settings report actions help)
DASH_ACTIONS=(
  "o|sampling|Sampling|Switch the regular checks on or off."
  "n|sample|Take a sample now|Check everything once and send any alert that is due."
  "t|test|Send a test alert|See that Telegram or email works."
  "r|report|Send today's report|The daily summary, right now."
  "b|bot|Telegram control|Answer commands from your phone."
  "u|resume|Resume all paused|Let every paused process run again."
  "c|health|Check the watchdog|Is sampling still running?"
)

DASH_HELP="Arrows move everywhere
  left / right      previous or next screen   (also Tab, 1-5, ?)
  up / down         choose a line              (also PgUp / PgDn)
  Enter             open, change or run        q, Esc   back (q quits from Processes)

Processes
  Enter   details: command line, parent, memory, process tree   (left = back)
  k       kill (asks first; SIGTERM, then SIGKILL only if you agree)
  h       pause (no CPU, keeps its memory), or resume
  s       sort: CPU, memory, PID, name
  f       show: all, mine, zombies, orphans, paused
  /       search by name or PID      Esc clears
  p       freeze the screen

Settings
  Enter   open a number: left / right change it or type it, Enter saves, Esc cancels
  space   on / off          + / -   change at once          r   back to the default

Colours: green running, red zombie or over your limit, yellow paused."

dash_view_init() {
  local utf=0
  case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in *[Uu][Tt][Ff]-8*|*[Uu][Tt][Ff]8*) utf=1 ;; esac
  if [ "$utf" = 1 ]; then
    D_FULL="█" D_EMPTY="░" D_SPARKS="▁ ▂ ▃ ▄ ▅ ▆ ▇ █" D_ARROWS="↑↓" D_LR="←→" D_HR="─" D_PTR="▶" D_DOT="●" D_OKM="✓" D_DOWN="▼"
  else
    D_FULL="#" D_EMPTY="." D_SPARKS="_ . - = + * % #" D_ARROWS="up/down" D_LR="left/right" D_HR="-" D_PTR=">" D_DOT="*" D_OKM="ok" D_DOWN="v"
  fi
  if [ "${SNITCHD_DASH_COLOR:-1}" = 0 ] || [ -n "${NO_COLOR:-}" ]; then
    C_0="" C_T="" C_DIM="" C_OK="" C_WARN="" C_BAD="" C_SEL="" C_BAR="" C_TAB="" C_KEY="" C_ALERT="" C_ASK=""
  else
    C_0=$'\e[0m' C_T=$'\e[1;36m' C_DIM=$'\e[90m' C_OK=$'\e[32m' C_WARN=$'\e[33m' C_BAD=$'\e[1;31m'
    C_SEL=$'\e[30;46m' C_BAR=$'\e[1;97;44m' C_TAB=$'\e[1;30;46m' C_KEY=$'\e[1;36m' C_ALERT=$'\e[1;97;41m' C_ASK=$'\e[1;30;43m'
  fi
}

# seg TEXT [COLOR]: add a piece to the current line, never past the screen width
seg() {
  local t=${1:0:D_W - D_N}
  D_N=$((D_N + ${#t}))
  D_L+="${2:-}$t${2:+$C_0}"
}

# endl [COLOR]: finish the line; with a colour, paint it to the full width
endl() {
  local pad
  if [ -n "${1:-}" ]; then printf -v pad '%*s' $((D_W - D_N)) ''; D_L+="$1$pad$C_0"; fi
  if [ "$D_LINES" -lt $((D_H - 1)) ]; then D_FRAME+="$D_L"$'\e[K\n'; D_LINES=$((D_LINES + 1)); fi
  D_L="" D_N=0
}

line() { seg "$1" "${2:-}"; endl; }
rule() { local r; printf -v r '%*s' "$D_W" ''; line "${r// /$D_HR}" "$C_DIM"; }

# meter LABEL PERCENT LIMIT "extra text": red above your alert limit, yellow when close
meter() {
  local pct=${2%.*} limit=${3%.*} width=$((D_W / 4)) fill bar="" rest="" i color=$C_OK head
  [[ "$pct" =~ ^[0-9]+$ ]] || pct=0
  [ "$pct" -le 100 ] || pct=100
  [ "$width" -le 30 ] || width=30
  fill=$(((pct * width + 50) / 100))
  for ((i = 0; i < width; i++)); do if [ "$i" -lt "$fill" ]; then bar+=$D_FULL; else rest+=$D_EMPTY; fi; done
  [ "$pct" -lt $((limit * 3 / 4)) ] || color=$C_WARN
  [ "$pct" -le "$limit" ] || color=$C_BAD
  printf -v head ' %-5s' "$1"
  seg "$head" "$C_T"; seg "$bar" "$color"; seg "$rest" "$C_DIM"
  printf -v head ' %3d%%  ' "$pct"
  seg "$head" "$color"; seg "$4"
  endl
}

gib() { local v=$(((${1:-0} * 10 + 524288) / 1048576)); printf -v "$2" '%d.%d' $((v / 10)) $((v % 10)); }
# size KB VAR -> 512M, 3.1G
size() { if [ "$1" -ge 1048576 ]; then gib "$1" "$2"; printf -v "$2" '%sG' "${!2}"; else printf -v "$2" '%dM' $(($1 / 1024)); fi; }
state_word() {
  case "$1" in
    R) printf -v "$2" running ;; S) printf -v "$2" sleeping ;; D) printf -v "$2" "disk wait" ;;
    Z) printf -v "$2" zombie ;; T|t) printf -v "$2" paused ;; I) printf -v "$2" idle ;; *) printf -v "$2" '%s' "$1" ;;
  esac
}

dash_is_secret() { case "$1" in TELEGRAM_BOT_TOKEN|HEARTBEAT_URL) return 0 ;; esac; return 1; }

# text_lines "text" ROOM: a scrollable block of plain lines
text_lines() {
  local -a all
  local i
  mapfile -t all <<< "$1"
  [ "$D_TOP" -lt "${#all[@]}" ] || D_TOP=$((${#all[@]} - 1))
  for ((i = D_TOP; i < ${#all[@]} && i < D_TOP + $2; i++)); do line " ${all[i]}"; done
}

draw_header() {
  local up=${D_UP%.*} right="" head
  up=${up:-0}
  printf -v head ' SNITCHD  %s  up %dd %dh' "$D_HOST" $((up / 86400)) $((up % 86400 / 3600))
  if [ "$D_PAUSED" = 1 ]; then right+="FROZEN  "; fi
  right+="$D_DOT sampling $D_SAMPLING  $D_DOT bot $D_BOT "
  if [ $((${#head} + ${#right})) -lt "$D_W" ]; then printf -v head '%-*s' $((D_W - ${#right})) "$head"; else head+="  "; fi
  seg "$head$right" "$C_BAR"; endl "$C_BAR"
}

draw_meters() {
  local total=0 used=0 avail=0 swt=0 swu=0 swp=0 g1 g2 s1 s2 dpct davail dmount k v
  while IFS='=' read -r k v; do
    case "$k" in
      total_kb) total=$v ;; used_kb) used=$v ;; avail_pct) avail=$v ;;
      swap_total_kb) swt=$v ;; swap_used_kb) swu=$v ;; swap_used_pct) swp=$v ;;
    esac
  done <<< "$D_MEM"
  gib "$used" g1; gib "$total" g2
  meter CPU "$D_CPU" "${CPU_MAX_PCT:-90}" "load $D_LOAD  $D_SPARK_CPU"
  meter RAM "$((100 - ${avail%.*}))" "$((100 - ${MEM_AVAIL_MIN_PCT%.*}))" "$g1 of $g2 GiB  $D_SPARK_RAM"
  if [ "$D_H" -ge 18 ]; then
    gib "$swu" s1; gib "$swt" s2
    meter SWAP "${swp:-0}" "$SWAP_USED_MAX_PCT" "$s1 of $s2 GiB"
    if [ -n "$D_DISK" ]; then
      IFS=$'\t' read -r dpct davail dmount <<< "${D_DISK%%$'\n'*}"
      gib "$davail" g1
      meter DISK "$dpct" "$DISK_USED_MAX_PCT" "$g1 GiB free on $dmount"
    fi
  fi
  if [ "$D_STALE" = 1 ]; then seg " ! sampling is stale: no recent sample (Actions, Check the watchdog) " "$C_ALERT"
  elif [ "$D_ALERT" != none ]; then seg " ! $D_ALERT " "$C_ALERT"
  else seg " $D_OKM all good" "$C_OK"; fi
  endl
}

draw_tabs() {
  local i name
  for ((i = 0; i < ${#DASH_TABS[@]}; i++)); do
    name="$((i + 1)) ${DASH_TABS[i]}"
    [ "${DASH_VIEWS[i]}" != help ] || name="? Help"
    if [ "${DASH_VIEWS[i]}" = "$D_VIEW" ] || { [ "$D_VIEW" = details ] && [ "$i" = 0 ]; }; then seg "[$name]" "$C_TAB"
    elif [ "$D_W" -ge 70 ]; then seg " $name " "$C_DIM"
    else seg "$name" "$C_DIM"; fi
    [ "$D_W" -ge 70 ] || seg " "
  done
  endl
}

draw_processes() {
  local room=$1 i first=0 pid uid cpu mem state rss comm user word rs row head wide=0 c="CPU%" m="MEM%" p="PID" n="COMMAND" color
  [ "$D_W" -lt 72 ] || wide=1
  case "$D_SORT" in cpu) c+=$D_DOWN ;; mem) m+=$D_DOWN ;; pid) p+=$D_DOWN ;; name) n+=$D_DOWN ;; esac
  if [ "$wide" = 1 ]; then printf -v head '  %-7s %-10s %6s %6s %6s  %-9s %s' "$p" USER "$c" "$m" RAM STATE "$n"
  else printf -v head '  %-7s %-8s %6s %6s  %-9s %s' "$p" USER "$c" "$m" STATE "$n"; fi
  line "$head" "$C_T"
  room=$((room - 1))
  [ "$D_SEL" -lt "$room" ] || first=$((D_SEL - room + 1))
  D_FIRST=$first D_SHOWN=0
  for ((i = first; i < ${#D_ROWS[@]} && i < first + room; i++)); do
    IFS=$'\t' read -r pid uid cpu mem state rss _ _ _ comm <<< "${D_ROWS[i]}"
    user=${D_USER[$uid]:-$uid}
    state_word "$state" word
    size "$rss" rs
    if [ "$wide" = 1 ]; then printf -v row '%-7s %-10.10s %6s %6s %6s  %-9s %s' "$pid" "$user" "$cpu" "$mem" "$rs" "$word" "$comm"
    else printf -v row '%-7s %-8.8s %6s %6s  %-9s %s' "$pid" "$user" "$cpu" "$mem" "$word" "$comm"; fi
    color=""
    case "$state" in R) color=$C_OK ;; Z) color=$C_BAD ;; T) color=$C_WARN ;; esac
    if [ "$i" = "$D_SEL" ]; then seg "$D_PTR $row" "$C_SEL"; endl "$C_SEL"
    else line "  $row" "$color"; fi
    D_SHOWN=$((D_SHOWN + 1))
  done
  [ "${#D_ROWS[@]}" -gt 0 ] || line "  no process matches (Esc clears the search and filter)" "$C_DIM"
}

draw_details() {
  line " Process $D_SEL_PID" "$C_T"
  text_lines "$D_DETAIL" $(($1 - 1))
}

draw_alerts() {
  local room=$1 ev row time rule sev pid comm detail sent color i=0
  if [ -s "$STATE_DIR/held" ]; then
    line " Paused by you: $(awk '{ printf "%s%s (%s)", (NR > 1 ? ", " : ""), $1, $3 }' "$STATE_DIR/held")" "$C_WARN"
    room=$((room - 1))
  fi
  line " $(printf '%-19s %-14s %-8s %s' TIME WHAT PROCESS DETAIL)" "$C_T"
  [ -s "$STATE_DIR/events.csv" ] || { line " no alerts yet" "$C_DIM"; return 0; }
  ev=$(tail -n +2 "$STATE_DIR/events.csv" | tail -n 200 | tac | tail -n +$((D_TOP + 1)) | head -n $((room - 1)))
  while IFS=, read -r time rule sev pid comm detail sent; do
    [ -n "$time" ] || continue
    color=""
    case "$sev" in high) color=$C_BAD ;; medium) color=$C_WARN ;; low) color=$C_DIM ;; esac
    printf -v row ' %-19s %-14s %-8.8s %s' "${time/T/ }" "$rule" "$comm" "$detail"
    line "$row" "$color"
  done <<< "$ev"
}

draw_settings() {
  local room=$1 i key group label unit val mark last="" first=0 n=${#DASH_SETTINGS[@]}
  local -a rows=()
  local sel=0
  for ((i = 0; i < n; i++)); do
    IFS='|' read -r key group label unit _ <<< "${DASH_SETTINGS[i]}"
    if [ "$group" != "$last" ]; then rows+=("G|$group"); last=$group; fi
    val=${!key:-}
    case "$unit" in
      toggle) if [ "$val" = 1 ]; then val="[ON ]"; else val="[off]"; fi ;;
      secret) if [ -n "$val" ]; then val="set (hidden)"; else val="not set"; fi ;;
      text) val=${val:-not set} ;;
      *) if [ "$i" = "$D_SET" ] && [ "$D_EDIT" = 1 ]; then val="< ${D_VAL}_ > $unit"; else val="$val $unit"; fi ;;
    esac
    [ "$i" != "$D_SET" ] || sel=${#rows[@]}
    printf -v mark '%-24s %s' "$label" "$val"
    rows+=("$i|$mark")
  done
  [ "$sel" -lt "$room" ] || first=$((sel - room + 1))
  for ((i = first; i < ${#rows[@]} && i < first + room; i++)); do
    mark=${rows[i]%%|*} val=${rows[i]#*|}
    if [ "$mark" = G ]; then line " $val" "$C_T"
    elif [ "$mark" = "$D_SET" ]; then seg "  $D_PTR $val" "$C_SEL"; endl "$C_SEL"
    else line "    $val"; fi
  done
}

draw_actions() {
  local i hot id name help state
  line " Choose with $D_ARROWS and press Enter, or press the letter" "$C_DIM"
  for ((i = 0; i < ${#DASH_ACTIONS[@]} && i < $1 - 1; i++)); do
    IFS='|' read -r hot id name help <<< "${DASH_ACTIONS[i]}"
    state=""
    case "$id" in sampling) state="now $D_SAMPLING" ;; bot) state="now $D_BOT" ;; esac
    printf -v name '%s  %-22s %-9s' "$hot" "$name" "$state"
    if [ "$i" = "$D_ACT" ]; then seg "  $D_PTR $name" "$C_SEL"; endl "$C_SEL"; else line "    $name"; fi
  done
}

# keys "key|label"...: the bottom line
keys() {
  local k
  for k in "$@"; do seg " ${k%%|*} " "$C_KEY"; seg "${k#*|} " "$C_DIM"; done
  endl
}

# context: one line that explains the current selection
draw_context() {
  local pid ppid threads nice comm help
  case "$D_VIEW" in
    main)
      [ "${#D_ROWS[@]}" -gt 0 ] || { line ""; return 0; }
      IFS=$'\t' read -r pid _ _ _ _ _ ppid threads nice comm <<< "${D_ROWS[D_SEL]}"
      line " $((D_SEL + 1))/${#D_ROWS[@]}  show: $D_FILTER  sort: $D_SORT${D_SEARCH:+  search: $D_SEARCH}  |  $comm: parent $ppid, $threads threads, nice $nice" "$C_DIM" ;;
    settings) IFS='|' read -r _ _ _ _ _ help <<< "${DASH_SETTINGS[D_SET]}"; line " $help" "$C_DIM" ;;
    actions) IFS='|' read -r _ _ _ help <<< "${DASH_ACTIONS[D_ACT]}"; line " $help" "$C_DIM" ;;
    *) line "" ;;
  esac
}

dash_draw() {
  D_FRAME="" D_LINES=0 D_L="" D_N=0
  if [ "$D_W" -lt 60 ] || [ "$D_H" -lt 16 ]; then
    line "window too small: make it at least 60x16 (q quits)"
    return 0
  fi
  draw_header
  draw_meters
  draw_tabs
  [ "$D_H" -lt 22 ] || rule
  # body, then 3 lines: context, message, keys
  local room=$((D_H - 1 - D_LINES - 3))
  case "$D_VIEW" in
    main) draw_processes "$room" ;;
    details) draw_details "$room" ;;
    alerts) draw_alerts "$room" ;;
    settings) draw_settings "$room" ;;
    report) text_lines "$(report_build 2>/dev/null)" "$room" ;;
    actions) draw_actions "$room" ;;
    help) text_lines "$DASH_HELP" "$room" ;;
  esac
  while [ "$D_LINES" -lt $((D_H - 4)) ]; do line ""; done
  if [ -n "$D_ASK" ]; then
    line " $D_ASK_TEXT " "$C_ASK"
    if [ "$D_CHOICE" = 0 ]; then seg " [ No ] " "$C_SEL"; seg "   Yes   " "$C_DIM"
    else seg "   No   " "$C_DIM"; seg " [ Yes ] " "$C_SEL"; fi
    endl
    keys "$D_LR|choose" "enter|confirm" "y|yes" "n|no"
    return 0
  fi
  draw_context
  line " $D_MSG" "$C_WARN"
  if [ "$D_EDIT" = 1 ]; then keys "$D_LR|change" "0-9|type" "enter|save" "esc|cancel"; return 0; fi
  case "$D_VIEW" in
    main) if [ "$D_W" -lt 90 ]; then keys "enter|open" "k|kill" "h|pause" "/|find" "?|help" "q|quit"; return 0; fi
      keys "$D_ARROWS|pick" "$D_LR|screen" "enter|open" "k|kill" "h|pause" "/|find" "s|sort" "f|show" "q|quit" ;;
    details) keys "k|kill" "h|pause" "$D_ARROWS|scroll" "left|back" ;;
    settings) keys "$D_ARROWS|pick" "$D_LR|screen" "enter|change" "space|on/off" "r|default" "q|back" ;;
    actions) keys "$D_ARROWS|pick" "$D_LR|screen" "enter|run" "q|back" ;;
    report) keys "r|send now" "$D_ARROWS|scroll" "$D_LR|screen" "q|back" ;;
    *) keys "$D_ARROWS|scroll" "$D_LR|screen" "q|back" ;;
  esac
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
