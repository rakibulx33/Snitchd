#!/usr/bin/env bash
# snitchd test runner: runs each test_*.sh separately with bash, plus fixture tests.
set -uo pipefail

TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$TESTS_DIR/.." && pwd)"
cd "$TESTS_DIR" || exit 1

fail=0
ran=0

# safety net: a test that forgets its own stub must not reach the real crontab or systemd
crontab() { return 1; }
systemctl() { return 1; }
export -f crontab systemctl
for t in test_*.sh; do
  [ -e "$t" ] || continue
  ran=$((ran + 1))
  if bash "$t"; then
    echo "PASS $t"
  else
    echo "FAIL $t"
    fail=$((fail + 1))
  fi
done

# --- fixture and dashboard tests ---
dash_pass_n=0
dash_fail_n=0

assert_eq() {
  local name="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    dash_pass_n=$((dash_pass_n + 1))
  else
    dash_fail_n=$((dash_fail_n + 1))
    printf 'FAIL %s\n  expected: %s\n  actual:   %s\n' "$name" "$expected" "$actual"
  fi
}

assert_has() {
  local name="$1" haystack="$2" needle="$3"
  case "$haystack" in
    *"$needle"*) dash_pass_n=$((dash_pass_n + 1)) ;;
    *)
      dash_fail_n=$((dash_fail_n + 1))
      printf 'FAIL %s\n  expected substring: %s\n  actual:\n%s\n' "$name" "$needle" "$haystack"
      ;;
  esac
}

run_dash_tests() {
  # shellcheck source=../lib/common.sh
  . "$ROOT/lib/common.sh"
  # shellcheck source=../lib/mem.sh
  . "$ROOT/lib/mem.sh"
  # shellcheck source=../lib/proc.sh
  . "$ROOT/lib/proc.sh"
  # shellcheck source=../lib/cpu.sh
  . "$ROOT/lib/cpu.sh"

  # shellcheck source=../lib/dash_view.sh
  . "$ROOT/lib/dash_view.sh"

  # Fixture checks across all 6 scenario directories
  local fx="$TESTS_DIR/fixtures"
  SNITCHD_PROC="$fx/basic"
  assert_eq "fixture basic avail_pct" "60.0" "$(kv_get avail_pct "$(mem_summary)")"
  assert_eq "fixture basic load1" "0.84" "$(kv_get load1 "$(cpu_load)")"
  assert_eq "fixture basic proc total" "4" "$(kv_get total "$(proc_state_counts)")"

  SNITCHD_PROC="$fx/low_memory"
  assert_eq "fixture low_memory avail_pct" "5.0" "$(kv_get avail_pct "$(mem_summary)")"
  assert_eq "fixture low_memory swap_used_pct" "80.0" "$(kv_get swap_used_pct "$(mem_summary)")"

  SNITCHD_PROC="$fx/no_swap"
  assert_eq "fixture no_swap swap_total_kb" "0" "$(kv_get swap_total_kb "$(mem_summary)")"
  assert_eq "fixture no_swap swap_used_pct" "0.0" "$(kv_get swap_used_pct "$(mem_summary)")"

  SNITCHD_PROC="$fx/zombie"
  assert_eq "fixture zombie proc_zombies" $'4127\t4120\tzombie_maker\tzombie_maker' "$(proc_zombies)"

  SNITCHD_PROC="$fx/old_kernel"
  assert_eq "fixture old_kernel fallback avail_kb" "400000" "$(kv_get avail_kb "$(mem_summary)")"
  assert_eq "fixture old_kernel fallback avail_pct" "50.0" "$(kv_get avail_pct "$(mem_summary)")"

  SNITCHD_PROC="$fx/weird_names"
  local wlist
  wlist=$(proc_list)
  assert_has "fixture weird_names Web Content" "$wlist" $'501\t1\tS\t1000\t0\tWeb Content'
  assert_has "fixture weird_names foo) bar" "$wlist" $'502\t1\tR\t1000\t0\tfoo) bar'

  # Alert line checks
  local mem_ok mem_low zrow
  mem_ok=$(SNITCHD_PROC="$fx/basic" mem_summary)
  mem_low=$(SNITCHD_PROC="$fx/low_memory" mem_summary)
  zrow=$(SNITCHD_PROC="$fx/zombie" proc_zombies)
  assert_eq "dash_alert_line healthy" "none" "$(dash_alert_line "$mem_ok" "" "15.0" "")"
  assert_has "dash_alert_line zombie" "$(dash_alert_line "$mem_ok" "" "15.0" "$zrow")" "zombie pid 4127"
  assert_has "dash_alert_line low memory" "$(dash_alert_line "$mem_low" "" "15.0" "")" "low memory: 5.0%"
  assert_has "dash_alert_line high cpu" "$(dash_alert_line "$mem_ok" "" "95.0" "")" "high cpu: 95.0%"
  assert_has "dash_alert_line ram hog" "$(dash_alert_line "$mem_ok" $'99\t3145728\thog' "15.0" "")" "ram hog: pid 99 (hog)"
}

ran=$((ran + 1))
run_dash_tests
printf 'fixture tests: %d passed, %d failed\n' "$dash_pass_n" "$dash_fail_n"
if [ "$dash_fail_n" -eq 0 ]; then
  echo "PASS fixtures"
else
  echo "FAIL fixtures"
  fail=$((fail + 1))
fi

echo "ran $ran test suite(s), $fail failed"
exit "$fail"
