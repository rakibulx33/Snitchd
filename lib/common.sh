#!/usr/bin/env bash
# snitchd shared helpers. Sourced by bin/snitchd and every lib/*.sh. Do not run directly.
set -uo pipefail

# Every module reads kernel files through $PROC, never a hard-coded /proc.
# shellcheck disable=SC2034  # used by the collector files
PROC="${SNITCHD_PROC:-/proc}"
STATE_DIR="${SNITCHD_STATE:-$HOME/.local/state/snitchd}"
CONFIG_FILE="${SNITCHD_CONFIG:-$HOME/.config/snitchd/snitchd.conf}"

die() { echo "snitchd: $*" >&2; exit 1; }

# Timestamps use the ISO format so CSV files sort and plot correctly.
now_iso() { date '+%Y-%m-%dT%H:%M:%S'; }
today() { date '+%Y-%m-%d'; }
host_name() { uname -n 2>/dev/null || echo unknown; }

# ---------------------------------------------------------------- configuration

# Default values. A config file only needs the lines the user wants to change.
config_defaults() {
  # shellcheck disable=SC2034  # these variables are used by the other lib files
  {
    SAMPLE_INTERVAL_MIN=5
    MEM_AVAIL_MIN_PCT=10
    SWAP_USED_MAX_PCT=50
    CPU_MAX_PCT=90
    PROC_RSS_MAX_MB=2048
    DISK_USED_MAX_PCT=90
    LEFTOVER_CPU_PCT=5
    LEFTOVER_RSS_MB=200
    ALERT_COOLDOWN_MIN=60
    DAILY_REPORT_HOUR=21
    TELEGRAM_ENABLED=1
    TELEGRAM_BOT_TOKEN=""
    TELEGRAM_CHAT_ID=""
    EMAIL_ENABLED=0
    EMAIL_TO=""
    HEARTBEAT_URL=""
    DASH_THEME=snitchd
  }
}

# Stop early with a clear message if a number in the config is not a number.
config_validate() {
  local k v
  for k in SAMPLE_INTERVAL_MIN PROC_RSS_MAX_MB LEFTOVER_CPU_PCT LEFTOVER_RSS_MB ALERT_COOLDOWN_MIN DAILY_REPORT_HOUR; do
    v="${!k}"
    [[ "$v" =~ ^[0-9]+$ ]] || die "config: $k must be a whole number (got '$v')"
    # bash reads 0900 as an octal number and fails, so store it as decimal (900)
    printf -v "$k" '%d' "$((10#$v))"
  done
  for k in MEM_AVAIL_MIN_PCT SWAP_USED_MAX_PCT CPU_MAX_PCT DISK_USED_MAX_PCT; do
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
  if [ -n "$(find -L "$CONFIG_FILE" -maxdepth 0 -perm /077 2>/dev/null)" ]; then
    die "config file $CONFIG_FILE can be read by other users. Fix it with: chmod 600 $CONFIG_FILE"
  fi
  # shellcheck source=/dev/null
  . "$CONFIG_FILE" || die "cannot read config file $CONFIG_FILE"
  config_validate
}

# file_fresh FILE: true when FILE was written within the last two sample intervals.
# Older data is from before a pause or a reboot, so it is not "the previous sample".
file_fresh() {
  [ -n "$(find "$1" -maxdepth 0 -mmin -$((2 * ${SAMPLE_INTERVAL_MIN:-5} + 1)) 2>/dev/null)" ]
}

# ---------------------------------------------------------------- snitchd config get / set

CONFIG_KEYS="SAMPLE_INTERVAL_MIN MEM_AVAIL_MIN_PCT SWAP_USED_MAX_PCT CPU_MAX_PCT DISK_USED_MAX_PCT PROC_RSS_MAX_MB LEFTOVER_CPU_PCT LEFTOVER_RSS_MB ALERT_COOLDOWN_MIN
  DAILY_REPORT_HOUR TELEGRAM_ENABLED TELEGRAM_BOT_TOKEN TELEGRAM_CHAT_ID EMAIL_ENABLED EMAIL_TO HEARTBEAT_URL DASH_THEME"

