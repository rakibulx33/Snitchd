#!/usr/bin/env bash
# snitchd rules engine: thresholds, events and cool-down. Sourced by bin/snitchd; do not run directly.
set -uo pipefail

# rules_check reads what the sampler just measured from these variables:
#   SAMPLE_MEM            output of mem_summary (key=value lines)
#   SAMPLE_TOP_MEM        output of mem_top (rows: pid rss_kb comm, largest first)
#   SAMPLE_TOP_CPU        output of cpu_top (rows: pid cpu_pct comm, busiest first)
#   SAMPLE_ZOMBIES        output of proc_zombies (rows: pid ppid comm parent_comm)
#   SAMPLE_CPU_PCT        CPU usage of this sample
#   SAMPLE_PREV_CPU_PCT   CPU usage of the previous sample (empty when there is none)
#   SAMPLE_LEFTOVER       output of leftover_list (rows: pid start ticks rss_kb comm)
#   SAMPLE_DISK           output of disk_list (rows: used_pct avail_kb mount, fullest first)
: "${SAMPLE_MEM:=}" "${SAMPLE_TOP_MEM:=}" "${SAMPLE_TOP_CPU:=}" "${SAMPLE_ZOMBIES:=}"
: "${SAMPLE_CPU_PCT:=}" "${SAMPLE_PREV_CPU_PCT:=}" "${SAMPLE_DISK:=}" "${SAMPLE_LEFTOVER:=}"

RULE_NOTIFIED=0   # set by rule_notify: 1 when the message was sent

# Header line of every alert message: "snitchd · host · 14:35"
alert_head() { printf 'snitchd · %s · %s' "$(host_name)" "$(date '+%H:%M')"; }

# rule_cooldown_ok RULE: true when the rule has never alerted, or its last alert is older than the cool-down.
# cooldown/<rule> is an empty file; its modification time is when the rule last alerted.
rule_cooldown_ok() {
  local f="$STATE_DIR/cooldown/$1"
  [ -e "$f" ] || return 0
  [ "${ALERT_COOLDOWN_MIN:-60}" -gt 0 ] || return 0
  [ -n "$(find "$f" -maxdepth 0 -mmin +"$ALERT_COOLDOWN_MIN" 2>/dev/null)" ]
}

# rule_notify RULE "message": send the message unless the rule is still in its cool-down.
# The cool-down file is touched only after a successful send, so a failed send
# (no internet) is tried again on the next sample while the problem lasts.
rule_notify() {
  RULE_NOTIFIED=0
  rule_cooldown_ok "$1" || return 0
  if notify "$2" "${3:-}"; then
    RULE_NOTIFIED=1
    mkdir -p "$STATE_DIR/cooldown"
    : > "$STATE_DIR/cooldown/$1"
  fi
  return 0
}

# rule_log RULE SEVERITY PID COMM DETAIL: one row in events.csv.
rule_log() {
  log_row events.csv "$(now_iso),$1,$2,$3,$(csv_clean "$4"),$(csv_clean "$5"),$RULE_NOTIFIED"
}

# rule_fire RULE SEVERITY PID COMM DETAIL "message": a broken rule always makes an event row;
# the message goes out only when the cool-down allows it.
rule_fire() {
  rule_notify "$1" "$6"
  rule_log "$1" "$2" "$3" "$4" "$5"
}

# mib KB: kB as a short human string, "3.0 GiB" or "412 MiB".
mib() {
  awk -v kb="$1" 'BEGIN { if (kb >= 1048576) printf "%.1f GiB", kb / 1048576; else printf "%d MiB", kb / 1024 }'
}

