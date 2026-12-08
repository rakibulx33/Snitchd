#!/usr/bin/env bash
# snitchd process collector. Sourced by bin/snitchd and tests; do not run directly.
set -uo pipefail

PROC="${SNITCHD_PROC:-${PROC:-/proc}}"

# Internal helper: read stat and status for one process directory.
# Prints: pid<TAB>ppid<TAB>state<TAB>uid<TAB>tty_nr<TAB>nice<TAB>threads<TAB>rss_kb<TAB>comm
proc_read_entry() {
  local dir="$1"
  local pid line comm rest uid rss_kb
  local -a f

  [ -d "$dir" ] || return 1
  pid=${dir##*/}
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1

  { line=$(<"$dir/stat"); } 2>/dev/null || return 1
  [ -n "$line" ] || return 1
  [[ "$line" == *"("*") "* ]] || return 1

  comm=${line#*(}
  comm=${comm%)*}
  comm=${comm//[[:cntrl:]]/ }   # a process picks its own name: no tabs, newlines or escape codes
  rest=${line##*) }
  read -r -a f <<< "$rest"

  # man 5 proc: field n is at index n - 3 (state=3->0, ppid=4->1, tty_nr=7->4, nice=19->16, threads=20->17)
  [ -n "${f[0]:-}" ] && [ -n "${f[1]:-}" ] && [ -n "${f[4]:-}" ] || return 1
  [ -n "${f[16]:-}" ] && [ -n "${f[17]:-}" ] || return 1

  [ -r "$dir/status" ] || return 1
  read -r uid rss_kb < <(awk '
    /^Uid:/ && uid == "" { uid = $2 }
    /^VmRSS:/ && rss == "" { rss = $2 }
    END { printf "%s %s\n", (uid != "" ? uid : "-"), (rss != "" ? rss : "0") }
  ' "$dir/status" 2>/dev/null) || return 1

  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$pid" "${f[1]}" "${f[0]}" "${uid:--}" "${f[4]}" "${f[16]}" "${f[17]}" "${rss_kb:-0}" "$comm"
}

# proc_list -> prints one row per process: pid<TAB>ppid<TAB>state<TAB>uid<TAB>tty_nr<TAB>comm
proc_list() {
  local proc_root="${SNITCHD_PROC:-${PROC:-/proc}}"
  local d row pid ppid state uid tty_nr nice threads rss_kb comm

  for d in "$proc_root"/[0-9]*; do
    row=$(proc_read_entry "$d") || continue
    IFS=$'\t' read -r pid ppid state uid tty_nr nice threads rss_kb comm <<< "$row"
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$pid" "$ppid" "$state" "$uid" "$tty_nr" "$comm"
  done | sort -t$'\t' -k1,1n
}

# proc_state_counts -> prints total=, R=, S=, D=, T=, Z=, I=
proc_state_counts() {
  proc_list | awk -F'\t' '
    {
      total++
      st = $3
      if (st == "t") st = "T"
      counts[st]++
    }
    END {
      printf "total=%d\nR=%d\nS=%d\nD=%d\nT=%d\nZ=%d\nI=%d\n",
        total + 0, counts["R"] + 0, counts["S"] + 0, counts["D"] + 0,
        counts["T"] + 0, counts["Z"] + 0, counts["I"] + 0
    }
  '
}

# proc_zombies -> prints rows: pid<TAB>ppid<TAB>comm<TAB>parent_comm
proc_zombies() {
  proc_list | awk -F'\t' '
    {
      n++
      pids[n] = $1
      ppid[$1] = $2
      state[$1] = $3
      comm[$1] = $6
    }
    END {
      for (i = 1; i <= n; i++) {
        p = pids[i]
        if (state[p] == "Z") {
          par = ppid[p]
          if (par == "0") {
            pcomm = "no parent"
          } else if (par in comm) {
            pcomm = comm[par]
          } else {
            pcomm = "unknown"
          }
          printf "%s\t%s\t%s\t%s\n", p, par, comm[p], pcomm
        }
      }
    }
  '
}

# proc_orphans -> prints rows: pid<TAB>ppid<TAB>comm (tty_nr != 0 and parent is PID 1 or systemd)
proc_orphans() {
  proc_list | awk -F'\t' '
    {
      n++
      pids[n] = $1
      ppid[$1] = $2
      tty[$1] = $5 + 0
      comm[$1] = $6
    }
    END {
      for (i = 1; i <= n; i++) {
        p = pids[i]
        if (p == "1") continue
        par = ppid[p]
        if (tty[p] != 0 && (par == "1" || (par in comm && comm[par] == "systemd"))) {
          printf "%s\t%s\t%s\n", p, par, comm[p]
        }
      }
    }
  '
}

# proc_tree [PID] -> prints indented process tree
proc_tree() {
  local root_pid="${1:-}"
  proc_list | awk -F'\t' -v root="$root_pid" '
    function print_node(pid, depth,    i, pad, cnt, arr, child) {
      if (pid in seen) return
      seen[pid] = 1
      pad = ""
      for (i = 0; i < depth; i++) pad = pad "  "
      printf "%s%s %s [%s]\n", pad, pid, comm[pid], state[pid]
      if (!(pid in children)) return
      cnt = split(children[pid], arr, "\t")
      for (i = 1; i <= cnt; i++) {
        child = arr[i]
        if (child != "") print_node(child, depth + 1)
      }
    }
    {
      n++
      pids[n] = $1
      ppid[$1] = $2
      state[$1] = $3
      comm[$1] = $6
      exists[$1] = 1
      if ($2 != "0" && $2 != $1) {
        children[$2] = ($2 in children) ? (children[$2] "\t" $1) : $1
      }
    }
    END {
      if (root != "") {
        if (!(root in exists)) exit 1
        print_node(root, 0)
        exit 0
      }
      for (i = 1; i <= n; i++) {
        p = pids[i]
        if (ppid[p] == "0" || !(ppid[p] in exists)) {
          print_node(p, 0)
        }
      }
    }
  '
}

# proc_info PID -> prints pid=, ppid=, state=, comm=, uid=, rss_kb=, nice=, threads=
proc_info() {
  local target_pid="${1:-}"
  local proc_root="${SNITCHD_PROC:-${PROC:-/proc}}"
  local row pid ppid state uid tty_nr nice threads rss_kb comm

  [ -n "$target_pid" ] || return 1
  row=$(proc_read_entry "$proc_root/$target_pid") || return 1
  IFS=$'\t' read -r pid ppid state uid tty_nr nice threads rss_kb comm <<< "$row"

  printf 'pid=%s\nppid=%s\nstate=%s\ncomm=%s\nuid=%s\nrss_kb=%s\nnice=%s\nthreads=%s\n' \
    "$pid" "$ppid" "$state" "$comm" "$uid" "$rss_kb" "$nice" "$threads"
}
