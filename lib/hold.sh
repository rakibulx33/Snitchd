#!/usr/bin/env bash
# snitchd pause and resume (SIGSTOP / SIGCONT). Sourced by bin/snitchd; do not run directly.
# $STATE_DIR/held has one line per paused process: pid start_time name
set -uo pipefail

# hold_check PID: like kill_check, and also refuses what would freeze your own session
hold_check() {
  local comm up
  comm=$(kill_check "$1") || exit 1
  case "$comm" in
    systemd*|sshd*|tmux*|screen*|bash|zsh|fish|sh|dash|gnome-shell|Xorg|Xwayland|kwin*|sway|dbus*)
      die "not pausing $1 ($comm): it could freeze your session or lock you out" ;;
  esac
  up=$$
  while [ "$up" -gt 1 ]; do
    [ "$up" != "$1" ] || die "not pausing $1 ($comm): snitchd runs inside it, it would lock you out"
    up=$(kv_get ppid "$(proc_info "$up" 2>/dev/null)")
    up=${up:-0}
  done
  printf '%s' "$comm"
}

# hold_is PID: on the list (cheap, used for every row the dashboard draws)
hold_is() {
  local p
  [ -s "$STATE_DIR/held" ] || return 1
  while read -r p _; do [ "$p" != "$1" ] || return 0; done < "$STATE_DIR/held"
  return 1
}

# hold_edit PID [LINE]: drop PID from the list, then add LINE
hold_edit() {
  state_init
  (
    flock -w 5 5 2>/dev/null
    { grep -v "^$1 " "$STATE_DIR/held" 2>/dev/null; [ -z "${2:-}" ] || printf '%s\n' "$2"; } > "$STATE_DIR/held.new"
    mv "$STATE_DIR/held.new" "$STATE_DIR/held"
  ) 5> "$STATE_DIR/held.lock"
}

# hold_wake PID: after a kill signal, a paused process must run again or it never receives it
hold_wake() {
  hold_is "$1" || return 0
  kill -CONT "$1" 2>/dev/null
  hold_edit "$1"
}

# hold_prune: forget processes that are gone (or whose PID now belongs to another one)
hold_prune() {
  local p start rest
  [ -s "$STATE_DIR/held" ] || return 0
  while read -r p start rest; do
    [ "$(proc_start_time "$p")" = "$start" ] || hold_edit "$p"
  done <<< "$(<"$STATE_DIR/held")"
}

# held_text: "pid (name), ..." for everything paused; names may contain spaces
held_text() {
  awk '{ p = $1; $1 = $2 = ""; sub(/^ +/, ""); printf "%s%s (%s)", (NR > 1 ? ", " : ""), p, $0 }' "$STATE_DIR/held"
}

cmd_pause() {
  local pid="${1:-}" comm start
  comm=$(hold_check "$pid") || exit 1
  start=$(proc_start_time "$pid")
  kill -STOP "$pid" 2>/dev/null || die "could not pause pid $pid"
  hold_edit "$pid" "$pid $start $(csv_clean "$comm")"
  kill_log "$pid" "$comm" "paused"
  echo "paused $pid ($comm). Undo: snitchd resume $pid"
}

cmd_resume() {
  local want="${1:-}" pid start comm found=0 failed=0
  [[ "$want" =~ ^([0-9]+|all)$ ]] || die "usage: snitchd resume PID|all"
  hold_is "$want" || [ "$want" = all ] || die "pid $want was not paused by snitchd (see: snitchd held)"
  while read -r pid start comm; do
    [ -n "$pid" ] || continue
    [ "$want" = all ] || [ "$want" = "$pid" ] || continue
    found=1
    if [ "$(proc_start_time "$pid")" = "$start" ] && kill -CONT "$pid" 2>/dev/null; then
      echo "resumed $pid ($comm)"; kill_log "$pid" "$comm" "resumed"
    else
      echo "pid $pid ($comm) is gone or changed"; failed=1
    fi
    hold_edit "$pid"
  done <<< "$(cat "$STATE_DIR/held" 2>/dev/null)"
  [ "$found" = 1 ] || echo "nothing is paused"
  return "$failed"
}

cmd_held() {
  local pid start comm
  hold_prune
  [ -s "$STATE_DIR/held" ] || { echo "nothing is paused"; return 0; }
  printf '%-8s %s\n' PID COMMAND
  while read -r pid start comm; do printf '%-8s %s\n' "$pid" "$comm"; done < "$STATE_DIR/held"
}