# rules_check: run every rule against the SAMPLE_* variables.
rules_check() {
  local avail_pct swap_pct swap_total
  local tpid tkb tcomm cpid cpct ccomm fix msg
  avail_pct=$(kv_get avail_pct "$SAMPLE_MEM")
  swap_pct=$(kv_get swap_used_pct "$SAMPLE_MEM")
  swap_total=$(kv_get swap_total_kb "$SAMPLE_MEM")

  # the biggest RAM user and the busiest process (named in the messages)
  IFS=$'\t' read -r tpid tkb tcomm <<< "${SAMPLE_TOP_MEM%%$'\n'*}"
  IFS=$'\t' read -r cpid cpct ccomm <<< "${SAMPLE_TOP_CPU%%$'\n'*}"
  tpid=${tpid:--}; tkb=${tkb:-0}; tcomm=${tcomm:--}
  cpid=${cpid:--}; cpct=${cpct:-0}; ccomm=${ccomm:--}

  # low_memory (high): available RAM below the limit
  if [ -n "$avail_pct" ] && num_lt "$avail_pct" "$MEM_AVAIL_MIN_PCT"; then
    fix=""; [ "$tpid" != "-" ] && fix=$'\n'"Fix: snitchd kill $tpid"
    msg="$(alert_head)"$'\n'"LOW MEMORY"$'\n'"Only ${avail_pct}% of RAM is available (alert below ${MEM_AVAIL_MIN_PCT}%)."$'\n'"Biggest process: $tcomm (pid $tpid) uses $(mib "$tkb")."$fix
    rule_fire low_memory high "$tpid" "$tcomm" "available ${avail_pct}% below ${MEM_AVAIL_MIN_PCT}%" "$msg"
  fi

  # swap_pressure (medium): only when the machine has swap at all
  if [ "${swap_total:-0}" -gt 0 ] 2>/dev/null && [ -n "$swap_pct" ] && num_gt "$swap_pct" "$SWAP_USED_MAX_PCT"; then
    msg="$(alert_head)"$'\n'"SWAP PRESSURE"$'\n'"Swap is ${swap_pct}% used (alert above ${SWAP_USED_MAX_PCT}%). The machine is running out of RAM."$'\n'"Biggest process: $tcomm (pid $tpid) uses $(mib "$tkb")."
    rule_fire swap_pressure medium "$tpid" "$tcomm" "swap ${swap_pct}% above ${SWAP_USED_MAX_PCT}%" "$msg"
  fi

  # cpu_high (medium): above the limit in this sample AND the previous one (one spike is normal)
  if [ -n "$SAMPLE_CPU_PCT" ] && [ -n "$SAMPLE_PREV_CPU_PCT" ] \
     && num_gt "$SAMPLE_CPU_PCT" "$CPU_MAX_PCT" && num_gt "$SAMPLE_PREV_CPU_PCT" "$CPU_MAX_PCT"; then
    fix=""; [ "$cpid" != "-" ] && fix=$'\n'"Fix: snitchd kill $cpid"
    msg="$(alert_head)"$'\n'"HIGH CPU"$'\n'"CPU has been above ${CPU_MAX_PCT}% for two samples in a row (now ${SAMPLE_CPU_PCT}%)."$'\n'"Busiest process: $ccomm (pid $cpid) at ${cpct}%."$fix
    rule_fire cpu_high medium "$cpid" "$ccomm" "cpu ${SAMPLE_CPU_PCT}% above ${CPU_MAX_PCT}% twice" "$msg"
  fi

  # ram_hog (medium): one process uses more than PROC_RSS_MAX_MB (we check the biggest one)
  if [[ "$tkb" =~ ^[0-9]+$ ]] && [ "$tkb" -gt $((PROC_RSS_MAX_MB * 1024)) ]; then
    msg="$(alert_head)"$'\n'"RAM HOG"$'\n'"pid $tpid ($tcomm) uses $(mib "$tkb") (limit ${PROC_RSS_MAX_MB} MiB)."$'\n'"Fix: snitchd kill $tpid"
    rule_fire ram_hog medium "$tpid" "$tcomm" "rss $((tkb / 1024)) MiB above ${PROC_RSS_MAX_MB} MiB" "$msg"
  fi

  # disk_full (high): the fullest local disk is above the limit
  local dpct davail dmount
  IFS=$'\t' read -r dpct davail dmount <<< "${SAMPLE_DISK%%$'\n'*}"
  if [ -n "$dpct" ] && num_gt "$dpct" "$DISK_USED_MAX_PCT"; then
    msg="$(alert_head)"$'\n'"DISK ALMOST FULL"$'\n'"$dmount is ${dpct}% used (alert above ${DISK_USED_MAX_PCT}%), $(mib "$davail") free."
    rule_fire disk_full high - "$dmount" "disk ${dpct}% above ${DISK_USED_MAX_PCT}%" "$msg"
  fi

  rules_zombies
  rules_leftover
  return 0
}

