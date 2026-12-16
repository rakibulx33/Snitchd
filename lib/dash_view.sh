#!/usr/bin/env bash
# snitchd terminal dashboard drawing. Builds D_FRAME with bash only, so a redraw is instant.
# shellcheck disable=SC2034,SC2153  # the D_* state is set in dash.sh
set -uo pipefail

# KEY|group|label|unit|step|help     unit "toggle" = on/off, "secret" = never shown, "text" = typed
DASH_SETTINGS=(
  "MEM_AVAIL_MIN_PCT|Alert limits|Free RAM below|%|1|Alert when less than this much of the RAM is free."
  "SWAP_USED_MAX_PCT|Alert limits|Swap above|%|5|Alert when swap is fuller than this."
  "CPU_MAX_PCT|Alert limits|CPU above|%|5|Alert when the CPU stays above this for two samples."
  "DISK_USED_MAX_PCT|Alert limits|Disk above|%|1|Alert when a local disk is fuller than this."
  "PROC_RSS_MAX_MB|Alert limits|One process above|MiB|256|Alert when a single process uses more RAM than this."
  "LEFTOVER_CPU_PCT|Alert limits|Leftover CPU above|%|1|A program left by a closed terminal is reported above this."
  "LEFTOVER_RSS_MB|Alert limits|Leftover RAM above|MiB|50|...or when it holds more memory than this."
  "SAMPLE_INTERVAL_MIN|Timing|Check every|min|1|How often a sample is taken (1-59). Updates cron or the timer."
  "ALERT_COOLDOWN_MIN|Timing|Repeat an alert after|min|15|The same alert is not sent again before this."
  "DAILY_REPORT_HOUR|Timing|Daily report after|h|1|Hour of the day (0-23) for the summary."
  "TELEGRAM_ENABLED|Telegram|Send to Telegram|toggle||Send alerts to your Telegram bot."
  "TELEGRAM_BOT_TOKEN|Telegram|Bot token|secret||From @BotFather. Typed hidden. Enter - to remove."
  "TELEGRAM_CHAT_ID|Telegram|Chat id|text||The number after \"chat\":{\"id\": in getUpdates."
  "EMAIL_ENABLED|Email|Send email|toggle||Also send alerts by email (needs msmtp)."
  "EMAIL_TO|Email|Email address|text||Where the email goes."
  "HEARTBEAT_URL|Watchdog|Heartbeat URL|secret||https address pinged after each sample. Enter - to remove."
  "DASH_THEME|Look|Colour theme|choice||Colours of this dashboard. Space or Enter picks the next one; the T key does too."
)
DASH_TABS=("F1 Live" "F2 History" "F3 Processes" "F4 Settings" "F5 Control")
DASH_VIEWS=(main alerts processes settings actions report help)
DASH_ACTIONS=(
  "o|sampling|Sampling|Switch the regular checks on or off."
  "n|sample|Take a sample now|Check everything once and send any alert that is due."
  "t|test|Send a test alert|See that Telegram or email works."
  "r|report|Send today's report|The daily summary, right now."
  "b|bot|Telegram control|Answer commands from your phone."
  "u|resume|Resume all paused|Let every paused process run again."
  "c|health|Check the watchdog|Is sampling still running?"
)

DASH_HELP="Navigation
  F1-F5 / 1-5       switch screen (6 = Report, h / ? = Help)
  F6 / p            freeze or unfreeze the screen
  F7                refresh immediately
  left / right      previous or next screen
  Tab / Shift-Tab   next or previous screen   (grid: next box)
  up / down         select a row or card      (also PgUp / PgDn)
  Enter             inspect process / change setting / run action
  q, Esc            back to Live (q on Live quits)

Process Actions (Live & Processes)
  k / [KILL]        kill selected process (asks first; SIGTERM then SIGKILL)
  z / [PAUSE]       pause a process (SIGSTOP), or [RESUME] it
  s                 sort: CPU, memory, PID, name   (tables and grid)
  v                 Processes: state boxes or table
  f                 filter: all, mine, zombies, orphans, paused
  /                 search by name or PID (Esc clears)

Settings
  Enter             open a number: arrows change or type, Enter saves, Esc cancels
  space             on / off          + / -   adjust          r   restore default"

# ---------------------------------------------------------------- logo
# The SnitchD mark is a watchdog in profile (the same shape as app-site/brand/mark.mjs). Its eye is the
# shell prompt ">" and its mouth is the cursor "_". Drawn as pixels, two per character cell (▀ ▄ █), so a
# pixel is square. "." is empty, "#" the brand colour, ">" the prompt and cursor, "w" the name.
DASH_MARK=(
  ".#.............."
  ".##............."
  ".###............"
  ".####..........."
  ".######........."
  "##########......"
  "##>>########...."
  "###>>#########.."
  "####>>#########."
  "###>>##########."
  "##>>###>>>>###.."
  "#############..."
  "#########......."
  "#########......."
  "#########......."
  "########........"
)
DASH_MARK_SMALL=(
  ".#......"
  ".##....."
  "#####..."
  "#>####.."
  "##>#####"
  "#>#>>>#."
  "#####..."
  "####...."
)
# SNITCHD, 5 pixels high in a 6-pixel box: bold for the big logo, thin for the small one
DASH_WORD=(
  "........................................."
  ".wwww.ww..ww.ww.wwwwww..wwww.ww..ww.wwww."
  "ww....www.ww.ww...ww...ww....ww..ww.ww.ww"
  ".www..ww.www.ww...ww...ww....wwwwww.ww.ww"
  "...ww.ww..ww.ww...ww...ww....ww..ww.ww.ww"
  "wwww..ww..ww.ww...ww....wwww.ww..ww.wwww."
)
DASH_WORD_SMALL=(
  "................................"
  ".www.w..w.www.www..www.w..w.www."
  "w....ww.w..w...w..w....w..w.w..w"
  ".ww..w.ww..w...w..w....wwww.w..w"
  "...w.w..w..w...w..w....w..w.w..w"
  "www..w..w.www..w...www.w..w.www."
)
DASH_TAGLINE="Automated process watchdog for Linux"

