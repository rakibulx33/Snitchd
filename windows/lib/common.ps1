# snitchd shared helpers (Windows PowerShell port). Dot-sourced by bin/snitchd.ps1.
Set-StrictMode -Off

$script:SnitchdVersion = '2.2.0'
$script:Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }

if (-not $script:StateDir) {
  $script:StateDir = if ($env:SNITCHD_STATE) { $env:SNITCHD_STATE } else { Join-Path $HOME '.local/state/snitchd' }
}
if (-not $script:ConfigFile) {
  $script:ConfigFile = if ($env:SNITCHD_CONFIG) { $env:SNITCHD_CONFIG } else { Join-Path $HOME '.config/snitchd/snitchd.conf' }
}

function Die {
  param([string]$Message)
  throw ("snitchd: " + $Message)
}

function Now-Iso { (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss') }
function Get-Today { (Get-Date).ToString('yyyy-MM-dd') }

function Get-HostName {
  if ($env:COMPUTERNAME) { return $env:COMPUTERNAME }
  try { return [System.Net.Dns]::GetHostName() } catch { return 'unknown' }
}

function Write-TextFile {
  param([string]$Path, [string]$Text)
  $dir = Split-Path -Parent $Path
  if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  [System.IO.File]::WriteAllText($Path, $Text, $script:Utf8NoBom)
}

function Append-TextFile {
  param([string]$Path, [string]$Text)
  $dir = Split-Path -Parent $Path
  if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  [System.IO.File]::AppendAllText($Path, $Text, $script:Utf8NoBom)
}

function Read-TextFile {
  param([string]$Path)
  if (-not (Test-Path -LiteralPath $Path)) { return '' }
  [System.IO.File]::ReadAllText($Path, $script:Utf8NoBom)
}

function Get-ConfigDefaults {
  return @{
    SAMPLE_INTERVAL_MIN  = '5'
    MEM_AVAIL_MIN_PCT    = '10'
    SWAP_USED_MAX_PCT    = '50'
    CPU_MAX_PCT          = '90'
    PROC_RSS_MAX_MB      = '2048'
    DISK_USED_MAX_PCT    = '90'
    LEFTOVER_CPU_PCT     = '5'
    LEFTOVER_RSS_MB      = '200'
    ALERT_COOLDOWN_MIN   = '60'
    DAILY_REPORT_HOUR    = '21'
    TELEGRAM_ENABLED     = '1'
    TELEGRAM_BOT_TOKEN   = ''
    TELEGRAM_CHAT_ID     = ''
    EMAIL_ENABLED        = '0'
    EMAIL_TO             = ''
    HEARTBEAT_URL        = ''
    DASH_THEME           = 'snitchd'
  }
}

$script:ConfigKeys = @(
  'SAMPLE_INTERVAL_MIN', 'MEM_AVAIL_MIN_PCT', 'SWAP_USED_MAX_PCT', 'CPU_MAX_PCT', 'DISK_USED_MAX_PCT',
  'PROC_RSS_MAX_MB', 'LEFTOVER_CPU_PCT', 'LEFTOVER_RSS_MB', 'ALERT_COOLDOWN_MIN', 'DAILY_REPORT_HOUR',
  'TELEGRAM_ENABLED', 'TELEGRAM_BOT_TOKEN', 'TELEGRAM_CHAT_ID', 'EMAIL_ENABLED', 'EMAIL_TO',
  'HEARTBEAT_URL', 'DASH_THEME'
)

function Test-ConfigNumber {
  param($Value)
  return ($Value -match '^[0-9]+(\.[0-9]+)?$')
}

function Test-ConfigCheck {
  param([string]$Key, [string]$Value)
  switch ($Key) {
    'SAMPLE_INTERVAL_MIN' {
      return ($Value -match '^[0-9]{1,2}$' -and [int]$Value -ge 1 -and [int]$Value -le 59)
    }
    'DAILY_REPORT_HOUR' {
      return ($Value -match '^[0-9]{1,2}$' -and [int]$Value -le 23)
    }
    { $_ -in 'MEM_AVAIL_MIN_PCT', 'SWAP_USED_MAX_PCT', 'CPU_MAX_PCT', 'DISK_USED_MAX_PCT' } {
      return ($Value -match '^[0-9]{1,3}(\.[0-9]{1,2})?$' -and [double]$Value -le 100)
    }
    { $_ -in 'PROC_RSS_MAX_MB', 'ALERT_COOLDOWN_MIN', 'LEFTOVER_RSS_MB', 'LEFTOVER_CPU_PCT' } {
      return ($Value -match '^[0-9]{1,7}$')
    }
    { $_ -in 'TELEGRAM_ENABLED', 'EMAIL_ENABLED' } {
      return ($Value -match '^[01]$')
    }
    'TELEGRAM_BOT_TOKEN' { return ($Value -match '^([0-9]+:[A-Za-z0-9_-]+)?$') }
    'TELEGRAM_CHAT_ID'   { return ($Value -match '^(-?[0-9]+)?$') }
    'EMAIL_TO'           { return ($Value -match '^([A-Za-z0-9._+][A-Za-z0-9._+-]*@[A-Za-z0-9.-]+)?$') }
    'DASH_THEME'         { return ($Value -match '^(snitchd|dracula|nord|gruvbox|catppuccin|tokyonight)$') }
    'HEARTBEAT_URL'      { return ($Value -match '^(https://[A-Za-z0-9._~:/?\&=%+\-]+)?$') }
    default { return $false }
  }
}

function Test-ConfigValues {
  param([hashtable]$Cfg)
  foreach ($k in @('SAMPLE_INTERVAL_MIN', 'PROC_RSS_MAX_MB', 'LEFTOVER_CPU_PCT', 'LEFTOVER_RSS_MB', 'ALERT_COOLDOWN_MIN', 'DAILY_REPORT_HOUR')) {
    $v = [string]$Cfg[$k]
    if ($v -notmatch '^[0-9]+$') { Die "config: $k must be a whole number (got '$v')" }
    $Cfg[$k] = [string][int]$v
  }
  foreach ($k in @('MEM_AVAIL_MIN_PCT', 'SWAP_USED_MAX_PCT', 'CPU_MAX_PCT', 'DISK_USED_MAX_PCT')) {
    $v = [string]$Cfg[$k]
    if ($v -notmatch '^[0-9]+(\.[0-9]+)?$') { Die "config: $k must be a number (got '$v')" }
  }
  if ([int]$Cfg['SAMPLE_INTERVAL_MIN'] -lt 1 -or [int]$Cfg['SAMPLE_INTERVAL_MIN'] -gt 59) {
    Die 'config: SAMPLE_INTERVAL_MIN must be between 1 and 59'
  }
  if ([int]$Cfg['DAILY_REPORT_HOUR'] -gt 23) {
    Die 'config: DAILY_REPORT_HOUR must be between 0 and 23'
  }
}

# Parse a snitchd.conf file into a hashtable. Mirrors the KEY=value format of the Linux version.
function Read-ConfigFile {
  param([string]$Path)
  $out = @{}
  foreach ($raw in ((Read-TextFile $Path) -split "`r?`n")) {
    $line = $raw.Trim()
    if ($line -eq '' -or $line.StartsWith('#')) { continue }
    if ($line -match '^([A-Za-z_][A-Za-z0-9_]*)=(.*)$') {
      $key = $Matches[1]
      $rest = $Matches[2].Trim()
      if ($rest.StartsWith('"')) {
        $end = $rest.IndexOf('"', 1)
        if ($end -ge 0) { $val = $rest.Substring(1, $end - 1) } else { $val = $rest.Trim('"') }
      } elseif ($rest.StartsWith("'")) {
        $end = $rest.IndexOf("'", 1)
        if ($end -ge 0) { $val = $rest.Substring(1, $end - 1) } else { $val = $rest.Trim("'") }
      } else {
        $hash = $rest.IndexOf('#')
        if ($hash -ge 0) { $rest = $rest.Substring(0, $hash) }
        $val = $rest.Trim()
      }
      $out[$key] = $val
    }
  }
  return $out
}

function Load-Config {
  $script:Cfg = Get-ConfigDefaults
  if (-not (Test-Path -LiteralPath $script:ConfigFile)) { return }
  $fileCfg = Read-ConfigFile $script:ConfigFile
  foreach ($k in $fileCfg.Keys) {
    if ($script:ConfigKeys -contains $k) { $script:Cfg[$k] = [string]$fileCfg[$k] }
  }
  Test-ConfigValues $script:Cfg
}

function Get-Cfg {
  param([string]$Key)
  if (-not $script:Cfg) { $script:Cfg = Get-ConfigDefaults }
  if ($script:Cfg.ContainsKey($Key)) { return $script:Cfg[$Key] }
  return ''
}

function Test-FileFresh {
  param([string]$Path)
  if (-not (Test-Path -LiteralPath $Path)) { return $false }
  $item = Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
  if (-not $item) { return $false }
  $mins = 2 * [int](Get-Cfg 'SAMPLE_INTERVAL_MIN') + 1
  return (((Get-Date) - $item.LastWriteTime).TotalMinutes -lt $mins)
}

function Set-PrivateFileAcl {
  param([string]$Path)
  if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { return }
  try {
    $user = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
    & icacls.exe $Path /inheritance:r /grant:r "${user}:(R,W)" 2>$null | Out-Null
  } catch { }
}

function Set-Config {
  param([string]$Key, [string]$Value)
  if (-not (Test-ConfigCheck $Key $Value)) { return $false }
  $dir = Split-Path -Parent $script:ConfigFile
  if ($dir -and -not (Test-Path -LiteralPath $dir)) {
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
  }
  $lockPath = $script:ConfigFile + '.lock'
  $mutex = $null
  try {
    $deadline = (Get-Date).AddSeconds(5)
    while (-not $mutex) {
      try {
        $mutex = [System.IO.File]::Open($lockPath, 'OpenOrCreate', 'ReadWrite', 'None')
      } catch {
        if ((Get-Date) -ge $deadline) { return $false }
        Start-Sleep -Milliseconds 50
      }
    }
    $file = $script:ConfigFile
    # follow a symlink on Windows if one exists
    try {
      $item = Get-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
      if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        $target = $item.Target
        if ($target) { $file = $target }
      }
    } catch { }
    $lines = @()
    if (Test-Path -LiteralPath $file) {
      $lines = @(((Read-TextFile $file) -split "`r?`n") | Where-Object { $_ -notmatch ('^\s*' + [regex]::Escape($Key) + '=') -and $_ -ne '' })
    }
    $lines += ($Key + '="' + $Value + '"')
    $tmp = $file + '.tmp-' + [guid]::NewGuid().ToString('N')
    Write-TextFile $tmp (($lines -join "`n") + "`n")
    if (Test-Path -LiteralPath $file) {
      Move-Item -LiteralPath $tmp -Destination $file -Force
    } else {
      Move-Item -LiteralPath $tmp -Destination $file
    }
    Set-PrivateFileAcl $file
    return $true
  } catch {
    return $false
  } finally {
    if ($mutex) { $mutex.Dispose() }
  }
}

function Get-ConfigReport {
  $lines = @()
  foreach ($k in $script:ConfigKeys) {
    if ($k -eq 'TELEGRAM_BOT_TOKEN' -or $k -eq 'HEARTBEAT_URL') {
      if ((Get-Cfg $k) -ne '') { $lines += "$k=set" } else { $lines += "$k=not set" }
    } else {
      $lines += "$k=$(Get-Cfg $k)"
    }
  }
  return $lines
}

function Initialize-State {
  try {
    New-Item -ItemType Directory -Force -Path (Join-Path $script:StateDir 'cooldown') | Out-Null
    New-Item -ItemType Directory -Force -Path (Join-Path $script:StateDir 'actions') | Out-Null
  } catch {
    Die "cannot create state folder $script:StateDir"
  }
}

function Clear-CsvValue {
  param([string]$Value)
  if ($null -eq $Value) { return '' }
  $s = $Value -replace ',', ' ' -replace '"', "'" -replace "`r", ' ' -replace "`n", ' '
  return $s
}

function Get-LogHeader {
  param([string]$Path)
  switch ([System.IO.Path]::GetFileName($Path)) {
    'memory.csv' { return 'timestamp,total_kb,used_kb,avail_kb,avail_pct,swap_used_kb,swap_used_pct,top_pid,top_comm,top_rss_kb' }
    'cpu.csv'    { return 'timestamp,cpu_pct,load1,load5,load15,ctxt_per_sec,top_pid,top_comm,top_cpu_pct' }
    'procs.csv'  { return 'timestamp,total,running,sleeping,disk_wait,stopped,zombie' }
    'events.csv' { return 'timestamp,rule,severity,pid,comm,detail,notified' }
    default      { return $null }
  }
}

function Add-LogRow {
  param([string]$File, [string]$Row)
  $path = if ([System.IO.Path]::IsPathRooted($File)) { $File } else { Join-Path $script:StateDir $File }
  $dir = Split-Path -Parent $path
  if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  if (-not (Test-Path -LiteralPath $path) -or (Get-Item -LiteralPath $path).Length -eq 0) {
    $header = Get-LogHeader $path
    if ($header) { Append-TextFile $path ($header + "`n") }
  }
  Append-TextFile $path ($Row + "`n")
}

function Invoke-LogTrim {
  param([string]$Path)
  $max = 100000
  if ($env:SNITCHD_LOG_MAX_ROWS -and $env:SNITCHD_LOG_MAX_ROWS -match '^[1-9][0-9]{0,8}$') { $max = [int]$env:SNITCHD_LOG_MAX_ROWS }
  if (-not (Test-Path -LiteralPath $Path)) { return }
  $header = Get-LogHeader $Path
  $lines = [System.IO.File]::ReadAllLines($Path, $script:Utf8NoBom)
  $count = $lines.Count
  if ($header) { $count = $count - 1 }
  if ($count -le ($max + [int]($max / 10))) { return }
  $keep = @()
  if ($header) { $keep += $header }
  $data = if ($header) { $lines | Select-Object -Skip 1 } else { $lines }
  $keep += @($data | Select-Object -Last $max)
  $tmp = $Path + '.tmp-' + [guid]::NewGuid().ToString('N')
  Write-TextFile $tmp (($keep -join "`n") + "`n")
  if ($header) {
    Move-Item -LiteralPath $tmp -Destination $Path -Force
  } else {
    [System.IO.File]::Copy($tmp, $Path, $true)
    Remove-Item -LiteralPath $tmp -Force
  }
}

# ---------------------------------------------------------------- locking

function Enter-FileLock {
  param([string]$Path, [int]$WaitSeconds = 0)
  $deadline = (Get-Date).AddSeconds($WaitSeconds)
  while ($true) {
    try {
      return [System.IO.File]::Open($Path, 'OpenOrCreate', 'ReadWrite', 'None')
    } catch {
      if ($WaitSeconds -le 0 -or (Get-Date) -ge $deadline) { return $null }
      Start-Sleep -Milliseconds 50
    }
  }
}

function Exit-FileLock {
  param($Lock)
  if ($Lock) { try { $Lock.Dispose() } catch { } }
}

function Write-LockLogEvent {
  param([string]$Row)
  Initialize-State
  $lock = Enter-FileLock (Join-Path $script:StateDir 'lock') 5
  try {
    if ($lock) { Add-LogRow 'events.csv' $Row }
  } finally {
    Exit-FileLock $lock
  }
}

# ---------------------------------------------------------------- small helpers

function Test-NumLt {
  param($A, $B)
  return ([double]$A -lt [double]$B)
}

function Test-NumGt {
  param($A, $B)
  return ([double]$A -gt [double]$B)
}

function Get-MibText {
  param($Kb)
  $kb = [double]$Kb
  if ($kb -ge 1048576) { return ('{0:F1} GiB' -f ($kb / 1048576)) }
  return ('{0:F0} MiB' -f ($kb / 1024))
}

function Get-SizeText {
  param($Kb)
  $kb = [double]$Kb
  if ($kb -ge 1048576) { return ('{0:F1}G' -f ($kb / 1048576)) }
  return ('{0:F0}M' -f ($kb / 1024))
}

function Get-GibText {
  param($Kb)
  $v = [math]::Floor((([double]$Kb * 10) + 524288) / 1048576)
  return ('{0}.{1}' -f [int]($v / 10), [int]($v % 10))
}

function Get-StateWord {
  param([string]$State)
  switch ($State) {
    'R' { return 'running' }
    'S' { return 'sleeping' }
    'D' { return 'disk wait' }
    'Z' { return 'zombie' }
    'T' { return 'paused' }
    't' { return 'paused' }
    'I' { return 'idle' }
    default { return $State }
  }
}

function Get-DeltaText {
  param([double]$Value, [int]$Digits = 1)
  return $Value.ToString('F' + $Digits, [System.Globalization.CultureInfo]::InvariantCulture)
}

function ConvertTo-RowString {
  param($Items)
  return ($Items -join "`t")
}

function Get-Field {
  param([string]$Line, [int]$Index)
  $parts = $Line -split "`t"
  if ($Index -lt $parts.Count) { return $parts[$Index] }
  return ''
}

function Test-IsWindowsPlatform {
  return ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT)
}
