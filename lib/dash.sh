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
  D_ROWS=() D_ZOMBIES="" D_TOTAL=0 D_MEM="" D_LOAD="" D_SPARK_CPU="" D_SPARK_RAM="" D_SAMPLING="?"
  D_H=${D_H:-24} D_W=${D_W:-80}
  D_ACT=0 D_FIRST=0 D_SHOWN=0 D_DETAIL="" D_DISK="" D_BOT=off D_STALE=0 D_LIVE=0 D_MOVED=0 D_ALERT=none D_CHOICE=0 D_EDIT=0 D_VAL="" D_TYPED=0 D_ME=$(id -u)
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

# dash_slow: what rarely changes, read every 15th refresh and after an action
dash_slow() {
  if sampling_on; then D_SAMPLING=on; else D_SAMPLING=off; fi
  if systemctl --user is-active -q snitchd-bot 2>/dev/null; then D_BOT=on; else D_BOT=off; fi
  D_DISK=$(disk_list)
  if health_stale; then D_STALE=1; else D_STALE=0; fi
  hold_prune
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
    dash_slow
  fi
  D_TICK=$((D_TICK + 1))
  dash_view
  dash_alert
}

# dash_alert: the warning line, worked out once per refresh (not on every redraw)
dash_alert() { D_ALERT=$(dash_alert_line "$D_MEM" "" "$D_CPU" "${D_ZOMBIES%$'\n'}"); }

# dash_view: filter and sort the last scan (no new read), and keep the selection on the same PID.
# D_ROWS: pid uid cpu_pct mem_pct state rss_kb ppid threads nice comm
dash_view() {
  local total_kb out line
  total_kb=$(kv_get total_kb "$D_MEM")
  out=$(
    { printf '%s\n' "$D_PREV"; printf '@\n%s\n' "$D_SCAN"; } | q="$D_SEARCH" LC_ALL=C awk -F'\t' \
      -v now="${D_UP:-0}" -v then="${D_PREV_UP:-0}" -v clk="$D_CLK" -v mem="${total_kb:-0}" -v filter="$D_FILTER" -v me="$D_ME" -v held=" $(awk '{ printf "%s ", $1 }' "$STATE_DIR/held" 2>/dev/null)" '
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
          if (filter == "mine" && f[4] != me) continue
          if (filter == "paused" && f[3] != "T" && !index(held, " " f[1] " ")) continue
          if (filter == "orphan" && !(f[1] != 1 && f[5] != 0 && (f[2] == 1 || name[f[2]] == "systemd"))) continue
          if (q != "" && !index(tolower(f[11]), q) && !index(f[1], q)) continue
          k = f[1] SUBSEP f[10]
          cpu = (dt > 0 && (k in ticks)) ? (f[9] - ticks[k]) * 100 / (clk * dt) : 0
          printf "R\t%s\t%s\t%.1f\t%.1f\t%s\t%d\t%s\t%s\t%s\t%s\n", f[1], f[4], (cpu > 0 ? cpu : 0), (mem > 0 ? f[8] * 100 / mem : 0), f[3], f[8], f[2], f[7], f[6], f[11]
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
  local key
  case "$D_SORT" in mem) key=-k5,5nr ;; pid) key=-k2,2n ;; name) key=-k11,11f ;; *) key=-k4,4nr ;; esac
  mapfile -t D_ROWS < <(printf '%s\n' "$out" | LC_ALL=C sort -t$'\t' -k1,1 "$key" -k2,2n | sed -n 's/^R\t//p')
  dash_reselect
}

