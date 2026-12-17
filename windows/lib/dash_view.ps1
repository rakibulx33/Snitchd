# snitchd terminal dashboard drawing (Windows PowerShell port).

$script:ESC = [char]27

$script:DashSettings = @(
  @('MEM_AVAIL_MIN_PCT', 'Alert limits', 'Free RAM below', '%', '1', 'Alert when less than this much of the RAM is free.'),
  @('SWAP_USED_MAX_PCT', 'Alert limits', 'Swap above', '%', '5', 'Alert when swap is fuller than this.'),
  @('CPU_MAX_PCT', 'Alert limits', 'CPU above', '%', '5', 'Alert when the CPU stays above this for two samples.'),
  @('DISK_USED_MAX_PCT', 'Alert limits', 'Disk above', '%', '1', 'Alert when a local disk is fuller than this.'),
  @('PROC_RSS_MAX_MB', 'Alert limits', 'One process above', 'MiB', '256', 'Alert when a single process uses more RAM than this.'),
  @('LEFTOVER_CPU_PCT', 'Alert limits', 'Leftover CPU above', '%', '1', 'A program left by a closed terminal is reported above this.'),
  @('LEFTOVER_RSS_MB', 'Alert limits', 'Leftover RAM above', 'MiB', '50', '...or when it holds more memory than this.'),
  @('SAMPLE_INTERVAL_MIN', 'Timing', 'Check every', 'min', '1', 'How often a sample is taken (1-59). Updates the scheduled task.'),
  @('ALERT_COOLDOWN_MIN', 'Timing', 'Repeat an alert after', 'min', '15', 'The same alert is not sent again before this.'),
  @('DAILY_REPORT_HOUR', 'Timing', 'Daily report after', 'h', '1', 'Hour of the day (0-23) for the summary.'),
  @('TELEGRAM_ENABLED', 'Telegram', 'Send to Telegram', 'toggle', '', 'Send alerts to your Telegram bot.'),
  @('TELEGRAM_BOT_TOKEN', 'Telegram', 'Bot token', 'secret', '', 'From @BotFather. Typed hidden. Enter - to remove.'),
  @('TELEGRAM_CHAT_ID', 'Telegram', 'Chat id', 'text', '', 'The number after "chat":{"id": in getUpdates.'),
  @('EMAIL_ENABLED', 'Email', 'Send email', 'toggle', '', 'Also send alerts by email (needs msmtp).'),
  @('EMAIL_TO', 'Email', 'Email address', 'text', '', 'Where the email goes.'),
  @('HEARTBEAT_URL', 'Watchdog', 'Heartbeat URL', 'secret', '', 'https address pinged after each sample. Enter - to remove.'),
  @('DASH_THEME', 'Look', 'Colour theme', 'choice', '', 'Colours of this dashboard. Space or Enter picks the next one; the T key does too.')
)
$script:DashTabs = @('F1 Live', 'F2 History', 'F3 Processes', 'F4 Settings', 'F5 Control')
$script:DashViews = @('main', 'alerts', 'processes', 'settings', 'actions', 'report', 'help')
$script:DashActions = @(
  @('o', 'sampling', 'Sampling', 'Switch the regular checks on or off.'),
  @('n', 'sample', 'Take a sample now', 'Check everything once and send any alert that is due.'),
  @('t', 'test', 'Send a test alert', 'See that Telegram or email works.'),
  @('r', 'report', "Send today's report", 'The daily summary, right now.'),
  @('b', 'bot', 'Telegram control', 'Answer commands from your phone.'),
  @('u', 'resume', 'Resume all paused', 'Let every paused process run again.'),
  @('c', 'health', 'Check the watchdog', 'Is sampling still running?')
)
$script:DashFilterHelp = if (Test-IsWindowsPlatform) { 'all, mine, orphans, paused' } else { 'all, mine, zombies, orphans, paused' }
$script:DashHelp = @"
Navigation
  F1-F5 / 1-5       switch screen (6 = Report, h / ? = Help)
  F6 / p            freeze or unfreeze the screen
  F7                refresh immediately
  left / right      previous or next screen
  Tab / Shift-Tab   next or previous screen   (grid: next box)
  up / down         select a row or card      (also PgUp / PgDn)
  Enter             inspect process / change setting / run action
  q, Esc            back to Live (q on Live quits)

Process Actions (Live & Processes)
  k / [KILL]        kill selected process (asks first; terminate then force kill)
  z / [PAUSE]       pause a process (suspend), or [RESUME] it
  s                 sort: CPU, memory, PID, name   (tables and grid)
  v                 Processes: state boxes or table
  f                 filter: $script:DashFilterHelp
  /                 search by name or PID (Esc clears)

Settings
  Enter             open a number: arrows change or type, Enter saves, Esc cancels
  space             on / off          + / -   adjust          r   restore default
"@

$script:DashMark = @(
  '.#..............',
  '.##.............',
  '.###............',
  '.####...........',
  '.######.........',
  '##########......',
  '##>>########....',
  '###>>#########..',
  '####>>#########.',
  '###>>##########.',
  '##>>###>>>>###..',
  '#############...',
  '#########.......',
  '#########.......',
  '#########.......',
  '########........'
)
$script:DashMarkSmall = @(
  '.#......',
  '.##.....',
  '#####...',
  '#>####..',
  '##>#####',
  '#>#>>>#.',
  '#####...',
  '####....'
)
$script:DashWord = @(
  '.........................................',
  '.wwww.ww..ww.ww.wwwwww..wwww.ww..ww.wwww.',
  'ww....www.ww.ww...ww...ww....ww..ww.ww.ww',
  '.www..ww.www.ww...ww...ww....wwwwww.ww.ww',
  '...ww.ww..ww.ww...ww...ww....ww..ww.ww.ww',
  'wwww..ww..ww.ww...ww....wwww.ww..ww.wwww.'
)
$script:DashWordSmall = @(
  '................................',
  '.www.w..w.www.www..www.w..w.www.',
  'w....ww.w..w...w..w....w..w.w..w',
  '.ww..w.ww..w...w..w....wwww.w..w',
  '...w.w..w..w...w..w....w..w.w..w',
  'www..w..w.www..w...www.w..w.www.'
)
$script:DashTagline = 'Automated process watchdog for Windows'

# name, then 11 colours: background text muted border accent ok warn bad alert selection brand
$script:DashThemes = @(
  'snitchd 0e0b16 e9e6f2 9a93ad 3a3150 28d9e8 3ddc84 ffb84d ff5c6c ff8a3d 35205c a866ff',
  'dracula 282a36 f8f8f2 8b93b8 44475a 8be9fd 50fa7b f1fa8c ff5555 ffb86c 44475a bd93f9',
  'nord 2e3440 eceff4 9aa5b8 4c566a 88c0d0 a3be8c ebcb8b bf616a d08770 434c5e b48ead',
  'gruvbox 282828 ebdbb2 a89984 504945 83a598 b8bb26 fabd2f fb4934 fe8019 504945 d3869b',
  'catppuccin 1e1e2e cdd6f4 a6adc8 45475a 89dceb a6e3a1 f9e2af f38ba8 fab387 45475a cba6f7',
  'tokyonight 1a1b26 c0caf5 9aa5ce 3b4261 7dcfff 9ece6a e0af68 f7768e ff9e64 33467c bb9af7'
)

function Get-NearColor {
  param([int]$R, [int]$G, [int]$B)
  $ri = if ($R -lt 48) { 0 } elseif ($R -lt 115) { 1 } else { [int][math]::Floor(($R - 35) / 40) }
  $gi = if ($G -lt 48) { 0 } elseif ($G -lt 115) { 1 } else { [int][math]::Floor(($G - 35) / 40) }
  $bi = if ($B -lt 48) { 0 } elseif ($B -lt 115) { 1 } else { [int][math]::Floor(($B - 35) / 40) }
  $cr = if ($ri -ne 0) { 55 + 40 * $ri } else { 0 }
  $cg = if ($gi -ne 0) { 55 + 40 * $gi } else { 0 }
  $cb = if ($bi -ne 0) { 55 + 40 * $bi } else { 0 }
  $gl = [int][math]::Floor(($R + $G + $B) / 3) - 3
  if ($gl -lt 0) { $gl = 0 }
  $gl = [int][math]::Floor($gl / 10)
  if ($gl -gt 23) { $gl = 23 }
  $gv = 8 + 10 * $gl
  $cd = ($R - $cr) * ($R - $cr) + ($G - $cg) * ($G - $cg) + ($B - $cb) * ($B - $cb)
  $gd = ($R - $gv) * ($R - $gv) + ($G - $gv) * ($G - $gv) + ($B - $gv) * ($B - $gv)
  if ($gd -lt $cd) { return 232 + $gl }
  return 16 + 36 * $ri + 6 * $gi + $bi
}

function Get-SgrCode {
  param([string]$Hex, [int]$Layer)
  $h = $Hex.TrimStart('#')
  $r = [Convert]::ToInt32($h.Substring(0, 2), 16)
  $g = [Convert]::ToInt32($h.Substring(2, 2), 16)
  $b = [Convert]::ToInt32($h.Substring(4, 2), 16)
  if ($script:D.True) { return ('{0};2;{1};{2};{3}' -f $Layer, $r, $g, $b) }
  $near = Get-NearColor $r $g $b
  return ('{0};5;{1}' -f $Layer, $near)
}

function Invoke-DashPixels {
  param([string[]]$Rows)
  if ($Rows.Count % 2 -ne 0) { $Rows += '' }
  $out = New-Object System.Collections.Generic.List[string]
  for ($y = 0; $y -lt $Rows.Count; $y += 2) {
    $top = $Rows[$y]
    $bot = if ($y + 1 -lt $Rows.Count) { $Rows[$y + 1] } else { '' }
    $sb = New-Object System.Text.StringBuilder
    $cur = ''
    for ($x = 0; $x -lt $top.Length; $x++) {
      $t = if ($x -lt $top.Length) { $top.Substring($x, 1) } else { '.' }
      $b = if ($x -lt $bot.Length) { $bot.Substring($x, 1) } else { '.' }
      if (-not $script:C_0) {
        if ($t -eq '>') { $t = '.' } elseif ($t -ne '.') { $t = '#' }
        if ($b -eq '>') { $b = '.' } elseif ($b -ne '.') { $b = '#' }
      }
      if ($t -eq '.' -and $b -eq '.') { $ch = ' '; $new = '' }
      elseif ($t -eq $b) { $ch = '█'; $new = [string]$script:D.PXF[$t] }
      elseif ($t -eq '.') { $ch = '▄'; $new = [string]$script:D.PXF[$b] }
      elseif ($b -eq '.') { $ch = '▀'; $new = [string]$script:D.PXF[$t] }
      else { $ch = '▀'; $new = [string]$script:D.PXF[$t] + [string]$script:D.PXB[$b] }
      if ($script:C_0 -and $new -ne $cur) {
        [void]$sb.Append($script:C_0)
        if ($new) { [void]$sb.Append($script:ESC + '[' + $new.TrimEnd(';') + 'm') }
        $cur = $new
      }
      [void]$sb.Append($ch)
    }
    if ($script:C_0) { [void]$sb.Append($script:C_0) }
    $out.Add($sb.ToString())
  }
  return $out.ToArray()
}

