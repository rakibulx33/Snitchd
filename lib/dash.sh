#!/usr/bin/env bash
# snitchd terminal dashboard: data, keys and actions. Drawing is in dash_view.sh. Sourced by bin/snitchd.
# One /proc scan per refresh. Keys only change state; the loop redraws from what was last collected.
# shellcheck disable=SC2034  # the D_* state is read in dash_view.sh
set -uo pipefail

DASH_REFRESH=${SNITCHD_DASH_REFRESH:-2}

# dash_init: reset the state and read the things that never change
dash_init() {
  D_VIEW=main D_PREV_VIEW=main D_SORT=cpu D_FILTER=all D_SEARCH="" D_PAUSED=0 D_QUIT=0
  D_SEL=0 D_SEL_PID="" D_PANE=mem D_PANE_IDX=0 D_LIVE_ROWS=8 D_TOP=0 D_SET=0
  D_PROC_MODE=grid D_QBOX=R D_GRID_COLS=3
  D_Q_R=() D_Q_S=() D_Q_I=() D_Q_TZ=()
  D_Q_IDX_R=0 D_Q_IDX_S=0 D_Q_IDX_I=0 D_Q_IDX_TZ=0
  D_Q_OFF_R=0 D_Q_OFF_S=0 D_Q_OFF_I=0 D_Q_OFF_TZ=0
  D_Q_STATS_R="0|0.0|0M" D_Q_STATS_S="0|0.0|0M" D_Q_STATS_I="0|0.0|0M" D_Q_STATS_TZ="0|0.0|0M"
  D_DISP_CPU=0 D_DISP_RAM=0 D_DISP_SWAP=0
  D_TGT_CPU=0 D_TGT_RAM=0 D_TGT_SWAP=0
  D_ANIM_TICK=0 D_TRANS=0 D_ANIMATING=0
  D_MSG="" D_ASK="" D_ASK_TEXT="" D_TARGET="" D_WAIT="" D_WAIT_UNTIL=0 D_WAIT_SIG="" D_TOPMEM="" D_REPORT="" D_FRAME=""
  D_SCAN="" D_PREV="" D_UP="" D_PREV_UP="" D_CPU_STAT="" D_CPU=0 D_TICK=0
  D_ROWS=() D_MEM_ROWS=() D_CPU_ROWS=() D_HITS=()
  D_ZOMBIES="" D_TOTAL=0 D_COUNTS="0 0 0 0 0 0 0" D_MEM="" D_BUF_CACHE_KB=0
  D_LOAD="" D_RUNNABLE=0 D_THREADS=0 D_CORES=0 D_TEMP="n/a"
  D_SPARK_CPU="" D_SPARK_RAM="" D_SAMPLING="?"
  D_H=${D_H:-24} D_W=${D_W:-80}
  D_ACT=0 D_FIRST=0 D_SHOWN=0 D_DETAIL="" D_DISK="" D_BOT=off D_STALE=0 D_LIVE=0
  D_MOVED=0 D_ALERT=none D_CHOICE=0 D_EDIT=0 D_VAL="" D_TYPED=0 D_ME=$(id -u)
  D_MOUSE="" D_KEY=""
  D_HOST=$(host_name)
  D_KERNEL=""
  [ -r "$PROC/sys/kernel/osrelease" ] && read -r D_KERNEL < "$PROC/sys/kernel/osrelease" 2>/dev/null
  D_KERNEL=${D_KERNEL:-$(uname -r 2>/dev/null || echo unknown)}
  D_CLK=${SNITCHD_CLK_TCK:-$(getconf CLK_TCK 2>/dev/null || echo 100)}
  D_TEMP_FILE=""
  dash_find_temp_file
  declare -gA D_USER=()
  local name uid rest
  while IFS=: read -r name _ uid rest; do D_USER[$uid]=$name; done < /etc/passwd
  dash_view_init
}

# dash_find_temp_file: locate the CPU thermal sensor path once at startup
dash_find_temp_file() {
  local cand name
  D_TEMP_FILE=""
  if [ "$PROC" = "/proc" ]; then
    for cand in /sys/class/hwmon/hwmon*/temp1_input; do
      [ -r "$cand" ] || continue
      read -r name < "${cand%/*}/name" 2>/dev/null || name=""
      case "$name" in k10temp|coretemp|zenpower|acpitz) D_TEMP_FILE=$cand; return 0 ;; esac
    done
    for cand in /sys/class/thermal/thermal_zone*/temp; do
      [ -r "$cand" ] || continue
      read -r name < "${cand%/*}/type" 2>/dev/null || name=""
      case "$name" in x86_pkg_temp|acpitz|Tctl) D_TEMP_FILE=$cand; return 0 ;; esac
      [ -n "$D_TEMP_FILE" ] || D_TEMP_FILE=$cand
    done
  fi
}

# dash_read_temp: read CPU temperature in Celsius from cached sysfs path (or SNITCHD_TEMP_FILE)
dash_read_temp() {
  local f=${SNITCHD_TEMP_FILE:-$D_TEMP_FILE} raw=""
  if [ -n "$f" ] && read -r raw < "$f" 2>/dev/null && [[ "$raw" =~ ^-?[0-9]+$ ]]; then
    if [ "$raw" -gt 1000 ] || [ "$raw" -lt -1000 ]; then raw=$((raw / 1000)); fi
    printf '%d' "$raw"
  else
    printf 'n/a'
  fi
}

# dash_spark FILE COLUMN -> a tiny history chart from the last 20 rows of a CSV file (values 0 to 100)
dash_spark() {
  [ -s "$1" ] || return 0
  tail -n 20 "$1" 2>/dev/null | awk -F, -v c="$2" -v set="$D_SPARKS" '
    BEGIN { n = split(set, ch, " ") }
    $c ~ /^[0-9.]+$/ { i = int($c * n / 100) + 1; printf "%s", ch[(i > n) ? n : i] }'
}

