#!/usr/bin/env bash
# snitchd M5 test runner: runs each test_*.sh separately with bash, plus M5 fixture & dashboard tests.
set -uo pipefail

TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$TESTS_DIR/.." && pwd)"
cd "$TESTS_DIR" || exit 1

fail=0
ran=0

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

# --- M5 fixture and dashboard tests ---
m5_pass=0
m5_fail=0

assert_eq() {
  local name="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    m5_pass=$((m5_pass + 1))
  else
    m5_fail=$((m5_fail + 1))
    printf 'FAIL %s\n  expected: %s\n  actual:   %s\n' "$name" "$expected" "$actual"
  fi
}

assert_has() {
  local name="$1" haystack="$2" needle="$3"
  case "$haystack" in
    *"$needle"*) m5_pass=$((m5_pass + 1)) ;;
    *)
      m5_fail=$((m5_fail + 1))
      printf 'FAIL %s\n  expected substring: %s\n  actual:\n%s\n' "$name" "$needle" "$haystack"
      ;;
  esac
}

run_m5_tests() {
  # shellcheck source=../lib/common.sh
  . "$ROOT/lib/common.sh"
  # shellcheck source=../lib/mem.sh
  . "$ROOT/lib/mem.sh"
  # shellcheck source=../lib/proc.sh
  . "$ROOT/lib/proc.sh"
  # shellcheck source=../lib/cpu.sh
  . "$ROOT/lib/cpu.sh"

  local source_out
  # shellcheck source=../lib/dash.sh
  source_out=$(. "$ROOT/lib/dash.sh")
  assert_eq "sourcing lib/dash.sh prints nothing" "" "$source_out"

  # shellcheck source=../lib/dash.sh
  . "$ROOT/lib/dash.sh"
  assert_eq "dash_main is defined" "0" "$(declare -F dash_main >/dev/null; echo $?)"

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

  # Dashboard helper unit tests
  assert_eq "dash_color_level green" "green" "$(dash_color_level 59.9)"
  assert_eq "dash_color_level yellow" "yellow" "$(dash_color_level 60)"
  assert_eq "dash_color_level yellow high" "yellow" "$(dash_color_level 84.9)"
  assert_eq "dash_color_level red" "red" "$(dash_color_level 85)"

  assert_eq "dash_bar 0%" "░░░░░░░░░░" "$(dash_bar 0 10)"
  assert_eq "dash_bar 50%" "█████░░░░░" "$(dash_bar 50 10)"
  assert_eq "dash_bar 100%" "██████████" "$(dash_bar 100 10)"
  assert_eq "dash_fmt_gib" "1.0" "$(dash_fmt_gib 1048576)"
  assert_eq "dash_fmt_short_mem GiB" "0.5G" "$(dash_fmt_short_mem 512000)"
  assert_eq "dash_fmt_short_mem MiB" "8M" "$(dash_fmt_short_mem 8192)"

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

  # Render frame on basic and narrow width
  local tmp_d frame80 frame40
  tmp_d=$(mktemp -d)
  SNITCHD_PROC="$fx/basic" dash_collect "$tmp_d" 0.01
  frame80=$(SNITCHD_DASH_COLOR=0 dash_render "$tmp_d" 80)
  assert_has "dash_render shows MEMORY" "$frame80" "MEMORY"
  assert_has "dash_render shows CPU" "$frame80" "CPU"
  assert_has "dash_render shows PROCS" "$frame80" "PROCS"
  assert_has "dash_render shows TOP RAM" "$frame80" "TOP RAM"
  assert_has "dash_render shows TOP CPU" "$frame80" "TOP CPU"
  assert_has "dash_render shows ALERT none" "$frame80" "ALERT   none"

  frame40=$(SNITCHD_DASH_COLOR=0 dash_render "$tmp_d" 40)
  assert_has "dash_render narrow compacts memory" "$frame40" "0.4/1.0G sw"
  rm -rf "$tmp_d"

  # End-to-end snitchd dashboard quit on 'q'
  local dash_out dash_rc
  dash_out=$(printf 'q' | SNITCHD_PROC="$fx/basic" SNITCHD_DASH_COLOR=0 SNITCHD_DASH_SECS=0.01 SNITCHD_DASH_WAIT=0.2 bash "$ROOT/bin/snitchd" dashboard 2>&1)
  dash_rc=$?
  assert_eq "snitchd dashboard exits 0 on q" "0" "$dash_rc"
  assert_has "snitchd dashboard prints header" "$dash_out" "q to quit"
}

ran=$((ran + 1))
run_m5_tests
printf 'dash & fixture tests: %d passed, %d failed\n' "$m5_pass" "$m5_fail"
if [ "$m5_fail" -eq 0 ]; then
  echo "PASS dash_and_fixtures"
else
  echo "FAIL dash_and_fixtures"
  fail=$((fail + 1))
fi

echo "ran $ran test suite(s), $fail failed"
exit "$fail"