function Update-DashLogo {
  $D = $script:D
  $D.Logo = @(Invoke-DashPixels $script:DashMark)
  $D.LogoSmall = @(Invoke-DashPixels $script:DashMarkSmall)
  $D.LogoWord = @(Invoke-DashPixels $script:DashWord)
  $D.LogoWordSmall = @(Invoke-DashPixels $script:DashWordSmall)
  $D.LogoW = $script:DashMark[0].Length
  $D.LogoSmallW = $script:DashMarkSmall[0].Length
  $D.LogoWordW = $script:DashWord[0].Length
  $D.LogoWordSmallW = $script:DashWordSmall[0].Length
}

function Update-DashTheme {
  $D = $script:D
  $noColor = ($env:SNITCHD_DASH_COLOR -eq '0') -or ($env:NO_COLOR) -or ($D.Color -eq $false)
  if ($noColor) {
    foreach ($v in @('C_0','C_T','C_DIM','C_OK','C_WARN','C_BAD','C_SEL','C_BAR','C_TAB','C_KEY','C_ALERT','C_ASK','C_BOX','C_TITLE','C_LOGO_FG','C_LOGO_CUT','C_LIVE','C_KILL','C_SLEEP','C_WAKE','C_SUB','C_VAL','C_G1','C_G2','C_G3','C_G4','C_CPU1','C_CPU2','C_SPK','C_QR','C_QS','C_QI','C_QTZ','C_QSEL')) {
      Set-Variable -Scope Script -Name $v -Value ''
    }
    $script:C_0 = ''
    $D.LivePal = @('', '', '', '', '', '')
    $D.PXF = @{}
    $D.PXB = @{}
    Update-DashLogo
    return
  }
  $themeName = Get-Cfg 'DASH_THEME'
  if (-not $themeName) { $themeName = 'snitchd' }
  $row = $null
  foreach ($r in $script:DashThemes) {
    $parts = $r -split '\s+'
    if ($parts[0] -eq $themeName) { $row = $parts; break }
  }
  if (-not $row) { $row = $script:DashThemes[0] -split '\s+' }
  $term = [string]$env:COLORTERM
  $D.True = ($term -match 'truecolor|24bit') -or ($env:WT_SESSION -ne $null -and $env:WT_SESSION -ne '') -or ([string]$env:TERM -match 'truecolor|24bit|direct')
  $bgf = Get-SgrCode $row[1] 38; $bgb = Get-SgrCode $row[1] 48
  $fgf = Get-SgrCode $row[2] 38; $sub = Get-SgrCode $row[3] 38; $box = Get-SgrCode $row[4] 38
  $acc = Get-SgrCode $row[5] 38; $accb = Get-SgrCode $row[5] 48
  $ok = Get-SgrCode $row[6] 38; $warn = Get-SgrCode $row[7] 38; $warnb = Get-SgrCode $row[7] 48
  $bad = Get-SgrCode $row[8] 38; $alert = Get-SgrCode $row[9] 38; $selb = Get-SgrCode $row[10] 48
  $brand = Get-SgrCode $row[11] 38; $brandb = Get-SgrCode $row[11] 48
  $E = $script:ESC
  $script:C_0 = "${E}[0;${fgf};${bgb}m"
  $script:C_T = "${E}[1;${acc}m"
  $script:C_KEY = $script:C_T
  $script:C_QSEL = $script:C_T
  $script:C_DIM = "${E}[${sub}m"
  $script:C_SUB = $script:C_DIM
  $script:C_VAL = "${E}[${fgf}m"
  $script:C_TITLE = "${E}[1;${fgf}m"
  $script:C_OK = "${E}[${ok}m"
  $script:C_WARN = "${E}[${warn}m"
  $script:C_BAD = "${E}[1;${bad}m"
  $script:C_ALERT = "${E}[${alert}m"
  $script:C_BOX = "${E}[${box}m"
  $script:C_SEL = "${E}[1;${fgf};${selb}m"
  $script:C_TAB = "${E}[1;${bgf};${accb}m"
  $script:C_ASK = "${E}[1;${bgf};${warnb}m"
  $script:C_LOGO_FG = "${E}[${brand}m"
  $script:C_LOGO_CUT = "${E}[${bgf};${brandb}m"
  $script:C_LIVE = $script:C_BAD
  $script:C_KILL = "${E}[1;${alert}m"
  $script:C_SLEEP = $script:C_T
  $script:C_WAKE = $script:C_WARN
  $script:C_G1 = $script:C_WARN
  $script:C_G2 = "${E}[${acc}m"
  $script:C_G3 = $script:C_LOGO_FG
  $script:C_G4 = $script:C_ALERT
  $script:C_CPU1 = $script:C_OK
  $script:C_CPU2 = $script:C_G2
  $script:C_SPK = $script:C_LOGO_FG
  $script:C_QR = $script:C_OK
  $script:C_QS = $script:C_G2
  $script:C_QI = $script:C_LOGO_FG
  $script:C_QTZ = $script:C_ALERT
  $D.LivePal = @($script:C_BAD, $script:C_ALERT, $script:C_BAD, $script:C_BAD, $script:C_ALERT, $script:C_BAD)
  $D.PXF = @{ '#' = ($brand + ';'); '>' = ($acc + ';'); 'w' = ($fgf + ';') }
  $D.PXB = @{ '#' = ($brandb + ';'); '>' = ($accb + ';'); 'w' = ($bgb + ';') }
  Update-DashLogo
}

function Initialize-DashView {
  $D = $script:D
  $utf = $false
  $enc = ''
  try { $enc = [Console]::OutputEncoding.WebName } catch { }
  $loc = (@($env:LC_ALL, $env:LC_CTYPE, $env:LANG) | Where-Object { $_ }) -join ' '
  if ($enc -match 'utf-?8' -or $loc -match 'utf-?8' -or $env:WT_SESSION) { $utf = $true }
  $D.UTF = $utf
  if ($utf) {
    $D.Full = '█'; $D.Seg = '▊'; $D.Empty = '░'; $D.Sparks = '▁ ▂ ▃ ▄ ▅ ▆ ▇ █'; $D.Arrows = '↑↓'; $D.LR = '←→'
    $D.SubBlocks = @('', '▏', '▎', '▍', '▌', '▋', '▊', '▊')
    $D.HR = '─'; $D.VL = '│'; $D.TL = '╭'; $D.TR = '╮'; $D.BL = '╰'; $D.BR = '╯'
    $D.PTR = '▶'; $D.DOT = '●'; $D.OKM = '✓'; $D.DOWN = '▼'; $D.DEG = '°C'
  } else {
    $D.Full = '#'; $D.Seg = '#'; $D.Empty = '.'; $D.Sparks = '_ . - = + * % #'; $D.Arrows = 'up/down'; $D.LR = 'left/right'
    $D.SubBlocks = @('', '.', '.', '-', '-', '=', '#', '#')
    $D.HR = '-'; $D.VL = '|'; $D.TL = '+'; $D.TR = '+'; $D.BL = '+'; $D.BR = '+'
    $D.PTR = '>'; $D.DOT = '*'; $D.OKM = 'ok'; $D.DOWN = 'v'; $D.DEG = 'C'
  }
  Update-DashTheme
  $D.SparkArr = @($D.Sparks -split ' ')
  $D.HeldSet = ''
}

# ---------------------------------------------------------------- frame helpers

function Seg {
  param([string]$Text, [string]$Color = '')
  $D = $script:D
  $lim = $D.W - $D.Col
  if ($lim -le 0) { return }
  $t = if ($Text.Length -gt $lim) { $Text.Substring(0, $lim) } else { $Text }
  $D.Col += $t.Length
  if ($Color) { $D.Line += $Color + $t + $script:C_0 }
  else { $D.Line += $t }
}

function SegCap {
  param([int]$Max, [string]$Text, [string]$Color = '')
  $D = $script:D
  if ($Max -gt $D.W) { $Max = $D.W }
  $lim = $Max - $D.Col
  if ($lim -le 0) { return }
  $t = if ($Text.Length -gt $lim) { $Text.Substring(0, $lim) } else { $Text }
  $D.Col += $t.Length
  if ($Color) { $D.Line += $Color + $t + $script:C_0 }
  else { $D.Line += $t }
}

function HitSeg {
  param([string]$Text, [string]$Color, [string]$Action, [string]$Arg)
  $D = $script:D
  $c1 = $D.Col + 1
  Seg $Text $Color
  $c2 = $D.Col
  if ($c2 -ge $c1) { $D.Hits += ("{0}:{1}:{2}:{3}:{4}" -f ($D.Lines + 1), $c1, $c2, $Action, $Arg) }
}

function HitSegCap {
  param([int]$Max, [string]$Text, [string]$Color, [string]$Action, [string]$Arg)
  $D = $script:D
  $c1 = $D.Col + 1
  SegCap $Max $Text $Color
  $c2 = $D.Col
  if ($c2 -ge $c1) { $D.Hits += ("{0}:{1}:{2}:{3}:{4}" -f ($D.Lines + 1), $c1, $c2, $Action, $Arg) }
}

function PadTo {
  param([int]$Target)
  $D = $script:D
  if ($Target -gt $D.W) { $Target = $D.W }
  $need = $Target - $D.Col
  if ($need -gt 0) {
    $D.Line += (' ' * $need)
    $D.Col = $Target
  }
}

function Endl {
  param([string]$Color = '')
  $D = $script:D
  if ($Color) {
    $pad = $D.W - $D.Col
    if ($pad -gt 0) { $D.Line += $Color + (' ' * $pad) + $script:C_0 }
  }
  if ($D.Lines -lt ($D.H - 1)) {
    [void]$D.Frame.Append($D.Line + $script:ESC + '[K' + "`n")
    $D.Lines++
  }
  $D.Line = ''
  $D.Col = 0
}

