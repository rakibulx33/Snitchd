#!/usr/bin/env bash
# snitchd shared helpers (M4). Sourced by bin/snitchd and every lib/*.sh. Do not run directly.
set -uo pipefail

# Contract 5.1: every module reads kernel files through $PROC, never a hard-coded /proc.
PROC="${SNITCHD_PROC:-/proc}"
STATE_DIR="${SNITCHD_STATE:-$HOME/.local/state/snitchd}"
CONFIG_FILE="${SNITCHD_CONFIG:-$HOME/.config/snitchd/snitchd.conf}"

die() { echo "snitchd: $*" >&2; exit 1; }

# Timestamps use the ISO format from contract 5.4 so CSV files sort and plot correctly.
now_iso() { date '+%Y-%m-%dT%H:%M:%S'; }
today() { date '+%Y-%m-%d'; }
host_name() { uname -n 2>/dev/null || echo unknown; }

# ---------------------------------------------------------------- configuration (contract 5.3)

# Default values. A config file only needs the lines the user wants to change.
config_defaults() {
  # shellcheck disable=SC2034  # these variables are used by the other lib files
  {
    SAMPLE_INTERVAL_MIN=5
    MEM_AVAIL_MIN_PCT=10
    SWAP_USED_MAX_PCT=50
    CPU_MAX_PCT=90
    PROC_RSS_MAX_MB=2048
    ALERT_COOLDOWN_MIN=60
    DAILY_REPORT_HOUR=21
    TELEGRAM_ENABLED=1
    TELEGRAM_BOT_TOKEN=""
    TELEGRAM_CHAT_ID=""
    EMAIL_ENABLED=0
    EMAIL_TO=""
  }
}

# Stop early with a clear message if a number in the config is not a number.
config_validate() {
  local k v
  for k in SAMPLE_INTERVAL_MIN PROC_RSS_MAX_MB ALERT_COOLDOWN_MIN DAILY_REPORT_HOUR; do
    v="${!k}"
    [[ "$v" =~ ^[0-9]+$ ]] || die "config: $k must be a whole number (got '$v')"
    # bash reads 0900 as an octal number and fails, so store it as decimal (900)
    printf -v "$k" '%d' "$((10#$v))"
  done
  for k in MEM_AVAIL_MIN_PCT SWAP_USED_MAX_PCT CPU_MAX_PCT; do
    v="${!k}"
    [[ "$v" =~ ^[0-9]+(\.[0-9]+)?$ ]] || die "config: $k must be a number (got '$v')"
  done
  { [ "$SAMPLE_INTERVAL_MIN" -ge 1 ] && [ "$SAMPLE_INTERVAL_MIN" -le 59 ]; } \
    || die "config: SAMPLE_INTERVAL_MIN must be between 1 and 59"
  [ "$DAILY_REPORT_HOUR" -le 23 ] || die "config: DAILY_REPORT_HOUR must be between 0 and 23"
}

# Load defaults, then the config file if it exists.
# The file holds the Telegram token and the email address, so snitchd refuses to start
# when other users can read it (find -perm /077 prints the file if group or others have any permission).
load_config() {
  config_defaults
  [ -e "$CONFIG_FILE" ] || return 0
  if [ -n "$(find "$CONFIG_FILE" -maxdepth 0 -perm /077 2>/dev/null)" ]; then
    die "config file $CONFIG_FILE can be read by other users. Fix it with: chmod 600 $CONFIG_FILE"
  fi
  # shellcheck source=/dev/null
  . "$CONFIG_FILE" || die "cannot read config file $CONFIG_FILE"
  config_validate
}

# ---------------------------------------------------------------- state folder and CSV logs (contract 5.4)

state_init() {
  mkdir -p "$STATE_DIR/cooldown" 2>/dev/null || die "cannot create state folder $STATE_DIR"
  chmod 700 "$STATE_DIR" 2>/dev/null || true
}

# A comma or a newline inside a value would break a CSV row, so replace them with a space.
csv_clean() {
  local s="$1"
  s=${s//,/ }
  s=${s//$'\n'/ }
  s=${s//$'\r'/ }
  printf '%s' "$s"
}

# The first line of each CSV file (the column names from contract 5.4).
log_header() {
  case "$(basename "$1")" in
    memory.csv) echo "timestamp,total_kb,used_kb,avail_kb,avail_pct,swap_used_kb,swap_used_pct,top_pid,top_comm,top_rss_kb" ;;
    cpu.csv)    echo "timestamp,cpu_pct,load1,load5,load15,ctxt_per_sec,top_pid,top_comm,top_cpu_pct" ;;
    procs.csv)  echo "timestamp,total,running,sleeping,disk_wait,stopped,zombie" ;;
    events.csv) echo "timestamp,rule,severity,pid,comm,detail,notified" ;;
    *) return 1 ;;
  esac
}

# log_row FILE "csv,row": append a row, writing the header first when the file is new.
# FILE is a name inside the state folder (memory.csv) or an absolute path.
# The sampler holds the flock while it writes, so two runs never write at the same time.
log_row() {
  local file="$1" row="$2" path header
  case "$file" in
    /*) path="$file" ;;
    *)  path="$STATE_DIR/$file" ;;
  esac
  mkdir -p "$(dirname "$path")" 2>/dev/null
  if [ ! -s "$path" ]; then
    header=$(log_header "$path") && printf '%s\n' "$header" >> "$path"
  fi
  printf '%s\n' "$row" >> "$path"
}

# ---------------------------------------------------------------- small helpers

# kv_get KEY "text": the collectors print key=value lines; this picks one value.
kv_get() {
  printf '%s\n' "$2" | awk -v k="$1" 'index($0, k "=") == 1 { print substr($0, length(k) + 2); exit }'
}

# num_lt A B / num_gt A B: compare numbers that may have decimals (bash only does integers).
num_lt() { awk -v a="$1" -v b="$2" 'BEGIN { exit !(a + 0 < b + 0) }'; }
num_gt() { awk -v a="$1" -v b="$2" 'BEGIN { exit !(a + 0 > b + 0) }'; }