# zombie (low): the same zombie PID in two samples in a row (a brief zombie is normal).
# seen_zombies holds the zombie PIDs of the previous sample.
rules_zombies() {
  local seen="$STATE_DIR/seen_zombies" prev zpid zppid zcomm zpcomm
  local -a found=() rows=() ppids=() parents=()
  prev=""; if file_fresh "$seen"; then prev=$(<"$seen"); fi

  while IFS=$'\t' read -r zpid zppid zcomm zpcomm; do
    [ -n "$zpid" ] || continue
    if printf '%s\n' "$prev" | grep -qx -- "$zpid" && ! ignored "$zpid" "$(proc_start_time "$zpid")"; then
      found+=("pid $zpid ($zcomm)")
      parents+=("pid $zppid ($zpcomm)")
      ppids+=("$zppid")
      rows+=("$zpid"$'\t'"$zcomm"$'\t'"parent $zppid ($zpcomm)")
    fi
  done <<< "$SAMPLE_ZOMBIES"

  # remember this sample's zombies for the next sample
  printf '%s\n' "$SAMPLE_ZOMBIES" | awk -F'\t' 'NF { print $1 }' > "$seen"

  [ "${#found[@]}" -gt 0 ] || return 0

  local msg row zdetail markup="" zfirst=${rows[0]%%$'\t'*}
  msg="$(alert_head)"$'\n'"ZOMBIE SPOTTED"$'\n'"${found[0]} has stayed dead for two samples in a row."
  [ "${#found[@]}" -gt 1 ] && msg+=$'\n'"(${#found[@]} zombies in total, first one shown)"
  if [ "${ppids[0]}" -gt 1 ] 2>/dev/null; then
    msg+=$'\n'"Its parent, ${parents[0]}, never called wait()."$'\n'"Fix: snitchd kill ${ppids[0]}"
  else
    msg+=$'\n'"Its parent is init, which should clean it up soon."
  fi
  # a zombie cannot be paused: only ending its parent removes it
  if [ "${ppids[0]}" -gt 1 ] 2>/dev/null && buttons_work; then
    markup=$(buttons "${ppids[0]}" "End parent:kill" "Ignore:keep:$zfirst")
  fi
  rule_notify zombie "$msg" "$markup"
  for row in "${rows[@]}"; do
    IFS=$'\t' read -r zpid zcomm zdetail <<< "$row"
    rule_log zombie low "$zpid" "$zcomm" "$zdetail"
    RULE_NOTIFIED=0   # one message was sent, so only the first row counts as a sent alert
  done
}

# leftover (low): a program left behind by a closed terminal that still uses CPU or memory,
# seen two samples in a row. Nothing is done to it: you are asked.
rules_leftover() {
  local seen="$STATE_DIR/seen_leftover" prev="" now clk pid start ticks rss comm old cpu new="" best="" best_rss=0 msg markup=""
  now=$(date +%s)
  clk=${SNITCHD_CLK_TCK:-$(getconf CLK_TCK 2>/dev/null || echo 100)}
  if file_fresh "$seen"; then prev=$(<"$seen"); fi
  while IFS=$'\t' read -r pid start ticks rss comm; do
    [ -n "$pid" ] || continue
    new+="$pid $start $ticks $now"$'\n'
    old=$(awk -v p="$pid" -v s="$start" '$1 == p && $2 == s { print $3, $4; exit }' <<< "$prev")
    if [ -z "$old" ] || ignored "$pid" "$start"; then continue; fi
    cpu=$(((ticks - ${old% *}) * 100 / (clk * (now - ${old#* } > 0 ? now - ${old#* } : 1))))
    if [ "$cpu" -gt "${LEFTOVER_CPU_PCT%.*}" ] || [ "$rss" -gt $((LEFTOVER_RSS_MB * 1024)) ]; then
      [ "$rss" -lt "$best_rss" ] || { best_rss=$rss; best="$pid $cpu $comm"; }
    fi
  done <<< "$SAMPLE_LEFTOVER"
  printf '%s' "$new" > "$seen"
  [ -n "$best" ] || return 0

  read -r pid cpu comm <<< "$best"
  msg="$(alert_head)"$'\n'"LEFTOVER PROCESS"$'\n'"$comm (pid $pid) was left behind by a closed terminal and still uses ${cpu}% CPU and $(mib "$best_rss")."
  if buttons_work; then markup=$(buttons "$pid" Pause:pause Kill:kill Keep:keep)
  else msg+=$'\n'"Fix: snitchd pause $pid   or   snitchd kill $pid"$'\n'"Buttons in Telegram: snitchd bot install"; fi
  rule_notify leftover "$msg" "$markup"
  rule_log leftover low "$pid" "$comm" "cpu ${cpu}% rss $((best_rss / 1024)) MiB"
}