# dash_reselect: the selection belongs to a PID, not to a line on the screen
dash_reselect() {
  local i
  if [ "$D_MOVED" = 0 ]; then D_SEL=0 D_SEL_PID=${D_ROWS[0]:-}; D_SEL_PID=${D_SEL_PID%%$'\t'*}; return 0; fi
  for ((i = 0; i < ${#D_ROWS[@]}; i++)); do
    if [ "${D_ROWS[i]%%$'\t'*}" = "$D_SEL_PID" ]; then D_SEL=$i; return; fi
  done
  [ "$D_SEL" -lt "${#D_ROWS[@]}" ] || D_SEL=$((${#D_ROWS[@]} - 1))
  [ "$D_SEL" -ge 0 ] || D_SEL=0
  D_SEL_PID=${D_ROWS[D_SEL]:-}
  D_SEL_PID=${D_SEL_PID%%$'\t'*}
}

# dash_clamp VALUE COUNT VAR: keep a list position inside the list
dash_clamp() {
  local v=$1
  [ "$v" -lt "$2" ] || v=$(($2 - 1))
  [ "$v" -ge 0 ] || v=0
  printf -v "$3" '%d' "$v"
}

dash_move() {
  case "$D_VIEW" in
    settings) dash_clamp $((D_SET + $1)) "${#DASH_SETTINGS[@]}" D_SET ;;
    actions) dash_clamp $((D_ACT + $1)) "${#DASH_ACTIONS[@]}" D_ACT ;;
    main) [ "${#D_ROWS[@]}" -gt 0 ] || return 0
          D_MOVED=1
          dash_clamp $((D_SEL + $1)) "${#D_ROWS[@]}" D_SEL
          D_SEL_PID=${D_ROWS[D_SEL]%%$'\t'*} ;;
    *) dash_clamp $((D_TOP + $1)) 100000 D_TOP ;;
  esac
}

# dash_go VIEW: open a screen
dash_go() { D_VIEW=$1 D_TOP=0 D_MSG=""; }

# dash_tab STEP: next or previous screen
dash_tab() {
  local i n=${#DASH_VIEWS[@]}
  for ((i = 0; i < n; i++)); do [ "${DASH_VIEWS[i]}" != "$D_VIEW" ] || break; done
  [ "$i" -lt "$n" ] || i=0
  dash_go "${DASH_VIEWS[(i + $1 + n) % n]}"
}

# dash_detail: everything about the selected process
dash_detail() {
  local info ppid pinfo cmd state word rss rs age start
  info=$(proc_info "$D_SEL_PID" 2>/dev/null) || { D_DETAIL="This process is gone."; return 0; }
  ppid=$(kv_get ppid "$info"); state=$(kv_get state "$info"); rss=$(kv_get rss_kb "$info")
  pinfo=$(proc_info "$ppid" 2>/dev/null) || pinfo=""
  # the process chose these bytes: no control characters may reach the terminal
  cmd=$(tr '\0' ' ' < "$PROC/$D_SEL_PID/cmdline" 2>/dev/null | LC_ALL=C tr '\001-\037\177' ' ')
  cmd=${cmd//$'\302'[$'\200'-$'\237']/ }
  state_word "$state" word; size "${rss:-0}" rs
  age="unknown"
  start=$(proc_start_time "$D_SEL_PID")
  if [ "${start:-0}" -gt 0 ]; then
    age=$((${D_UP%.*} - start / D_CLK)); [ "$age" -ge 0 ] || age=0
    age="$((age / 3600))h $((age % 3600 / 60))m ago"
  fi
  printf -v D_DETAIL '%-14s %s\n' Name "$(kv_get comm "$info")" State "$word" \
    User "${D_USER[$(kv_get uid "$info")]:-$(kv_get uid "$info")}" \
    Parent "$ppid $(kv_get comm "$pinfo")" Memory "$rs" Threads "$(kv_get threads "$info")" Nice "$(kv_get nice "$info")" \
    Started "$age" "Command line" "${cmd:-(none)}"
  D_DETAIL+=$'\n'"Process tree"$'\n'"$(proc_tree "$D_SEL_PID" 2>/dev/null)"
}

# dash_confirm ACTION "question": nothing happens until the user presses y
dash_confirm() { D_ASK=$1 D_ASK_TEXT=$2 D_CHOICE=0; }

# dash_run COMMAND...: run a snitchd command (it may exit) and show its last message
dash_run() {
  local out
  D_MSG="working..."
  [ "$D_LIVE" = 0 ] || dash_paint
  out=$( ("$@") 2>&1 )
  D_MSG=${out##*$'\n'}
  dash_slow
}

dash_kill() {
  local pid=$D_SEL_PID comm
  [ -n "$pid" ] || return 0
  if ! comm=$(kill_check "$pid" 2>&1); then D_MSG=${comm#snitchd: }; return 0; fi
  D_WAIT="$pid $(proc_start_time "$pid") $comm"
  dash_confirm TERM "Send SIGTERM to $pid ($comm)?"
}

# dash_hold: h pauses the selected process (after a question), or resumes a paused one at once
dash_hold() {
  local pid=$D_SEL_PID comm
  [ -n "$pid" ] || return 0
  if hold_is "$pid"; then dash_run cmd_resume "$pid"; return 0; fi
  if ! comm=$(hold_check "$pid" 2>&1); then D_MSG=${comm#snitchd: }; return 0; fi
  D_WAIT="$pid $(proc_start_time "$pid") $comm"
  dash_confirm pause "Pause $pid ($comm)? It stops using the CPU until you press h again."
}

# dash_signal SIG: send it to the process the user confirmed, if it is still the same one
dash_signal() {
  local pid start comm
  read -r pid start comm <<< "$D_WAIT"
  if [ "$(proc_start_time "$pid")" != "$start" ] || ! kill "-$1" "$pid" 2>/dev/null; then
    D_MSG="pid $pid is gone or changed. Nothing was done."; D_WAIT=""; return 0
  fi
  hold_wake "$pid"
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
  local ask=$D_ASK pid start
  D_ASK="" D_ASK_TEXT=""
  if [ "$1" != y ] && [ "$1" != Y ]; then D_ASK_TEXT=""; D_MSG="cancelled"; D_WAIT=""; return 0; fi
  case "$ask" in
    TERM|KILL) dash_signal "$ask" ;;
    pause)
      read -r pid start _ <<< "$D_WAIT"; D_WAIT=""
      if [ "$(proc_start_time "$pid")" = "$start" ]; then dash_run cmd_pause "$pid"; else D_MSG="pid $pid changed. Nothing was done."; fi ;;
    off)    dash_run cmd_uninstall ;;
    botoff) dash_run bot_uninstall ;;
    report) dash_run cmd_report ;;
  esac
}

# dash_action ID: one entry of the Actions screen
dash_action() {
  case "$1" in
    sampling) if [ "$D_SAMPLING" = on ]; then dash_confirm off "Switch sampling off? No alerts will be sent."; else dash_run cmd_install; fi ;;
    sample) dash_run eval 'cmd_sample && echo "sample taken"' ;;
    test) dash_run cmd_test_alert ;;
    report) dash_confirm report "Send today's report now?" ;;
    bot) if [ "$D_BOT" = on ]; then dash_confirm botoff "Switch Telegram control off?"; else dash_run bot_install; fi ;;
    resume) dash_run cmd_resume all ;;
    health) dash_run cmd_health ;;
  esac
}

