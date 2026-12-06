#!/usr/bin/env bash
# M2 process collector tests (uses fake /proc fixtures; safe on any OS).
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../lib/common.sh
. "$ROOT/lib/common.sh"
# shellcheck source=../lib/proc.sh
. "$ROOT/lib/proc.sh"

pass=0
fail=0

assert_eq() {
  local name="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf 'FAIL %s\n  expected: %s\n  actual:   %s\n' "$name" "$expected" "$actual"
  fi
}

make_fake_proc() {
  local base="$1" pid="$2" comm="$3" state="$4" ppid="$5" tty_nr="$6" nice="$7" threads="$8" uid="$9" rss="${10:-}"
  mkdir -p "$base/$pid"
  # fields: pid (comm) state ppid pgrp session tty_nr tpgid flags minflt cminflt majflt cmajflt utime stime cutime cstime priority nice num_threads ...
  printf '%s (%s) %s %s %s %s %s -1 0 0 0 0 0 10 5 0 0 20 %s %s 0 100 0 0\n' \
    "$pid" "$comm" "$state" "$ppid" "$pid" "$pid" "$tty_nr" "$nice" "$threads" > "$base/$pid/stat"
  {
    printf 'Name:\t%s\n' "$comm"
    printf 'State:\t%s\n' "$state"
    printf 'Pid:\t%s\n' "$pid"
    printf 'PPid:\t%s\n' "$ppid"
    printf 'Uid:\t%s\t%s\t%s\t%s\n' "$uid" "$uid" "$uid" "$uid"
    if [ -n "$rss" ]; then
      printf 'VmRSS:\t%s kB\n' "$rss"
    fi
  } > "$base/$pid/status"
}

TMP_TEST="$(mktemp -d)"
trap 'rm -rf "$TMP_TEST"' EXIT

# --- Fixture 1: mixed processes, weird names, zombie, orphans, vanished PID ---
P1="$TMP_TEST/proc1"
mkdir -p "$P1/net" "$P1/999" "$P1/123abc"
# 999 has no stat/status (simulates vanished process); net & 123abc are non-PID dirs

make_fake_proc "$P1" 1 "systemd" "S" 0 0 0 1 0 12000
make_fake_proc "$P1" 10 "kthreadd" "I" 0 0 -20 1 0 ""
make_fake_proc "$P1" 50 "systemd" "S" 1 0 0 1 1000 8500
make_fake_proc "$P1" 100 "bash" "S" 1 34816 0 1 1000 4200
make_fake_proc "$P1" 101 "Web Content" "R" 100 0 -5 4 1000 256000
make_fake_proc "$P1" 102 "foo) bar" "D" 100 34816 0 2 1000 1024
make_fake_proc "$P1" 103 "worker" "T" 50 34817 0 1 1000 512
make_fake_proc "$P1" 200 "zombie_maker" "S" 100 34816 0 1 1000 800
make_fake_proc "$P1" 201 "zombie_maker" "Z" 200 34816 0 1 1000 ""

SNITCHD_PROC="$P1"

out_list="$(proc_list)"
expected_list="$(printf '1\t0\tS\t0\t0\tsystemd\n10\t0\tI\t0\t0\tkthreadd\n50\t1\tS\t1000\t0\tsystemd\n100\t1\tS\t1000\t34816\tbash\n101\t100\tR\t1000\t0\tWeb Content\n102\t100\tD\t1000\t34816\tfoo) bar\n103\t50\tT\t1000\t34817\tworker\n200\t100\tS\t1000\t34816\tzombie_maker\n201\t200\tZ\t1000\t34816\tzombie_maker')"
assert_eq "proc_list parses weird names and skips vanished/non-pid" "$expected_list" "$out_list"

out_counts="$(proc_state_counts)"
expected_counts=$'total=9\nR=1\nS=4\nD=1\nT=1\nZ=1\nI=1'
assert_eq "proc_state_counts matches fixture states" "$expected_counts" "$out_counts"

out_zombies="$(proc_zombies)"
expected_zombies="$(printf '201\t200\tzombie_maker\tzombie_maker')"
assert_eq "proc_zombies finds Z process with parent comm" "$expected_zombies" "$out_zombies"

out_orphans="$(proc_orphans)"
expected_orphans="$(printf '100\t1\tbash\n103\t50\tworker')"
assert_eq "proc_orphans flags tty with ppid=1 or systemd, ignores non-tty" "$expected_orphans" "$out_orphans"

out_subtree="$(proc_tree 200)"
expected_subtree=$'200 zombie_maker [S]\n  201 zombie_maker [Z]'
assert_eq "proc_tree PID prints indented subtree" "$expected_subtree" "$out_subtree"

out_fulltree="$(proc_tree)"
expected_fulltree=$'1 systemd [S]\n  50 systemd [S]\n    103 worker [T]\n  100 bash [S]\n    101 Web Content [R]\n    102 foo) bar [D]\n    200 zombie_maker [S]\n      201 zombie_maker [Z]\n10 kthreadd [I]'
assert_eq "proc_tree full prints roots and children" "$expected_fulltree" "$out_fulltree"

out_info="$(proc_info 101)"
expected_info=$'pid=101\nppid=100\nstate=R\ncomm=Web Content\nuid=1000\nrss_kb=256000\nnice=-5\nthreads=4'
assert_eq "proc_info returns exact fields for weird-named process" "$expected_info" "$out_info"

out_zinfo="$(proc_info 201)"
expected_zinfo=$'pid=201\nppid=200\nstate=Z\ncomm=zombie_maker\nuid=1000\nrss_kb=0\nnice=0\nthreads=1'
assert_eq "proc_info handles zombie without VmRSS" "$expected_zinfo" "$out_zinfo"

if proc_info 99999 >/dev/null 2>&1; then
  fail=$((fail + 1))
  printf 'FAIL proc_info missing PID should return non-zero\n'
else
  pass=$((pass + 1))
fi

# --- Fixture 2: empty proc directory and no zombies ---
P2="$TMP_TEST/proc_empty"
mkdir -p "$P2"
SNITCHD_PROC="$P2"

assert_eq "proc_state_counts on empty proc" $'total=0\nR=0\nS=0\nD=0\nT=0\nZ=0\nI=0' "$(proc_state_counts)"
assert_eq "proc_zombies on empty proc" "" "$(proc_zombies)"
assert_eq "proc_orphans on empty proc" "" "$(proc_orphans)"

# --- Fixture 3: C demo programs compile cleanly on Linux ---
if command -v gcc >/dev/null 2>&1 && [ "$(uname -s)" = "Linux" ]; then
  if gcc -Wall -Wextra -Werror -o "$TMP_TEST/zombie_maker" "$ROOT/c/zombie_maker.c" && \
     gcc -Wall -Wextra -Werror -o "$TMP_TEST/orphan_maker" "$ROOT/c/orphan_maker.c"; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf 'FAIL zombie_maker.c / orphan_maker.c compile with -Wall -Wextra -Werror\n'
  fi
fi

printf 'proc tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