function LineOut {
  param([string]$Text, [string]$Color = '')
  Seg $Text $Color
  Endl
}

function RuleLine {
  $D = $script:D
  LineOut ($D.HR * $D.W) $script:C_BOX
}

function HrStr {
  param([int]$N)
  if ($N -lt 0) { $N = 0 }
  return ($script:D.HR * $N)
}

function Test-IsHeld {
  param([string]$ProcId)
  $set = [string]$script:D.HeldSet
  return ($set.Contains(" $ProcId "))
}

function NeonBar {
  param([int]$Max, [int]$P10, [int]$W, [string]$Style = 'ram')
  $D = $script:D
  if ($P10 -lt 0) { $P10 = 0 }
  if ($P10 -gt 1000) { $P10 = 1000 }
  if ($W -le 0) { return }
  $totalSub = [int][math]::Floor(($P10 * $W * 8 + 500) / 1000)
  $fullN = [int][math]::Floor($totalSub / 8)
  $remSub = $totalSub % 8
  if ($fullN -gt $W) { $fullN = $W; $remSub = 0 }
  for ($i = 0; $i -lt $W; $i++) {
    if ($i -lt $fullN -or ($i -eq $fullN -and $remSub -gt 0)) {
      if ($Style -eq 'cpu') {
        if ($i -lt [int]($W / 2)) { $col = $script:C_CPU1 } else { $col = $script:C_CPU2 }
      } elseif ($Style -eq 'temp') {
        if ($i -lt [int]($W / 2)) { $col = $script:C_WARN } else { $col = $script:C_ALERT }
      } else {
        if ($i -lt [int]($W * 3 / 10)) { $col = $script:C_G1 }
        elseif ($i -lt [int]($W * 6 / 10)) { $col = $script:C_G2 }
        elseif ($i -lt [int]($W * 85 / 100)) { $col = $script:C_G3 }
        else { $col = $script:C_G4 }
      }
      if ($i -lt $fullN) {
        SegCap $Max $D.Seg $col
      } else {
        SegCap $Max $D.SubBlocks[$remSub] $col
      }
    } else {
      SegCap $Max $D.Empty $script:C_DIM
    }
  }
}

function MiniBar {
  param([long]$Val, [long]$Max, [int]$W = 3, [string]$Col = '')
  $D = $script:D
  if (-not $Col) { $Col = $script:C_G2 }
  if ($Max -le 0) { $Max = 1 }
  $n = $D.SparkArr.Count
  for ($i = 0; $i -lt $W; $i++) {
    $thr = [int][math]::Floor((($i + 1) * $Max) / ($W + 1))
    if ($Val -gt $thr) {
      $idx = [int][math]::Floor(($Val * $n) / $Max)
      if ($idx -ge $n) { $idx = $n - 1 }
      if ($idx -lt 0) { $idx = 0 }
      Seg $D.SparkArr[$idx] $Col
    } else {
      Seg $D.SparkArr[0] $script:C_DIM
    }
  }
}

function Meter {
  param([string]$Label, [string]$Percent, [string]$Limit, [string]$Extra)
  $D = $script:D
  $pct = [int]([double]($Percent -replace '\..*$', ''))
  if ($pct -gt 100) { $pct = 100 }
  if ($pct -lt 0) { $pct = 0 }
  $lim = [double]$Limit
  $width = [int]($D.W / 4)
  if ($width -gt 30) { $width = 30 }
  $fill = [int][math]::Floor(($pct * $width + 50) / 100)
  $bar = $D.Seg * $fill
  $rest = $D.Empty * ($width - $fill)
  $color = $script:C_OK
  if ($pct -ge [int]($lim * 3 / 4)) { $color = $script:C_WARN }
  if ($pct -gt $lim) { $color = $script:C_BAD }
  $head = ' {0,-5}' -f $Label
  Seg $head $script:C_T
  Seg $bar $color
  Seg $rest $script:C_DIM
  Seg (' {0,3}%  ' -f $pct) $color
  Seg $Extra $script:C_SUB
  Endl
}

function Get-StateWordColor {
  param([string]$State)
  switch ($State) {
    'R' { return $script:C_OK }
    'Z' { return $script:C_BAD }
    'T' { return $script:C_WARN }
    't' { return $script:C_WARN }
    default { return '' }
  }
}

function Test-DashIsSecret {
  param([string]$Key)
  return ($Key -eq 'TELEGRAM_BOT_TOKEN' -or $Key -eq 'HEARTBEAT_URL')
}

function Show-TextLines {
  param([string]$Text, [int]$Room)
  $D = $script:D
  $all = @($Text -split "`r?`n")
  if ($D.Top -gt ($all.Count - 1)) { $D.Top = $all.Count - 1 }
  if ($D.Top -lt 0) { $D.Top = 0 }
  for ($i = $D.Top; $i -lt $all.Count -and $i -lt ($D.Top + $Room); $i++) {
    LineOut (' ' + $all[$i])
  }
}

# ---------------------------------------------------------------- header, banner, alert, tabs

function Get-DashLogoSize {
  $D = $script:D
  $D.LogoSize = 0
  if ($D.View -ne 'main' -or -not $D.UTF) { return }
  if ($D.H -ge 36 -and $D.W -ge ($D.LogoW + $D.LogoWordW + 9)) { $D.LogoSize = 2 }
  elseif ($D.H -ge 30 -and $D.W -ge ($D.LogoSmallW + $D.LogoWordSmallW + 9)) { $D.LogoSize = 1 }
}

function Draw-Header {
  $D = $script:D
  $ver = $script:SnitchdVersion
  if ($env:SNITCHD_DASH_TIME) { $nowT = $env:SNITCHD_DASH_TIME } else { $nowT = (Get-Date).ToString('hh:mm:ss tt') }
  $liveCol = $D.LivePal[$D.AnimTick % $D.LivePal.Count]
  if (-not $liveCol) { $liveCol = $script:C_LIVE }
  if ($D.Paused -eq 1) { $badge = 'FROZEN'; $badgeCol = $script:C_WARN }
  else { $badge = 'LIVE'; $badgeCol = $liveCol }
  if ($D.LogoSize -gt 0) { $open = $D.TL + $D.HR + ' '; $close = ' ' + $D.HR + $D.TR }
  else { $open = '  '; $close = '  ' }
  $title = " v$ver "
  $tail = ($D.HR * 2) + ' ' + $D.Host + ' ' + ($D.HR * 2) + ' ' + $nowT
  if ($D.W -ge 92) { $title = (' ' + $D.HR + ' process watchdog v' + $ver + ' ') }
  $badgeW = $badge.Length + 6
  $dashLen = $D.W - $open.Length - 7 - $title.Length - $badgeW - 2 - $tail.Length - $close.Length
  if ($dashLen -lt 1) {
    $tail = $nowT
    $dashLen = $D.W - $open.Length - 7 - $title.Length - $badgeW - 2 - $tail.Length - $close.Length
  }
  if ($dashLen -lt 1) { $dashLen = 1 }
  $hrs = HrStr $dashLen
  Seg $open $script:C_BOX
  Seg 'SNITCHD' $script:C_TITLE
  Seg $title $script:C_SUB
  Seg ($hrs + ' ') $script:C_BOX
  Seg '[ ' $script:C_BOX
  Seg ($D.DOT + ' ') $badgeCol
  Seg $badge $script:C_TITLE
  Seg ' ]' $script:C_BOX
  Seg ' '
  SegCap ($D.W - $close.Length) $tail $script:C_SUB
  PadTo ($D.W - $close.Length)
  Seg $close $script:C_BOX
  Endl
}

function Get-DashInfo {
  $D = $script:D
  $up = [int][double]$D.Up
  $d = [int]($up / 86400); $h = [int](($up % 86400) / 3600); $m = [int](($up % 3600) / 60)
  if ($d -gt 0) { $upStr = "{0}d {1}h {2}m" -f $d, $h, $m } else { $upStr = "{0}h {1}m" -f $h, $m }
  $kernel = if ($D.Kernel) { $D.Kernel } else { 'unknown' }
  return ('{0}  {1}  Windows {2}  {3}  up {4}' -f $D.Host, $D.DOT, $kernel, $D.DOT, $upStr)
}

function Add-Art {
  param([string]$Text, [int]$Width)
  $D = $script:D
  if (($D.Col + $Width) -le ($D.W - 2)) {
    $D.Line += $Text
    $D.Col += $Width
  }
}

function PanelRow {
  param([int]$Left)
  Seg $script:D.VL $script:C_BOX
  PadTo $Left
}

function PanelEnd {
  $D = $script:D
  PadTo ($D.W - 1)
  Seg $D.VL $script:C_BOX
  Endl
}

function Draw-Banner {
  $D = $script:D
  $info = Get-DashInfo
  if ($D.LogoSize -eq 2) {
    $w = $D.LogoW + 3 + $D.LogoWordW
    $left = [int](($D.W - $w) / 2)
    if ($left -lt 2) { $left = 2 }
    for ($r = 0; $r -lt $D.Logo.Count; $r++) {
      PanelRow $left
      Add-Art $D.Logo[$r] $D.LogoW
      SegCap ($D.W - 2) '   '
      if ($r -in 2, 3, 4) { Add-Art $D.LogoWord[$r - 2] $D.LogoWordW }
      elseif ($r -eq 6) { SegCap ($D.W - 2) (' ' + $script:DashTagline) $script:C_VAL }
      elseif ($r -eq 7) { SegCap ($D.W - 2) (' ' + $info) $script:C_SUB }
      PanelEnd
    }
    Seg ($D.BL + (HrStr ($D.W - 2)) + $D.BR) $script:C_BOX
    Endl
    return
  }
  if ($D.LogoSize -eq 1) {
    $tagLen = $script:DashTagline.Length
    $w = $D.LogoSmallW + 3 + $D.LogoWordSmallW + 3 + $tagLen
    if ($w -gt ($D.W - 4)) { $w = $D.LogoSmallW + 3 + $D.LogoWordSmallW }
    $left = [int](($D.W - $w) / 2)
    if ($left -lt 2) { $left = 2 }
    for ($r = 0; $r -lt $D.LogoSmall.Count; $r++) {
      PanelRow $left
      Add-Art $D.LogoSmall[$r] $D.LogoSmallW
      SegCap ($D.W - 2) '   '
      if ($r -le 2) {
        Add-Art $D.LogoWordSmall[$r] $D.LogoWordSmallW
        if ($r -eq 2) { SegCap ($D.W - 2) ('   ' + $script:DashTagline) $script:C_VAL }
      } elseif ($r -eq 3) {
        SegCap ($D.W - 2) $info $script:C_SUB
      }
      PanelEnd
    }
    Seg ($D.BL + (HrStr ($D.W - 2)) + $D.BR) $script:C_BOX
    Endl
    return
  }
  Seg ('  ' + $D.DOT + ' ') $script:C_LOGO_FG
  Seg $info $script:C_SUB
  if ($D.Paused -eq 1) {
    Seg ('  ' + $D.DOT + '  ') $script:C_SUB
    Seg 'frozen' $script:C_WARN
  }
  Endl
}