# dash_push_spark VAR PERCENT: keep a short rolling sparkline from live samples.
dash_push_spark() {
  local name=$1 value=${2:-0} n=${#D_SPARK_ARR[@]} idx chart
  [ "$n" -gt 0 ] || return 0
  [ "$value" -ge 0 ] || value=0
  [ "$value" -le 100 ] || value=100
  idx=$((value * (n - 1) / 100))
  chart=${!name:-}
  if [ -z "$chart" ]; then
    for ((idx = 0; idx < 8; idx++)); do chart+="${D_SPARK_ARR[$((value * (n - 1) / 100))]}"; done
  else
    chart+="${D_SPARK_ARR[idx]}"
  fi
  [ "${#chart}" -le 10 ] || chart=${chart: -10}
  printf -v "$name" '%s' "$chart"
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
  local user nice sys idle iowait irq softirq steal total busy_idle cores=0 line l1 l2 l3 rt
  D_PREV=$D_SCAN D_PREV_UP=$D_UP
  { read -r D_UP _ < "$PROC/uptime"; } 2>/dev/null || D_UP=0
  D_SCAN=$(proc_scan)
  if [ -r "$PROC/stat" ]; then
    while IFS= read -r line; do
      case "$line" in
        "cpu "*) read -r _ user nice sys idle iowait irq softirq steal _ <<< "$line" ;;
        cpu[0-9]*) cores=$((cores + 1)) ;;
      esac
    done < "$PROC/stat"
    D_CORES=$cores
    if [ -n "${user:-}" ]; then
      total=$((user + nice + sys + idle + ${iowait:-0} + ${irq:-0} + ${softirq:-0} + ${steal:-0}))
      busy_idle=$((idle + ${iowait:-0}))
      if [ -n "$D_CPU_STAT" ]; then
        local pt=${D_CPU_STAT% *} pi=${D_CPU_STAT#* }
        [ "$total" -gt "$pt" ] && D_CPU=$(( (100 * ((total - pt) - (busy_idle - pi))) / (total - pt) ))
        # these counters can step back a little (iowait, steal): keep the percent between 0 and 100
        [ "$D_CPU" -ge 0 ] || D_CPU=0
        [ "$D_CPU" -le 100 ] || D_CPU=100
      fi
      D_CPU_STAT="$total $busy_idle"
    fi
  fi
  D_MEM=$(mem_summary)
  D_BUF_CACHE_KB=$(awk '/^(Buffers|Cached):/ { s += $2 + 0 } END { printf "%d", s }' "$PROC/meminfo" 2>/dev/null)
  D_BUF_CACHE_KB=${D_BUF_CACHE_KB:-0}
  if read -r l1 l2 l3 rt _ < "$PROC/loadavg" 2>/dev/null; then
    D_LOAD="$l1 $l2 $l3"
    D_RUNNABLE=${rt%/*}; D_THREADS=${rt#*/}
  else
    D_LOAD="" D_RUNNABLE=0 D_THREADS=0
  fi
  D_TEMP=$(dash_read_temp)
  # the slow-changing things: every 15th refresh
  if [ $((D_TICK % 15)) -eq 0 ]; then
    [ -n "$D_SPARK_CPU" ] || D_SPARK_CPU=$(dash_spark "$STATE_DIR/cpu.csv" 2)
    [ -n "$D_SPARK_RAM" ] || D_SPARK_RAM=$(awk -F, 'NR > 1 { print "," 100 - $5 }' <(tail -n 20 "$STATE_DIR/memory.csv" 2>/dev/null) | dash_spark /dev/stdin 2)
    dash_slow
  fi
  D_TICK=$((D_TICK + 1))
  dash_view
  [ "$D_VIEW" != details ] || dash_detail
  D_REPORT=""
  dash_alert
  dash_set_targets
  dash_push_spark D_SPARK_CPU "$((D_TGT_CPU / 10))"
  dash_push_spark D_SPARK_RAM "$((D_TGT_RAM / 10))"
  [ "$D_LIVE" = 1 ] || dash_anim_snap
}

