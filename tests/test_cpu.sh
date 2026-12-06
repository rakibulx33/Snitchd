#!/usr/bin/env bash
# M3 CPU collector tests (uses fake /proc fixtures, no sleep required).
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../lib/common.sh
. "$ROOT/lib/common.sh"
# shellcheck source=../lib/cpu.sh
. "$ROOT/lib/cpu.sh"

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

# --- Fixture 1: /proc/stat snapshots ---
cat > "$TMP_TEST/stat1" <<'EOF'
cpu  1000 0 500 8500 0 0 0 0 0 0
cpu0 500 0 250 4250 0 0 0 0 0 0
cpu1 500 0 250 4250 0 0 0 0 0 0
ctxt 10000
EOF

cat > "$TMP_TEST/stat2" <<'EOF'
cpu  1200 50 550 9200 0 0 0 0 0 0
cpu0 600 25 275 4600 0 0 0 0 0 0
cpu1 600 25 275 4600 0 0 0 0 0 0
ctxt 10500
EOF

out_usage="$(cpu_usage 2 "$TMP_TEST/stat1" "$TMP_TEST/stat2")"
assert_eq "cpu_usage known delta" $'cpu_pct=30.0\nncpu=2' "$out_usage"

# --- Fixture 2: guest / guest_nice ignored ---
cat > "$TMP_TEST/stat_g1" <<'EOF'
cpu  1000 0 0 1000 0 0 0 0 100 0
cpu0 1000 0 0 1000 0 0 0 0 100 0
EOF

cat > "$TMP_TEST/stat_g2" <<'EOF'
cpu  1100 0 0 1100 0 0 0 0 200 50
cpu0 1100 0 0 1100 0 0 0 0 200 50
EOF

out_guest="$(cpu_usage 1 "$TMP_TEST/stat_g1" "$TMP_TEST/stat_g2")"
assert_eq "cpu_usage ignores guest fields" $'cpu_pct=50.0\nncpu=1' "$out_guest"

# --- Fixture 3: zero delta (no division by zero) ---
out_zero="$(cpu_usage 1 "$TMP_TEST/stat1" "$TMP_TEST/stat1")"
assert_eq "cpu_usage zero delta" $'cpu_pct=0.0\nncpu=2' "$out_zero"

# --- Fixture 4: cpu_load ---
mkdir -p "$TMP_TEST/proc_load"
printf '0.84 0.71 0.66 2/1203 98123\n' > "$TMP_TEST/proc_load/loadavg"
SNITCHD_PROC="$TMP_TEST/proc_load"
out_load="$(cpu_load)"
assert_eq "cpu_load fields" $'load1=0.84\nload5=0.71\nload15=0.66\nrunning=2\ntotal_threads=1203' "$out_load"

# --- Fixture 5: cpu_ctxt ---
out_ctxt="$(cpu_ctxt 2 "$TMP_TEST/stat1" "$TMP_TEST/stat2")"
assert_eq "cpu_ctxt rate" "ctxt_per_sec=250.0" "$out_ctxt"

# --- Fixture 6: cpu_top with spaces, ')', multi-core >100%, vanished & new PIDs ---
mkdir -p "$TMP_TEST/p1/101" "$TMP_TEST/p1/102" "$TMP_TEST/p1/103" "$TMP_TEST/p1/104"
mkdir -p "$TMP_TEST/p2/101" "$TMP_TEST/p2/102" "$TMP_TEST/p2/103" "$TMP_TEST/p2/105"

printf '101 (cpu_burner) R 1 101 101 0 -1 0 0 0 0 0 60 40 0 0 20 0 1 0 100 0 0\n' > "$TMP_TEST/p1/101/stat"
printf '101 (cpu_burner) R 1 101 101 0 -1 0 0 0 0 0 200 100 0 0 20 0 1 0 100 0 0\n' > "$TMP_TEST/p2/101/stat"

printf '102 (Web Content) S 1 102 102 0 -1 0 0 0 0 0 30 20 0 0 20 0 1 0 100 0 0\n' > "$TMP_TEST/p1/102/stat"
printf '102 (Web Content) S 1 102 102 0 -1 0 0 0 0 0 70 40 0 0 20 0 1 0 100 0 0\n' > "$TMP_TEST/p2/102/stat"

printf '103 (foo) bar) R 1 103 103 0 -1 0 0 0 0 0 5 5 0 0 20 0 4 0 100 0 0\n' > "$TMP_TEST/p1/103/stat"
printf '103 (foo) bar) R 1 103 103 0 -1 0 0 0 0 0 200 60 0 0 20 0 4 0 100 0 0\n' > "$TMP_TEST/p2/103/stat"

printf '104 (vanished) S 1 104 104 0 -1 0 0 0 0 0 10 10 0 0 20 0 1 0 100 0 0\n' > "$TMP_TEST/p1/104/stat"
printf '105 (newcomer) R 1 105 105 0 -1 0 0 0 0 0 50 50 0 0 20 0 1 0 100 0 0\n' > "$TMP_TEST/p2/105/stat"

out_top="$(SNITCHD_CLK_TCK=100 cpu_top 2 2 "$TMP_TEST/p1" "$TMP_TEST/p2")"
expected_top="$(printf '103\t125.0\tfoo) bar\n101\t100.0\tcpu_burner')"
assert_eq "cpu_top top 2 ordering and weird names" "$expected_top" "$out_top"

out_top_all="$(SNITCHD_CLK_TCK=100 cpu_top 10 2 "$TMP_TEST/p1" "$TMP_TEST/p2")"
expected_top_all="$(printf '103\t125.0\tfoo) bar\n101\t100.0\tcpu_burner\n102\t30.0\tWeb Content')"
assert_eq "cpu_top skips vanished and newcomer PIDs" "$expected_top_all" "$out_top_all"

# --- Fixture 7: standard contract signatures via SNITCHD_PROC (short 0.1s sleep) ---
cp "$TMP_TEST/stat1" "$TMP_TEST/p1/stat"
SNITCHD_PROC="$TMP_TEST/p1"
out_live_usage="$(cpu_usage 0.1)"
assert_eq "cpu_usage via SNITCHD_PROC" $'cpu_pct=0.0\nncpu=2' "$out_live_usage"

out_live_ctxt="$(cpu_ctxt 0.1)"
assert_eq "cpu_ctxt via SNITCHD_PROC" "ctxt_per_sec=0.0" "$out_live_ctxt"

out_live_top="$(SNITCHD_CLK_TCK=100 cpu_top 2 0.1)"
assert_eq "cpu_top via SNITCHD_PROC runs cleanly" "0.0" "$(printf '%s\n' "$out_live_top" | head -n 1 | awk -F'\t' '{print $2}')"

# --- Fixture 8: cpu_burner.c compiles cleanly ---
if command -v gcc >/dev/null 2>&1; then
  if gcc -Wall -Wextra -Werror -o "$TMP_TEST/cpu_burner" "$ROOT/c/cpu_burner.c"; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf 'FAIL cpu_burner.c compile with -Wall -Wextra -Werror\n'
  fi
fi

printf 'cpu tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