function Draw-AlertBox {
  $D = $script:D
  $msg = ''
  $bcol = $script:C_OK
  $title = '[{0}] STATUS' -f $D.OKM
  if ($D.Stale -eq 1) {
    $msg = 'sampling is stale: no recent sample (F5 Control -> Check the watchdog)'
    $bcol = $script:C_ALERT; $title = '[!] ALERT'
  } elseif ($D.Alert -ne 'none') {
    $msg = $D.Alert
    $bcol = $script:C_ALERT; $title = '[!] ALERT'
  } elseif ($D.Sampling -eq 'off') {
    $msg = 'sampling is off, no alerts (F5 Control)'
    $bcol = $script:C_ALERT; $title = '[!] OFF'
  } else {
    $msg = ('system healthy -- no active alerts (sampling {0}, bot {1})' -f $D.Sampling, $D.Bot)
  }
  if ($D.H -lt 28 -or $D.W -lt 80) {
    Seg (' ' + $title + ': ') $bcol
    $mc = if ($bcol -eq $script:C_ALERT) { $script:C_VAL } else { $script:C_OK }
    Seg $msg $mc
    Endl
    return
  }
  $fill = $D.W - 5 - $title.Length
  if ($fill -lt 1) { $fill = 1 }
  Seg ($D.TL + $D.HR + ' ') $bcol
  Seg $title $bcol
  Seg (' ' + (HrStr $fill) + $D.TR) $bcol
  Endl
  Seg ($D.VL + ' ') $bcol
  SegCap ($D.W - 1) $msg $script:C_VAL
  PadTo ($D.W - 1)
  Seg $D.VL $bcol
  Endl
  Seg ($D.BL + (HrStr ($D.W - 2)) + $D.BR) $bcol
  Endl
}

function Draw-Tabs {
  $D = $script:D
  $sp = ' '
  if ($D.W -lt 108) { $sp = '' }
  for ($i = 0; $i -lt $script:DashTabs.Count; $i++) {
    $label = $script:DashTabs[$i]
    $view = $script:DashViews[$i]
    $fkey = 'f' + ($i + 1)
    if ($view -eq $D.View -or ($D.View -eq 'details' -and $view -eq $D.PrevView)) {
      HitSeg ($sp + '[' + $sp + $label + $sp + ']' + $sp) $script:C_TAB 'tab' $fkey
    } else {
      HitSeg ($sp + ' ' + $sp + $label + $sp + ' ' + $sp) $script:C_SUB 'tab' $fkey
    }
  }
  $col = $script:C_SUB
  $word = 'Freeze'
  if ($D.Paused -eq 1) { $col = $script:C_WARN; $word = 'Unfreeze' }
  $label = $sp + ' ' + $sp + 'F6 ' + $word + $sp + ' ' + $sp
  if (($D.Col + $label.Length) -le $D.W) { HitSeg $label $col 'tab' 'f6' }
  $label = $sp + ' ' + $sp + 'F7 Refresh' + $sp + ' ' + $sp
  if (($D.Col + $label.Length) -le $D.W) { HitSeg $label $script:C_SUB 'tab' 'f7' }
  Endl
}

# ---------------------------------------------------------------- overview cards

function Draw-Cards {
  $D = $script:D
  $w1 = [int](($D.W - 2) / 3); $w2 = [int](($D.W - 2) / 3)
  $w3 = $D.W - 2 - $w1 - $w2
  $c1 = $w1; $c2 = $w1 + 1 + $w2; $c3 = $D.W
  $mem = $D.Mem
  $total = 0.0; $used = 0.0; $avail = 0.0; $availPct = 0.0; $swt = 0.0; $swu = 0.0; $swp = 0.0
  if ($mem) {
    $total = [double]$mem['total_kb']; $used = [double]$mem['used_kb']; $avail = [double]$mem['avail_kb']; $availPct = [double]$mem['avail_pct']
    $swt = [double]$mem['swap_total_kb']; $swu = [double]$mem['swap_used_kb']; $swp = [double]$mem['swap_used_pct']
  }
  $usedG = Get-GibText $used; $availG = Get-GibText $avail; $bufG = Get-GibText $D.BufCacheKb
  $swuG = Get-GibText $swu; $swtG = Get-GibText $swt
  if ($D.Live -eq 1) {
    $ram10 = $D.DispRam; $swap10 = $D.DispSwap; $cpu10 = $D.DispCpu
  } else {
    if ($total -gt 0) { $ram10 = [int](($used * 1000) / $total) } else { $ram10 = 0 }
    $swap10 = ConvertTo-Pct10 $swp
    $cpu10 = [int]([double]$D.Cpu) * 10
  }
  $ramStr = '{0,3}.{1}% ' -f [int]($ram10 / 10), [int]($ram10 % 10)
  $swapStr = '{0,3}.{1}% ' -f [int]($swap10 / 10), [int]($swap10 % 10)
  $cpuStr = '{0,3}.{1}% ' -f [int]($cpu10 / 10), [int]($cpu10 % 10)
  $up = [int][double]$D.Up
  $ud = [int]($up / 86400); $uh = [int](($up % 86400) / 3600); $um = [int](($up % 3600) / 60)
  $upLong = "{0}h {1}m" -f $uh, $um
  if ($ud -ne 0) { $upLong = "{0}d {1}" -f $ud, $upLong }
  $cnt = $D.Counts
  $ct = $cnt[0]; $cr = $cnt[1]; $cs = $cnt[2]; $cd = $cnt[3]; $cp = $cnt[4]; $cz = $cnt[5]; $ci = $cnt[6]
  $barW1 = $w2 - 29; $barW2 = $w3 - 23
  if ($barW1 -lt 6) { $barW1 = 6 }; if ($barW1 -gt 20) { $barW1 = 20 }
  if ($barW2 -lt 6) { $barW2 = 6 }; if ($barW2 -gt 18) { $barW2 = 18 }
  $tempPct = 0
  if ([string]$D.Temp -match '^[0-9]+$') { $tempPct = [int]$D.Temp * 10 }
  if ($tempPct -gt 1000) { $tempPct = 1000 }
  $tempStr = [string]$D.Temp
  if ($tempStr -ne 'n/a') { $tempStr = $tempStr + $D.DEG }
  $zc = $script:C_VAL
  if ($cz -gt 0) { $zc = $script:C_BAD }

  CardTop $c1 $w1 'System overview'; Seg ' '
  CardTop $c2 $w2 'Memory and swap'; Seg ' '
  CardTop $c3 $w3 'CPU and processes'
  Endl

  CardOpen $c1 'Host'; SegCap ($c1 - 1) $D.Host $script:C_VAL; CardClose $c1; Seg ' '
  CardOpen $c2 'RAM'; SegCap ($c2 - 1) $ramStr $script:C_VAL
  SegCap ($c2 - 1) '[' $script:C_DIM; NeonBar ($c2 - 1) $ram10 $barW1 'ram'; SegCap ($c2 - 1) ']' $script:C_DIM
  SegCap ($c2 - 1) (" {0}G" -f $usedG) $script:C_G2; CardClose $c2; Seg ' '
  CardOpen $c3 'CPU use'; SegCap ($c3 - 1) $cpuStr $script:C_VAL
  SegCap ($c3 - 1) '[' $script:C_DIM; NeonBar ($c3 - 1) $cpu10 $barW2 'cpu'; SegCap ($c3 - 1) ']' $script:C_DIM
  CardClose $c3
  Endl

  CardOpen $c1 'Uptime'; SegCap ($c1 - 1) $upLong $script:C_VAL; CardClose $c1; Seg ' '
  CardOpen $c2 'Swap'; SegCap ($c2 - 1) $swapStr $script:C_VAL
  SegCap ($c2 - 1) '[' $script:C_DIM; NeonBar ($c2 - 1) $swap10 $barW1 'ram'; SegCap ($c2 - 1) ']' $script:C_DIM
  SegCap ($c2 - 1) (" {0}G" -f $swuG) $script:C_G2; CardClose $c2; Seg ' '
  CardOpen $c3 'Cores'; SegCap ($c3 - 1) ([string]$D.Cores) $script:C_VAL
  SegCap ($c3 - 1) '   Disk wait: ' $script:C_SUB; SegCap ($c3 - 1) ([string]$cd) $script:C_VAL
  CardClose $c3
  Endl

  CardOpen $c1 'Kernel'; SegCap ($c1 - 1) $D.Kernel $script:C_VAL; CardClose $c1; Seg ' '
  CardOpen $c2 'Available'; SegCap ($c2 - 1) ('{0,5}%' -f $(if ($mem) { [string]$mem['avail_pct'] } else { '0.0' })) $script:C_VAL; SegCap ($c2 - 1) ("  {0} GiB" -f $availG) $script:C_SUB; CardClose $c2; Seg ' '
  Seg ($D.VL + ' ') $script:C_BOX
  SegCap ($c3 - 1) 'Total: ' $script:C_SUB; SegCap ($c3 - 1) ([string]$ct) $script:C_VAL
  SegCap ($c3 - 1) '  Run: ' $script:C_SUB; SegCap ($c3 - 1) ([string]$cr) $script:C_OK
  SegCap ($c3 - 1) '  Sleep: ' $script:C_SUB; SegCap ($c3 - 1) ([string]$cs) $script:C_VAL
  CardClose $c3
  Endl

  CardOpen $c1 'Load'; SegCap ($c1 - 1) ($D.Load + ' ') $script:C_VAL
  if ($D.SparkCpu) {
    $sp = $D.SparkCpu
    if ($sp.Length -gt 8) { $sp = $sp.Substring($sp.Length - 8) }
    SegCap ($c1 - 1) $sp $script:C_SPK
  }
  CardClose $c1; Seg ' '
  CardOpen $c2 'Cache'; SegCap ($c2 - 1) ("{0} GiB" -f $bufG) $script:C_VAL; CardClose $c2; Seg ' '
  Seg ($D.VL + ' ') $script:C_BOX
  SegCap ($c3 - 1) 'Idle: ' $script:C_SUB; SegCap ($c3 - 1) ([string]$ci) $script:C_VAL
  if (Test-IsWindowsPlatform) {
    SegCap ($c3 - 1) '  Suspended/stopped: ' $script:C_SUB; SegCap ($c3 - 1) ([string]$cp) $script:C_VAL
  } else {
    SegCap ($c3 - 1) '  Stopped: ' $script:C_SUB; SegCap ($c3 - 1) ([string]$cp) $script:C_VAL
    SegCap ($c3 - 1) '  Zombie: ' $script:C_SUB; SegCap ($c3 - 1) ([string]$cz) $zc
  }
  CardClose $c3
  Endl

  CardOpen $c1 'Threads'; SegCap ($c1 - 1) ([string]$D.Runnable) $script:C_VAL; SegCap ($c1 - 1) (" of {0} runnable" -f $D.Threads) $script:C_SUB; CardClose $c1; Seg ' '
  CardOpen $c2 'Swap size'; SegCap ($c2 - 1) ("{0} GiB" -f $swtG) $script:C_VAL; CardClose $c2; Seg ' '
  CardOpen $c3 'Temp'; SegCap ($c3 - 1) $tempStr $script:C_VAL
  if ([string]$D.Temp -match '^[0-9]+$' -and $D.W -ge 120) {
    SegCap ($c3 - 1) '  [' $script:C_DIM; NeonBar ($c3 - 1) $tempPct 10 'temp'; SegCap ($c3 - 1) ']' $script:C_DIM
  }
  CardClose $c3
  Endl

  Seg ($D.BL + (HrStr ($w1 - 2)) + $D.BR) $script:C_BOX; Seg ' '
  Seg ($D.BL + (HrStr ($w2 - 2)) + $D.BR) $script:C_BOX; Seg ' '
  Seg ($D.BL + (HrStr ($w3 - 2)) + $D.BR) $script:C_BOX
  Endl
}