# config_check KEY VALUE: true only for a known key with a safe value.
# The config file is run as shell code, so a value may never contain quotes, $, spaces or new lines.
config_check() {
  local v="$2"
  case "$1" in
    SAMPLE_INTERVAL_MIN) [[ "$v" =~ ^[0-9]{1,2}$ ]] && [ "$((10#$v))" -ge 1 ] && [ "$((10#$v))" -le 59 ] ;;
    DAILY_REPORT_HOUR)   [[ "$v" =~ ^[0-9]{1,2}$ ]] && [ "$((10#$v))" -le 23 ] ;;
    MEM_AVAIL_MIN_PCT|SWAP_USED_MAX_PCT|CPU_MAX_PCT|DISK_USED_MAX_PCT)
      [[ "$v" =~ ^[0-9]{1,3}(\.[0-9]{1,2})?$ ]] && ! num_gt "$v" 100 ;;
    PROC_RSS_MAX_MB|ALERT_COOLDOWN_MIN|LEFTOVER_RSS_MB|LEFTOVER_CPU_PCT) [[ "$v" =~ ^[0-9]{1,7}$ ]] ;;
    TELEGRAM_ENABLED|EMAIL_ENABLED) [[ "$v" =~ ^[01]$ ]] ;;
    TELEGRAM_BOT_TOKEN) [[ "$v" =~ ^([0-9]+:[A-Za-z0-9_-]+)?$ ]] ;;
    TELEGRAM_CHAT_ID)   [[ "$v" =~ ^(-?[0-9]+)?$ ]] ;;
    EMAIL_TO)           [[ "$v" =~ ^([A-Za-z0-9._+][A-Za-z0-9._+-]*@[A-Za-z0-9.-]+)?$ ]] ;;
    DASH_THEME)         [[ "$v" =~ ^(snitchd|dracula|nord|gruvbox|catppuccin|tokyonight)$ ]] ;;
    HEARTBEAT_URL)      [[ "$v" =~ ^(https://[A-Za-z0-9._~:/?\&=%+-]+)?$ ]] ;;
    *) return 1 ;;
  esac
}

# config_set KEY VALUE: check, write a new private file, then rename it over the old one in one step.
# The lock stops the dashboard and the Telegram bot from writing at the same time.
config_set() {
  local key="$1" value="$2" dir tmp file
  config_check "$key" "$value" || return 1
  dir=$(dirname "$CONFIG_FILE")
  mkdir -p "$dir" || return 1
  (
    umask 077
    flock -w 5 7 || exit 1
    # write the real file, so a symlinked config stays a symlink
    file=$CONFIG_FILE; if [ -L "$file" ]; then file=$(readlink -f "$file") || exit 1; fi
    tmp=$(mktemp "$file.XXXXXX") || exit 1
    if [ -e "$file" ]; then grep -v "^[[:space:]]*$key=" "$file" > "$tmp"; fi
    printf '%s="%s"\n' "$key" "$value" >> "$tmp" && mv "$tmp" "$file"
  ) 7> "$CONFIG_FILE.lock"
}

# config_get: every setting as KEY=value. The bot token and the heartbeat URL are secret: only "set" or "not set".
config_get() {
  local k
  for k in $CONFIG_KEYS; do
    if [ "$k" != TELEGRAM_BOT_TOKEN ] && [ "$k" != HEARTBEAT_URL ]; then printf '%s=%s\n' "$k" "${!k}"
    elif [ -n "${!k}" ]; then echo "$k=set"
    else echo "$k=not set"
    fi
  done
}

# ---------------------------------------------------------------- state folder and CSV logs

state_init() {
  mkdir -p "$STATE_DIR/cooldown" 2>/dev/null || die "cannot create state folder $STATE_DIR"
  chmod 700 "$STATE_DIR" 2>/dev/null || true
}

# A comma, newline or quote inside a value would break a CSV row, so replace them.
csv_clean() {
  local s="$1"
  s=${s//,/ }
  s=${s//\"/\'}
  s=${s//$'\n'/ }
  s=${s//$'\r'/ }
  printf '%s' "$s"
}

# The first line of each CSV file (the column names).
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

# log_trim FILE: keep only the newest SNITCHD_LOG_MAX_ROWS lines, plus the header of a CSV file.
# The sampler calls it while it holds the flock. It waits until the file is 10% over the limit,
# so a full log is not rewritten on every sample.
log_trim() {
  local path="$1" max="${SNITCHD_LOG_MAX_ROWS:-100000}" lines header="" tmp
  [[ "$max" =~ ^[1-9][0-9]{0,8}$ ]] || max=100000
  [ -f "$path" ] || return 0
  header=$(log_header "$path") || header=""
  lines=$(wc -l < "$path")
  [ -z "$header" ] || lines=$((lines - 1))
  [ "$lines" -gt $((max + max / 10)) ] || return 0
  tmp=$(mktemp "$path.XXXXXX") || return 1
  { [ -z "$header" ] || printf '%s\n' "$header"; tail -n "$max" "$path"; } > "$tmp" || { rm -f "$tmp"; return 1; }
  if [ -n "$header" ]; then
    mv "$tmp" "$path"      # one step, so the dashboard never reads half a file
  else
    cat "$tmp" > "$path"   # cron holds cron.log open: keep the same file
    rm -f "$tmp"
  fi
}

# ---------------------------------------------------------------- small helpers

# kv_get KEY "text": the collectors print key=value lines; this picks one value.
kv_get() {
  printf '%s\n' "$2" | awk -v k="$1" 'index($0, k "=") == 1 { print substr($0, length(k) + 2); exit }'
}

# num_lt A B / num_gt A B: compare numbers that may have decimals (bash only does integers).
num_lt() { awk -v a="$1" -v b="$2" 'BEGIN { exit !(a + 0 < b + 0) }'; }
num_gt() { awk -v a="$1" -v b="$2" 'BEGIN { exit !(a + 0 > b + 0) }'; }
