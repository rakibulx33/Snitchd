#!/usr/bin/env bash
# snitchd memory collector. Sourced by bin/snitchd and tests; do not run directly.
set -uo pipefail

PROC="${SNITCHD_PROC:-${PROC:-/proc}}"

# mem_summary -> prints total_kb=, used_kb=, avail_kb=, avail_pct=, swap_total_kb=, swap_used_kb=, swap_used_pct=
mem_summary() {
  local proc_root="${SNITCHD_PROC:-${PROC:-/proc}}"
  local meminfo="$proc_root/meminfo"

  [ -r "$meminfo" ] || return 1

  awk '
    /^MemTotal:/     { total = $2 + 0 }
    /^MemFree:/      { mfree = $2 + 0 }
    /^Buffers:/      { buffers = $2 + 0 }
    /^Cached:/       { cached = $2 + 0 }
    /^MemAvailable:/ { avail = $2 + 0; has_avail = 1 }
    /^SwapTotal:/    { swap_total = $2 + 0 }
    /^SwapFree:/     { swap_free = $2 + 0 }
    END {
      if (!has_avail) {
        avail = mfree + buffers + cached
      }
      used = total - avail
      if (used < 0) used = 0
      avail_pct = (total > 0) ? (avail / total) * 100 : 0

      swap_used = swap_total - swap_free
      if (swap_used < 0) swap_used = 0
      swap_pct = (swap_total > 0) ? (swap_used / swap_total) * 100 : 0

      printf "total_kb=%d\n", total
      printf "used_kb=%d\n", used
      printf "avail_kb=%d\n", avail
      printf "avail_pct=%.1f\n", avail_pct
      printf "swap_total_kb=%d\n", swap_total
      printf "swap_used_kb=%d\n", swap_used
      printf "swap_used_pct=%.1f\n", swap_pct
    }
  ' "$meminfo" 2>/dev/null
}

# mem_top [N] -> prints N rows: pid<TAB>rss_kb<TAB>comm (largest first)
mem_top() {
  local n="${1:-5}"
  local proc_root="${SNITCHD_PROC:-${PROC:-/proc}}"
  local d pid

  if [ "$n" -le 0 ] 2>/dev/null; then
    return 0
  fi

  for d in "$proc_root"/[0-9]*; do
    [ -d "$d" ] || continue
    pid=${d##*/}
    awk -v pid="$pid" '
      /^Name:/ {
        sub(/^Name:[ \t]*/, "")
        gsub(/[[:cntrl:]]/, " ")
        comm = $0
      }
      /^VmRSS:/ {
        rss = $2 + 0
        has_rss = 1
      }
      END {
        if (has_rss) {
          printf "%s\t%d\t%s\n", pid, rss, comm
        }
      }
    ' "$d/status" 2>/dev/null || continue
  done | LC_ALL=C sort -t$'\t' -k2,2nr -k1,1n | head -n "$n"
}