function CardTop {
  param([int]$EndCol, [int]$Width, [string]$Title)
  SegCap ($EndCol - 1) ($script:D.TL + $script:D.HR + ' ') $script:C_BOX
  SegCap ($EndCol - 1) $Title $script:C_TITLE
  SegCap ($EndCol - 1) (' ' + (HrStr ($Width - 5 - $Title.Length))) $script:C_BOX
  SegCap $EndCol $script:D.TR $script:C_BOX
}

function CardOpen {
  param([int]$EndCol, [string]$Label)
  $l = '{0,-9} ' -f $Label
  Seg ($script:D.VL + ' ') $script:C_BOX
  SegCap ($EndCol - 1) $l $script:C_SUB
}

function CardClose {
  param([int]$EndCol)
  PadTo ($EndCol - 1)
  Seg $script:D.VL $script:C_BOX
}

function Draw-Meters {
  $D = $script:D
  $mem = $D.Mem
  $total = 0.0; $used = 0.0; $avail = 0.0; $swt = 0.0; $swu = 0.0; $swp = 0.0
  if ($mem) {
    $total = [double]$mem['total_kb']; $used = [double]$mem['used_kb']; $avail = [double]$mem['avail_pct']
    $swt = [double]$mem['swap_total_kb']; $swu = [double]$mem['swap_used_kb']; $swp = [double]$mem['swap_used_pct']
  }
  $g1 = Get-GibText $used; $g2 = Get-GibText $total
  Meter 'CPU' ([string]$D.Cpu) (Get-Cfg 'CPU_MAX_PCT') ("load {0}  {1}" -f $D.Load, $D.SparkCpu)
  Meter 'RAM' ([string](100 - [int][double]$avail)) ([string](100 - [int][double](Get-Cfg 'MEM_AVAIL_MIN_PCT'))) ("{0} of {1} GiB  {2}" -f $g1, $g2, $D.SparkRam)
  if ($D.H -ge 20) {
    $s1 = Get-GibText $swu; $s2 = Get-GibText $swt
    Meter 'SWAP' ([string]$swp) (Get-Cfg 'SWAP_USED_MAX_PCT') ("{0} of {1} GiB" -f $s1, $s2)
    if ($D.Disk -and @($D.Disk).Count -gt 0) {
      $disk = @($D.Disk)[0]
      $g1 = Get-GibText $disk.AvailKb
      Meter 'DISK' ([string]$disk.Pct) (Get-Cfg 'DISK_USED_MAX_PCT') ("{0} GiB free on {1}" -f $g1, $disk.Mount)
    }
  }
}

# ---------------------------------------------------------------- side-by-side live tables

function Draw-ConsumerCell {
  param([string]$Pane, [int]$Idx, [string]$RowStr, [int]$Max, [int]$W, [bool]$IsSel)
  $D = $script:D
  $inner = $W - 2
  Seg $D.VL $script:C_BOX
  if (-not $RowStr) {
    PadTo $Max
    Seg $D.VL $script:C_BOX
    return
  }
  $f = $RowStr -split "`t"
  $procId = $f[0]; $uid = $f[1]; $cpu = $f[2]; $memPct = $f[3]; $state = $f[4]; $rss = [long]$f[5]
  $comm = if ($f.Count -gt 9) { $f[9] } else { '' }
  $user = if ($D.User.ContainsKey($uid)) { $D.User[$uid] } else { $uid }
  if ($Pane -eq 'mem') { $valStr = Get-SizeText $rss } else { $valStr = $cpu + '%' }
  $cmdW = $inner - 45
  if ($cmdW -lt 6) { $cmdW = 6 }
  $rowCol = ''; $kc = $script:C_SUB; $pc = $script:C_SUB; $wc = $script:C_SUB
  if ($IsSel) { $kc = $script:C_KILL; $pc = $script:C_SLEEP; $wc = $script:C_WAKE }
  if ($state -in 'Z') { $rowCol = $script:C_BAD } elseif ($state -in 'T', 't') { $rowCol = $script:C_WARN }
  if ($IsSel) {
    SegCap $Max (' ' + $D.PTR) $script:C_T
    $rowCol = $script:C_SEL
  } else {
    SegCap $Max '  '
  }
  if ($user.Length -gt 9) { $user = $user.Substring(0, 9) }
  if ($comm.Length -gt $cmdW) { $comm = $comm.Substring(0, $cmdW) }
  $lineTxt = ('{0,-7} {1,-9} {2} {3,5} ' -f $procId, $user, $comm.PadRight($cmdW), $valStr)
  HitSegCap $Max $lineTxt $rowCol 'row' ("{0}|{1}|{2}" -f $Pane, $Idx, $procId)
  if ($Pane -eq 'mem') {
    $maxRss = [long]1048576
    if ($D.MemRows.Count -gt 0) {
      $mf = ([string]$D.MemRows[0]) -split "`t"
      if ($mf.Count -gt 5) { $maxRss = [long]$mf[5] }
    }
    MiniBar $rss $maxRss 3 $script:C_G2
  } else {
    $barVal = [int][double]($cpu -replace '\..*$', '')
    if ($barVal -lt 0) { $barVal = 0 }
    MiniBar $barVal 100 3 $script:C_CPU1
  }
  SegCap $Max ' '
  HitSegCap $Max '[KILL]' $kc 'kill' $procId
  if ((Test-IsHeld $procId) -or $state -in 'T', 't') {
    HitSegCap $Max '[RESUME]' $wc 'sleep' $procId
  } else {
    HitSegCap $Max '[PAUSE]' $pc 'sleep' $procId
  }
  PadTo $Max
  Seg $D.VL $script:C_BOX
}

function Draw-LiveTables {
  param([int]$Room)
  $D = $script:D
  $lw = [int](($D.W - 1) / 2); $rw = $D.W - 1 - $lw
  $lc = $lw - 1; $rc = $D.W - 1
  $bodyRows = $Room - 3
  if ($bodyRows -lt 1) { $bodyRows = 1 }
  $D.LiveRows = $bodyRows
  $lt = 'Top memory'; $rt = 'Top CPU'
  SegCap $lc ($D.TL + $D.HR + ' ') $script:C_BOX; SegCap $lc $lt $script:C_TITLE; SegCap $lc (' ' + (HrStr ($lw - 5 - $lt.Length))) $script:C_BOX; Seg $D.TR $script:C_BOX
  Seg ' '
  SegCap $rc ($D.TL + $D.HR + ' ') $script:C_BOX; SegCap $rc $rt $script:C_TITLE; SegCap $rc (' ' + (HrStr ($rw - 5 - $rt.Length))) $script:C_BOX; Seg $D.TR $script:C_BOX
  Endl
  $lcmdW = $lw - 47; $rcmdW = $rw - 47
  if ($lcmdW -lt 6) { $lcmdW = 6 }; if ($rcmdW -lt 6) { $rcmdW = 6 }
  $lhead = ('  {0,-7} {1,-9} {2} {3,5}      {4,-13}' -f 'PID', 'USER', 'COMMAND'.PadRight($lcmdW), 'RSS', 'ACTION')
  $rhead = ('  {0,-7} {1,-9} {2} {3,5}      {4,-13}' -f 'PID', 'USER', 'COMMAND'.PadRight($rcmdW), 'CPU%', 'ACTION')
  Seg $D.VL $script:C_BOX; SegCap $lc $lhead $script:C_T; PadTo $lc; Seg $D.VL $script:C_BOX
  Seg ' '
  Seg $D.VL $script:C_BOX; SegCap $rc $rhead $script:C_T; PadTo $rc; Seg $D.VL $script:C_BOX
  Endl
  $lfirst = 0; $rfirst = 0
  if ($D.Pane -eq 'mem' -and $D.PaneIdx -ge $bodyRows) { $lfirst = $D.PaneIdx - $bodyRows + 1 }
  if ($D.Pane -eq 'cpu' -and $D.PaneIdx -ge $bodyRows) { $rfirst = $D.PaneIdx - $bodyRows + 1 }
  for ($i = 0; $i -lt $bodyRows; $i++) {
    $li = $lfirst + $i; $ri = $rfirst + $i
    $lrow = if ($li -lt $D.MemRows.Count) { [string]$D.MemRows[$li] } else { '' }
    $rrow = if ($ri -lt $D.CpuRows.Count) { [string]$D.CpuRows[$ri] } else { '' }
    $lsel = ($D.Pane -eq 'mem' -and $li -eq $D.PaneIdx -and $lrow)
    $rsel = ($D.Pane -eq 'cpu' -and $ri -eq $D.PaneIdx -and $rrow)
    Draw-ConsumerCell 'mem' $li $lrow $lc $lw ([bool]$lsel)
    Seg ' '
    Draw-ConsumerCell 'cpu' $ri $rrow $rc $rw ([bool]$rsel)
    Endl
  }
  Seg ($D.BL + (HrStr ($lw - 2)) + $D.BR) $script:C_BOX; Seg ' '
  Seg ($D.BL + (HrStr ($rw - 2)) + $D.BR) $script:C_BOX
  Endl
}