# dash_save KEY VALUE: the value goes to "config set" on standard input, never as an argument
dash_save() {
  local out
  if out=$(printf '%s' "$2" | (cmd_config set "$1") 2>&1); then load_config; D_MSG="saved $1"; dash_slow; dash_alert; else D_MSG=${out##*$'\n'}; fi
}

# dash_step VALUE -1|1 -> VALUE moved by the step of the selected setting, or VALUE at a limit
dash_step() {
  local key step new
  IFS='|' read -r key _ _ _ step _ <<< "${DASH_SETTINGS[D_SET]}"
  new=${1%.*}
  new=$((10#${new:-0} + $2 * step))
  [ "$new" -ge 0 ] || new=0
  if config_check "$key" "$new"; then printf '%s' "$new"; else printf '%s' "$1"; fi
}

# dash_adjust -1|1: change the selected setting at once
dash_adjust() {
  local key unit step
  IFS='|' read -r key _ _ unit step _ <<< "${DASH_SETTINGS[D_SET]}"
  if [ "$unit" = toggle ]; then dash_save "$key" $((1 - ${!key})); return 0; fi
  [ -n "$step" ] || { D_MSG="press Enter to type a value"; return 0; }
  dash_save "$key" "$(dash_step "${!key}" "$1")"
}

# dash_editing KEY: the selected number is open. Arrows or digits change it, Enter saves, Esc leaves it.
dash_editing() {
  local key
  IFS='|' read -r key _ <<< "${DASH_SETTINGS[D_SET]}"
  case "$1" in
    right|up) D_VAL=$(dash_step "$D_VAL" 1) D_TYPED=0 ;;
    left|down) D_VAL=$(dash_step "$D_VAL" -1) D_TYPED=0 ;;
    [0-9.]) [ "$D_TYPED" = 1 ] || D_VAL=""; D_VAL+=$1 D_TYPED=1 ;;
    back) D_VAL=${D_VAL%?} D_TYPED=1 ;;
    enter) D_EDIT=0; [ "$D_VAL" = "${!key}" ] || dash_save "$key" "$D_VAL" ;;
    esc|q) D_EDIT=0; D_MSG="not changed" ;;
  esac
}

dash_default() {
  local key
  IFS='|' read -r key _ <<< "${DASH_SETTINGS[D_SET]}"
  if dash_is_secret "$key"; then D_MSG="press Enter and type - to remove it"; return 0; fi
  dash_save "$key" "$(config_defaults; printf '%s' "${!key}")"
}

# dash_edit: type a new value (secrets are typed hidden; "-" removes it; empty changes nothing)
dash_edit() {
  local key label unit value hide=""
  IFS='|' read -r key _ label unit _ <<< "${DASH_SETTINGS[D_SET]}"
  if [ "$unit" = toggle ]; then dash_adjust 1; return 0; fi
  if [ "$unit" != secret ] && [ "$unit" != text ]; then D_EDIT=1 D_TYPED=0 D_VAL=${!key}; return 0; fi
  dash_is_secret "$key" && hide=-s
  printf '\033[%s;1H\033[K\033[?25h %s: ' "$D_H" "$label"
  stty echo 2>/dev/null
  # -s only for secrets
  IFS= read -r ${hide:+"$hide"} value || value=""
  stty -echo 2>/dev/null
  printf '\033[?25l'
  case "$value" in
    "") D_MSG="not changed" ;;
    -) dash_save "$key" "" ;;
    *) dash_save "$key" "$value" ;;
  esac
}