# pct10 VAL -> integer tenths 0..1000 in pure bash
pct10() {
  local v=${1:-0} ip fp
  case "$v" in
    *.*) ip=${v%.*}; fp=${v#*.}; printf '%d' $((10#${ip:-0} * 10 + 10#${fp:0:1})) ;;
    *)   printf '%d' $((10#${v:-0} * 10)) ;;
  esac
}

# dash_set_targets: compute target tenths (0..1000) for smooth bar easing
dash_set_targets() {
  local k v total=0 used=0 swp=0
  while IFS='=' read -r k v; do
    case "$k" in total_kb) total=$v ;; used_kb) used=$v ;; swap_used_pct) swp=$v ;; esac
  done <<< "$D_MEM"
  D_TGT_CPU=$((10#${D_CPU:-0} * 10))
  [ "$D_TGT_CPU" -le 1000 ] || D_TGT_CPU=1000
  if [ "${total:-0}" -gt 0 ]; then D_TGT_RAM=$((used * 1000 / total)); else D_TGT_RAM=0; fi
  [ "$D_TGT_RAM" -le 1000 ] || D_TGT_RAM=1000
  D_TGT_SWAP=$(pct10 "$swp")
  [ "$D_TGT_SWAP" -le 1000 ] || D_TGT_SWAP=1000
}

dash_anim_snap() {
  D_DISP_CPU=$D_TGT_CPU D_DISP_RAM=$D_TGT_RAM D_DISP_SWAP=$D_TGT_SWAP
  D_TRANS=0 D_ANIMATING=0
}

# ease_step CUR_VAR TARGET -> advance CUR_VAR smoothly toward TARGET
ease_step() {
  local cur=${!1} tgt=$2 diff step
  diff=$((tgt - cur))
  [ "$diff" -ne 0 ] || return 0
  if [ "$diff" -gt 0 ]; then
    step=$(((diff + 2) / 3))
    [ "$step" -ge 1 ] || step=1
  else
    step=$(((diff - 2) / 3))
    [ "$step" -le -1 ] || step=-1
  fi
  printf -v "$1" '%d' $((cur + step))
}

# dash_anim_step: advance one animation frame; sets D_ANIMATING=1 while easing or transitioning
dash_anim_step() {
  D_ANIM_TICK=$(( (D_ANIM_TICK + 1) % 12 ))
  ease_step D_DISP_CPU "$D_TGT_CPU"
  ease_step D_DISP_RAM "$D_TGT_RAM"
  ease_step D_DISP_SWAP "$D_TGT_SWAP"
  [ "$D_TRANS" -le 0 ] || D_TRANS=$((D_TRANS - 1))
  if [ "$D_DISP_CPU" != "$D_TGT_CPU" ] || [ "$D_DISP_RAM" != "$D_TGT_RAM" ] || \
     [ "$D_DISP_SWAP" != "$D_TGT_SWAP" ] || [ "$D_TRANS" -gt 0 ]; then
    D_ANIMATING=1
  else
    D_ANIMATING=0
  fi
}

# dash_alert: the warning line, worked out once per refresh (not on every redraw)
dash_alert() { D_ALERT=$(dash_alert_line "$D_MEM" "$D_TOPMEM" "$D_CPU" "${D_ZOMBIES%$'\n'}" "$D_DISK"); }

# the two-pane and grid layouts need this much room; every place that draws or moves asks here
dash_wide() { [ "$D_W" -ge 112 ] && [ "$D_H" -ge 24 ]; }
dash_grid() { [ "$D_PROC_MODE" = grid ] && dash_wide; }

# dash_view: filter and sort the last scan (no new read), and keep the selection on the same PID.
# D_ROWS: pid uid cpu_pct mem_pct state rss_kb ppid threads nice comm
dash_view() {
  local total_kb out line key
  total_kb=$(kv_get total_kb "$D_MEM")
  out=$(
    { printf '%s\n' "$D_PREV"; printf '@\n%s\n' "$D_SCAN"; } | q="$D_SEARCH" LC_ALL=C awk -F'\t' \
      -v now="${D_UP:-0}" -v then="${D_PREV_UP:-0}" -v clk="$D_CLK" -v mem="${total_kb:-0}" -v filter="$D_FILTER" -v me="$D_ME" -v held=" $(awk '{ printf "%s ", $1 }' "$STATE_DIR/held" 2>/dev/null)" '
      $0 == "@" { cur = 1; next }
      NF < 11 { next }
      !cur { ticks[$1 SUBSEP $10] = $9; next }
      { n++; row[n] = $0; name[$1] = $11; st = $3; if (st == "t") st = "T"; cnt[st]++ }
      END {
        dt = now - then; q = tolower(ENVIRON["q"])
        # the banner looks at every process, whatever the filter hides
        for (i = 1; i <= n; i++) { split(row[i], f, "\t"); if (f[8] + 0 > big) { big = f[8] + 0; bpid = f[1]; bcomm = f[11] } }
        if (big) printf "M\t%s\t%d\t%s\n", bpid, big, bcomm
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
        printf "C\t%d\t%d\t%d\t%d\t%d\t%d\t%d\n", n, cnt["R"] + 0, cnt["S"] + 0, cnt["D"] + 0, cnt["T"] + 0, cnt["Z"] + 0, cnt["I"] + 0
      }'
  )
  D_ZOMBIES="" D_TOPMEM="" D_TOTAL=0 D_COUNTS="0 0 0 0 0 0 0"
  while IFS= read -r line; do
    case "$line" in
      M$'\t'*) D_TOPMEM=${line#M?} ;;
      Z$'\t'*) D_ZOMBIES+="${line#Z?}"$'\n' ;;
      C$'\t'*)
        D_COUNTS=${line#C$'\t'}
        D_COUNTS=${D_COUNTS//$'\t'/ }
        D_TOTAL=${D_COUNTS%% *} ;;
    esac
  done <<< "$out"
  case "$D_SORT" in mem) key=-k7,7nr ;; pid) key=-k2,2n ;; name) key=-k11,11f ;; *) key=-k4,4nr ;; esac
  mapfile -t D_ROWS < <(printf '%s\n' "$out" | LC_ALL=C sort -t$'\t' -k1,1 "$key" -k2,2n | sed -n 's/^R\t//p')
  mapfile -t D_MEM_ROWS < <(printf '%s\n' "$out" | LC_ALL=C sort -t$'\t' -k1,1 -k7,7nr -k2,2n | sed -n 's/^R\t//p' | head -n 100)
  mapfile -t D_CPU_ROWS < <(printf '%s\n' "$out" | LC_ALL=C sort -t$'\t' -k1,1 -k4,4nr -k7,7nr -k2,2n | sed -n 's/^R\t//p' | head -n 100)
  dash_group_quads
  dash_reselect
}