# ---------------------------------------------------------------- State Box Grid

function Get-QuadInfo {
  param([string]$Q)
  switch ($Q) {
    'R'  { return @('RUNNING / ACTIVE (R)', 'RUNNING / ACTIVE', $script:C_QR) }
    'S'  { return @('SLEEPING (S)', 'SLEEPING', $script:C_QS) }
    'I'  { return @('IDLE / KERNEL (I)', 'IDLE / KERNEL', $script:C_QI) }
    'TZ' {
      if (Test-IsWindowsPlatform) { return @('SUSPENDED / STOPPED / ALERT (T)', 'SUSPENDED / STOPPED', $script:C_QTZ) }
      return @('STOPPED / ZOMBIE / ALERT (T/Z)', 'STOPPED / ZOMBIE', $script:C_QTZ)
    }
  }
  return @('', '', '')
}

function Draw-CardLine {
  param([int]$Kind, [int]$Cw, [string]$Qt, [int]$Idx, [string]$RowStr, [bool]$IsSel, [int]$Max, [string]$Chr)
  $D = $script:D
  $inner = $Cw - 2
  $qi = Get-QuadInfo $Qt
  $qcol = $qi[2]
  if ($IsSel) { $bcol = $script:C_QSEL } else { $bcol = $qcol }
  if (-not $RowStr) {
    SegCap $Max (' ' * $Cw)
    return
  }
  $f = $RowStr -split "`t"
  $procId = $f[0]; $uid = $f[1]; $cpu = $f[2]; $memPct = $f[3]; $state = $f[4]; $rss = [long]$f[5]
  $comm = if ($f.Count -gt 9) { $f[9] } else { '' }
  $rs = Get-SizeText $rss
  switch ($Kind) {
    0 { SegCap $Max ($D.TL + $Chr + $D.TR) $bcol }
    3 { SegCap $Max ($D.BL + $Chr + $D.BR) $bcol }
    1 {
      $title = "$procId $comm"
      if ($Qt -eq 'TZ') {
        if ((Test-IsHeld $procId) -or $state -in 'T', 't') { $title = "$procId $comm (STOPPED)" }
        elseif ($state -eq 'Z') { $title = "$procId $comm (ZOMBIE)" }
        elseif ($state -eq 'D') { $title = "$procId $comm (DISK)" }
        else { $title = "$procId $comm (ALERT)" }
      }
      $tw = $inner - 2
      $tcol = $script:C_VAL
      if ($IsSel) { $tcol = $script:C_QSEL }
      if ($Qt -eq 'TZ') { $tcol = $script:C_KILL }
      if ($title.Length -gt $tw) { $title = $title.Substring(0, $tw) }
      $title = $title.PadRight($tw)
      SegCap $Max ($D.VL + ' ') $bcol
      HitSegCap $Max $title $tcol 'card' ("{0}|{1}|{2}" -f $Qt, $Idx, $procId)
      SegCap $Max (' ' + $D.VL) $bcol
    }
    2 {
      $leftS = $rs; $tagCol = $qcol; $act = ''; $tag = ''
      if ($Qt -eq 'R' -or $cpu -ne '0.0') { $leftS = "$cpu% $rs" }
      if ($Qt -eq 'TZ') {
        if ((Test-IsHeld $procId) -or $state -in 'T', 't') { $tag = '[RESUME]'; $act = 'sleep'; $tagCol = $script:C_WAKE }
        elseif ($state -eq 'Z') { $tag = '[REAP]'; $act = 'kill'; $tagCol = $script:C_BAD }
        else { $tag = '[KILL]'; $act = 'kill'; $tagCol = $script:C_KILL }
      } else {
        $tag = "[$Qt]"
      }
      $cur = ''
      if ($IsSel) { $cur = ' ' + $D.Full }
      $bodyW = $inner - 2
      $usedW = $leftS.Length + $cur.Length + $tag.Length
      $padW = $bodyW - $usedW
      if ($padW -lt 1) {
        $maxLeft = $bodyW - $tag.Length - 1
        if ($maxLeft -lt 0) { $maxLeft = 0 }
        if ($leftS.Length -gt $maxLeft) { $leftS = $leftS.Substring(0, $maxLeft) }
        $cur = ''
        $padW = $bodyW - $leftS.Length - $tag.Length
        if ($padW -lt 1) { $padW = 1 }
      }
      $sp = ' ' * $padW
      SegCap $Max ($D.VL + ' ') $bcol
      HitSegCap $Max $leftS $script:C_SUB 'card' ("{0}|{1}|{2}" -f $Qt, $Idx, $procId)
      if ($cur) { SegCap $Max $cur $script:C_T }
      SegCap $Max $sp
      if ($act) { HitSegCap $Max $tag $tagCol $act $procId }
      else { HitSegCap $Max $tag $tagCol 'card' ("{0}|{1}|{2}" -f $Qt, $Idx, $procId) }
      SegCap $Max (' ' + $D.VL) $bcol
    }
  }
}

function Draw-QuadPair {
  param([string]$Lq, [string]$Rq, [int]$Qh)
  $D = $script:D
  $lw = [int](($D.W - 1) / 2); $rw = $D.W - 1 - $lw
  $lc = $lw - 1; $rc = $D.W - 1
  $cols = $D.GridCols
  $iw1 = $lw - 4; $iw2 = $rw - 4
  $cw1 = [int][math]::Floor(($iw1 - ($cols - 1)) / $cols)
  $cw2 = [int][math]::Floor(($iw2 - ($cols - 1)) / $cols)
  $chr1 = HrStr ($cw1 - 2); $chr2 = HrStr ($cw2 - 2)
  $hrsBot1 = HrStr ($lw - 2); $hrsBot2 = HrStr ($rw - 2)
  $lqi = Get-QuadInfo $Lq; $rqi = Get-QuadInfo $Rq
  $ltitle = $lqi[0]; $lshort = $lqi[1]; $lcol = $lqi[2]
  $rtitle = $rqi[0]; $rshort = $rqi[1]; $rcol = $rqi[2]
  $lbcol = $lcol; $rbcol = $rcol
  if ($D.QBox -eq $Lq) { $lbcol = $script:C_QSEL }
  if ($D.QBox -eq $Rq) { $rbcol = $script:C_QSEL }
  $lf = $lw - 5 - $ltitle.Length; $rf = $rw - 5 - $rtitle.Length
  if ($lf -lt 1) { $lf = 1 }; if ($rf -lt 1) { $rf = 1 }
  $hrsTop1 = HrStr $lf; $hrsTop2 = HrStr $rf
  SegCap $lc ($D.TL + $D.HR + ' ') $lbcol; SegCap $lc $ltitle $lcol; SegCap $lc (' ' + $hrsTop1) $lbcol; Seg $D.TR $lbcol
  Seg ' '
  SegCap $rc ($D.TL + $D.HR + ' ') $rbcol; SegCap $rc $rtitle $rcol; SegCap $rc (' ' + $hrsTop2) $rbcol; Seg $D.TR $rbcol
  Endl

  $lstats = $D.QStats[$Lq] -split '\|'
  $rstats = $D.QStats[$Rq] -split '\|'
  Seg ($D.VL + ' ') $lbcol
  SegCap $lc ("[ {0} ] -- {1} Procs -- CPU: {2}% | RAM: {3}" -f $lshort, $lstats[0], $lstats[1], $lstats[2]) $lcol
  PadTo $lc; Seg $D.VL $lbcol; Seg ' '
  Seg ($D.VL + ' ') $rbcol
  SegCap $rc ("[ {0} ] -- {1} Procs -- CPU: {2}% | RAM: {3}" -f $rshort, $rstats[0], $rstats[1], $rstats[2]) $rcol
  PadTo $rc; Seg $D.VL $rbcol
  Endl

  $cardRows = [int](($Qh - 3) / 4)
  if ($cardRows -lt 1) { $cardRows = 1 }
  $larr = @($D.Q[$Lq]); $rarr = @($D.Q[$Rq])
  $lidx = [int]$D.QIdx[$Lq]; $ridx = [int]$D.QIdx[$Rq]
  $loff = [int]$D.QOff[$Lq]; $roff = [int]$D.QOff[$Rq]
  $perPage = $cardRows * $cols
  if ($lidx -lt $loff) { $loff = [int][math]::Floor($lidx / $cols) * $cols }
  if ($lidx -ge ($loff + $perPage)) { $loff = [int]([math]::Floor(($lidx - $perPage) / $cols) + 1) * $cols }
  if ($ridx -lt $roff) { $roff = [int][math]::Floor($ridx / $cols) * $cols }
  if ($ridx -ge ($roff + $perPage)) { $roff = [int]([math]::Floor(($ridx - $perPage) / $cols) + 1) * $cols }
  $D.QOff[$Lq] = $loff; $D.QOff[$Rq] = $roff
  $drawn = 0
  for ($r = 0; $r -lt $cardRows; $r++) {
    for ($k = 0; $k -lt 4; $k++) {
      Seg ($D.VL + ' ') $lbcol
      if ($r -eq 0 -and $k -eq 1 -and $larr.Count -eq 0) {
        SegCap $lc 'no processes in this state' $script:C_DIM
      } else {
        for ($c = 0; $c -lt $cols; $c++) {
          if ($c -ne 0) { SegCap $lc ' ' }
          $li = $loff + $r * $cols + $c
          $lrow = if ($li -lt $larr.Count) { [string]$larr[$li] } else { '' }
          $lsel = ($D.QBox -eq $Lq -and $li -eq $lidx -and $lrow)
          Draw-CardLine $k $cw1 $Lq $li $lrow ([bool]$lsel) $lc $chr1
        }
      }
      PadTo $lc; Seg $D.VL $lbcol; Seg ' '
      Seg ($D.VL + ' ') $rbcol
      if ($r -eq 0 -and $k -eq 1 -and $rarr.Count -eq 0) {
        SegCap $rc $(if (Test-IsWindowsPlatform) { 'no suspended, stopped, or alert processes' } else { 'no stopped, zombie, or alert processes' }) $script:C_DIM
      } else {
        for ($c = 0; $c -lt $cols; $c++) {
          if ($c -ne 0) { SegCap $rc ' ' }
          $ri = $roff + $r * $cols + $c
          $rrow = if ($ri -lt $rarr.Count) { [string]$rarr[$ri] } else { '' }
          $rsel = ($D.QBox -eq $Rq -and $ri -eq $ridx -and $rrow)
          Draw-CardLine $k $cw2 $Rq $ri $rrow ([bool]$rsel) $rc $chr2
        }
      }
      PadTo $rc; Seg $D.VL $rbcol
      Endl
      $drawn++
    }
  }
  while ($drawn -lt ($Qh - 3)) {
    Seg $D.VL $lbcol; PadTo $lc; Seg $D.VL $lbcol; Seg ' '
    Seg $D.VL $rbcol; PadTo $rc; Seg $D.VL $rbcol
    Endl
    $drawn++
  }
  Seg ($D.BL + $hrsBot1 + $D.BR) $lbcol; Seg ' '
  Seg ($D.BL + $hrsBot2 + $D.BR) $rbcol
  Endl
}

