#!/usr/bin/env bash
# snitchd CPU collector. Sourced by bin/snitchd and tests; do not run directly.
set -uo pipefail

PROC="${SNITCHD_PROC:-${PROC:-/proc}}"

# cpu_usage SECONDS [STAT1 STAT2] -> prints cpu_pct= and ncpu=
cpu_usage() {
  local seconds="${1:-1}"
  local stat1="${2:-}"
  local stat2="${3:-}"
  local proc_root="${SNITCHD_PROC:-${PROC:-/proc}}"
  local s1 s2 ncpu cpu_pct

  if [ -n "$stat1" ] && [ -n "$stat2" ]; then
    s1=$(awk '/^cpu / {print $2,$3,$4,$5,$6,$7,$8,$9; exit}' "$stat1" 2>/dev/null)
    ncpu=$(awk '/^cpu[0-9]+/ {c++} END {print c+0}' "$stat1" 2>/dev/null)
    s2=$(awk '/^cpu / {print $2,$3,$4,$5,$6,$7,$8,$9; exit}' "$stat2" 2>/dev/null)
  else
    s1=$(awk '/^cpu / {print $2,$3,$4,$5,$6,$7,$8,$9; exit}' "$proc_root/stat" 2>/dev/null)
    ncpu=$(awk '/^cpu[0-9]+/ {c++} END {print c+0}' "$proc_root/stat" 2>/dev/null)
    sleep "$seconds"
    s2=$(awk '/^cpu / {print $2,$3,$4,$5,$6,$7,$8,$9; exit}' "$proc_root/stat" 2>/dev/null)
  fi

  cpu_pct=$(awk -v s1="$s1" -v s2="$s2" 'BEGIN {
    n1 = split(s1, a, " ")
    n2 = split(s2, b, " ")
    if (n1 < 4 || n2 < 4) {
      printf "0.0\n"
      exit
    }
    t1 = 0
    t2 = 0
    for (i = 1; i <= 8; i++) {
      t1 += (i in a ? a[i] + 0 : 0)
      t2 += (i in b ? b[i] + 0 : 0)
    }
    idle1 = (4 in a ? a[4] + 0 : 0) + (5 in a ? a[5] + 0 : 0)
    idle2 = (4 in b ? b[4] + 0 : 0) + (5 in b ? b[5] + 0 : 0)
    dt = t2 - t1
    di = idle2 - idle1
    if (dt <= 0) {
      printf "0.0\n"
    } else {
      pct = (dt - di) / dt * 100
      if (pct < 0) pct = 0
      printf "%.1f\n", pct
    }
  }')

  printf 'cpu_pct=%s\nncpu=%s\n' "$cpu_pct" "${ncpu:-0}"
}

# cpu_load -> prints load1=, load5=, load15=, running=, total_threads=
cpu_load() {
  local proc_root="${SNITCHD_PROC:-${PROC:-/proc}}"
  awk '{
    split($4, rt, "/")
    printf "load1=%s\nload5=%s\nload15=%s\nrunning=%s\ntotal_threads=%s\n",
      $1, $2, $3, rt[1] + 0, rt[2] + 0
    exit
  }' "$proc_root/loadavg" 2>/dev/null
}

# cpu_ctxt SECONDS [STAT1 STAT2] -> prints ctxt_per_sec=
cpu_ctxt() {
  local seconds="${1:-1}"
  local stat1="${2:-}"
  local stat2="${3:-}"
  local proc_root="${SNITCHD_PROC:-${PROC:-/proc}}"
  local c1 c2 rate

  if [ -n "$stat1" ] && [ -n "$stat2" ]; then
    c1=$(awk '/^ctxt / {print $2; exit}' "$stat1" 2>/dev/null)
    c2=$(awk '/^ctxt / {print $2; exit}' "$stat2" 2>/dev/null)
  else
    c1=$(awk '/^ctxt / {print $2; exit}' "$proc_root/stat" 2>/dev/null)
    sleep "$seconds"
    c2=$(awk '/^ctxt / {print $2; exit}' "$proc_root/stat" 2>/dev/null)
  fi

  rate=$(awk -v c1="${c1:-0}" -v c2="${c2:-0}" -v sec="$seconds" 'BEGIN {
    if (sec + 0 <= 0) {
      printf "0.0\n"
      exit
    }
    dc = (c2 + 0) - (c1 + 0)
    if (dc < 0) dc = 0
    printf "%.1f\n", dc / (sec + 0)
  }')

  printf 'ctxt_per_sec=%s\n' "$rate"
}

# cpu_snapshot_procs PROC_DIR -> prints pid<TAB>ticks<TAB>comm for each live process
cpu_snapshot_procs() {
  local proc_dir="$1"
  local d pid line comm rest
  local -a f

  for d in "$proc_dir"/[0-9]*; do
    [ -d "$d" ] || continue
    pid=${d##*/}
    { line=$(<"$d/stat"); } 2>/dev/null || continue
    [ -n "$line" ] || continue
    comm=${line#*(}
    comm=${comm%)*}
    comm=${comm//[[:cntrl:]]/ }   # a process picks its own name: no tabs, newlines or escape codes
    rest=${line##*) }
    read -r -a f <<< "$rest"
    if [ -z "${f[11]:-}" ] || [ -z "${f[12]:-}" ]; then continue; fi
    printf '%s\t%s\t%s\n' "$pid" "$(( f[11] + f[12] ))" "$comm"
  done
}

# cpu_top N SECONDS [PROC1 PROC2] -> prints top N rows: pid<TAB>cpu_pct<TAB>comm
cpu_top() {
  local n="${1:-5}"
  local seconds="${2:-1}"
  local proc1="${3:-}"
  local proc2="${4:-}"
  local proc_root="${SNITCHD_PROC:-${PROC:-/proc}}"
  local clk_tck snap1 snap2

  if [ "$n" -le 0 ] 2>/dev/null; then
    return 0
  fi

  clk_tck="${SNITCHD_CLK_TCK:-$(getconf CLK_TCK 2>/dev/null || echo 100)}"
  [ -n "$clk_tck" ] || clk_tck=100

  if [ -n "$proc1" ] && [ -n "$proc2" ]; then
    snap1=$(cpu_snapshot_procs "$proc1")
    snap2=$(cpu_snapshot_procs "$proc2")
  else
    snap1=$(cpu_snapshot_procs "$proc_root")
    sleep "$seconds"
    snap2=$(cpu_snapshot_procs "$proc_root")
  fi

  {
    printf '%s\n' "$snap1"
    printf '__SNITCHD_SNAP2__\n'
    printf '%s\n' "$snap2"
  } | awk -F'\t' -v clk="$clk_tck" -v sec="$seconds" '
    $0 == "__SNITCHD_SNAP2__" { phase = 2; next }
    NF < 3 { next }
    phase == 0 {
      t1[$1] = $2 + 0
      next
    }
    ($1 in t1) {
      dt = ($2 + 0) - t1[$1]
      if (dt < 0) dt = 0
      pct = (clk * sec > 0) ? (dt / (clk * sec)) * 100 : 0
      printf "%s\t%.1f\t%s\n", $1, pct, $3
    }
  ' | sort -t$'\t' -k2,2nr -k1,1n | head -n "$n"
}