# dash_group_quads: partition D_ROWS into R, S, I, TZ quadrants and compute totals in pure bash (0 forks)
dash_group_quads() {
  local -a r_rows=() s_rows=() i_rows=() tz_rows=()
  local held_list="" r cpu state pid rss c_int c_frac c10
  local rc=0 sc=0 ic=0 tzc=0 rcpu10=0 scpu10=0 icpu10=0 tzcpu10=0 rmem=0 smem=0 imem=0 tzmem=0
  local max_cpu=${CPU_MAX_PCT:-90} max_cpu10 max_rss=$((${PROC_RSS_MAX_MB:-2048} * 1024))
  case "$max_cpu" in
    *.*) max_cpu10=$((10#${max_cpu%.*} * 10 + 10#${max_cpu#*.})) ;;
    *)   max_cpu10=$((10#${max_cpu:-90} * 10)) ;;
  esac
  if [ -s "$STATE_DIR/held" ]; then
    local hp _hr
    while read -r hp _hr; do [ -z "$hp" ] || held_list+=" $hp "; done < "$STATE_DIR/held"
  fi
  D_HELD_SET=$held_list
  for r in "${D_ROWS[@]}"; do
    IFS=$'\t' read -r pid _ cpu _ state rss _ _ _ _ <<< "$r"
    c_int=${cpu%.*}
    c_frac=${cpu#*.}
    [ "$c_frac" != "$cpu" ] || c_frac=0
    c10=$((10#${c_int:-0} * 10 + 10#${c_frac:0:1}))
    if [ "$state" = T ] || [ "$state" = t ] || [ "$state" = Z ] || [ "$state" = D ] || [[ "$held_list" == *" $pid "* ]]; then
      tz_rows+=("$r"); tzc=$((tzc + 1)); tzmem=$((tzmem + rss)); tzcpu10=$((tzcpu10 + c10))
    elif [ "$state" = R ]; then
      r_rows+=("$r"); rc=$((rc + 1)); rmem=$((rmem + rss)); rcpu10=$((rcpu10 + c10))
      if [ "$rss" -gt "$max_rss" ] || [ "$c10" -gt "$max_cpu10" ]; then
        tz_rows+=("$r"); tzc=$((tzc + 1)); tzmem=$((tzmem + rss)); tzcpu10=$((tzcpu10 + c10))
      fi
    elif [ "$state" = I ]; then
      i_rows+=("$r"); ic=$((ic + 1)); imem=$((imem + rss)); icpu10=$((icpu10 + c10))
    else
      s_rows+=("$r"); sc=$((sc + 1)); smem=$((smem + rss)); scpu10=$((scpu10 + c10))
      if [ "$rss" -gt "$max_rss" ] || [ "$c10" -gt "$max_cpu10" ]; then
        tz_rows+=("$r"); tzc=$((tzc + 1)); tzmem=$((tzmem + rss)); tzcpu10=$((tzcpu10 + c10))
      fi
    fi
  done
  D_Q_R=("${r_rows[@]}") D_Q_S=("${s_rows[@]}") D_Q_I=("${i_rows[@]}") D_Q_TZ=("${tz_rows[@]}")
  local rs1 rs2 rs3 rs4
  size "$rmem" rs1; size "$smem" rs2; size "$imem" rs3; size "$tzmem" rs4
  D_Q_STATS_R="$rc|$((rcpu10 / 10)).$((rcpu10 % 10))|$rs1"
  D_Q_STATS_S="$sc|$((scpu10 / 10)).$((scpu10 % 10))|$rs2"
  D_Q_STATS_I="$ic|$((icpu10 / 10)).$((icpu10 % 10))|$rs3"
  D_Q_STATS_TZ="$tzc|$((tzcpu10 / 10)).$((tzcpu10 % 10))|$rs4"
  dash_clamp "$D_Q_IDX_R" "${#D_Q_R[@]}" D_Q_IDX_R
  dash_clamp "$D_Q_IDX_S" "${#D_Q_S[@]}" D_Q_IDX_S
  dash_clamp "$D_Q_IDX_I" "${#D_Q_I[@]}" D_Q_IDX_I
  dash_clamp "$D_Q_IDX_TZ" "${#D_Q_TZ[@]}" D_Q_IDX_TZ
}

dash_quad_sync() {
  local -n qarr="D_Q_$D_QBOX"
  local -n qidx="D_Q_IDX_$D_QBOX"
  local idx
  if [ "${#qarr[@]}" -gt 0 ]; then
    dash_clamp "$qidx" "${#qarr[@]}" "D_Q_IDX_$D_QBOX"
    D_SEL_PID=${qarr[qidx]%%$'\t'*}
    idx=$(dash_find_pid D_ROWS "$D_SEL_PID")
    [ "$idx" -lt 0 ] || D_SEL=$idx
  else
    D_SEL_PID=""
  fi
}

dash_quad_switch() {
  local step=${1:-1} i
  local -a boxes=(R S I TZ)
  for ((i = 0; i < 4; i++)); do [ "${boxes[i]}" != "$D_QBOX" ] || break; done
  [ "$i" -lt 4 ] || i=0
  D_QBOX=${boxes[(i + step + 4) % 4]}
  D_MOVED=1
  dash_quad_sync
}

dash_quad_move() {
  local -n qarr="D_Q_$D_QBOX"
  local -n qidx="D_Q_IDX_$D_QBOX"
  [ "${#qarr[@]}" -gt 0 ] || return 0
  D_MOVED=1
  dash_clamp $((qidx + $1)) "${#qarr[@]}" "D_Q_IDX_$D_QBOX"
  dash_quad_sync
}

# dash_quad_walk -1|1: the next card; past the end of a box, on into the next box that has one
dash_quad_walk() {
  local -n here="D_Q_$D_QBOX" at="D_Q_IDX_$D_QBOX"
  local to=$((at + $1)) i k n
  local -a boxes=(R S I TZ)
  if [ "$to" -ge 0 ] && [ "$to" -lt "${#here[@]}" ]; then dash_quad_move "$1"; return 0; fi
  for ((i = 0; i < 4; i++)); do [ "${boxes[i]}" != "$D_QBOX" ] || break; done
  for ((k = i + $1; k >= 0 && k < 4; k += $1)); do
    local -n next="D_Q_${boxes[k]}"
    n=${#next[@]}
    [ "$n" -gt 0 ] || continue
    D_QBOX=${boxes[k]} D_MOVED=1
    printf -v "D_Q_IDX_$D_QBOX" '%d' $(($1 > 0 ? 0 : n - 1))
    dash_quad_sync
    return 0
  done
}

# dash_find_pid ARRAY_NAME PID -> index or -1
dash_find_pid() {
  local -n arr=$1
  local i
  for ((i = 0; i < ${#arr[@]}; i++)); do
    if [ "${arr[i]%%$'\t'*}" = "$2" ]; then echo "$i"; return 0; fi
  done
  echo "-1"
}

# dash_reselect: the selection belongs to a PID, not to a line on the screen
dash_reselect() {
  local idx
  # the details screen stays on its process, also after it is gone
  if [ "$D_VIEW" = details ]; then
    idx=$(dash_find_pid D_ROWS "$D_SEL_PID"); [ "$idx" -lt 0 ] || D_SEL=$idx
    return 0
  fi
  if [ "$D_MOVED" = 0 ]; then
    D_SEL=0 D_PANE=mem D_PANE_IDX=0
    if [ "$D_VIEW" = main ] && dash_wide && [ "${#D_MEM_ROWS[@]}" -gt 0 ]; then
      D_SEL_PID=${D_MEM_ROWS[0]%%$'\t'*}
    elif [ "$D_VIEW" = processes ] && dash_grid; then
      if [ "${#D_Q_R[@]}" -gt 0 ]; then D_QBOX=R D_Q_IDX_R=0 D_SEL_PID=${D_Q_R[0]%%$'\t'*}
      elif [ "${#D_Q_S[@]}" -gt 0 ]; then D_QBOX=S D_Q_IDX_S=0 D_SEL_PID=${D_Q_S[0]%%$'\t'*}
      elif [ "${#D_Q_I[@]}" -gt 0 ]; then D_QBOX=I D_Q_IDX_I=0 D_SEL_PID=${D_Q_I[0]%%$'\t'*}
      elif [ "${#D_Q_TZ[@]}" -gt 0 ]; then D_QBOX=TZ D_Q_IDX_TZ=0 D_SEL_PID=${D_Q_TZ[0]%%$'\t'*}
      else D_SEL_PID=""; fi
    else
      D_SEL_PID=${D_ROWS[0]:-}
      D_SEL_PID=${D_SEL_PID%%$'\t'*}
    fi
    dash_quad_follow
    return 0
  fi
  if [ "$D_VIEW" = processes ] && dash_grid; then
    # an empty box has nothing selected, so no key can act on a card you cannot see
    local -n box="D_Q_$D_QBOX" at="D_Q_IDX_$D_QBOX"
    if [ -z "$D_SEL_PID" ] || [ "$(dash_find_pid D_ROWS "$D_SEL_PID")" -lt 0 ]; then
      D_SEL_PID=${box[at]:-}; D_SEL_PID=${D_SEL_PID%%$'\t'*}
      [ -n "$D_SEL_PID" ] || return 0
    fi
  fi
  idx=$(dash_find_pid D_ROWS "$D_SEL_PID")
  if [ "$idx" -ge 0 ]; then
    D_SEL=$idx
  else
    [ "$D_SEL" -lt "${#D_ROWS[@]}" ] || D_SEL=$((${#D_ROWS[@]} - 1))
    [ "$D_SEL" -ge 0 ] || D_SEL=0
    D_SEL_PID=${D_ROWS[D_SEL]:-}
    D_SEL_PID=${D_SEL_PID%%$'\t'*}
  fi
  if [ "$D_PANE" = cpu ]; then
    idx=$(dash_find_pid D_CPU_ROWS "$D_SEL_PID")
    [ "$idx" -ge 0 ] || { idx=$(dash_find_pid D_MEM_ROWS "$D_SEL_PID"); [ "$idx" -lt 0 ] || D_PANE=mem; }
  else
    idx=$(dash_find_pid D_MEM_ROWS "$D_SEL_PID")
    [ "$idx" -ge 0 ] || { idx=$(dash_find_pid D_CPU_ROWS "$D_SEL_PID"); [ "$idx" -lt 0 ] || D_PANE=cpu; }
  fi
  [ "$idx" -ge 0 ] && D_PANE_IDX=$idx || D_PANE_IDX=0
  dash_quad_follow
}

# dash_quad_follow: put the grid highlight on whatever box and position now holds the selected PID
dash_quad_follow() {
  [ -n "$D_SEL_PID" ] || return 0
  local box idx
  for box in "$D_QBOX" R S I TZ; do
    idx=$(dash_find_pid "D_Q_$box" "$D_SEL_PID")
    [ "$idx" -ge 0 ] || continue
    D_QBOX=$box; printf -v "D_Q_IDX_$box" '%d' "$idx"; return 0
  done
}

# dash_clamp VALUE COUNT VAR: keep a list position inside the list
dash_clamp() {
  local v=$1
  [ "$v" -lt "$2" ] || v=$(($2 - 1))
  [ "$v" -ge 0 ] || v=0
  printf -v "$3" '%d' "$v"
}

dash_move_live() {
  local n_mem=${#D_MEM_ROWS[@]} n_cpu=${#D_CPU_ROWS[@]} next
  [ $((n_mem + n_cpu)) -gt 0 ] || return 0
  D_MOVED=1
  if [ "$D_PANE" = mem ]; then
    next=$((D_PANE_IDX + $1))
    if [ "$next" -ge "$n_mem" ] && [ "$n_cpu" -gt 0 ]; then
      D_PANE=cpu D_PANE_IDX=0
    else
      dash_clamp "$next" "$n_mem" D_PANE_IDX
    fi
    if [ "$D_PANE" = cpu ]; then D_SEL_PID=${D_CPU_ROWS[D_PANE_IDX]%%$'\t'*}
    elif [ "$n_mem" -gt 0 ]; then D_SEL_PID=${D_MEM_ROWS[D_PANE_IDX]%%$'\t'*}; fi
  else
    next=$((D_PANE_IDX + $1))
    if [ "$next" -lt 0 ] && [ "$n_mem" -gt 0 ]; then
      D_PANE=mem D_PANE_IDX=$((n_mem - 1))
    else
      dash_clamp "$next" "$n_cpu" D_PANE_IDX
    fi
    if [ "$D_PANE" = mem ]; then D_SEL_PID=${D_MEM_ROWS[D_PANE_IDX]%%$'\t'*}
    elif [ "$n_cpu" -gt 0 ]; then D_SEL_PID=${D_CPU_ROWS[D_PANE_IDX]%%$'\t'*}; fi
  fi
  local idx
  idx=$(dash_find_pid D_ROWS "$D_SEL_PID")
  [ "$idx" -lt 0 ] || D_SEL=$idx
}

dash_move() {
  case "$D_VIEW" in
    settings) dash_clamp $((D_SET + $1)) "${#DASH_SETTINGS[@]}" D_SET ;;
    actions) dash_clamp $((D_ACT + $1)) "${#DASH_ACTIONS[@]}" D_ACT ;;
    main)
      if dash_wide; then dash_move_live "$1"; return 0; fi
      [ "${#D_ROWS[@]}" -gt 0 ] || return 0
      D_MOVED=1
      dash_clamp $((D_SEL + $1)) "${#D_ROWS[@]}" D_SEL
      D_SEL_PID=${D_ROWS[D_SEL]%%$'\t'*} ;;
    processes)
      if dash_grid; then
        dash_quad_walk "$1"
        return 0
      fi
      [ "${#D_ROWS[@]}" -gt 0 ] || return 0
      D_MOVED=1
      dash_clamp $((D_SEL + $1)) "${#D_ROWS[@]}" D_SEL
      D_SEL_PID=${D_ROWS[D_SEL]%%$'\t'*} ;;
    *) dash_clamp $((D_TOP + $1)) 100000 D_TOP ;;
  esac
}

# dash_go VIEW: open a screen (with a quick smooth reveal when live)
dash_go() {
  if [ "$1" = details ] && [ "$D_VIEW" != details ]; then D_PREV_VIEW=$D_VIEW; fi
  if [ "$D_LIVE" = 1 ] && [ "$1" != "$D_VIEW" ]; then D_TRANS=3 D_ANIMATING=1; fi
  D_VIEW=$1 D_TOP=0 D_MSG=""
}

# dash_tab STEP: next or previous top tab (Report and Help are not tabs: they step back into them)
dash_tab() {
  local i n=${#DASH_TABS[@]}
  for ((i = 0; i < n; i++)); do [ "${DASH_VIEWS[i]}" != "$D_VIEW" ] || break; done
  [ "$i" -lt "$n" ] || i=$(($1 > 0 ? -1 : n))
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
  local pid=$D_SEL_PID comm info ppid pcomm
  [ -n "$pid" ] || return 0
  info=$(proc_info "$pid" 2>/dev/null) || { D_MSG="pid $pid is gone"; return 0; }
  if [ "$(kv_get state "$info")" = Z ]; then
    ppid=$(kv_get ppid "$info")
    [ "${ppid:-0}" -gt 1 ] 2>/dev/null || { D_MSG="zombie $pid has parent ${ppid:-1}; init cleans it up"; return 0; }
    if ! pcomm=$(kill_check "$ppid" 2>&1); then D_MSG=${pcomm#snitchd: }; return 0; fi
    D_TARGET="$ppid $(proc_start_time "$ppid") $pcomm"
    dash_confirm TERM "Zombie $pid: send SIGTERM to parent $ppid ($pcomm)?"
    return 0
  fi
  if ! comm=$(kill_check "$pid" 2>&1); then D_MSG=${comm#snitchd: }; return 0; fi
  D_TARGET="$pid $(proc_start_time "$pid") $comm"
  dash_confirm TERM "Send SIGTERM to $pid ($comm)?"
}

# dash_hold: z pauses the selected process (SIGSTOP after confirm), or resumes a paused one at once
dash_hold() {
  local pid=$D_SEL_PID comm info st
  [ -n "$pid" ] || return 0
  if hold_is "$pid"; then dash_run cmd_resume "$pid"; return 0; fi
  info=$(proc_info "$pid" 2>/dev/null) || { D_MSG="pid $pid is gone"; return 0; }
  st=$(kv_get state "$info")
  if [ "$st" = T ] || [ "$st" = t ]; then
    comm=$(kv_get comm "$info")
    if kill -CONT "$pid" 2>/dev/null; then
      kill_log "$pid" "$comm" "resumed"
      D_MSG="resumed $pid ($comm)"
    else
      D_MSG="could not resume pid $pid"
    fi
    return 0
  fi
  if ! comm=$(hold_check "$pid" 2>&1); then D_MSG=${comm#snitchd: }; return 0; fi
  D_TARGET="$pid $(proc_start_time "$pid") $comm"
  dash_confirm pause "Pause $pid ($comm)? It stops using the CPU until you resume it with z."
}

# dash_signal SIG: send it to the process the user confirmed, if it is still the same one
dash_signal() {
  local pid start comm
  read -r pid start comm <<< "$D_TARGET"
  if [ "$(proc_start_time "$pid")" != "$start" ] || ! kill "-$1" "$pid" 2>/dev/null; then
    D_MSG="pid $pid is gone or changed. Nothing was done."; return 0
  fi
  hold_wake "$pid"
  kill_log "$pid" "$comm" "SIG$1 (dashboard)"
  D_MSG="SIG$1 sent to $pid ($comm)..."
  D_WAIT=$D_TARGET
  D_WAIT_SIG=$1
  D_WAIT_UNTIL=$((SECONDS + 5))
}

# dash_tick: watch a process that was sent a signal, without freezing the screen
dash_tick() {
  [ -n "$D_WAIT" ] && [ -z "$D_ASK" ] || return 0
  local pid start comm
  read -r pid start comm <<< "$D_WAIT"
  if ! proc_alive "$pid" || [ "$(proc_start_time "$pid")" != "$start" ]; then
    D_MSG="pid $pid ($comm) is gone"; D_WAIT=""
  elif [ "$SECONDS" -ge "$D_WAIT_UNTIL" ]; then
    if [ "$D_WAIT_SIG" = TERM ]; then D_TARGET=$D_WAIT; dash_confirm KILL "$pid ($comm) is still running. Send SIGKILL?"
    else D_MSG="pid $pid is still alive after SIGKILL"; fi
    D_WAIT=""
  fi
}

dash_answer() {
  local ask=$D_ASK pid start
  D_ASK="" D_ASK_TEXT=""
  if [ "$1" != y ] && [ "$1" != Y ]; then D_MSG="cancelled"; return 0; fi
  case "$ask" in
    TERM|KILL) dash_signal "$ask" ;;
    pause)
      read -r pid start _ <<< "$D_TARGET"
      if [ "$(proc_start_time "$pid")" = "$start" ]; then dash_run cmd_pause "$pid"; else D_MSG="pid $pid changed. Nothing was done."; fi ;;
    off)    dash_run cmd_uninstall ;;
    botoff) dash_run bot_uninstall ;;
    report) dash_run cmd_report ;;
  esac
}

# dash_action ID: one entry of the Actions screen
dash_action() {
  case "$1" in
    sampling) if [ "$D_SAMPLING" = on ]; then dash_confirm off "Switch sampling off? No alerts; paused processes resume."; else dash_run cmd_install; fi ;;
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
  if out=$(printf '%s' "$2" | (cmd_config set "$1") 2>&1); then load_config; D_MSG="saved $1"; dash_slow; dash_alert; if [ "$1" = DASH_THEME ]; then dash_theme; dash_build_logo; fi; else D_MSG=${out##*$'\n'}; fi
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

# dash_next_theme 1|-1: the next (or previous) colour theme, saved to the config
dash_next_theme() {
  local i n=${#DASH_THEMES[@]} cur=${DASH_THEME:-snitchd} at=0 t
  for ((i = 0; i < n; i++)); do read -r t _ <<< "${DASH_THEMES[i]}"; [ "$t" != "$cur" ] || at=$i; done
  read -r t _ <<< "${DASH_THEMES[$(((at + ${1:-1} + n) % n))]}"
  dash_save DASH_THEME "$t"
}

# dash_adjust -1|1: change the selected setting at once
dash_adjust() {
  local key unit step
  IFS='|' read -r key _ _ unit step _ <<< "${DASH_SETTINGS[D_SET]}"
  if [ "$unit" = toggle ]; then dash_save "$key" $((1 - ${!key})); return 0; fi
  if [ "$unit" = choice ]; then dash_next_theme "$1"; return 0; fi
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
  if [ "$unit" = toggle ] || [ "$unit" = choice ]; then dash_adjust 1; return 0; fi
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
  local q="" c
  printf '\033[?25h'
  while :; do
    printf '\033[%s;1H\033[K search name or PID (esc cancels): %s' "$D_H" "$q"
    IFS= read -rsn1 c || break
    case "$c" in
      "") break ;;
      $'\e') while IFS= read -rsn1 -t 0.02 _; do :; done; q=$D_SEARCH; break ;;
      $'\177'|$'\b') q=${q%?} ;;
      [[:cntrl:]]) ;;
      *) q+=$c ;;
    esac
  done
  D_SEARCH=$q
  printf '\033[?25l'
}

# dash_mouse "btn;col;row;type": handle clicks on tabs, [KILL], [SLEEP], rows, and dialogs
dash_mouse() {
  local btn col row typ hit hrow hc1 hc2 act arg p1 p2
  IFS=';' read -r btn col row typ <<< "$1"
  [ "${btn:-}" = 64 ] && { dash_move -1; return 0; }
  [ "${btn:-}" = 65 ] && { dash_move 1; return 0; }
  [ "${btn:-}" = 0 ] && [ "${typ:-}" = M ] || return 0
  for hit in "${D_HITS[@]}"; do
    IFS=':' read -r hrow hc1 hc2 act arg <<< "$hit"
    if [ "$row" != "$hrow" ] || [ "$col" -lt "$hc1" ] || [ "$col" -gt "$hc2" ]; then continue; fi
    case "$act" in
      ask) dash_answer "$arg" ;;
      tab) dash_key "$arg" ;;
      kill) D_SEL_PID=$arg; D_MOVED=1; dash_reselect; dash_kill ;;
      sleep) D_SEL_PID=$arg; D_MOVED=1; dash_reselect; dash_hold; dash_view ;;
      pick) D_SEL_PID=$arg D_MOVED=1; dash_reselect ;;
      row)
        IFS='|' read -r p1 p2 arg <<< "$arg"
        D_PANE=$p1 D_PANE_IDX=$p2 D_SEL_PID=$arg D_MOVED=1; dash_reselect ;;
      card)
        IFS='|' read -r p1 p2 arg <<< "$arg"
        D_QBOX=$p1
        printf -v "D_Q_IDX_$p1" '%d' "$p2"
        D_SEL_PID=$arg D_MOVED=1; dash_quad_sync; dash_reselect ;;
    esac
    return 0
  done
}

