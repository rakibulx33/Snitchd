#!/usr/bin/env bash
# snitchd terminal dashboard: data, keys and actions. Drawing is in dash_view.sh. Sourced by bin/snitchd.
# One /proc scan per refresh. Keys only change state; the loop redraws from what was last collected.
# shellcheck disable=SC2034  # the D_* state is read in dash_view.sh
set -uo pipefail

DASH_REFRESH=${SNITCHD_DASH_REFRESH:-2}

# dash_init: reset the state and read the things that never change
dash_init() {
  D_VIEW=main D_SORT=cpu D_FILTER=all D_SEARCH="" D_PAUSED=0 D_QUIT=0 D_SEL=0 D_SEL_PID="" D_TOP=0 D_SET=0
  D_MSG="" D_ASK="" D_ASK_TEXT="" D_WAIT="" D_WAIT_UNTIL=0 D_FRAME=""
  D_SCAN="" D_PREV="" D_UP="" D_PREV_UP="" D_CPU_STAT="" D_CPU=0 D_TICK=0
  D_ROWS=() D_ZOMBIES="" D_TOTAL=0 D_MEM="" D_LOAD="" D_SPARK_CPU="" D_SPARK_RAM="" D_SAMPLING="?" D_EXTRA=""
  D_H=${D_H:-24} D_W=${D_W:-80}
  D_HOST=$(host_name)
  D_CLK=${SNITCHD_CLK_TCK:-$(getconf CLK_TCK 2>/dev/null || echo 100)}
  declare -gA D_USER=()
  local name uid rest
  while IFS=: read -r name _ uid rest; do D_USER[$uid]=$name; done < /etc/passwd
  dash_view_init
}

# dash_spark FILE COLUMN -> a tiny history chart from the last 20 rows of a CSV file (values 0 to 100)
dash_spark() {
  [ -s "$1" ] || return 0
  tail -n 20 "$1" 2>/dev/null | awk -F, -v c="$2" -v set="$D_SPARKS" '
    BEGIN { n = split(set, ch, " ") }
    $c ~ /^[0-9.]+$/ { i = int($c * n / 100) + 1; printf "%s", ch[i > n ? n : i] }'
}