function Draw-ProcessesGrid {
  param([int]$Room)
  $D = $script:D
  $D.GridCols = 3
  if ($D.W -lt 108) { $D.GridCols = 2 }
  $topH = [int]($Room / 2)
  $botH = $Room - $topH
  Draw-QuadPair 'R' 'S' $topH
  Draw-QuadPair 'I' 'TZ' $botH
}

# ---------------------------------------------------------------- full process table

function Draw-Processes {
  param([int]$Room)
  $D = $script:D
  $wide = $false; $actCol = $false
  if ($D.W -ge 72) { $wide = $true }
  if ($D.W -ge 90) { $actCol = $true }
  $c = 'CPU%'; $m = 'MEM%'; $p = 'PID'; $n = 'COMMAND'
  switch ($D.Sort) {
    'cpu' { $c += $D.Down }
    'mem' { $m += $D.Down }
    'pid' { $p += $D.Down }
    'name' { $n += $D.Down }
  }
  if ($actCol) {
    $head = '  {0,-7} {1,-9} {2,6} {3,6} {4,6}  {5,-9} {6,-22} {7}' -f $p, 'USER', $c, $m, 'RAM', 'STATE', $n, 'ACTION'
  } elseif ($wide) {
    $head = '  {0,-7} {1,-10} {2,6} {3,6} {4,6}  {5,-9} {6}' -f $p, 'USER', $c, $m, 'RAM', 'STATE', $n
  } else {
    $head = '  {0,-7} {1,-8} {2,6} {3,6}  {4,-9} {5}' -f $p, 'USER', $c, $m, 'STATE', $n
  }
  LineOut $head $script:C_T
  $Room = $Room - 1
  if ($Room -lt 1) { $Room = 1 }
  $first = 0
  if ($D.Sel -ge $Room) { $first = $D.Sel - $Room + 1 }
  $D.First = $first; $D.Shown = 0
  $rows = @($D.Rows)
  for ($i = $first; $i -lt $rows.Count -and $i -lt ($first + $Room); $i++) {
    $f = ([string]$rows[$i]) -split "`t"
    $procId = $f[0]; $uid = $f[1]; $cpu = $f[2]; $memPct = $f[3]; $state = $f[4]; $rss = [long]$f[5]
    $comm = if ($f.Count -gt 9) { $f[9] } else { '' }
    $user = if ($D.User.ContainsKey($uid)) { $D.User[$uid] } else { $uid }
    $word = Get-StateWord $state
    $rs = Get-SizeText $rss
    if ($actCol) {
      $row = '{0,-7} {1,-9} {2,6} {3,6} {4,6}  {5,-9} {6,-22} ' -f $procId, $user.Substring(0, [math]::Min(9, $user.Length)), $cpu, $memPct, $rs, $word, $comm.Substring(0, [math]::Min(22, $comm.Length))
    } elseif ($wide) {
      $row = '{0,-7} {1,-10} {2,6} {3,6} {4,6}  {5,-9} {6}' -f $procId, $user.Substring(0, [math]::Min(10, $user.Length)), $cpu, $memPct, $rs, $word, $comm
    } else {
      $row = '{0,-7} {1,-8} {2,6} {3,6}  {4,-9} {5}' -f $procId, $user.Substring(0, [math]::Min(8, $user.Length)), $cpu, $memPct, $word, $comm
    }
    $color = Get-StateWordColor $state
    if ($i -eq $D.Sel) {
      HitSeg ($D.PTR + ' ' + $row) $script:C_SEL 'pick' $procId
    } else {
      HitSeg ('  ' + $row) $color 'pick' $procId
    }
    if ($actCol) {
      $kc = $script:C_SUB; $pc = $script:C_SUB; $wc = $script:C_SUB
      if ($i -eq $D.Sel) { $kc = $script:C_KILL; $pc = $script:C_SLEEP; $wc = $script:C_WAKE }
      HitSeg '[KILL]' $kc 'kill' $procId
      if ((Test-IsHeld $procId) -or $state -in 'T', 't') {
        HitSeg '[RESUME]' $wc 'sleep' $procId
      } else {
        HitSeg '[PAUSE]' $pc 'sleep' $procId
      }
    }
    if ($i -eq $D.Sel) { Endl $script:C_SEL } else { Endl }
    $D.Shown = $D.Shown + 1
  }
  if ($rows.Count -eq 0) { LineOut '  no process matches (Esc clears the search and filter)' $script:C_DIM }
}

function Draw-Details {
  param([int]$Room)
  $D = $script:D
  LineOut (' Process ' + $D.SelPid) $script:C_T
  Show-TextLines $D.Detail ($Room - 1)
}

function Draw-Alerts {
  param([int]$Room)
  $D = $script:D
  $heldPath = Join-Path $script:StateDir 'held'
  if ((Test-Path -LiteralPath $heldPath) -and (Read-TextFile $heldPath).Trim()) {
    LineOut (' Paused by you: ' + (Get-HeldText)) $script:C_WARN
    $Room = $Room - 1
  }
  $pw = 8
  if ($D.W -ge 100) { $pw = 15 }
  LineOut (' ' + ('{0,-19} {1,-14} {2} {3}' -f 'TIME', 'WHAT', 'PROCESS'.PadRight($pw), 'DETAIL')) $script:C_T
  $evPath = Join-Path $script:StateDir 'events.csv'
  if (-not (Test-Path -LiteralPath $evPath) -or (Get-Item -LiteralPath $evPath).Length -eq 0) {
    LineOut ' no alerts yet' $script:C_DIM
    return
  }
  $lines = @([System.IO.File]::ReadAllLines($evPath, $script:Utf8NoBom) | Select-Object -Skip 1 | Select-Object -Last 500)
  [array]::Reverse($lines)
  $ev = @()
  $prevKey = ''
  $group = $null
  foreach ($line in $lines) {
    $f = $line -split ','
    if ($f.Count -lt 7) { continue }
    $key = $f[1] + "`t" + $f[3] + "`t" + $f[4]
    if ($group -and $key -eq $prevKey) {
      $group.n++
      $group.sent += [int]$f[6]
    } else {
      if ($group) {
        $detail = $group.detail
        if ($group.n -gt 1) { $detail += (" (x{0}; sent {1})" -f $group.n, $group.sent) }
        $ev += [pscustomobject]@{ T = $group.t; Rule = $group.rule; Sev = $group.sev; Pid = $group.pid; Comm = $group.comm; Detail = $detail }
      }
      $group = [pscustomobject]@{ t = $f[0]; rule = $f[1]; sev = $f[2]; pid = $f[3]; comm = $f[4]; detail = $f[5]; sent = [int]$f[6]; n = 1 }
      $prevKey = $key
    }
  }
  if ($group) {
    $detail = $group.detail
    if ($group.n -gt 1) { $detail += (" (x{0}; sent {1})" -f $group.n, $group.sent) }
    $ev += [pscustomobject]@{ T = $group.t; Rule = $group.rule; Sev = $group.sev; Pid = $group.pid; Comm = $group.comm; Detail = $detail }
  }
  if ($D.Top -lt 0) { $D.Top = 0 }
  if ($D.Top -gt ($ev.Count - 1)) { $D.Top = [math]::Max(0, $ev.Count - 1) }
  for ($i = $D.Top; $i -lt $ev.Count -and $i -lt ($D.Top + $Room - 1); $i++) {
    $e = $ev[$i]
    $color = ''
    switch ($e.Sev) { 'high' { $color = $script:C_BAD } 'medium' { $color = $script:C_WARN } 'low' { $color = $script:C_DIM } }
    $time = ([string]$e.T).Replace('T', ' ')
    $comm = [string]$e.Comm
    if ($comm.Length -gt $pw) { $comm = $comm.Substring(0, $pw) }
    $row = ' {0,-19} {1,-14} {2} {3}' -f $time, $e.Rule, $comm.PadRight($pw), $e.Detail
    LineOut $row $color
  }
}

function Draw-Settings {
  param([int]$Room)
  $D = $script:D
  $rows = @()
  $last = ''
  $sel = 0
  for ($i = 0; $i -lt $script:DashSettings.Count; $i++) {
    $s = $script:DashSettings[$i]
    $key = $s[0]; $group = $s[1]; $label = $s[2]; $unit = $s[3]
    if ($group -ne $last) { $rows += ('G|' + $group); $last = $group }
    $val = [string](Get-Cfg $key)
    switch ($unit) {
      'toggle' { if ($val -eq '1') { $val = '[ON ]' } else { $val = '[off]' } }
      'secret' { if ($val) { $val = 'set (hidden)' } else { $val = 'not set' } }
      'text' { if (-not $val) { $val = 'not set' } }
      'choice' { }
      default {
        if ($i -eq $D.Set -and $D.Edit -eq 1) { $val = "< $($D.Val)_ > $unit" }
        else { $val = "$val $unit" }
      }
    }
    if ($i -eq $D.Set) { $sel = $rows.Count }
    $mark = '{0,-24} {1}' -f $label, $val
    $rows += ("$i|$mark")
  }
  $first = 0
  if ($sel -ge $Room) { $first = $sel - $Room + 1 }
  for ($i = $first; $i -lt $rows.Count -and $i -lt ($first + $Room); $i++) {
    $mark = $rows[$i].Substring(0, $rows[$i].IndexOf('|'))
    $val = $rows[$i].Substring($rows[$i].IndexOf('|') + 1)
    if ($mark -eq 'G') { LineOut (' ' + $val) $script:C_T }
    elseif ($mark -eq [string]$D.Set) {
      Seg ('  ' + $D.PTR + ' ' + $val) $script:C_SEL
      Endl $script:C_SEL
    } else { LineOut ('    ' + $val) }
  }
}