# dash_key KEY: one character, or up down left right tab btab enter space back esc pgup pgdn f1..f7 mouse
dash_key() {
  local i hot id
  [ "$1" = mouse ] && { dash_mouse "$D_MOUSE"; return 0; }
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
      if [ "$D_VIEW" = details ]; then dash_go "${D_PREV_VIEW:-main}"
      elif [ "$D_VIEW" != main ]; then dash_go main
      elif [ "$1" = q ]; then D_QUIT=1
      else D_SEARCH="" D_FILTER=all D_MOVED=0; dash_view; fi ;;
    f1|1) dash_go main ;;
    f2|2) dash_go alerts ;;
    f3|3) dash_go processes ;;
    f4|4) dash_go settings ;;
    f5|5) dash_go actions ;;
    6) dash_go report ;;
    f6) D_PAUSED=$((1 - D_PAUSED)); D_MSG=$([ "$D_PAUSED" = 1 ] && echo "screen frozen" || echo "live") ;;
    f7) dash_collect; D_MSG="refreshed" ;;
    h|'?') dash_go help ;;
    T) dash_next_theme 1 ;;
    tab)
      if [ "$D_VIEW" = processes ] && dash_grid; then
        dash_quad_switch 1
      else
        dash_tab 1
      fi ;;
    btab)
      if [ "$D_VIEW" = processes ] && dash_grid; then
        dash_quad_switch -1
      else
        dash_tab -1
      fi ;;
    left) if [ "$D_VIEW" = details ]; then dash_go "${D_PREV_VIEW:-main}"; else dash_tab -1; fi ;;
    right) dash_tab 1 ;;
    back) if [ "$D_VIEW" = details ]; then dash_go "${D_PREV_VIEW:-main}"; else dash_go main; fi ;;
    up)   dash_move -1 ;;
    down) dash_move 1 ;;
    pgup)
      if [ "$D_VIEW" = processes ] && dash_grid; then
        dash_quad_move $((-${D_GRID_COLS:-3} * 2))
      else dash_move -10; fi ;;
    pgdn)
      if [ "$D_VIEW" = processes ] && dash_grid; then
        dash_quad_move $((${D_GRID_COLS:-3} * 2))
      else dash_move 10; fi ;;
    *)
      case "$D_VIEW:$1" in
        main:p|processes:p) D_PAUSED=$((1 - D_PAUSED)) ;;
        processes:v)
          if [ "$D_PROC_MODE" = grid ]; then D_PROC_MODE=table; else D_PROC_MODE=grid; fi ;;
        main:s|processes:s) [ "$D_VIEW" != main ] || ! dash_wide || return 0
          case "$D_SORT" in cpu) D_SORT=mem ;; mem) D_SORT=pid ;; pid) D_SORT=name ;; *) D_SORT=cpu ;; esac; dash_view ;;
        main:f|processes:f) case "$D_FILTER" in all) D_FILTER=mine ;; mine) D_FILTER=zombie ;; zombie) D_FILTER=orphan ;; orphan) D_FILTER=paused ;; *) D_FILTER=all ;; esac; dash_view ;;
        main:/|processes:/) dash_search; dash_view ;;
        main:k|processes:k|details:k) dash_kill ;;
        main:z|processes:z|details:z) dash_hold; dash_view; [ "$D_VIEW" != details ] || dash_detail ;;
        main:enter|processes:enter) [ -z "$D_SEL_PID" ] || { D_MOVED=1; dash_go details; dash_detail; } ;;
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
  local rest="" seq="" ch=""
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
        OP) D_KEY=f1 ;;
        OQ) D_KEY=f2 ;;
        OR) D_KEY=f3 ;;
        OS) D_KEY=f4 ;;
        "[5") IFS= read -rsn1 -t 0.02 _; D_KEY=pgup ;;
        "[6") IFS= read -rsn1 -t 0.02 _; D_KEY=pgdn ;;
        "[1"|"[2")
          seq="${rest:1}"
          while IFS= read -rsn1 -t 0.02 ch && [ -n "$ch" ] && [ "$ch" != "~" ]; do seq+=$ch; done
          case "$seq" in
            11) D_KEY=f1 ;; 12) D_KEY=f2 ;; 13) D_KEY=f3 ;; 14) D_KEY=f4 ;;
            15) D_KEY=f5 ;; 17) D_KEY=f6 ;; 18) D_KEY=f7 ;;
            *) D_KEY=other ;;
          esac ;;
        "[<")
          seq=""
          while IFS= read -rsn1 -t 0.02 ch && [ -n "$ch" ] && [ "$ch" != M ] && [ "$ch" != m ]; do seq+=$ch; done
          D_MOUSE="$seq;$ch"
          D_KEY=mouse ;;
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
  printf '\033[?2026h\033[H%s\033[J\033[?2026l' "$D_FRAME"
}