dash_search() {
  printf '\033[%s;1H\033[K\033[?25h search name or PID: ' "$D_H"
  stty echo 2>/dev/null
  IFS= read -r D_SEARCH || D_SEARCH=""
  stty -echo 2>/dev/null
  printf '\033[?25l'
}

# dash_key KEY: one character, or up down left right tab btab enter space back esc pgup pgdn
dash_key() {
  local i hot id
  if [ -n "$D_ASK" ]; then
    case "$1" in
      left|right|up|down|tab|btab) D_CHOICE=$((1 - D_CHOICE)) ;;
      enter) if [ "$D_CHOICE" = 1 ]; then dash_answer y; else dash_answer n; fi ;;
      *) dash_answer "$1" ;;
    esac
    return 0
  fi
  D_MSG=""
  if [ "$D_EDIT" = 1 ]; then dash_editing "$1"; return 0; fi
  case "$1" in
    q|esc)
      if [ "$D_VIEW" != main ]; then dash_go main
      elif [ "$1" = q ]; then D_QUIT=1
      else D_SEARCH="" D_FILTER=all D_MOVED=0; dash_view; fi ;;
    [1-5]) dash_go "${DASH_VIEWS[$1 - 1]}" ;;
    '?') dash_go help ;;
    tab) dash_tab 1 ;;
    btab) dash_tab -1 ;;
    left) if [ "$D_VIEW" = details ]; then dash_go main; else dash_tab -1; fi ;;
    right) dash_tab 1 ;;
    back) dash_go main ;;
    up)   dash_move -1 ;;
    down) dash_move 1 ;;
    pgup) dash_move -10 ;;
    pgdn) dash_move 10 ;;
    *)
      case "$D_VIEW:$1" in
        main:p) D_PAUSED=$((1 - D_PAUSED)) ;;
        main:s) case "$D_SORT" in cpu) D_SORT=mem ;; mem) D_SORT=pid ;; pid) D_SORT=name ;; *) D_SORT=cpu ;; esac; dash_view ;;
        main:f) case "$D_FILTER" in all) D_FILTER=mine ;; mine) D_FILTER=zombie ;; zombie) D_FILTER=orphan ;; orphan) D_FILTER=paused ;; *) D_FILTER=all ;; esac; dash_view ;;
        main:/) dash_search; dash_view ;;
        main:k|details:k) dash_kill ;;
        main:h|details:h) dash_hold; dash_view; [ "$D_VIEW" != details ] || dash_detail ;;
        main:enter) [ -z "$D_SEL_PID" ] || { D_MOVED=1; dash_go details; dash_detail; } ;;
        settings:enter) dash_edit ;;
        settings:+|settings:=) dash_adjust 1 ;;
        settings:-) dash_adjust -1 ;;
        settings:space) dash_adjust 1 ;;
        settings:r) dash_default ;;
        report:r) dash_action report ;;
        actions:enter) IFS='|' read -r _ id _ <<< "${DASH_ACTIONS[D_ACT]}"; dash_action "$id" ;;
        actions:*)
          for ((i = 0; i < ${#DASH_ACTIONS[@]}; i++)); do
            IFS='|' read -r hot id _ <<< "${DASH_ACTIONS[i]}"
            [ "$hot" != "$1" ] || { D_ACT=$i; dash_action "$id"; break; }
          done ;;
      esac ;;
  esac
}

# dash_read_key SECONDS -> sets D_KEY; returns 1 when no key came
dash_read_key() {
  local rest=""
  IFS= read -rsn1 -t "$1" D_KEY || return 1
  case "$D_KEY" in
    "") D_KEY=enter ;;
    " ") D_KEY=space ;;
    $'\177'|$'\b') D_KEY=back ;;
    $'\t') D_KEY=tab ;;
    $'\e')
      IFS= read -rsn2 -t 0.02 rest
      case "$rest" in
        "[A"|OA) D_KEY=up ;;
        "[B"|OB) D_KEY=down ;;
        "[C"|OC) D_KEY=right ;;
        "[D"|OD) D_KEY=left ;;
        "[Z") D_KEY=btab ;;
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
  D_LIVE=1
  printf '\033[?1049h\033[?25l\033[2J'
  dash_collect; dash_paint
  sleep 0.2
  dash_collect
  dash_paint
  next=$((${EPOCHREALTIME/[.,]/} + DASH_REFRESH * 1000000))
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