# dash_pixels OUT ROW...: pixel rows to lines of half blocks in OUT (two pixel rows a line), coloured
# with D_PXF / D_PXB. Without colour the prompt pixels are holes, as in the printed mark.
dash_pixels() {
  local -n _px_out=$1
  shift
  local -a px=("$@")
  local y x t b ch new cur s top bot
  _px_out=()
  [ $((${#px[@]} % 2)) = 0 ] || px+=("")
  for ((y = 0; y < ${#px[@]}; y += 2)); do
    top=${px[y]} bot=${px[y + 1]} s="" cur=""
    for ((x = 0; x < ${#top}; x++)); do
      t=${top:x:1} b=${bot:x:1}
      [ -n "$b" ] || b=.
      if [ -z "$C_0" ]; then
        case "$t" in ">") t=. ;; .) ;; *) t="#" ;; esac
        case "$b" in ">") b=. ;; .) ;; *) b="#" ;; esac
      fi
      if [ "$t" = . ] && [ "$b" = . ]; then ch=" " new=""
      elif [ "$t" = "$b" ]; then ch="█" new=${D_PXF[$t]-}
      elif [ "$t" = . ]; then ch="▄" new=${D_PXF[$b]-}
      elif [ "$b" = . ]; then ch="▀" new=${D_PXF[$t]-}
      else ch="▀" new="${D_PXF[$t]-}${D_PXB[$b]-}"
      fi
      if [ -n "$C_0" ] && [ "$new" != "$cur" ]; then
        s+=$C_0
        [ -z "$new" ] || s+=$'\e['"${new%;}m"
        cur=$new
      fi
      s+=$ch
    done
    [ -z "$C_0" ] || s+=$C_0
    _px_out+=("$s")
  done
}

# dash_build_logo: the mark and the name, big and small, in the current theme
dash_build_logo() {
  dash_pixels D_LOGO "${DASH_MARK[@]}"
  dash_pixels D_LOGO_SMALL "${DASH_MARK_SMALL[@]}"
  dash_pixels D_LOGO_WORD "${DASH_WORD[@]}"
  dash_pixels D_LOGO_WORD_SMALL "${DASH_WORD_SMALL[@]}"
  D_LOGO_W=${#DASH_MARK[0]} D_LOGO_SMALL_W=${#DASH_MARK_SMALL[0]}
  D_LOGO_WORD_W=${#DASH_WORD[0]} D_LOGO_WORD_SMALL_W=${#DASH_WORD_SMALL[0]}
}

# ---------------------------------------------------------------- themes
# name, then 11 colours: background text muted border accent ok warn bad alert selection brand
DASH_THEMES=(
  "snitchd 0e0b16 e9e6f2 9a93ad 3a3150 28d9e8 3ddc84 ffb84d ff5c6c ff8a3d 35205c a866ff"
  "dracula 282a36 f8f8f2 8b93b8 44475a 8be9fd 50fa7b f1fa8c ff5555 ffb86c 44475a bd93f9"
  "nord 2e3440 eceff4 9aa5b8 4c566a 88c0d0 a3be8c ebcb8b bf616a d08770 434c5e b48ead"
  "gruvbox 282828 ebdbb2 a89984 504945 83a598 b8bb26 fabd2f fb4934 fe8019 504945 d3869b"
  "catppuccin 1e1e2e cdd6f4 a6adc8 45475a 89dceb a6e3a1 f9e2af f38ba8 fab387 45475a cba6f7"
  "tokyonight 1a1b26 c0caf5 9aa5ce 3b4261 7dcfff 9ece6a e0af68 f7768e ff9e64 33467c bb9af7"
)

# dash_near R G B: the closest colour of the 256-colour palette, in D_NEAR (0 forks)
dash_near() {
  local r=$1 g=$2 b=$3 ri gi bi cr cg cb gl gv cd gd
  ri=$((r < 48 ? 0 : r < 115 ? 1 : (r - 35) / 40)); gi=$((g < 48 ? 0 : g < 115 ? 1 : (g - 35) / 40)); bi=$((b < 48 ? 0 : b < 115 ? 1 : (b - 35) / 40))
  cr=$((ri ? 55 + 40 * ri : 0)); cg=$((gi ? 55 + 40 * gi : 0)); cb=$((bi ? 55 + 40 * bi : 0))
  gl=$(((r + g + b) / 3 - 3)); gl=$((gl < 0 ? 0 : gl / 10)); [ "$gl" -le 23 ] || gl=23; gv=$((8 + 10 * gl))
  cd=$(((r - cr) * (r - cr) + (g - cg) * (g - cg) + (b - cb) * (b - cb)))
  gd=$(((r - gv) * (r - gv) + (g - gv) * (g - gv) + (b - gv) * (b - gv)))
  if [ "$gd" -lt "$cd" ]; then D_NEAR=$((232 + gl)); else D_NEAR=$((16 + 36 * ri + 6 * gi + bi)); fi
}

# dash_sgr HEX 38|48 VAR: the colour code for HEX, 24-bit when the terminal says it can, else the nearest of 256
dash_sgr() {
  local h=${1#"#"} r g b
  r=$((16#${h:0:2})) g=$((16#${h:2:2})) b=$((16#${h:4:2}))
  if [ "${D_TRUE:-0}" = 1 ]; then printf -v "$3" '%s;2;%d;%d;%d' "$2" "$r" "$g" "$b"
  else dash_near "$r" "$g" "$b"; printf -v "$3" '%s;5;%d' "$2" "$D_NEAR"; fi
}

# dash_theme: set every C_* colour from DASH_THEME (an unknown name means the first theme)
dash_theme() {
  if [ "${SNITCHD_DASH_COLOR:-1}" = 0 ] || [ -n "${NO_COLOR:-}" ]; then
    C_0="" C_T="" C_DIM="" C_OK="" C_WARN="" C_BAD="" C_SEL="" C_BAR="" C_TAB="" C_KEY="" C_ALERT="" C_ASK=""
    C_BOX="" C_TITLE="" C_LOGO_FG="" C_LOGO_CUT="" C_LIVE="" C_KILL="" C_SLEEP="" C_WAKE="" C_SUB="" C_VAL=""
    C_G1="" C_G2="" C_G3="" C_G4="" C_CPU1="" C_CPU2="" C_SPK=""
    C_QR="" C_QS="" C_QI="" C_QTZ="" C_QSEL=""
    D_LIVE_PAL=("" "" "" "" "" "")
    declare -gA D_PXF=() D_PXB=()
    dash_build_logo
    return 0
  fi
  local -a tc=()
  local row
  for row in "${DASH_THEMES[@]}"; do
    read -r -a tc <<< "$row"
    [ "${tc[0]}" != "${DASH_THEME:-snitchd}" ] || break
    tc=()
  done
  [ "${#tc[@]}" -gt 0 ] || read -r -a tc <<< "${DASH_THEMES[0]}"
  case "${COLORTERM:-}" in truecolor|24bit) D_TRUE=1 ;; *) D_TRUE=0 ;; esac
  local bgf fgf fgb sub box acc ok warn bad alert selb brand bgb accb warnb brandb
  dash_sgr "${tc[1]}" 38 bgf; dash_sgr "${tc[1]}" 48 bgb
  dash_sgr "${tc[2]}" 38 fgf; dash_sgr "${tc[3]}" 38 sub; dash_sgr "${tc[4]}" 38 box
  dash_sgr "${tc[5]}" 38 acc; dash_sgr "${tc[5]}" 48 accb
  dash_sgr "${tc[6]}" 38 ok; dash_sgr "${tc[7]}" 38 warn; dash_sgr "${tc[7]}" 48 warnb
  dash_sgr "${tc[8]}" 38 bad; dash_sgr "${tc[9]}" 38 alert; dash_sgr "${tc[10]}" 48 selb
  dash_sgr "${tc[11]}" 38 brand; dash_sgr "${tc[11]}" 48 brandb
  C_0=$'\e[0;'"$fgf;$bgb"m
  C_T=$'\e[1;'"$acc"m
  C_KEY=$C_T
  C_QSEL=$C_T
  C_DIM=$'\e['"$sub"m
  C_SUB=$C_DIM
  C_VAL=$'\e['"$fgf"m
  C_TITLE=$'\e[1;'"$fgf"m
  C_OK=$'\e['"$ok"m
  C_WARN=$'\e['"$warn"m
  C_BAD=$'\e[1;'"$bad"m
  C_ALERT=$'\e['"$alert"m
  C_BOX=$'\e['"$box"m
  C_SEL=$'\e[1;'"$fgf;$selb"m
  C_TAB=$'\e[1;'"$bgf;$accb"m
  C_ASK=$'\e[1;'"$bgf;$warnb"m
  C_LOGO_FG=$'\e['"$brand"m
  C_LOGO_CUT=$'\e['"$bgf;$brandb"m
  C_LIVE=$C_BAD
  C_KILL=$'\e[1;'"$alert"m
  C_SLEEP=$C_T
  C_WAKE=$C_WARN
  C_G1=$C_WARN
  C_G2=$'\e['"$acc"m
  C_G3=$C_LOGO_FG
  C_G4=$C_ALERT
  C_CPU1=$C_OK
  C_CPU2=$C_G2
  C_SPK=$C_LOGO_FG
  C_QR=$C_OK
  C_QS=$C_G2
  C_QI=$C_LOGO_FG
  C_QTZ=$C_ALERT
  D_LIVE_PAL=("$C_BAD" "$C_ALERT" "$C_BAD" "$C_BAD" "$C_ALERT" "$C_BAD")
  # logo pixels: brand mark, accent prompt and cursor, the name in the text colour
  dash_sgr "${tc[2]}" 48 fgb
  declare -gA D_PXF=(["#"]="$brand;" [">"]="$acc;" [w]="$fgf;") D_PXB=(["#"]="$brandb;" [">"]="$accb;" [w]="$fgb;")
  dash_build_logo
}

dash_view_init() {
  local utf=0
  case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in *[Uu][Tt][Ff]-8*|*[Uu][Tt][Ff]8*) utf=1 ;; esac
  D_UTF=$utf
  if [ "$utf" = 1 ]; then
    D_FULL="█" D_SEG="▊" D_EMPTY="░" D_SPARKS="▁ ▂ ▃ ▄ ▅ ▆ ▇ █" D_ARROWS="↑↓" D_LR="←→"
    D_SUB_BLOCKS=("" "▏" "▎" "▍" "▌" "▋" "▊" "▊")
    D_HR="─" D_VL="│" D_TL="╭" D_TR="╮" D_BL="╰" D_BR="╯"
    D_PTR="▶" D_DOT="●" D_OKM="✓" D_DOWN="▼" D_DEG="°C"
  else
    D_FULL="#" D_SEG="#" D_EMPTY="." D_SPARKS="_ . - = + * % #" D_ARROWS="up/down" D_LR="left/right"
    D_SUB_BLOCKS=("" "." "." "-" "-" "=" "#" "#")
    D_HR="-" D_VL="|" D_TL="+" D_TR="+" D_BL="+" D_BR="+"
    D_PTR=">" D_DOT="*" D_OKM="ok" D_DOWN="v" D_DEG="C"
  fi
  dash_theme
  read -r -a D_SPARK_ARR <<< "$D_SPARKS"
  D_HELD_SET=""
}

# seg TEXT [COLOR]: add a piece to the current line, never past the screen width
seg() {
  local lim=$((D_W - D_N))
  [ "$lim" -gt 0 ] || return 0
  local t=${1:0:lim}
  D_N=$((D_N + ${#t}))
  D_L+="${2:-}$t${2:+$C_0}"
}

# seg_cap MAX_COL TEXT [COLOR]: like seg, clamped to MAX_COL
seg_cap() {
  local max=$1 lim
  [ "$max" -le "$D_W" ] || max=$D_W
  lim=$((max - D_N))
  [ "$lim" -gt 0 ] || return 0
  local t=${2:0:lim}
  D_N=$((D_N + ${#t}))
  D_L+="${3:-}$t${3:+$C_0}"
}

# hit_seg TEXT COLOR ACTION ARG: draw TEXT and record a clickable rectangle in D_HITS
hit_seg() {
  local c1=$((D_N + 1))
  seg "$1" "$2"
  local c2=$D_N
  [ "$c2" -lt "$c1" ] || D_HITS+=("$((D_LINES + 1)):$c1:$c2:$3:$4")
}

# hit_seg_cap MAX_COL TEXT COLOR ACTION ARG: bounded clickable rectangle
hit_seg_cap() {
  local c1=$((D_N + 1))
  seg_cap "$1" "$2" "$3"
  local c2=$D_N
  [ "$c2" -lt "$c1" ] || D_HITS+=("$((D_LINES + 1)):$c1:$c2:$4:$5")
}

# pad_to COL: advance visible column D_N with spaces up to COL
pad_to() {
  local target=$1 need pad
  [ "$target" -le "$D_W" ] || target=$D_W
  need=$((target - D_N))
  [ "$need" -gt 0 ] || return 0
  printf -v pad '%*s' "$need" ''
  D_L+="$pad"
  D_N=$target
}

# endl [COLOR]: finish the line; with a colour, paint it to the full width
endl() {
  local pad
  if [ -n "${1:-}" ]; then printf -v pad '%*s' $((D_W - D_N)) ''; D_L+="$1$pad$C_0"; fi
  if [ "$D_LINES" -lt $((D_H - 1)) ]; then D_FRAME+="$D_L"$'\e[K\n'; D_LINES=$((D_LINES + 1)); fi
  D_L="" D_N=0
}

line() { seg "$1" "${2:-}"; endl; }
rule() { local r; printf -v r '%*s' "$D_W" ''; line "${r// /$D_HR}" "$C_BOX"; }
hr_str() { local s; printf -v s '%*s' "$1" ''; printf '%s' "${s// /$D_HR}"; }
# hr_var LEN VAR: fill VAR with LEN horizontal border chars (0 forks)
hr_var() { local s; printf -v s '%*s' "$1" ''; printf -v "$2" '%s' "${s// /$D_HR}"; }
# is_held PID: fast check using cached D_HELD_SET (falls back to hold_is if unset)
is_held() {
  if [ -n "${D_HELD_SET+x}" ]; then [[ "$D_HELD_SET" == *" $1 "* ]]; else hold_is "$1"; fi
}

# neon_bar MAX_COL PCT10 WIDTH STYLE: segmented neon progress bar with sub-character tip easing
neon_bar() {
  local max=$1 p10=$2 w=$3 style=${4:-ram} total_sub full_n rem_sub i col tip=""
  [ "$p10" -ge 0 ] 2>/dev/null || p10=0
  [ "$p10" -le 1000 ] || p10=1000
  [ "$w" -gt 0 ] || return 0
  total_sub=$(((p10 * w * 8 + 500) / 1000))
  full_n=$((total_sub / 8))
  rem_sub=$((total_sub % 8))
  [ "$full_n" -le "$w" ] || { full_n=$w; rem_sub=0; }
  for ((i = 0; i < w; i++)); do
    if [ "$i" -lt "$full_n" ] || { [ "$i" = "$full_n" ] && [ "$rem_sub" -gt 0 ]; }; then
      if [ "$style" = cpu ]; then
        if [ "$i" -lt $((w / 2)) ]; then col=$C_CPU1; else col=$C_CPU2; fi
      elif [ "$style" = temp ]; then
        if [ "$i" -lt $((w / 2)) ]; then col=$C_WARN; else col=$C_ALERT; fi
      else
        if [ "$i" -lt $((w * 3 / 10)) ]; then col=$C_G1
        elif [ "$i" -lt $((w * 6 / 10)) ]; then col=$C_G2
        elif [ "$i" -lt $((w * 85 / 100)) ]; then col=$C_G3
        else col=$C_G4; fi
      fi
      if [ "$i" -lt "$full_n" ]; then
        seg_cap "$max" "$D_SEG" "$col"
      else
        tip=${D_SUB_BLOCKS[rem_sub]}
        seg_cap "$max" "$tip" "$col"
      fi
    else
      seg_cap "$max" "$D_EMPTY" "$C_DIM"
    fi
  done
}

# mini_bar VAL MAX WIDTH COLOR: compact 3-char visual indicator next to RSS / CPU% (0 forks)
mini_bar() {
  local val=$1 max=$2 w=${3:-3} col=${4:-$C_G2} n=${#D_SPARK_ARR[@]} i idx thr
  [ "$max" -gt 0 ] || max=1
  for ((i = 0; i < w; i++)); do
    thr=$(((i + 1) * max / (w + 1)))
    if [ "$val" -gt "$thr" ]; then
      idx=$(( (val * n) / max ))
      [ "$idx" -lt "$n" ] || idx=$((n - 1))
      [ "$idx" -ge 0 ] || idx=0
      seg "${D_SPARK_ARR[idx]}" "$col"
    else
      seg "${D_SPARK_ARR[0]}" "$C_DIM"
    fi
  done
}

# meter LABEL PERCENT LIMIT "extra text": compact meter for narrow screens
meter() {
  local pct=${2%.*} limit=${3%.*} width=$((D_W / 4)) fill bar="" rest="" i color=$C_OK head
  [[ "$pct" =~ ^[0-9]+$ ]] || pct=0
  [ "$pct" -le 100 ] || pct=100
  [ "$width" -le 30 ] || width=30
  fill=$(((pct * width + 50) / 100))
  for ((i = 0; i < width; i++)); do if [ "$i" -lt "$fill" ]; then bar+=$D_SEG; else rest+=$D_EMPTY; fi; done
  [ "$pct" -lt $((limit * 3 / 4)) ] || color=$C_WARN
  [ "$pct" -le "$limit" ] || color=$C_BAD
  printf -v head ' %-5s' "$1"
  seg "$head" "$C_T"; seg "$bar" "$color"; seg "$rest" "$C_DIM"
  printf -v head ' %3d%%  ' "$pct"
  seg "$head" "$color"; seg "$4" "$C_SUB"
  endl
}

gib() { local v=$(((${1:-0} * 10 + 524288) / 1048576)); printf -v "$2" '%d.%d' $((v / 10)) $((v % 10)); }
# size KB VAR -> 512M, 3.1G
size() { if [ "$1" -ge 1048576 ]; then gib "$1" "$2"; printf -v "$2" '%sG' "${!2}"; else printf -v "$2" '%dM' $(($1 / 1024)); fi; }
state_word() {
  case "$1" in
    R) printf -v "$2" running ;; S) printf -v "$2" sleeping ;; D) printf -v "$2" "disk wait" ;;
    Z) printf -v "$2" zombie ;; T|t) printf -v "$2" paused ;; I) printf -v "$2" idle ;; *) printf -v "$2" '%s' "$1" ;;
  esac
}

dash_is_secret() { case "$1" in TELEGRAM_BOT_TOKEN|HEARTBEAT_URL) return 0 ;; esac; return 1; }

# text_lines "text" ROOM: a scrollable block of plain lines
text_lines() {
  local -a all
  local i
  mapfile -t all <<< "$1"
  [ "$D_TOP" -lt "${#all[@]}" ] || D_TOP=$((${#all[@]} - 1))
  [ "$D_TOP" -ge 0 ] || D_TOP=0
  for ((i = D_TOP; i < ${#all[@]} && i < D_TOP + $2; i++)); do line " ${all[i]}"; done
}

# ---------------------------------------------------------------- header, banner, alert, tabs

# dash_logo_size: how big the logo panel on Live is (D_LOGO_SIZE): 2 big, 1 small, 0 none (one info line)
dash_logo_size() {
  D_LOGO_SIZE=0
  [ "$D_VIEW" = main ] && [ "${D_UTF:-0}" = 1 ] || return 0
  if [ "$D_H" -ge 36 ] && [ "$D_W" -ge $((D_LOGO_W + D_LOGO_WORD_W + 9)) ]; then D_LOGO_SIZE=2
  elif [ "$D_H" -ge 30 ] && [ "$D_W" -ge $((D_LOGO_SMALL_W + D_LOGO_WORD_SMALL_W + 9)) ]; then D_LOGO_SIZE=1; fi
}

# The top line. With a logo panel it is the panel's top edge; without one it has no corners to close.
draw_header() {
  local now_t dash_len ver="${VERSION:-2.2.0}" badge hrs live_col badge_col open close
  if [ -n "${SNITCHD_DASH_TIME:-}" ]; then now_t=$SNITCHD_DASH_TIME
  else printf -v now_t '%(%I:%M:%S %p)T' -1; fi
  live_col=${D_LIVE_PAL[$((${D_ANIM_TICK:-0} % ${#D_LIVE_PAL[@]}))]:-$C_LIVE}
  if [ "$D_PAUSED" = 1 ]; then badge="FROZEN" badge_col=$C_WARN; else badge="LIVE" badge_col=$live_col; fi
  if [ "${D_LOGO_SIZE:-0}" -gt 0 ]; then open="${D_TL}${D_HR} " close=" ${D_HR}${D_TR}"; else open="  " close="  "; fi
  local title=" v$ver " tail="${D_HR}${D_HR} $D_HOST ${D_HR}${D_HR} $now_t" badge_w
  [ "$D_W" -lt 92 ] || title=" ${D_HR} process watchdog v$ver "
  # the badge keeps one width, so nothing on the line moves while it pulses
  badge_w=$((${#badge} + 6))
  # open SNITCHD title hrs " " badge " " tail close; a narrow screen loses the host name, never the clock
  dash_len=$((D_W - ${#open} - 7 - ${#title} - badge_w - 2 - ${#tail} - ${#close}))
  if [ "$dash_len" -lt 1 ]; then tail=$now_t; dash_len=$((D_W - ${#open} - 7 - ${#title} - badge_w - 2 - ${#tail} - ${#close})); fi
  [ "$dash_len" -ge 1 ] || dash_len=1
  hr_var "$dash_len" hrs
  seg "$open" "$C_BOX"
  seg "SNITCHD" "$C_TITLE"
  seg "$title" "$C_SUB"
  seg "$hrs " "$C_BOX"
  seg "[ " "$C_BOX"
  seg "$D_DOT " "$badge_col"
  seg "$badge" "$C_TITLE"
  seg " ]" "$C_BOX"
  seg " "
  seg_cap $((D_W - ${#close})) "$tail" "$C_SUB"
  pad_to $((D_W - ${#close}))
  seg "$close" "$C_BOX"
  endl
}

# dash_info VAR: host, kernel and uptime in one short line
dash_info() {
  local up=${D_UP%.*} d h m up_str
  up=${up:-0}
  d=$((up / 86400)) h=$((up % 86400 / 3600)) m=$((up % 3600 / 60))
  if [ "$d" -gt 0 ]; then up_str="${d}d ${h}h ${m}m"; else up_str="${h}h ${m}m"; fi
  printf -v "$1" '%s  %s  Linux %s  %s  up %s' "$D_HOST" "$D_DOT" "${D_KERNEL:-unknown}" "$D_DOT" "$up_str"
}

# art TEXT WIDTH: add a piece already coloured by dash_pixels, only if all of it fits inside the panel
art() {
  [ $((D_N + $2)) -le $((D_W - 2)) ] || return 0
  D_L+=$1
  D_N=$((D_N + $2))
}

# panel_row LEFT: the left wall and the space up to column LEFT
panel_row() { seg "$D_VL" "$C_BOX"; pad_to "$1"; }
panel_end() { pad_to $((D_W - 1)); seg "$D_VL" "$C_BOX"; endl; }

draw_banner() {
  local info r w left
  dash_info info
  if [ "${D_LOGO_SIZE:-0}" = 2 ]; then
    # mark (8 lines) | name on lines 2-4, tagline on 6, host on 7; the group sits in the middle
    w=$((D_LOGO_W + 3 + D_LOGO_WORD_W))
    left=$(((D_W - w) / 2))
    [ "$left" -ge 2 ] || left=2
    for ((r = 0; r < ${#D_LOGO[@]}; r++)); do
      panel_row "$left"
      art "${D_LOGO[r]}" "$D_LOGO_W"
      seg_cap $((D_W - 2)) "   "
      case "$r" in
        2|3|4) art "${D_LOGO_WORD[r - 2]}" "$D_LOGO_WORD_W" ;;
        6) seg_cap $((D_W - 2)) " $DASH_TAGLINE" "$C_VAL" ;;
        7) seg_cap $((D_W - 2)) " $info" "$C_SUB" ;;
      esac
      panel_end
    done
    seg "${D_BL}$(hr_str $((D_W - 2)))${D_BR}" "$C_BOX"
    endl
    return 0
  fi
  if [ "${D_LOGO_SIZE:-0}" = 1 ]; then
    # small mark (4 lines) | thin name on lines 0-2, tagline and host on 3
    w=$((D_LOGO_SMALL_W + 3 + D_LOGO_WORD_SMALL_W + 3 + ${#DASH_TAGLINE}))
    [ "$w" -le $((D_W - 4)) ] || w=$((D_LOGO_SMALL_W + 3 + D_LOGO_WORD_SMALL_W))
    left=$(((D_W - w) / 2))
    [ "$left" -ge 2 ] || left=2
    for ((r = 0; r < ${#D_LOGO_SMALL[@]}; r++)); do
      panel_row "$left"
      art "${D_LOGO_SMALL[r]}" "$D_LOGO_SMALL_W"
      seg_cap $((D_W - 2)) "   "
      case "$r" in
        0|1|2) art "${D_LOGO_WORD_SMALL[r]}" "$D_LOGO_WORD_SMALL_W"
          [ "$r" != 2 ] || seg_cap $((D_W - 2)) "   $DASH_TAGLINE" "$C_VAL" ;;
        3) seg_cap $((D_W - 2)) "$info" "$C_SUB" ;;
      esac
      panel_end
    done
    seg "${D_BL}$(hr_str $((D_W - 2)))${D_BR}" "$C_BOX"
    endl
    return 0
  fi
  seg "  $D_DOT " "$C_LOGO_FG"
  seg "$info" "$C_SUB"
  if [ "$D_PAUSED" = 1 ]; then seg "  $D_DOT  " "$C_SUB"; seg "frozen" "$C_WARN"; fi
  endl
}

draw_alert_box() {
  local msg="" bcol=$C_OK title="[${D_OKM}] STATUS"
  if [ "$D_STALE" = 1 ]; then
    msg="sampling is stale: no recent sample (F5 Control -> Check the watchdog)"
    bcol=$C_ALERT title="[!] ALERT"
  elif [ "$D_ALERT" != none ]; then
    msg=$D_ALERT
    bcol=$C_ALERT title="[!] ALERT"
  elif [ "$D_SAMPLING" = off ]; then
    msg="sampling is off, no alerts (F5 Control)"
    bcol=$C_ALERT title="[!] OFF"
  else
    msg="system healthy -- no active alerts (sampling $D_SAMPLING, bot $D_BOT)"
  fi
  if [ "$D_H" -lt 28 ] || [ "$D_W" -lt 80 ]; then
    seg " $title: " "$bcol"
    seg "$msg" "$([ "$bcol" = "$C_ALERT" ] && printf '%s' "$C_VAL" || printf '%s' "$C_OK")"
    endl
    return 0
  fi
  local fill=$((D_W - 5 - ${#title}))
  [ "$fill" -ge 1 ] || fill=1
  seg "${D_TL}${D_HR} " "$bcol"
  seg "$title" "$bcol"
  seg " $(hr_str "$fill")${D_TR}" "$bcol"
  endl
  seg "${D_VL} " "$bcol"
  seg_cap $((D_W - 1)) "$msg" "$C_VAL"
  pad_to $((D_W - 1))
  seg "$D_VL" "$bcol"
  endl
  seg "${D_BL}$(hr_str $((D_W - 2)))${D_BR}" "$bcol"
  endl
}

draw_tabs() {
  local i label view fkey sp=" "
  [ "$D_W" -ge 108 ] || sp=""
  for ((i = 0; i < ${#DASH_TABS[@]}; i++)); do
    label=${DASH_TABS[i]}
    view=${DASH_VIEWS[i]}
    fkey="f$((i + 1))"
    if [ "$view" = "$D_VIEW" ] || { [ "$D_VIEW" = details ] && [ "$view" = "${D_PREV_VIEW:-main}" ]; }; then
      hit_seg "${sp}[${sp}$label${sp}]${sp}" "$C_TAB" tab "$fkey"
    else
      hit_seg "${sp} ${sp}$label${sp} ${sp}" "$C_SUB" tab "$fkey"
    fi
  done
  local col=$C_SUB word=Freeze
  [ "$D_PAUSED" = 0 ] || { col=$C_WARN word=Unfreeze; }
  label="${sp} ${sp}F6 $word${sp} ${sp}"
  [ $((D_N + ${#label})) -gt "$D_W" ] || hit_seg "$label" "$col" tab f6
  label="${sp} ${sp}F7 Refresh${sp} ${sp}"
  [ $((D_N + ${#label})) -gt "$D_W" ] || hit_seg "$label" "$C_SUB" tab f7
  endl
}

# ---------------------------------------------------------------- overview cards (F1 Live, D_W >= 96)

draw_cards() {
  local w1=$(( (D_W - 2) / 3 )) w2=$(( (D_W - 2) / 3 )) w3
  w3=$((D_W - 2 - w1 - w2))
  local c1=$w1 c2=$((w1 + 1 + w2)) c3=$D_W

  local total=0 used=0 avail=0 avail_pct=0 swt=0 swu=0 swp=0
  local k v used_g avail_g buf_g swu_g swt_g ram10=0 swap10=0 cpu10=0 ram_str swap_str cpu_str
  while IFS='=' read -r k v; do
    case "$k" in
      total_kb) total=$v ;; used_kb) used=$v ;; avail_kb) avail=$v ;; avail_pct) avail_pct=$v ;;
      swap_total_kb) swt=$v ;; swap_used_kb) swu=$v ;; swap_used_pct) swp=$v ;;
    esac
  done <<< "$D_MEM"
  gib "$used" used_g; gib "$avail" avail_g; gib "$D_BUF_CACHE_KB" buf_g
  gib "$swu" swu_g; gib "$swt" swt_g
  if [ "$D_LIVE" = 1 ]; then
    ram10=${D_DISP_RAM:-0} swap10=${D_DISP_SWAP:-0} cpu10=${D_DISP_CPU:-0}
  else
    if [ "${total:-0}" -gt 0 ]; then ram10=$((used * 1000 / total)); fi
    swap10=$(pct10 "$swp")
    cpu10=$((10#${D_CPU:-0} * 10))
  fi
  printf -v ram_str '%3d.%d%% ' $((ram10 / 10)) $((ram10 % 10))
  printf -v swap_str '%3d.%d%% ' $((swap10 / 10)) $((swap10 % 10))
  printf -v cpu_str '%3d.%d%% ' $((cpu10 / 10)) $((cpu10 % 10))

  local up=${D_UP%.*} ud uh um up_long
  up=${up:-0}
  ud=$((up / 86400)) uh=$((up % 86400 / 3600)) um=$((up % 3600 / 60))
  up_long="${uh}h ${um}m"
  [ "$ud" = 0 ] || up_long="${ud}d $up_long"

  local ct=0 cr=0 cs=0 cd=0 cp=0 cz=0 ci=0
  read -r ct cr cs cd cp cz ci <<< "${D_COUNTS:-0 0 0 0 0 0 0}"
  # "│ " label(9) " " pct(7) "[" bar "]" " 15.4G" " │"
  local bar_w1=$((w2 - 29)) bar_w2=$((w3 - 23))
  [ "$bar_w1" -ge 6 ] || bar_w1=6
  [ "$bar_w1" -le 20 ] || bar_w1=20
  [ "$bar_w2" -ge 6 ] || bar_w2=6
  [ "$bar_w2" -le 18 ] || bar_w2=18
  local temp_pct=0
  if [[ "$D_TEMP" =~ ^[0-9]+$ ]]; then temp_pct=$((D_TEMP * 10)); fi
  [ "$temp_pct" -le 1000 ] || temp_pct=1000
  local temp_str="$D_TEMP"
  [ "$temp_str" = "n/a" ] || temp_str="${temp_str}${D_DEG}"
  local zc=$C_VAL
  [ "$cz" -le 0 ] 2>/dev/null || zc=$C_BAD

  # Row 0: card top borders
  card_top "$c1" "$w1" "System overview"; seg " "
  card_top "$c2" "$w2" "Memory and swap"; seg " "
  card_top "$c3" "$w3" "CPU and processes"
  endl

  # Row 1
  card_open "$c1" Host; seg_cap $((c1 - 1)) "$D_HOST" "$C_VAL"; card_close "$c1"; seg " "
  card_open "$c2" RAM; seg_cap $((c2 - 1)) "$ram_str" "$C_VAL"
  seg_cap $((c2 - 1)) "[" "$C_DIM"; neon_bar $((c2 - 1)) "$ram10" "$bar_w1" ram; seg_cap $((c2 - 1)) "]" "$C_DIM"
  seg_cap $((c2 - 1)) " ${used_g}G" "$C_G2"; card_close "$c2"; seg " "
  card_open "$c3" "CPU use"; seg_cap $((c3 - 1)) "$cpu_str" "$C_VAL"
  seg_cap $((c3 - 1)) "[" "$C_DIM"; neon_bar $((c3 - 1)) "$cpu10" "$bar_w2" cpu; seg_cap $((c3 - 1)) "]" "$C_DIM"
  card_close "$c3"
  endl

  # Row 2
  card_open "$c1" Uptime; seg_cap $((c1 - 1)) "$up_long" "$C_VAL"; card_close "$c1"; seg " "
  card_open "$c2" Swap; seg_cap $((c2 - 1)) "$swap_str" "$C_VAL"
  seg_cap $((c2 - 1)) "[" "$C_DIM"; neon_bar $((c2 - 1)) "$swap10" "$bar_w1" ram; seg_cap $((c2 - 1)) "]" "$C_DIM"
  seg_cap $((c2 - 1)) " ${swu_g}G" "$C_G2"; card_close "$c2"; seg " "
  card_open "$c3" Cores; seg_cap $((c3 - 1)) "$D_CORES" "$C_VAL"
  seg_cap $((c3 - 1)) "   Disk wait: " "$C_SUB"; seg_cap $((c3 - 1)) "$cd" "$C_VAL"
  card_close "$c3"
  endl

  # Row 3
  card_open "$c1" Kernel; seg_cap $((c1 - 1)) "$D_KERNEL" "$C_VAL"; card_close "$c1"; seg " "
  card_open "$c2" Available; seg_cap $((c2 - 1)) "$(printf '%5s%%' "$avail_pct")" "$C_VAL"; seg_cap $((c2 - 1)) "  ${avail_g} GiB" "$C_SUB"; card_close "$c2"; seg " "
  seg "${D_VL} " "$C_BOX"
  seg_cap $((c3 - 1)) "Total: " "$C_SUB"; seg_cap $((c3 - 1)) "$ct" "$C_VAL"
  seg_cap $((c3 - 1)) "  Run: " "$C_SUB"; seg_cap $((c3 - 1)) "$cr" "$C_OK"
  seg_cap $((c3 - 1)) "  Sleep: " "$C_SUB"; seg_cap $((c3 - 1)) "$cs" "$C_VAL"
  card_close "$c3"
  endl

  # Row 4
  card_open "$c1" Load; seg_cap $((c1 - 1)) "$D_LOAD " "$C_VAL"
  [ -z "$D_SPARK_CPU" ] || seg_cap $((c1 - 1)) "${D_SPARK_CPU: -8}" "$C_SPK"
  card_close "$c1"; seg " "
  card_open "$c2" Cache; seg_cap $((c2 - 1)) "${buf_g} GiB" "$C_VAL"; card_close "$c2"; seg " "
  seg "${D_VL} " "$C_BOX"
  seg_cap $((c3 - 1)) "Idle: " "$C_SUB"; seg_cap $((c3 - 1)) "$ci" "$C_VAL"
  seg_cap $((c3 - 1)) "  Stopped: " "$C_SUB"; seg_cap $((c3 - 1)) "$cp" "$C_VAL"
  seg_cap $((c3 - 1)) "  Zombie: " "$C_SUB"; seg_cap $((c3 - 1)) "$cz" "$zc"
  card_close "$c3"
  endl

  # Row 5
  card_open "$c1" Threads; seg_cap $((c1 - 1)) "$D_RUNNABLE" "$C_VAL"; seg_cap $((c1 - 1)) " of $D_THREADS runnable" "$C_SUB"; card_close "$c1"; seg " "
  card_open "$c2" "Swap size"; seg_cap $((c2 - 1)) "${swt_g} GiB" "$C_VAL"; card_close "$c2"; seg " "
  card_open "$c3" Temp; seg_cap $((c3 - 1)) "$temp_str" "$C_VAL"
  if [[ "$D_TEMP" =~ ^[0-9]+$ ]] && [ "$D_W" -ge 120 ]; then
    seg_cap $((c3 - 1)) "  [" "$C_DIM"; neon_bar $((c3 - 1)) "$temp_pct" 10 temp; seg_cap $((c3 - 1)) "]" "$C_DIM"
  fi
  card_close "$c3"
  endl

  # Row 6: card bottom borders
  seg "${D_BL}$(hr_str $((w1 - 2)))${D_BR}" "$C_BOX"; seg " "
  seg "${D_BL}$(hr_str $((w2 - 2)))${D_BR}" "$C_BOX"; seg " "
  seg "${D_BL}$(hr_str $((w3 - 2)))${D_BR}" "$C_BOX"
  endl
}

# card_top END_COL WIDTH TITLE: a card's top edge with its title
card_top() {
  seg_cap $(($1 - 1)) "${D_TL}${D_HR} " "$C_BOX"; seg_cap $(($1 - 1)) "$3" "$C_TITLE"
  seg_cap $(($1 - 1)) " $(hr_str $(($2 - 5 - ${#3})))" "$C_BOX"; seg_cap "$1" "$D_TR" "$C_BOX"
}
# card_open END_COL LABEL: the left wall and a label in a column of its own; card_close END_COL: the right wall
card_open() { local l; printf -v l '%-9s ' "$2"; seg "${D_VL} " "$C_BOX"; seg_cap $(($1 - 1)) "$l" "$C_SUB"; }
card_close() { pad_to $(($1 - 1)); seg "$D_VL" "$C_BOX"; }

draw_meters() {
  local total=0 used=0 avail=0 swt=0 swu=0 swp=0 g1 g2 s1 s2 dpct davail dmount k v
  while IFS='=' read -r k v; do
    case "$k" in
      total_kb) total=$v ;; used_kb) used=$v ;; avail_pct) avail=$v ;;
      swap_total_kb) swt=$v ;; swap_used_kb) swu=$v ;; swap_used_pct) swp=$v ;;
    esac
  done <<< "$D_MEM"
  gib "$used" g1; gib "$total" g2
  meter CPU "$D_CPU" "${CPU_MAX_PCT:-90}" "load $D_LOAD  $D_SPARK_CPU"
  meter RAM "$((100 - ${avail%.*}))" "$((100 - ${MEM_AVAIL_MIN_PCT%.*}))" "$g1 of $g2 GiB  $D_SPARK_RAM"
  if [ "$D_H" -ge 20 ]; then
    gib "$swu" s1; gib "$swt" s2
    meter SWAP "${swp:-0}" "$SWAP_USED_MAX_PCT" "$s1 of $s2 GiB"
    if [ -n "$D_DISK" ]; then
      IFS=$'\t' read -r dpct davail dmount <<< "${D_DISK%%$'\n'*}"
      gib "$davail" g1
      meter DISK "$dpct" "$DISK_USED_MAX_PCT" "$g1 GiB free on $dmount"
    fi
  fi
}

# ---------------------------------------------------------------- side-by-side live tables

# draw_consumer_cell PANE IDX ROW_STR MAX_COL WIDTH IS_SEL
draw_consumer_cell() {
  local pane=$1 idx=$2 row_str=$3 max=$4 w=$5 is_sel=$6
  local inner=$((w - 2)) pid uid cpu mem state rss comm user val_str cmd_w bar_val max_rss=1048576
  seg "${D_VL}" "$C_BOX"
  if [ -z "$row_str" ]; then
    pad_to "$max"
    seg "${D_VL}" "$C_BOX"
    return 0
  fi
  IFS=$'\t' read -r pid uid cpu mem state rss _ _ _ comm <<< "$row_str"
  user=${D_USER[$uid]:-$uid}
  if [ "$pane" = mem ]; then
    size "$rss" val_str
  else
    val_str="${cpu}%"
  fi
  # layout inside cell: " [>]PID(7) USER(9) COMMAND(cmd_w) VAL(5) BAR(3) [KILL][SLEEP]"
  cmd_w=$((inner - 45))
  [ "$cmd_w" -ge 6 ] || cmd_w=6
  local row_col="" kc=$C_SUB pc=$C_SUB wc=$C_SUB
  [ "$is_sel" != 1 ] || { kc=$C_KILL pc=$C_SLEEP wc=$C_WAKE; }
  case "$state" in Z) row_col=$C_BAD ;; T|t) row_col=$C_WARN ;; esac
  if [ "$is_sel" = 1 ]; then
    seg_cap "$max" " $D_PTR" "$C_T"
    row_col=$C_SEL
  else
    seg_cap "$max" "  " ""
  fi
  local line_txt
  printf -v line_txt '%-7s %-9.9s %-*.*s %5s ' "$pid" "$user" "$cmd_w" "$cmd_w" "$comm" "$val_str"
  hit_seg_cap "$max" "$line_txt" "$row_col" row "${pane}|${idx}|${pid}"
  if [ "$pane" = mem ]; then
    [ "${#D_MEM_ROWS[@]}" -gt 0 ] && IFS=$'\t' read -r _ _ _ _ _ max_rss _ <<< "${D_MEM_ROWS[0]}"
    mini_bar "$rss" "${max_rss:-1048576}" 3 "$C_G2"
  else
    bar_val=${cpu%.*}
    mini_bar "${bar_val:-0}" 100 3 "$C_CPU1"
  fi
  seg_cap "$max" " " ""
  hit_seg_cap "$max" "[KILL]" "$kc" kill "$pid"
  if is_held "$pid" || [ "$state" = T ] || [ "$state" = t ]; then
    hit_seg_cap "$max" "[RESUME]" "$wc" sleep "$pid"
  else
    hit_seg_cap "$max" "[PAUSE]" "$pc" sleep "$pid"
  fi
  pad_to "$max"
  seg "${D_VL}" "$C_BOX"
}

draw_live_tables() {
  local room=$1
  local lw=$(( (D_W - 1) / 2 )) rw
  rw=$((D_W - 1 - lw))
  local lc=$((lw - 1)) rc=$((D_W - 1))
  local body_rows=$((room - 3))
  [ "$body_rows" -ge 1 ] || body_rows=1
  D_LIVE_ROWS=$body_rows

  # Top borders
  local lt="Top memory" rt="Top CPU"
  seg_cap "$lc" "${D_TL}${D_HR} " "$C_BOX"; seg_cap "$lc" "$lt" "$C_TITLE"; seg_cap "$lc" " $(hr_str $((lw - 5 - ${#lt})))" "$C_BOX"; seg "$D_TR" "$C_BOX"
  seg " "
  seg_cap "$rc" "${D_TL}${D_HR} " "$C_BOX"; seg_cap "$rc" "$rt" "$C_TITLE"; seg_cap "$rc" " $(hr_str $((rw - 5 - ${#rt})))" "$C_BOX"; seg "$D_TR" "$C_BOX"
  endl

  # Column headers
  local lcmd_w=$((lw - 47)) rcmd_w=$((rw - 47)) lhead rhead
  [ "$lcmd_w" -ge 6 ] || lcmd_w=6
  [ "$rcmd_w" -ge 6 ] || rcmd_w=6
  printf -v lhead '  %-7s %-9s %-*s %5s      %-13s' PID USER "$lcmd_w" COMMAND RSS ACTION
  printf -v rhead '  %-7s %-9s %-*s %5s      %-13s' PID USER "$rcmd_w" COMMAND CPU% ACTION
  seg "$D_VL" "$C_BOX"; seg_cap "$lc" "$lhead" "$C_T"; pad_to "$lc"; seg "$D_VL" "$C_BOX"
  seg " "
  seg "$D_VL" "$C_BOX"; seg_cap "$rc" "$rhead" "$C_T"; pad_to "$rc"; seg "$D_VL" "$C_BOX"
  endl

  # Rows
  local i lrow rrow lsel rsel li ri lfirst=0 rfirst=0
  [ "$D_PANE" != mem ] || [ "$D_PANE_IDX" -lt "$body_rows" ] || lfirst=$((D_PANE_IDX - body_rows + 1))
  [ "$D_PANE" != cpu ] || [ "$D_PANE_IDX" -lt "$body_rows" ] || rfirst=$((D_PANE_IDX - body_rows + 1))
  for ((i = 0; i < body_rows; i++)); do
    li=$((lfirst + i)) ri=$((rfirst + i))
    lrow=${D_MEM_ROWS[li]:-}
    rrow=${D_CPU_ROWS[ri]:-}
    lsel=0 rsel=0
    if [ "$D_PANE" = mem ] && [ "$li" = "$D_PANE_IDX" ] && [ -n "$lrow" ]; then lsel=1; fi
    if [ "$D_PANE" = cpu ] && [ "$ri" = "$D_PANE_IDX" ] && [ -n "$rrow" ]; then rsel=1; fi
    draw_consumer_cell mem "$li" "$lrow" "$lc" "$lw" "$lsel"
    seg " "
    draw_consumer_cell cpu "$ri" "$rrow" "$rc" "$rw" "$rsel"
    endl
  done

  # Bottom borders
  seg "${D_BL}$(hr_str $((lw - 2)))${D_BR}" "$C_BOX"; seg " "
  seg "${D_BL}$(hr_str $((rw - 2)))${D_BR}" "$C_BOX"
  endl
}

# ---------------------------------------------------------------- State Box Grid (F3 Processes)

# quad_info QTYPE TITLE_VAR SHORT_VAR COL_VAR (0 forks)
quad_info() {
  case "$1" in
    R)  printf -v "$2" '%s' "RUNNING / ACTIVE (R)"; printf -v "$3" '%s' "RUNNING / ACTIVE"; printf -v "$4" '%s' "$C_QR" ;;
    S)  printf -v "$2" '%s' "SLEEPING (S)"; printf -v "$3" '%s' "SLEEPING"; printf -v "$4" '%s' "$C_QS" ;;
    I)  printf -v "$2" '%s' "IDLE / KERNEL (I)"; printf -v "$3" '%s' "IDLE / KERNEL"; printf -v "$4" '%s' "$C_QI" ;;
    TZ) printf -v "$2" '%s' "STOPPED / ZOMBIE / ALERT (T/Z)"; printf -v "$3" '%s' "STOPPED / ZOMBIE"; printf -v "$4" '%s' "$C_QTZ" ;;
  esac
}

# draw_card_line KIND CARD_W QTYPE IDX ROW_STR IS_SEL MAX_COL CHR
draw_card_line() {
  local kind=$1 cw=$2 qt=$3 idx=$4 row_str=$5 is_sel=$6 max=$7 chr=$8
  local inner=$((cw - 2)) bcol qcol qt1 qt2
  quad_info "$qt" qt1 qt2 qcol
  if [ "$is_sel" = 1 ]; then bcol=$C_QSEL; else bcol=$qcol; fi
  if [ -z "$row_str" ]; then
    local sp; printf -v sp '%*s' "$cw" ''
    seg_cap "$max" "$sp" ""
    return 0
  fi
  local pid uid cpu mem state rss comm rs title tag act=""
  IFS=$'\t' read -r pid uid cpu mem state rss _ _ _ comm <<< "$row_str"
  size "$rss" rs
  case "$kind" in
    0) seg_cap "$max" "${D_TL}${chr}${D_TR}" "$bcol" ;;
    3) seg_cap "$max" "${D_BL}${chr}${D_BR}" "$bcol" ;;
    1)
      title="$pid $comm"
      if [ "$qt" = TZ ]; then
        if is_held "$pid" || [ "$state" = T ] || [ "$state" = t ]; then title="$pid $comm (STOPPED)"
        elif [ "$state" = Z ]; then title="$pid $comm (ZOMBIE)"
        elif [ "$state" = D ]; then title="$pid $comm (DISK)"
        else title="$pid $comm (ALERT)"; fi
      fi
      local tw=$((inner - 2)) tcol=$C_VAL
      [ "$is_sel" = 0 ] || tcol=$C_QSEL
      [ "$qt" != TZ ] || tcol=$C_KILL
      printf -v title '%-*.*s' "$tw" "$tw" "$title"
      seg_cap "$max" "${D_VL} " "$bcol"
      hit_seg_cap "$max" "$title" "$tcol" card "${qt}|${idx}|${pid}"
      seg_cap "$max" " ${D_VL}" "$bcol" ;;
    2)
      local left_s="$rs" tag_col=$qcol pad_w
      if [ "$qt" = R ] || [ "$cpu" != "0.0" ]; then left_s="${cpu}% ${rs}"; fi
      if [ "$qt" = TZ ]; then
        if is_held "$pid" || [ "$state" = T ] || [ "$state" = t ]; then tag="[RESUME]" act=sleep tag_col=$C_WAKE
        elif [ "$state" = Z ]; then tag="[REAP]" act=kill tag_col=$C_BAD
        else tag="[KILL]" act=kill tag_col=$C_KILL; fi
      else
        tag="[$qt]"
      fi
      local cur=""
      [ "$is_sel" = 0 ] || cur=" $D_FULL"
      local body_w=$((inner - 2))
      local used_w=$((${#left_s} + ${#cur} + ${#tag}))
      pad_w=$((body_w - used_w))
      if [ "$pad_w" -lt 1 ]; then
        left_s=${left_s:0:$((body_w - ${#tag} - 1))}
        cur=""
        pad_w=$((body_w - ${#left_s} - ${#tag}))
        [ "$pad_w" -ge 1 ] || pad_w=1
      fi
      local sp; printf -v sp '%*s' "$pad_w" ''
      seg_cap "$max" "${D_VL} " "$bcol"
      hit_seg_cap "$max" "$left_s" "$C_SUB" card "${qt}|${idx}|${pid}"
      [ -z "$cur" ] || seg_cap "$max" "$cur" "$C_T"
      seg_cap "$max" "$sp" ""
      if [ -n "$act" ]; then
        hit_seg_cap "$max" "$tag" "$tag_col" "$act" "$pid"
      else
        hit_seg_cap "$max" "$tag" "$tag_col" card "${qt}|${idx}|${pid}"
      fi
      seg_cap "$max" " ${D_VL}" "$bcol" ;;
  esac
}

# draw_quad_pair LQ RQ HEIGHT
draw_quad_pair() {
  local lq=$1 rq=$2 qh=$3
  local lw=$(( (D_W - 1) / 2 )) rw
  rw=$((D_W - 1 - lw))
  local lc=$((lw - 1)) rc=$((D_W - 1))
  local cols=$D_GRID_COLS
  local iw1=$((lw - 4)) iw2=$((rw - 4))
  local cw1=$(( (iw1 - (cols - 1)) / cols ))
  local cw2=$(( (iw2 - (cols - 1)) / cols ))
  local chr1 chr2 hrs_top1 hrs_top2 hrs_bot1 hrs_bot2
  hr_var $((cw1 - 2)) chr1
  hr_var $((cw2 - 2)) chr2
  hr_var $((lw - 2)) hrs_bot1
  hr_var $((rw - 2)) hrs_bot2

  local ltitle lshort lcol rtitle rshort rcol
  quad_info "$lq" ltitle lshort lcol
  quad_info "$rq" rtitle rshort rcol
  local lbcol=$lcol rbcol=$rcol
  [ "$D_QBOX" != "$lq" ] || lbcol=$C_QSEL
  [ "$D_QBOX" != "$rq" ] || rbcol=$C_QSEL

  # Top border
  local lf=$((lw - 5 - ${#ltitle})) rf=$((rw - 5 - ${#rtitle}))
  [ "$lf" -ge 1 ] || lf=1
  [ "$rf" -ge 1 ] || rf=1
  hr_var "$lf" hrs_top1; hr_var "$rf" hrs_top2
  seg_cap "$lc" "${D_TL}${D_HR} " "$lbcol"; seg_cap "$lc" "$ltitle" "$lcol"; seg_cap "$lc" " $hrs_top1" "$lbcol"; seg "$D_TR" "$lbcol"
  seg " "
  seg_cap "$rc" "${D_TL}${D_HR} " "$rbcol"; seg_cap "$rc" "$rtitle" "$rcol"; seg_cap "$rc" " $hrs_top2" "$rbcol"; seg "$D_TR" "$rbcol"
  endl

  # Summary line
  local -n lstats="D_Q_STATS_$lq" rstats="D_Q_STATS_$rq"
  local lc_n lcpu lram rc_n rcpu rram
  IFS='|' read -r lc_n lcpu lram <<< "$lstats"
  IFS='|' read -r rc_n rcpu rram <<< "$rstats"
  seg "${D_VL} " "$lbcol"
  seg_cap "$lc" "[ $lshort ] -- $lc_n Procs -- CPU: ${lcpu}% | RAM: $lram" "$lcol"
  pad_to "$lc"; seg "$D_VL" "$lbcol"; seg " "
  seg "${D_VL} " "$rbcol"
  seg_cap "$rc" "[ $rshort ] -- $rc_n Procs -- CPU: ${rcpu}% | RAM: $rram" "$rcol"
  pad_to "$rc"; seg "$D_VL" "$rbcol"
  endl

  # Card rows
  local card_rows=$(( (qh - 3) / 4 ))
  [ "$card_rows" -ge 1 ] || card_rows=1
  local -n larr="D_Q_$lq" rarr="D_Q_$rq"
  local -n lidx="D_Q_IDX_$lq" ridx="D_Q_IDX_$rq"
  local -n loff="D_Q_OFF_$lq" roff="D_Q_OFF_$rq"
  local per_page=$((card_rows * cols))
  [ "$lidx" -ge "$loff" ] || loff=$(((lidx / cols) * cols))
  [ "$lidx" -lt $((loff + per_page)) ] || loff=$((((lidx - per_page) / cols + 1) * cols))
  [ "$ridx" -ge "$roff" ] || roff=$(((ridx / cols) * cols))
  [ "$ridx" -lt $((roff + per_page)) ] || roff=$((((ridx - per_page) / cols + 1) * cols))

  local r k c li ri lrow rrow lsel rsel drawn=0
  for ((r = 0; r < card_rows; r++)); do
    for ((k = 0; k < 4; k++)); do
      seg "${D_VL} " "$lbcol"
      if [ "$r" = 0 ] && [ "$k" = 1 ] && [ "${#larr[@]}" -eq 0 ]; then
        seg_cap "$lc" "no processes in this state" "$C_DIM"
      else
        for ((c = 0; c < cols; c++)); do
          [ "$c" = 0 ] || seg_cap "$lc" " " ""
          li=$((loff + r * cols + c))
          lrow=${larr[li]:-}
          lsel=0; [ "$D_QBOX" = "$lq" ] && [ "$li" = "$lidx" ] && [ -n "$lrow" ] && lsel=1
          draw_card_line "$k" "$cw1" "$lq" "$li" "$lrow" "$lsel" "$lc" "$chr1"
        done
      fi
      pad_to "$lc"; seg "$D_VL" "$lbcol"; seg " "
      seg "${D_VL} " "$rbcol"
      if [ "$r" = 0 ] && [ "$k" = 1 ] && [ "${#rarr[@]}" -eq 0 ]; then
        seg_cap "$rc" "no stopped, zombie, or alert processes" "$C_DIM"
      else
        for ((c = 0; c < cols; c++)); do
          [ "$c" = 0 ] || seg_cap "$rc" " " ""
          ri=$((roff + r * cols + c))
          rrow=${rarr[ri]:-}
          rsel=0; [ "$D_QBOX" = "$rq" ] && [ "$ri" = "$ridx" ] && [ -n "$rrow" ] && rsel=1
          draw_card_line "$k" "$cw2" "$rq" "$ri" "$rrow" "$rsel" "$rc" "$chr2"
        done
      fi
      pad_to "$rc"; seg "$D_VL" "$rbcol"
      endl
      drawn=$((drawn + 1))
    done
  done

  while [ "$drawn" -lt $((qh - 3)) ]; do
    seg "$D_VL" "$lbcol"; pad_to "$lc"; seg "$D_VL" "$lbcol"; seg " "
    seg "$D_VL" "$rbcol"; pad_to "$rc"; seg "$D_VL" "$rbcol"; endl
    drawn=$((drawn + 1))
  done

  # Bottom border
  seg "${D_BL}$hrs_bot1${D_BR}" "$lbcol"; seg " "
  seg "${D_BL}$hrs_bot2${D_BR}" "$rbcol"
  endl
}

draw_processes_grid() {
  local room=$1
  D_GRID_COLS=3
  [ "$D_W" -ge 108 ] || D_GRID_COLS=2
  local top_h=$((room / 2)) bot_h
  bot_h=$((room - top_h))
  draw_quad_pair R S "$top_h"
  draw_quad_pair I TZ "$bot_h"
}

# ---------------------------------------------------------------- full process table (F3 Processes, or narrow main)

draw_processes() {
  local room=$1 i first=0 pid uid cpu mem state rss comm user word rs row head wide=0 c="CPU%" m="MEM%" p="PID" n="COMMAND" color act_col=0
  [ "$D_W" -lt 72 ] || wide=1
  [ "$D_W" -lt 90 ] || act_col=1
  case "$D_SORT" in cpu) c+=$D_DOWN ;; mem) m+=$D_DOWN ;; pid) p+=$D_DOWN ;; name) n+=$D_DOWN ;; esac
  if [ "$act_col" = 1 ]; then
    printf -v head '  %-7s %-9s %6s %6s %6s  %-9s %-22s %s' "$p" USER "$c" "$m" RAM STATE "$n" ACTION
  elif [ "$wide" = 1 ]; then
    printf -v head '  %-7s %-10s %6s %6s %6s  %-9s %s' "$p" USER "$c" "$m" RAM STATE "$n"
  else
    printf -v head '  %-7s %-8s %6s %6s  %-9s %s' "$p" USER "$c" "$m" STATE "$n"
  fi
  line "$head" "$C_T"
  room=$((room - 1))
  [ "$room" -ge 1 ] || room=1
  [ "$D_SEL" -lt "$room" ] || first=$((D_SEL - room + 1))
  D_FIRST=$first D_SHOWN=0
  for ((i = first; i < ${#D_ROWS[@]} && i < first + room; i++)); do
    IFS=$'\t' read -r pid uid cpu mem state rss _ _ _ comm <<< "${D_ROWS[i]}"
    user=${D_USER[$uid]:-$uid}
    state_word "$state" word
    size "$rss" rs
    if [ "$act_col" = 1 ]; then
      printf -v row '%-7s %-9.9s %6s %6s %6s  %-9s %-22.22s ' "$pid" "$user" "$cpu" "$mem" "$rs" "$word" "$comm"
    elif [ "$wide" = 1 ]; then
      printf -v row '%-7s %-10.10s %6s %6s %6s  %-9s %s' "$pid" "$user" "$cpu" "$mem" "$rs" "$word" "$comm"
    else
      printf -v row '%-7s %-8.8s %6s %6s  %-9s %s' "$pid" "$user" "$cpu" "$mem" "$word" "$comm"
    fi
    color=""
    case "$state" in R) color=$C_OK ;; Z) color=$C_BAD ;; T|t) color=$C_WARN ;; esac
    if [ "$i" = "$D_SEL" ]; then
      hit_seg "$D_PTR $row" "$C_SEL" pick "$pid"
    else
      hit_seg "  $row" "$color" pick "$pid"
    fi
    if [ "$act_col" = 1 ]; then
      local kc=$C_SUB pc=$C_SUB wc=$C_SUB
      [ "$i" != "$D_SEL" ] || { kc=$C_KILL pc=$C_SLEEP wc=$C_WAKE; }
      hit_seg "[KILL]" "$kc" kill "$pid"
      if is_held "$pid" || [ "$state" = T ] || [ "$state" = t ]; then
        hit_seg "[RESUME]" "$wc" sleep "$pid"
      else
        hit_seg "[PAUSE]" "$pc" sleep "$pid"
      fi
    fi
    if [ "$i" = "$D_SEL" ]; then endl "$C_SEL"; else endl; fi
    D_SHOWN=$((D_SHOWN + 1))
  done
  [ "${#D_ROWS[@]}" -gt 0 ] || line "  no process matches (Esc clears the search and filter)" "$C_DIM"
}

draw_details() {
  line " Process $D_SEL_PID" "$C_T"
  text_lines "$D_DETAIL" $(($1 - 1))
}

draw_alerts() {
  local room=$1 row time rule sev pid comm detail sent color
  local -a ev=()
  if [ -s "$STATE_DIR/held" ]; then
    line " Paused by you: $(held_text)" "$C_WARN"
    room=$((room - 1))
  fi
  local pw=8
  [ "$D_W" -lt 100 ] || pw=15
  line " $(printf '%-19s %-14s %-*s %s' TIME WHAT "$pw" PROCESS DETAIL)" "$C_T"
  [ -s "$STATE_DIR/events.csv" ] || { line " no alerts yet" "$C_DIM"; return 0; }
  # the same alert repeating every sample is one line, newest first
  mapfile -t ev < <(tail -n +2 "$STATE_DIR/events.csv" | tail -n 500 | tac | awk -F, '
    function out() { printf "%s,%s,%s,%s,%s,%s%s,\n", f[1], f[2], f[3], f[4], f[5], f[6], (n > 1 ? " (x" n "; sent " sent ")" : "") }
    { k = $2 FS $4 FS $5 }
    n && k == prev { n++; sent += $7; next }
    { if (n) out(); prev = k; split($0, f, ","); n = 1; sent = $7 }
    END { if (n) out() }')
  dash_clamp "$D_TOP" "${#ev[@]}" D_TOP
  for row in "${ev[@]:D_TOP:room-1}"; do
    IFS=, read -r time rule sev pid comm detail sent <<< "$row"
    [ -n "$time" ] || continue
    color=""
    case "$sev" in high) color=$C_BAD ;; medium) color=$C_WARN ;; low) color=$C_DIM ;; esac
    printf -v row ' %-19s %-14s %-*.*s %s' "${time/T/ }" "$rule" "$pw" "$pw" "$comm" "$detail"
    line "$row" "$color"
  done
}

draw_settings() {
  local room=$1 i key group label unit val mark last="" first=0 n=${#DASH_SETTINGS[@]}
  local -a rows=()
  local sel=0
  for ((i = 0; i < n; i++)); do
    IFS='|' read -r key group label unit _ <<< "${DASH_SETTINGS[i]}"
    if [ "$group" != "$last" ]; then rows+=("G|$group"); last=$group; fi
    val=${!key:-}
    case "$unit" in
      toggle) if [ "$val" = 1 ]; then val="[ON ]"; else val="[off]"; fi ;;
      secret) if [ -n "$val" ]; then val="set (hidden)"; else val="not set"; fi ;;
      text) val=${val:-not set} ;;
      choice) ;;
      *) if [ "$i" = "$D_SET" ] && [ "$D_EDIT" = 1 ]; then val="< ${D_VAL}_ > $unit"; else val="$val $unit"; fi ;;
    esac
    [ "$i" != "$D_SET" ] || sel=${#rows[@]}
    printf -v mark '%-24s %s' "$label" "$val"
    rows+=("$i|$mark")
  done
  [ "$sel" -lt "$room" ] || first=$((sel - room + 1))
  for ((i = first; i < ${#rows[@]} && i < first + room; i++)); do
    mark=${rows[i]%%|*} val=${rows[i]#*|}
    if [ "$mark" = G ]; then line " $val" "$C_T"
    elif [ "$mark" = "$D_SET" ]; then seg "  $D_PTR $val" "$C_SEL"; endl "$C_SEL"
    else line "    $val"; fi
  done
}

draw_actions() {
  local i hot id name help state
  line " Choose with $D_ARROWS and press Enter, or press the letter (6 for Report)" "$C_DIM"
  for ((i = 0; i < ${#DASH_ACTIONS[@]} && i < $1 - 1; i++)); do
    IFS='|' read -r hot id name help <<< "${DASH_ACTIONS[i]}"
    state=""
    case "$id" in sampling) state="now $D_SAMPLING" ;; bot) state="now $D_BOT" ;; esac
    printf -v name '%s  %-22s %-9s' "$hot" "$name" "$state"
    if [ "$i" = "$D_ACT" ]; then seg "  $D_PTR $name" "$C_SEL"; endl "$C_SEL"; else line "    $name"; fi
  done
}

# keys "key|label"...: the bottom line
keys() {
  local k i reserve=0
  for k in "${@: -2}"; do reserve=$((reserve + ${#k} + 4)); done
  for ((i = 1; i <= $#; i++)); do
    k=${!i}
    [ "$i" -gt $(($# - 2)) ] || [ $((D_N + ${#k} + 4 + reserve)) -le "$D_W" ] || continue
    seg " [${k%%|*}] " "$C_KEY"; seg "${k#*|} " "$C_SUB"
  done
  endl
}

# context: one line that explains the current selection
draw_context() {
  local pid ppid threads nice comm help row=""
  case "$D_VIEW" in
    main|processes)
      if [ -n "$D_SEL_PID" ]; then
        local r
        for r in "${D_ROWS[@]}"; do [ "${r%%$'\t'*}" != "$D_SEL_PID" ] || { row=$r; break; }; done
      fi
      local shown="show: $D_FILTER  sort: $D_SORT${D_SEARCH:+  search: $D_SEARCH}"
      [ "$D_VIEW" != main ] || ! dash_wide || shown="show: $D_FILTER${D_SEARCH:+  search: $D_SEARCH}"
      if [ -z "$row" ]; then
        if [ "${#D_ROWS[@]}" -eq 0 ]; then line " no process matches | $shown  (Esc clears)" "$C_WARN"; else line ""; fi
        return 0
      fi
      IFS=$'\t' read -r pid _ _ _ _ _ ppid threads nice comm <<< "$row"
      local mode_label=""
      if [ "$D_VIEW" = processes ]; then
        if dash_grid; then
          mode_label=" | View: State Box Grid"
        else
          mode_label=" | View: Table"
        fi
      fi
      line " Selected PID $pid ($comm) | parent $ppid | $threads threads | $shown$mode_label" "$C_DIM" ;;
    settings) IFS='|' read -r _ _ _ _ _ help <<< "${DASH_SETTINGS[D_SET]}"; line " $help" "$C_DIM" ;;
    actions) IFS='|' read -r _ _ _ help <<< "${DASH_ACTIONS[D_ACT]}"; line " $help" "$C_DIM" ;;
    *) line "" ;;
  esac
}

draw_body() {
  local room=$1
  case "$D_VIEW" in
    main)
      if dash_wide; then draw_live_tables "$room"
      else draw_processes "$room"; fi ;;
    processes)
      if dash_grid; then draw_processes_grid "$room"
      else draw_processes "$room"; fi ;;
    details) draw_details "$room" ;;
    alerts) draw_alerts "$room" ;;
    settings) draw_settings "$room" ;;
    report) [ -n "$D_REPORT" ] || D_REPORT=$(report_build 2>/dev/null)
      text_lines "$D_REPORT" "$room" ;;
    actions) draw_actions "$room" ;;
    help) text_lines "$DASH_HELP" "$room" ;;
  esac
}

dash_draw() {
  D_FRAME=$C_0 D_LINES=0 D_L="" D_N=0 D_HITS=()
  if [ "$D_W" -lt 60 ] || [ "$D_H" -lt 16 ]; then
    line "window too small: make it at least 60x16 (q quits)"
    return 0
  fi
  dash_logo_size
  draw_header
  draw_banner
  draw_alert_box
  draw_tabs
  if [ "$D_VIEW" = main ] && dash_wide; then
    draw_cards
  elif [ "$D_VIEW" = main ]; then
    draw_meters
    [ "$D_H" -lt 22 ] || rule
  elif [ "$D_VIEW" = processes ] && dash_grid; then
    :
  else
    [ "$D_H" -lt 20 ] || rule
  fi
  # body, then 3 lines: context, message, keys
  local room=$((D_H - 1 - D_LINES - 3))
  [ "$room" -ge 1 ] || room=1
  if [ "${D_TRANS:-0}" -gt 0 ] && [ "$room" -gt 4 ]; then
    local reveal=$(( (room * (4 - D_TRANS)) / 4 ))
    [ "$reveal" -ge 4 ] || reveal=4
    local saved_frame=$D_FRAME saved_lines=$D_LINES
    draw_body "$room"
    local body=${D_FRAME#"$saved_frame"} kept="" line_i=0 ln
    while IFS= read -r ln; do
      [ "$line_i" -lt "$reveal" ] || break
      kept+="$ln"$'\n'
      line_i=$((line_i + 1))
    done <<< "$body"
    D_FRAME="$saved_frame$kept"
    D_LINES=$((saved_lines + line_i))
  else
    draw_body "$room"
  fi
  while [ "$D_LINES" -lt $((D_H - 4)) ]; do line ""; done
  if [ -n "$D_ASK" ]; then
    line " $D_ASK_TEXT " "$C_ASK"
    if [ "$D_CHOICE" = 0 ]; then
      hit_seg " [ No ] " "$C_SEL" ask n; hit_seg "   Yes   " "$C_DIM" ask y
    else
      hit_seg "   No   " "$C_DIM" ask n; hit_seg " [ Yes ] " "$C_SEL" ask y
    fi
    endl
    keys "$D_LR|choose" "enter|confirm" "y|yes" "n|no"
    return 0
  fi
  draw_context
  line " $D_MSG" "$C_WARN"
  if [ "$D_EDIT" = 1 ]; then keys "$D_LR|change" "0-9|type" "enter|save" "esc|cancel"; return 0; fi
  case "$D_VIEW" in
    main)
      if dash_wide; then
        keys "$D_ARROWS|Select" "$D_LR|Screen" "Enter|Inspect" "k|Kill" "z|Pause" "p|Freeze" "/|Search" "f|Filter" "T|Theme" "h|Help" "q|Quit"
      else
        keys "enter|Inspect" "k|Kill" "z|Pause" "/|Search" "s|Sort" "f|Filter" "h|Help" "q|Quit"
      fi ;;
    processes)
      if dash_grid; then
        keys "$D_ARROWS|Select" "$D_LR|Screen" "Tab|Box" "Enter|Inspect" "k|Kill" "z|Pause" "s|Sort" "v|View Mode" "h|Help" "q|Quit"
      else
        keys "$D_ARROWS|Select" "Enter|Inspect" "k|Kill" "z|Pause" "p|Freeze" "/|Search" "s|Sort" "v|View Mode" "h|Help" "q|Quit"
      fi ;;
    details) keys "k|Kill" "z|Pause" "$D_ARROWS|Scroll" "left|Back" ;;
    settings) keys "$D_ARROWS|Pick" "$D_LR|Screen" "Enter|Change" "Space|On/Off" "r|Default" "q|Back" ;;
    actions) keys "$D_ARROWS|Pick" "$D_LR|Screen" "Enter|Run" "6|Report" "q|Back" ;;
    report) keys "r|Send now" "$D_ARROWS|Scroll" "$D_LR|Screen" "q|Back" ;;
    *) keys "$D_ARROWS|Scroll" "$D_LR|Screen" "q|Back" ;;
  esac
}

# dash_alert_line MEM TOP_MEM CPU_PCT ZOMBIES DISK -> one-line summary of the current problem, or "none"
dash_alert_line() {
  local mem="$1" top_mem="$2" cpu_pct="$3" zombies="$4" disk="${5:-}"
  local avail_pct swap_pct swap_total zpid zppid zcomm zpcomm tpid tkb tcomm
  if [ -n "$zombies" ]; then
    IFS=$'\t' read -r zpid zppid zcomm zpcomm <<< "${zombies%%$'\n'*}"
    printf 'zombie pid %s (%s), parent %s (%s)\n' "$zpid" "$zcomm" "$zppid" "$zpcomm"
    return 0
  fi
  avail_pct=$(kv_get avail_pct "$mem")
  if [ -n "$avail_pct" ] && num_lt "$avail_pct" "${MEM_AVAIL_MIN_PCT:-10}"; then
    printf 'low memory: %s%% available (below %s%%)\n' "$avail_pct" "${MEM_AVAIL_MIN_PCT:-10}"
    return 0
  fi
  swap_total=$(kv_get swap_total_kb "$mem")
  swap_pct=$(kv_get swap_used_pct "$mem")
  if [ "${swap_total:-0}" -gt 0 ] 2>/dev/null && [ -n "$swap_pct" ] && num_gt "$swap_pct" "${SWAP_USED_MAX_PCT:-50}"; then
    printf 'swap pressure: %s%% used (above %s%%)\n' "$swap_pct" "${SWAP_USED_MAX_PCT:-50}"
    return 0
  fi
  if [ -n "$cpu_pct" ] && num_gt "$cpu_pct" "${CPU_MAX_PCT:-90}"; then
    printf 'high cpu: %s%% (above %s%%)\n' "$cpu_pct" "${CPU_MAX_PCT:-90}"
    return 0
  fi
  local dpct dmount
  IFS=$'\t' read -r dpct _ dmount <<< "${disk%%$'\n'*}"
  if [ -n "$dpct" ] && num_gt "$dpct" "${DISK_USED_MAX_PCT:-90}"; then
    printf 'disk almost full: %s is %s%% used\n' "$dmount" "$dpct"
    return 0
  fi
  IFS=$'\t' read -r tpid tkb tcomm <<< "${top_mem%%$'\n'*}"
  if [[ "${tkb:-}" =~ ^[0-9]+$ ]] && [ "$tkb" -gt $((${PROC_RSS_MAX_MB:-2048} * 1024)) ]; then
    printf 'ram hog: pid %s (%s) uses %d MiB\n' "$tpid" "$tcomm" $((tkb / 1024))
    return 0
  fi
  printf 'none\n'
}
