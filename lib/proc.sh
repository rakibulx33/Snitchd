#!/usr/bin/env bash
# snitchd process collector. Sourced by bin/snitchd and tests; do not run directly.
set -uo pipefail

PROC="${SNITCHD_PROC:-${PROC:-/proc}}"

# proc_scan [DIR...] -> one row per process (default: every process), read by a single awk:
# pid ppid state uid tty_nr nice threads rss_kb ticks start comm   (tab separated, no empty field)
# A process that vanishes while we read it is skipped quietly.
# shellcheck disable=SC2120  # most callers want every process and pass nothing
proc_scan() {
  local proc_root="${SNITCHD_PROC:-${PROC:-/proc}}"
  [ "$#" -gt 0 ] || set -- "$proc_root"/[0-9]*
  # C locale: process names are raw bytes. A process picks its own name, so control characters
  # (also the two-byte UTF-8 ones, C1) become spaces.
  printf '%s\n' "$@" | LC_ALL=C awk '
    {
      dir = $0; pid = dir; sub(/.*\//, "", pid)
      if (pid !~ /^[0-9]+$/) next
      file = dir "/stat"; stat = ""; n = 0
      while ((r = (getline line < file)) > 0) stat = stat (n++ ? " " : "") line
      close(file)
      if (r < 0 || !match(stat, /.*\)/)) next
      last = RLENGTH; first = index(stat, "(")
      if (!first) next
      comm = substr(stat, first + 1, last - first - 1)
      nf = split(substr(stat, last + 2), s, " ")
      if (nf < 18) next
      file = dir "/status"; uid = "-"; rss = 0
      while ((r = (getline line < file)) > 0) {
        if (line ~ /^Uid:/) { split(line, a, " "); uid = a[2] }
        else if (line ~ /^VmRSS:/) { split(line, a, " "); rss = a[2] }
      }
      close(file)
      if (r < 0) next
      gsub(/[\001-\037\177]/, " ", comm); gsub(/\302[\200-\237]/, " ", comm)
      printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%d\t%s\t%s\n", pid, s[2], s[1], uid, s[5], s[17], s[18], rss, s[12] + s[13], (nf >= 20 ? s[20] : 0), comm
    }
  '
}

# proc_list -> prints one row per process: pid<TAB>ppid<TAB>state<TAB>uid<TAB>tty_nr<TAB>comm
proc_list() {
  proc_scan | awk -F'\t' -v OFS='\t' '{ print $1, $2, $3, $4, $5, $11 }' | sort -t$'\t' -k1,1n
}

# proc_start_time PID: when the process started. A reused PID has another start time.
proc_start_time() {
  local row start
  row=$(proc_scan "${SNITCHD_PROC:-${PROC:-/proc}}/$1")
  [ -n "$row" ] || return 1
  IFS=$'\t' read -r _ _ _ _ _ _ _ _ _ start _ <<< "$row"
  printf '%s' "$start"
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
  local row pid ppid state uid nice threads rss_kb comm

  [ -n "$target_pid" ] || return 1
  row=$(proc_scan "$proc_root/$target_pid")
  [ -n "$row" ] || return 1
  IFS=$'\t' read -r pid ppid state uid _ nice threads rss_kb _ _ comm <<< "$row"

  printf 'pid=%s\nppid=%s\nstate=%s\ncomm=%s\nuid=%s\nrss_kb=%s\nnice=%s\nthreads=%s\n' \
    "$pid" "$ppid" "$state" "$comm" "$uid" "$rss_kb" "$nice" "$threads"
}
