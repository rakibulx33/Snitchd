#!/usr/bin/env bash
# snitchd test runner: runs each test_*.sh separately with bash, plus fixture & dashboard tests.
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

  # Render frame on basic (112, 80) and narrow (40) widths + tabs 2..6
  local tmp_d frame112 frame80 frame40 tab2 tab6
  tmp_d=$(mktemp -d)
  SNITCHD_PROC="$fx/basic" dash_collect "$tmp_d" 0.01
  frame112=$(SNITCHD_DASH_COLOR=0 SNITCHD_DASH_KERNEL=6.8.0-test dash_render "$tmp_d" 112 1)
  assert_has "dash_render 112 shows banner" "$frame112" "Automated Process Watchdog"
  assert_has "dash_render 112 shows System Overview" "$frame112" "System Overview"
  assert_has "dash_render 112 shows Resource Usage" "$frame112" "Resource Usage"
  assert_has "dash_render 112 shows Watchdog Status" "$frame112" "Watchdog Status"
  assert_has "dash_render 112 shows Top Processes" "$frame112" "Top Processes (by Memory)"
  assert_has "dash_render 112 shows healthy bar" "$frame112" "System Healthy"

  frame80=$(SNITCHD_DASH_COLOR=0 SNITCHD_DASH_KERNEL=6.8.0-test dash_render "$tmp_d" 80 1)
  assert_has "dash_render 80 shows RAM line" "$frame80" "RAM  [████░░░░░░] 40% (0.4/1.0 GB)"
  assert_has "dash_render 80 shows Swap line" "$frame80" "Swap [██░░░░░░░░] 20% (0.1/0.5 GB)"
  assert_has "dash_render 80 shows compact tab bar" "$frame80" "[1]Dash [2]Procs"
  assert_has "dash_render 80 shows uptime" "$frame80" "3 hours, 0 mins"

  frame40=$(SNITCHD_DASH_COLOR=0 SNITCHD_DASH_KERNEL=6.8.0-test dash_render "$tmp_d" 40 1)
  assert_has "dash_render 40 shows Resource Usage" "$frame40" "Resource Usage"
  assert_has "dash_render 40 keeps 40-char status bar" "$frame40" "SWAP: 20% │"

  tab2=$(SNITCHD_DASH_COLOR=0 dash_render "$tmp_d" 80 2)
  assert_has "dash_render tab 2 shows Processes & Problems" "$tab2" "Processes & Problems"
  tab6=$(SNITCHD_DASH_COLOR=0 dash_render "$tmp_d" 80 6)
  assert_has "dash_render tab 6 shows Watchdog Settings" "$tab6" "Watchdog Settings"
  rm -rf "$tmp_d"

  # End-to-end snitchd dashboard --terminal quit on 'q'
  local dash_out dash_rc
  dash_out=$(printf 'q' | SNITCHD_PROC="$fx/basic" SNITCHD_DASH_COLOR=0 SNITCHD_DASH_SECS=0.01 SNITCHD_DASH_WAIT=0.2 bash "$ROOT/bin/snitchd" dashboard --terminal 2>&1)
  dash_rc=$?
  assert_eq "snitchd dashboard --terminal exits 0 on q" "0" "$dash_rc"
  assert_has "snitchd dashboard --terminal prints tab bar" "$dash_out" "[q]Quit"
}

ran=$((ran + 1))
run_dash_tests
printf 'dash & fixture tests: %d passed, %d failed\n' "$dash_pass_n" "$dash_fail_n"
if [ "$dash_fail_n" -eq 0 ]; then
  echo "PASS dash_and_fixtures"
else
  echo "FAIL dash_and_fixtures"
  fail=$((fail + 1))
fi

echo "ran $ran test suite(s), $fail failed"
exit "$fail"