dash_restore() {
  stty "$D_STTY" 2>/dev/null
  printf '\033[?2026l\033[0m\033[?1006l\033[?1000l\033[?25h\033[?1049l'
}

# dash_refresh: one tick. A frozen screen keeps its old picture but still watches a signalled process.
dash_refresh() {
  [ "$D_PAUSED" = 1 ] || { dash_collect; dash_anim_step; }
  local asked=$D_ASK
  dash_tick
  # a question that opens by itself must not be answered by keys typed before it was on screen
  if [ -z "$asked" ] && [ -n "$D_ASK" ]; then while dash_read_key 0.001; do :; done; fi
}

dash_loop() {
  local now next_sample=0 next_anim=0 wait anim_us
  D_STTY=$(stty -g 2>/dev/null)
  trap dash_restore EXIT
  trap 'exit 0' INT TERM HUP
  trap 'D_RESIZED=1' WINCH
  stty -echo 2>/dev/null
  D_LIVE=1
  printf '\033[?1049h\033[?25l\033[?1000h\033[?1006h\033[2J'
  dash_size
  dash_collect; dash_anim_snap; dash_paint
  sleep 0.2
  dash_collect
  dash_anim_step
  dash_paint
  now=${EPOCHREALTIME/[.,]/}
  next_sample=$((now + DASH_REFRESH * 1000000))
  next_anim=$((now + 40000))
  while [ "$D_QUIT" = 0 ]; do
    now=${EPOCHREALTIME/[.,]/}
    if [ "$now" -ge "$next_sample" ]; then
      dash_refresh
      dash_paint
      next_sample=$((${EPOCHREALTIME/[.,]/} + DASH_REFRESH * 1000000))
      next_anim=$((${EPOCHREALTIME/[.,]/} + (D_ANIMATING ? 40000 : 500000)))
    elif [ "$now" -ge "$next_anim" ]; then
      if [ "$D_PAUSED" = 0 ]; then
        dash_anim_step
        dash_paint
      fi
      anim_us=$([ "$D_ANIMATING" = 1 ] && echo 40000 || echo 500000)
      next_anim=$((${EPOCHREALTIME/[.,]/} + anim_us))
    fi
    wait=$(( (next_sample < next_anim ? next_sample : next_anim) - ${EPOCHREALTIME/[.,]/} ))
    [ "$wait" -gt 10000 ] || wait=10000
    printf -v wait '%d.%06d' $((wait / 1000000)) $((wait % 1000000))
    if dash_read_key "$wait"; then
      dash_key "$D_KEY"
      # a held arrow sends keys faster than we draw: take the waiting ones, then draw once.
      # Stop at a question, so a key typed early never answers a dialog nobody has seen.
      while [ "$D_QUIT" = 0 ] && [ -z "$D_ASK" ] && dash_read_key 0.001; do dash_key "$D_KEY"; done
      if [ "$D_QUIT" = 0 ]; then
        dash_paint
        [ "$D_ANIMATING" = 0 ] || next_anim=$((${EPOCHREALTIME/[.,]/} + 35000))
      fi
    elif [ "${D_RESIZED:-0}" = 1 ]; then
      D_RESIZED=0; dash_paint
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
  dash_size
  if [ -t 0 ] && [ -t 1 ]; then dash_loop; return 0; fi
  dash_collect
  sleep 0.2
  dash_collect
  dash_draw
  printf '%s\n' "${D_FRAME//$'\033[K'/}"
}