function Draw-Actions {
  param([int]$Room)
  $D = $script:D
  LineOut (' Choose with {0} and press Enter, or press the letter (6 for Report)' -f $D.Arrows) $script:C_DIM
  for ($i = 0; $i -lt $script:DashActions.Count -and $i -lt ($Room - 1); $i++) {
    $a = $script:DashActions[$i]
    $hot = $a[0]; $id = $a[1]; $name = $a[2]
    $state = ''
    if ($id -eq 'sampling') { $state = 'now ' + $D.Sampling }
    elseif ($id -eq 'bot') { $state = 'now ' + $D.Bot }
    $nameFmt = '{0}  {1,-22} {2,-9}' -f $hot, $name, $state
    if ($i -eq $D.Act) {
      Seg ('  ' + $D.PTR + ' ' + $nameFmt) $script:C_SEL
      Endl $script:C_SEL
    } else {
      LineOut ('    ' + $nameFmt)
    }
  }
}

function Draw-Keys {
  param([string[]]$Pairs)
  $D = $script:D
  $reserve = 0
  $n = $Pairs.Count
  for ($i = [math]::Max(0, $n - 2); $i -lt $n; $i++) {
    $k = $Pairs[$i]
    $reserve += $k.Length + 4
  }
  for ($i = 0; $i -lt $n; $i++) {
    $k = $Pairs[$i]
    if ($i -lt ($n - 2) -and ($D.Col + $k.Length + 4 + $reserve) -gt $D.W) { continue }
    $parts = $k -split '\|', 2
    $key = $parts[0]; $label = if ($parts.Count -gt 1) { $parts[1] } else { '' }
    Seg (' [' + $key + '] ') $script:C_KEY
    Seg ($label + ' ') $script:C_SUB
  }
  Endl
}

function Draw-Context {
  $D = $script:D
  $row = ''
  switch ($D.View) {
    { $_ -in 'main', 'processes' } {
      if ($D.SelPid) {
        foreach ($r in @($D.Rows)) {
          $f = ([string]$r) -split "`t"
          if ($f[0] -eq [string]$D.SelPid) { $row = [string]$r; break }
        }
      }
      $shown = 'show: ' + $D.Filter + '  sort: ' + $D.Sort
      if ($D.Search) { $shown += '  search: ' + $D.Search }
      if ($D.View -eq 'main' -and (Test-DashWide)) {
        $shown = 'show: ' + $D.Filter
        if ($D.Search) { $shown += '  search: ' + $D.Search }
      }
      if (-not $row) {
        if (@($D.Rows).Count -eq 0) { LineOut (' no process matches | ' + $shown + '  (Esc clears)') $script:C_WARN }
        else { LineOut '' }
        return
      }
      $f = $row -split "`t"
      $procId = $f[0]; $ppid = $f[6]; $threads = $f[7]; $comm = if ($f.Count -gt 9) { $f[9] } else { '' }
      $modeLabel = ''
      if ($D.View -eq 'processes') {
        if (Test-DashGrid) { $modeLabel = ' | View: State Box Grid' } else { $modeLabel = ' | View: Table' }
      }
      LineOut (" Selected PID {0} ({1}) | parent {2} | {3} threads | {4}{5}" -f $procId, $comm, $ppid, $threads, $shown, $modeLabel) $script:C_DIM
    }
    'settings' {
      $help = $script:DashSettings[$D.Set][5]
      LineOut (' ' + $help) $script:C_DIM
    }
    'actions' {
      $help = $script:DashActions[$D.Act][3]
      LineOut (' ' + $help) $script:C_DIM
    }
    default { LineOut '' }
  }
}

function Draw-Body {
  param([int]$Room)
  $D = $script:D
  switch ($D.View) {
    'main' {
      if (Test-DashWide) { Draw-LiveTables $Room } else { Draw-Processes $Room }
    }
    'processes' {
      if (Test-DashGrid) { Draw-ProcessesGrid $Room } else { Draw-Processes $Room }
    }
    'details' { Draw-Details $Room }
    'alerts' { Draw-Alerts $Room }
    'settings' { Draw-Settings $Room }
    'report' {
      if (-not $D.Report) { $D.Report = Build-Report }
      Show-TextLines $D.Report $Room
    }
    'actions' { Draw-Actions $Room }
    'help' { Show-TextLines $script:DashHelp $Room }
  }
}

function Invoke-DashDraw {
  $D = $script:D
  $D.Frame = New-Object System.Text.StringBuilder
  $D.Lines = 0; $D.Line = ''; $D.Col = 0; $D.Hits = @()
  if ($D.W -lt 60 -or $D.H -lt 16) {
    LineOut 'window too small: make it at least 60x16 (q quits)'
    return
  }
  Get-DashLogoSize
  Draw-Header
  Draw-Banner
  Draw-AlertBox
  Draw-Tabs
  if ($D.View -eq 'main' -and (Test-DashWide)) {
    Draw-Cards
  } elseif ($D.View -eq 'main') {
    Draw-Meters
    if ($D.H -ge 22) { RuleLine }
  } elseif ($D.View -eq 'processes' -and (Test-DashGrid)) {
    # grid fills the body itself
  } else {
    if ($D.H -ge 20) { RuleLine }
  }
  $room = $D.H - 1 - $D.Lines - 3
  if ($room -lt 1) { $room = 1 }
  Draw-Body $room
  while ($D.Lines -lt ($D.H - 4)) { LineOut '' }
  if ($D.Ask) {
    LineOut (' ' + $D.AskText + ' ') $script:C_ASK
    if ($D.Choice -eq 0) {
      HitSeg ' [ No ] ' $script:C_SEL 'ask' 'n'; HitSeg '   Yes   ' $script:C_DIM 'ask' 'y'
    } else {
      HitSeg '   No   ' $script:C_DIM 'ask' 'n'; HitSeg ' [ Yes ] ' $script:C_SEL 'ask' 'y'
    }
    Endl
    Draw-Keys @(($D.LR + '|choose'), 'enter|confirm', 'y|yes', 'n|no')
    return
  }
  Draw-Context
  LineOut (' ' + $D.Msg) $script:C_WARN
  if ($D.Edit -eq 1) { Draw-Keys @(($D.LR + '|change'), '0-9|type', 'enter|save', 'esc|cancel'); return }
  switch ($D.View) {
    'main' {
      if (Test-DashWide) {
        Draw-Keys @(($D.Arrows + '|Select'), ($D.LR + '|Screen'), 'Enter|Inspect', 'k|Kill', 'z|Pause', 'p|Freeze', '/|Search', 'f|Filter', 'T|Theme', 'h|Help', 'q|Quit')
      } else {
        Draw-Keys @('enter|Inspect', 'k|Kill', 'z|Pause', '/|Search', 's|Sort', 'f|Filter', 'h|Help', 'q|Quit')
      }
    }
    'processes' {
      if (Test-DashGrid) {
        Draw-Keys @(($D.Arrows + '|Select'), ($D.LR + '|Screen'), 'Tab|Box', 'Enter|Inspect', 'k|Kill', 'z|Pause', 's|Sort', 'v|View Mode', 'h|Help', 'q|Quit')
      } else {
        Draw-Keys @(($D.Arrows + '|Select'), 'Enter|Inspect', 'k|Kill', 'z|Pause', 'p|Freeze', '/|Search', 's|Sort', 'v|View Mode', 'h|Help', 'q|Quit')
      }
    }
    'details' { Draw-Keys @('k|Kill', 'z|Pause', ($D.Arrows + '|Scroll'), 'left|Back') }
    'settings' { Draw-Keys @(($D.Arrows + '|Pick'), ($D.LR + '|Screen'), 'Enter|Change', 'Space|On/Off', 'r|Default', 'q|Back') }
    'actions' { Draw-Keys @(($D.Arrows + '|Pick'), ($D.LR + '|Screen'), 'Enter|Run', '6|Report', 'q|Back') }
    'report' { Draw-Keys @('r|Send now', ($D.Arrows + '|Scroll'), ($D.LR + '|Screen'), 'q|Back') }
    default { Draw-Keys @(($D.Arrows + '|Scroll'), ($D.LR + '|Screen'), 'q|Back') }
  }
}

function Get-DashAlertLine {
  param($Mem, $TopMem, [string]$CpuPct, $Zombies, $Disk)
  if ($Zombies -and @($Zombies).Count -gt 0) {
    $z = @($Zombies)[0]
    return ('zombie pid {0} ({1}), parent {2} ({3})' -f $z.Pid, $z.Comm, $z.Ppid, $z.ParentComm)
  }
  if ($Mem) {
    $availPct = [string]$Mem['avail_pct']
    if ($availPct -and (Test-NumLt $availPct (Get-Cfg 'MEM_AVAIL_MIN_PCT'))) {
      return ('low memory: {0}% available (below {1}%)' -f $availPct, (Get-Cfg 'MEM_AVAIL_MIN_PCT'))
    }
    $swapTotal = [long]$Mem['swap_total_kb']
    $swapPct = [string]$Mem['swap_used_pct']
    if ($swapTotal -gt 0 -and $swapPct -and (Test-NumGt $swapPct (Get-Cfg 'SWAP_USED_MAX_PCT'))) {
      return ('swap pressure: {0}% used (above {1}%)' -f $swapPct, (Get-Cfg 'SWAP_USED_MAX_PCT'))
    }
  }
  if ($CpuPct -and (Test-NumGt $CpuPct (Get-Cfg 'CPU_MAX_PCT'))) {
    return ('high cpu: {0}% (above {1}%)' -f $CpuPct, (Get-Cfg 'CPU_MAX_PCT'))
  }
  if ($Disk -and @($Disk).Count -gt 0) {
    $d = @($Disk)[0]
    if ($null -ne $d.Pct -and (Test-NumGt $d.Pct (Get-Cfg 'DISK_USED_MAX_PCT'))) {
      return ('disk almost full: {0} is {1}% used' -f $d.Mount, $d.Pct)
    }
  }
  if ($TopMem -and @($TopMem).Count -gt 0) {
    $t = @($TopMem)[0]
    if ([long]$t.RssKb -gt ([long](Get-Cfg 'PROC_RSS_MAX_MB') * 1024)) {
      return ('ram hog: pid {0} ({1}) uses {2} MiB' -f $t.Pid, $t.Comm, [int]([long]$t.RssKb / 1024))
    }
  }
  return 'none'
}