# dash_collect: read /proc once. CPU numbers are the difference from the previous collect.
dash_collect() {
  local user nice sys idle iowait irq softirq steal total busy_idle
  D_PREV=$D_SCAN D_PREV_UP=$D_UP
  { read -r D_UP _ < "$PROC/uptime"; } 2>/dev/null || D_UP=0
  D_SCAN=$(proc_scan)
  { read -r _ user nice sys idle iowait irq softirq steal _ < "$PROC/stat"; } 2>/dev/null || user=""
  if [ -n "$user" ]; then
    total=$((user + nice + sys + idle + ${iowait:-0} + ${irq:-0} + ${softirq:-0} + ${steal:-0}))
    busy_idle=$((idle + ${iowait:-0}))
    if [ -n "$D_CPU_STAT" ]; then
      local pt=${D_CPU_STAT% *} pi=${D_CPU_STAT#* }
      [ "$total" -gt "$pt" ] && D_CPU=$(( (100 * ((total - pt) - (busy_idle - pi))) / (total - pt) ))
    fi
    D_CPU_STAT="$total $busy_idle"
  fi
  D_MEM=$(mem_summary)
  { read -r D_LOAD < "$PROC/loadavg"; } 2>/dev/null || D_LOAD=""
  D_LOAD=${D_LOAD% */*}
  # the slow-changing things: every 15th refresh
  if [ $((D_TICK % 15)) -eq 0 ]; then
    D_SPARK_CPU=$(dash_spark "$STATE_DIR/cpu.csv" 2)
    D_SPARK_RAM=$(awk -F, 'NR > 1 { print "," 100 - $5 }' <(tail -n 20 "$STATE_DIR/memory.csv" 2>/dev/null) | dash_spark /dev/stdin 2)
    if sampling_on; then D_SAMPLING=ON; else D_SAMPLING=OFF; fi
    declare -F dash_extra >/dev/null && dash_extra
  fi
  D_TICK=$((D_TICK + 1))
  dash_view
}

# dash_view: filter and sort the last scan (no new read), and keep the selection on the same PID.
# D_ROWS: pid uid cpu_pct mem_pct state comm
dash_view() {
  local total_kb out line
  total_kb=$(kv_get total_kb "$D_MEM")
  out=$(
    { printf '%s\n' "$D_PREV"; printf '@\n%s\n' "$D_SCAN"; } | q="$D_SEARCH" LC_ALL=C awk -F'\t' \
      -v now="${D_UP:-0}" -v then="${D_PREV_UP:-0}" -v clk="$D_CLK" -v mem="${total_kb:-0}" -v filter="$D_FILTER" '
      $0 == "@" { cur = 1; next }
      NF < 11 { next }
      !cur { ticks[$1 SUBSEP $10] = $9; next }
      { n++; row[n] = $0; name[$1] = $11 }
      END {
        dt = now - then; q = tolower(ENVIRON["q"])
        for (i = 1; i <= n; i++) {
          split(row[i], f, "\t")
          if (f[3] == "Z") printf "Z\t%s\t%s\t%s\t%s\n", f[1], f[2], f[11], (f[2] in name ? name[f[2]] : "unknown")
          if (filter == "zombie" && f[3] != "Z") continue
          if (filter == "orphan" && !(f[1] != 1 && f[5] != 0 && (f[2] == 1 || name[f[2]] == "systemd"))) continue
          if (q != "" && !index(tolower(f[11]), q) && !index(f[1], q)) continue
          k = f[1] SUBSEP f[10]
          cpu = (dt > 0 && (k in ticks)) ? (f[9] - ticks[k]) * 100 / (clk * dt) : 0
          printf "R\t%s\t%s\t%.1f\t%.1f\t%s\t%s\n", f[1], f[4], (cpu > 0 ? cpu : 0), (mem > 0 ? f[8] * 100 / mem : 0), f[3], f[11]
        }
        printf "T\t%d\n", n
      }'
  )
  D_ZOMBIES=""
  while IFS= read -r line; do
    case "$line" in
      Z$'\t'*) D_ZOMBIES+="${line#Z?}"$'\n' ;;
      T$'\t'*) D_TOTAL=${line#T?} ;;
    esac
  done <<< "$out"
  local col=4; [ "$D_SORT" = mem ] && col=5
  mapfile -t D_ROWS < <(printf '%s\n' "$out" | LC_ALL=C sort -t$'\t' -k1,1 -k${col},${col}nr -k2,2n | sed -n 's/^R\t//p')
  dash_reselect
}

# dash_reselect: the selection belongs to a PID, not to a line on the screen
dash_reselect() {
  local i
  for ((i = 0; i < ${#D_ROWS[@]}; i++)); do
    if [ "${D_ROWS[i]%%$'\t'*}" = "$D_SEL_PID" ]; then D_SEL=$i; return; fi
  done
  [ "$D_SEL" -lt "${#D_ROWS[@]}" ] || D_SEL=$((${#D_ROWS[@]} - 1))
  [ "$D_SEL" -ge 0 ] || D_SEL=0
  D_SEL_PID=${D_ROWS[D_SEL]:-}
  D_SEL_PID=${D_SEL_PID%%$'\t'*}
}

dash_move() {
  local n=${#D_ROWS[@]}
  case "$D_VIEW" in
    settings) D_SET=$((D_SET + $1)); [ "$D_SET" -ge 0 ] || D_SET=0
              local -a keys; read -r -d '' -a keys <<< "$CONFIG_KEYS"
              [ "$D_SET" -lt "${#keys[@]}" ] || D_SET=$((${#keys[@]} - 1)) ;;
    main)     [ "$n" -gt 0 ] || return 0
              D_SEL=$((D_SEL + $1))
              [ "$D_SEL" -ge 0 ] || D_SEL=0
              [ "$D_SEL" -lt "$n" ] || D_SEL=$((n - 1))
              D_SEL_PID=${D_ROWS[D_SEL]%%$'\t'*} ;;
    *)        D_TOP=$((D_TOP + $1)); [ "$D_TOP" -ge 0 ] || D_TOP=0 ;;
  esac
}

# dash_confirm ACTION "question": nothing happens until the user presses y
dash_confirm() { D_ASK=$1; D_ASK_TEXT="$2  [y/N]"; }

# dash_run COMMAND...: run a snitchd command (it may exit) and show its last message
dash_run() {
  local out
  out=$( ("$@") 2>&1 )
  D_MSG=${out##*$'\n'}
}

dash_kill() {
  local pid=$D_SEL_PID comm
  [ -n "$pid" ] || return 0
  if ! comm=$(kill_check "$pid" 2>&1); then D_MSG=${comm#snitchd: }; return 0; fi
  D_WAIT="$pid $(proc_start_time "$pid") $comm"
  dash_confirm TERM "Send SIGTERM to $pid ($comm)?"
}

# dash_signal SIG: send it to the process the user confirmed, if it is still the same one
dash_signal() {
  local pid start comm
  read -r pid start comm <<< "$D_WAIT"
  if [ "$(proc_start_time "$pid")" != "$start" ] || ! kill "-$1" "$pid" 2>/dev/null; then
    D_MSG="pid $pid is gone or changed. Nothing was done."; D_WAIT=""; return 0
  fi
  declare -F hold_forget >/dev/null && hold_forget "$pid"
  kill_log "$pid" "$comm" "SIG$1 (dashboard)"
  D_MSG="SIG$1 sent to $pid ($comm)..."
  D_WAIT_SIG=$1
  D_WAIT_UNTIL=$((SECONDS + 5))
  D_SENT=1
}

# dash_tick: watch a process that was sent a signal, without freezing the screen
dash_tick() {
  [ -n "$D_WAIT" ] && [ "${D_SENT:-0}" = 1 ] && [ -z "$D_ASK" ] || return 0
  local pid start comm
  read -r pid start comm <<< "$D_WAIT"
  if ! proc_alive "$pid" || [ "$(proc_start_time "$pid")" != "$start" ]; then
    D_MSG="pid $pid ($comm) is gone"; D_WAIT="" D_SENT=0
  elif [ "$SECONDS" -ge "$D_WAIT_UNTIL" ]; then
    D_SENT=0
    if [ "$D_WAIT_SIG" = TERM ]; then dash_confirm KILL "$pid ($comm) is still running. Send SIGKILL?"
    else D_MSG="pid $pid is still alive after SIGKILL"; D_WAIT=""; fi
  fi
}

dash_answer() {
  local ask=$D_ASK
  D_ASK="" D_ASK_TEXT=""
  if [ "$1" != y ] && [ "$1" != Y ]; then D_MSG="cancelled"; D_WAIT=""; return 0; fi
  case "$ask" in
    TERM|KILL) dash_signal "$ask" ;;
    off)    dash_run cmd_uninstall; D_TICK=0 ;;
    report) dash_run cmd_report ;;
  esac
}

# dash_save KEY VALUE: the value goes to "config set" on standard input, never as an argument
dash_save() {
  local out
  if out=$(printf '%s' "$2" | (cmd_config set "$1") 2>&1); then load_config; D_MSG="saved $1"; else D_MSG=${out##*$'\n'}; fi
}

# dash_edit: ask for a new value of the selected setting (secrets are typed hidden)
dash_edit() {
  local -a keys
  local key value hide=""
  read -r -d '' -a keys <<< "$CONFIG_KEYS"
  key=${keys[D_SET]}
  dash_is_secret "$key" && hide=-s
  printf '\033[%s;1H\033[K\033[?25h%s = ' "$D_H" "$key"
  stty echo 2>/dev/null
  # -s only for secrets
  IFS= read -r ${hide:+"$hide"} value || value=""
  stty -echo 2>/dev/null
  printf '\033[?25l'
  if [ -n "$value" ]; then dash_save "$key" "$value"; else D_MSG="not changed"; fi
}

dash_search() {
  printf '\033[%s;1H\033[K\033[?25hsearch name or PID: ' "$D_H"
  stty echo 2>/dev/null
  IFS= read -r D_SEARCH || D_SEARCH=""
  stty -echo 2>/dev/null
  printf '\033[?25l'
}

# dash_key KEY: KEY is one character, or up / down / enter / esc / pgup / pgdn
dash_key() {
  if [ -n "$D_ASK" ]; then dash_answer "$1"; return 0; fi
  D_MSG=""
  case "$1" in
    q|esc) if [ "$D_VIEW" = main ]; then
             if [ "$1" = q ]; then D_QUIT=1; else D_SEARCH="" D_FILTER=all; dash_view; fi
           else D_VIEW=main; fi ;;
    1) D_VIEW=main ;;
    2) D_VIEW=alerts D_TOP=0 ;;
    3) D_VIEW=settings ;;
    4) D_VIEW=report D_TOP=0 ;;
    5) D_VIEW=actions ;;
    '?') D_VIEW=help D_TOP=0 ;;
    up)   dash_move -1 ;;
    down) dash_move 1 ;;
    pgup) dash_move -10 ;;
    pgdn) dash_move 10 ;;
    p) D_PAUSED=$((1 - D_PAUSED)) ;;
    *)
      case "$D_VIEW:$1" in
        main:s) if [ "$D_SORT" = cpu ]; then D_SORT=mem; else D_SORT=cpu; fi; dash_view ;;
        main:f) case "$D_FILTER" in all) D_FILTER=zombie ;; zombie) D_FILTER=orphan ;; *) D_FILTER=all ;; esac; dash_view ;;
        main:/) dash_search; dash_view ;;
        main:k) dash_kill ;;
        main:h) declare -F dash_hold >/dev/null && dash_hold ;;
        main:enter) [ -n "$D_SEL_PID" ] && { D_VIEW=tree D_TOP=0; D_TREE=$(proc_tree "$D_SEL_PID" 2>/dev/null) || D_TREE="process is gone"; } ;;
        settings:enter) dash_edit ;;
        actions:o) dash_run cmd_install; D_TICK=0 ;;
        actions:x) dash_confirm off "Switch sampling off? No alerts will be sent." ;;
        actions:t) dash_run cmd_test_alert ;;
        actions:r|report:r) dash_confirm report "Send today's report now?" ;;
      esac ;;
  esac
}

# dash_read_key SECONDS -> sets D_KEY; returns 1 when no key came
dash_read_key() {
  local rest=""
  IFS= read -rsn1 -t "$1" D_KEY || return 1
  case "$D_KEY" in
    "") D_KEY=enter ;;
    $'\e')
      IFS= read -rsn2 -t 0.02 rest
      case "$rest" in
        "[A"|OA) D_KEY=up ;;
        "[B"|OB) D_KEY=down ;;
        "[5") IFS= read -rsn1 -t 0.02 _; D_KEY=pgup ;;
        "[6") IFS= read -rsn1 -t 0.02 _; D_KEY=pgdn ;;
        "") D_KEY=esc ;;
        *) D_KEY=other ;;
      esac ;;
  esac
}

dash_size() {
  local h="" w=""
  read -r h w < <(stty size 2>/dev/null)
  D_H=${SNITCHD_DASH_LINES:-${h:-24}} D_W=${SNITCHD_DASH_COLS:-${w:-80}}
}

dash_paint() {
  dash_size
  dash_draw
  printf '\033[H%s\033[J' "$D_FRAME"
}

dash_restore() {
  stty "$D_STTY" 2>/dev/null
  printf '\033[0m\033[?25h\033[?1049l'
}

dash_loop() {
  local now next=0 wait
  D_STTY=$(stty -g 2>/dev/null)
  trap dash_restore EXIT
  trap 'exit 0' INT TERM HUP
  trap 'D_RESIZED=1' WINCH
  stty -echo 2>/dev/null
  printf '\033[?1049h\033[?25l\033[2J'
  dash_collect; dash_paint
  sleep 0.2
  while [ "$D_QUIT" = 0 ]; do
    now=${EPOCHREALTIME/[.,]/}
    if [ "$now" -ge "$next" ]; then
      [ "$D_PAUSED" = 1 ] || dash_collect
      dash_tick
      next=$((${EPOCHREALTIME/[.,]/} + DASH_REFRESH * 1000000))
      dash_paint
    fi
    wait=$((next - ${EPOCHREALTIME/[.,]/}))
    [ "$wait" -gt 10000 ] || wait=10000
    printf -v wait '%d.%06d' $((wait / 1000000)) $((wait % 1000000))
    if dash_read_key "$wait"; then
      dash_key "$D_KEY"
      [ "$D_QUIT" = 0 ] && dash_paint
    elif [ "${D_RESIZED:-0}" = 1 ]; then
      D_RESIZED=0; printf '\033[2J'; dash_paint
    fi
  done
}

# dash_main [ARGS]: the live dashboard. Without a terminal it prints one plain picture and stops.
dash_main() {
  case "${1:-}" in
    ""|--terminal|-t) ;;
    -h|--help) echo "usage: snitchd dashboard"; return 0 ;;
    --port|--no-browser) echo "snitchd: the web dashboard was removed in 2.0.0. Run: snitchd dashboard" >&2; return 1 ;;
    *) echo "usage: snitchd dashboard" >&2; return 1 ;;
  esac
  [ -t 1 ] || SNITCHD_DASH_COLOR=0
  dash_init
  if [ -t 0 ] && [ -t 1 ]; then dash_loop; return 0; fi
  dash_collect
  dash_size
  dash_draw
  printf '%s\n' "${D_FRAME//$'\033[K'/}"
}
