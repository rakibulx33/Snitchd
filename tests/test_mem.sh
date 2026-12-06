#!/usr/bin/env bash
# M1 memory collector tests (uses fake /proc fixtures).
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../lib/common.sh
. "$ROOT/lib/common.sh"
# shellcheck source=../lib/mem.sh
. "$ROOT/lib/mem.sh"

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

TMP_TEST="$(mktemp -d)"
trap 'rm -rf "$TMP_TEST"' EXIT

# --- Fixture 1: known numbers for RAM and swap ---
mkdir -p "$TMP_TEST/basic"
cat > "$TMP_TEST/basic/meminfo" <<'EOF'
MemTotal:       1000000 kB
MemFree:         200000 kB
MemAvailable:    600000 kB
Buffers:          50000 kB
Cached:          350000 kB
SwapTotal:       500000 kB
SwapFree:        400000 kB
EOF

SNITCHD_PROC="$TMP_TEST/basic"
out_basic="$(mem_summary)"
expected_basic=$'total_kb=1000000\nused_kb=400000\navail_kb=600000\navail_pct=60.0\nswap_total_kb=500000\nswap_used_kb=100000\nswap_used_pct=20.0'
assert_eq "mem_summary known numbers" "$expected_basic" "$out_basic"

# --- Fixture 2: old kernel without MemAvailable (uses MemFree + Buffers + Cached) ---
mkdir -p "$TMP_TEST/old_kernel"
cat > "$TMP_TEST/old_kernel/meminfo" <<'EOF'
MemTotal:        800000 kB
MemFree:         100000 kB
Buffers:         100000 kB
Cached:          200000 kB
SwapTotal:       200000 kB
SwapFree:        150000 kB
EOF

SNITCHD_PROC="$TMP_TEST/old_kernel"
out_old="$(mem_summary)"
expected_old=$'total_kb=800000\nused_kb=400000\navail_kb=400000\navail_pct=50.0\nswap_total_kb=200000\nswap_used_kb=50000\nswap_used_pct=25.0'
assert_eq "mem_summary fallback without MemAvailable" "$expected_old" "$out_old"

# --- Fixture 3: SwapTotal 0 (no division-by-zero) ---
mkdir -p "$TMP_TEST/no_swap"
cat > "$TMP_TEST/no_swap/meminfo" <<'EOF'
MemTotal:       1000000 kB
MemFree:         100000 kB
MemAvailable:    250000 kB
Buffers:          50000 kB
Cached:          100000 kB
SwapTotal:            0 kB
SwapFree:             0 kB
EOF

SNITCHD_PROC="$TMP_TEST/no_swap"
out_noswap="$(mem_summary)"
expected_noswap=$'total_kb=1000000\nused_kb=750000\navail_kb=250000\navail_pct=25.0\nswap_total_kb=0\nswap_used_kb=0\nswap_used_pct=0.0'
assert_eq "mem_summary with SwapTotal 0" "$expected_noswap" "$out_noswap"

# --- Fixture 4: MemAvailable explicitly 0 (does not fall back) ---
mkdir -p "$TMP_TEST/zero_avail"
cat > "$TMP_TEST/zero_avail/meminfo" <<'EOF'
MemTotal:        500000 kB
MemFree:          10000 kB
MemAvailable:         0 kB
Buffers:          10000 kB
Cached:           20000 kB
SwapTotal:            0 kB
SwapFree:             0 kB
EOF

SNITCHD_PROC="$TMP_TEST/zero_avail"
out_zero_avail="$(mem_summary)"
expected_zero_avail=$'total_kb=500000\nused_kb=500000\navail_kb=0\navail_pct=0.0\nswap_total_kb=0\nswap_used_kb=0\nswap_used_pct=0.0'
assert_eq "mem_summary explicit MemAvailable 0" "$expected_zero_avail" "$out_zero_avail"

# --- Fixture 5: mem_top ordering, kernel thread skipped, spaces in Name, vanished PID ---
mkdir -p "$TMP_TEST/procs/10" "$TMP_TEST/procs/20" "$TMP_TEST/procs/30" "$TMP_TEST/procs/40" "$TMP_TEST/procs/50"

# Kernel thread: no VmRSS line
cat > "$TMP_TEST/procs/10/status" <<'EOF'
Name:	kworker/0:1
State:	I (idle)
Pid:	10
EOF

# Normal processes (including space in Name)
cat > "$TMP_TEST/procs/20/status" <<'EOF'
Name:	bash
Pid:	20
VmRSS:	    4096 kB
EOF

cat > "$TMP_TEST/procs/30/status" <<'EOF'
Name:	Web Content
Pid:	30
VmRSS:	  512000 kB
EOF

cat > "$TMP_TEST/procs/40/status" <<'EOF'
Name:	python3
Pid:	40
VmRSS:	  128000 kB
EOF

# PID 50 has no status file (simulates process exiting mid-loop)

SNITCHD_PROC="$TMP_TEST/procs"
out_top2="$(mem_top 2)"
expected_top2="$(printf '30\t512000\tWeb Content\n40\t128000\tpython3')"
assert_eq "mem_top 2 ordering and kernel thread skipped" "$expected_top2" "$out_top2"

out_top_all="$(mem_top 10)"
expected_top_all="$(printf '30\t512000\tWeb Content\n40\t128000\tpython3\n20\t4096\tbash')"
assert_eq "mem_top skips kernel thread and missing status" "$expected_top_all" "$out_top_all"

out_top0="$(mem_top 0)"
assert_eq "mem_top 0 returns empty" "" "$out_top0"

printf 'mem tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
