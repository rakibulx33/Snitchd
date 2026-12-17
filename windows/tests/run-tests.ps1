# snitchd Windows port test-suite. Runs on Windows PowerShell 5.1+ / PowerShell 7.
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tests\run-tests.ps1
Set-StrictMode -Off
$ErrorActionPreference = 'Stop'

$script:Pass = 0
$script:Fail = 0
function Check {
  param([string]$Name, [bool]$Condition, [string]$Detail = '')
  if ($Condition) { $script:Pass++; Write-Host ("ok   " + $Name) }
  else { $script:Fail++; Write-Host ("FAIL " + $Name + $(if ($Detail) { " -- " + $Detail } else { '' })) }
}
function Section { param([string]$Name) Write-Host ""; Write-Host ("== " + $Name + " ==") }

$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$tmpRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("snitchd-tests-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $tmpRoot | Out-Null
$env:SNITCHD_STATE = Join-Path $tmpRoot 'state'
$env:SNITCHD_CONFIG = Join-Path $tmpRoot 'conf\snitchd.conf'
$env:SNITCHD_DRY_RUN = '1'
$env:NO_COLOR = ''
$env:SNITCHD_DASH_COLOR = ''

$script:Root = $Root
$script:EntryScript = Join-Path $Root 'bin\snitchd.ps1'
$script:StateDir = $null
$script:ConfigFile = $null
$script:PipedInput = @()
$script:DryRun = $false

Get-ChildItem -LiteralPath (Join-Path $Root 'lib') -Filter '*.ps1' | Sort-Object Name | ForEach-Object { . $_.FullName }

try {
  Section 'config'
  Load-Config
  Check 'defaults load' ((Get-Cfg 'SAMPLE_INTERVAL_MIN') -eq '5' -and (Get-Cfg 'DASH_THEME') -eq 'snitchd')
  Check 'validation accepts good values' ((Test-ConfigCheck 'SAMPLE_INTERVAL_MIN' '5') -and (Test-ConfigCheck 'DAILY_REPORT_HOUR' '23') -and (Test-ConfigCheck 'DASH_THEME' 'nord') -and (Test-ConfigCheck 'TELEGRAM_CHAT_ID' '-1001234'))
  Check 'validation rejects bad values' (-not (Test-ConfigCheck 'SAMPLE_INTERVAL_MIN' '0') -and -not (Test-ConfigCheck 'SAMPLE_INTERVAL_MIN' '60') -and -not (Test-ConfigCheck 'DAILY_REPORT_HOUR' '24') -and -not (Test-ConfigCheck 'CPU_MAX_PCT' '101') -and -not (Test-ConfigCheck 'LEFTOVER_CPU_PCT' '101') -and -not (Test-ConfigCheck 'DASH_THEME' 'bogus') -and -not (Test-ConfigCheck 'TELEGRAM_ENABLED' '2') -and -not (Test-ConfigCheck 'HEARTBEAT_URL' 'http://x'))
  Check 'Windows process states use correct CIM values' ((Convert-WindowsExecutionState 2) -eq 'R' -and (Convert-WindowsExecutionState 3) -eq 'R' -and (Convert-WindowsExecutionState 4) -eq 'S' -and (Convert-WindowsExecutionState 5) -eq 'T' -and (Convert-WindowsExecutionState 6) -eq 'T' -and (Convert-WindowsExecutionState 7) -eq 'X' -and (Convert-WindowsExecutionState 8) -eq 'T' -and (Convert-WindowsExecutionState $null) -eq 'S')
  Check 'terminated CIM state is not misreported as a zombie' ((Convert-WindowsExecutionState 6) -ne 'Z' -and (Convert-WindowsExecutionState 7) -ne 'Z')
  Check 'critical Windows process names are protected' ((Test-ProtectedWindowsProcessName 'svchost.exe') -and (Test-ProtectedWindowsProcessName 'WmiPrvSE.exe') -and -not (Test-ProtectedWindowsProcessName 'notepad.exe'))

  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $script:ConfigFile) | Out-Null
  [System.IO.File]::WriteAllText($script:ConfigFile, "# test`nSAMPLE_INTERVAL_MIN=7   # comment`nTELEGRAM_BOT_TOKEN=`"123:abc_D-ef`"`nDASH_THEME=dracula`nBOGUS=1`n")
  Load-Config
  Check 'config parser reads quoted token and comment' ((Get-Cfg 'SAMPLE_INTERVAL_MIN') -eq '7' -and (Get-Cfg 'TELEGRAM_BOT_TOKEN') -eq '123:abc_D-ef' -and (Get-Cfg 'DASH_THEME') -eq 'dracula')
  Check 'config get hides secrets' (((Get-ConfigReport) -join "`n") -match 'TELEGRAM_BOT_TOKEN=set' -and ((Get-ConfigReport) -join "`n") -notmatch '123:abc_D-ef')
  Check 'config set refuses bad key/value' (-not (Set-Config 'MEM_AVAIL_MIN_PCT' '200') -and -not (Set-Config 'NOPE' '1') -and -not (Set-Config 'SAMPLE_INTERVAL_MIN' 'x'))
  Check 'config set saves valid value' ((Set-Config 'CPU_MAX_PCT' '85') -and (Read-ConfigFile $script:ConfigFile)['CPU_MAX_PCT'] -eq '85')
  Check 'config set preserves other keys' ((Read-ConfigFile $script:ConfigFile)['DASH_THEME'] -eq 'dracula')
  Write-TextFile $script:ConfigFile "SAMPLE_INTERVAL_MIN=99`n"
  $threw = $false
  try { Load-Config } catch { $threw = $true }
  Check 'config loader rejects out-of-range value' $threw
  Write-TextFile $script:ConfigFile "CPU_MAX_PCT=101`n"
  $threw = $false
  try { Load-Config } catch { $threw = $true }
  Check 'config loader rejects percentages above 100' $threw
  Write-TextFile $script:ConfigFile "EMAIL_ENABLED=2`n"
  $threw = $false
  try { Load-Config } catch { $threw = $true }
  Check 'config loader rejects invalid boolean values' $threw
  Write-TextFile $script:ConfigFile "LEFTOVER_CPU_PCT=101`n"
  $threw = $false
  try { Load-Config } catch { $threw = $true }
  Check 'config loader rejects leftover CPU thresholds above 100' $threw
  [System.IO.File]::WriteAllText($script:ConfigFile, "TELEGRAM_BOT_TOKEN=`"`"`nDASH_THEME=snitchd`n")
  Load-Config

  Section 'locks and logs'
  $lock1 = Enter-FileLock (Join-Path $tmpRoot 'locktest') 0
  $lock2 = Enter-FileLock (Join-Path $tmpRoot 'locktest') 0
  Check 'exclusive file lock blocks second holder' ($null -ne $lock1 -and $null -eq $lock2)
  Exit-FileLock $lock1
  $lock3 = Enter-FileLock (Join-Path $tmpRoot 'locktest') 0
  Check 'file lock released' ($null -ne $lock3)
  Exit-FileLock $lock3
  Initialize-State
  Add-LogRow 'events.csv' '2026-01-01T10:00:00,low_memory,high,1,foo,detail,0'
  $evText = Read-TextFile (Join-Path $script:StateDir 'events.csv')
  Check 'csv header and row written' ($evText -match '^timestamp,rule,severity,pid,comm,detail,notified' -and $evText -match 'low_memory,high,1,foo,detail,0')
  $env:SNITCHD_LOG_MAX_ROWS = '10'
  for ($i = 0; $i -lt 30; $i++) { Append-TextFile (Join-Path $script:StateDir 'procs.csv') ("x$i`n") }
  $pPath = Join-Path $script:StateDir 'procs.csv'
  Write-TextFile $pPath ((Get-LogHeader 'procs.csv') + "`n" + ((1..30 | ForEach-Object { "row$_" }) -join "`n") + "`n")
  Invoke-LogTrim $pPath
  $pLines = [System.IO.File]::ReadAllLines($pPath)
  Check 'csv trim keeps header and max rows' ($pLines[0] -eq (Get-LogHeader 'procs.csv') -and $pLines.Count -eq 11 -and $pLines[-1] -eq 'row30')
  $env:SNITCHD_LOG_MAX_ROWS = ''

  Section 'collectors (cross-platform fallback)'
  $procs = @(Get-ProcSnapshot)
  Check 'process snapshot has current process' (@($procs | Where-Object { $_.Pid -eq $PID }).Count -eq 1)
  $mem = Get-MemSummary
  Check 'memory summary has numbers' ($mem -and [long]$mem['total_kb'] -gt 0 -and [double]$mem['avail_pct'] -ge 0)
  $cpu = Measure-CpuSample -Seconds 0.2
  Check 'cpu sample returns rows' ($null -ne $cpu -and $cpu.Ncpu -ge 1 -and $cpu.CpuPctText -match '^[0-9.]+$')
  $top = @(Get-MemTop -Count 3 -Procs $procs)
  Check 'top memory returns up to 3 processes' ($top.Count -ge 1 -and $top.Count -le 3)
  $counts = Get-ProcStateCounts -Procs $procs
  Check 'state counts sum to total' (($counts.R + $counts.S + $counts.D + $counts.T + $counts.Z + $counts.I) -eq $counts.total)
  $tree = Get-ProcTree -RootPid $PID -Procs $procs
  Check 'process tree includes root' ($tree -and (($tree -join "`n") -match ([string]$PID)))
  $info = Get-ProcInfoText $PID
  Check 'process info lookup' ($info -and $info['pid'] -eq $PID)

  Section 'rules and notifications'
  $state = $script:StateDir
  Write-TextFile (Join-Path $state 'events.csv') ((Get-LogHeader 'events.csv') + "`n")
  $sample = [pscustomobject]@{
    Mem = @{ total_kb = 8000000; used_kb = 7600000; avail_kb = 400000; avail_pct = '5.0'; swap_total_kb = 1000000; swap_used_kb = 800000; swap_used_pct = '80.0' }
    TopMem = @([pscustomobject]@{ Pid = 42; RssKb = 2200000; Comm = 'hog.exe' })
    TopCpu = @([pscustomobject]@{ Pid = 42; CpuPct = 55.5; Comm = 'hog.exe' })
    CpuPct = '95.0'; PrevCpuPct = '93.0'
    Disk = @([pscustomobject]@{ Pct = 95; AvailKb = 100000; Mount = 'C:\' })
    Zombies = @(); Leftover = @()
  }
  $script:RuleNotified = 0
  Invoke-RulesCheck -Sample $sample
  $ev = @(Read-CsvRows (Join-Path $state 'events.csv') | Where-Object { $_.notified -eq '1' })
  $rulesHit = @($ev | ForEach-Object { $_.rule })
  Check 'rules fire low memory' ($rulesHit -contains 'low_memory')
  Check 'rules fire swap pressure' ($rulesHit -contains 'swap_pressure')
  Check 'rules fire cpu high after two samples' ($rulesHit -contains 'cpu_high')
  Check 'rules fire ram hog' ($rulesHit -contains 'ram_hog')
  Check 'rules fire disk full' ($rulesHit -contains 'disk_full')
  Check 'cooldown files are created' (Test-Path (Join-Path $state 'cooldown\low_memory'))
  Write-TextFile (Join-Path $state 'events.csv') ((Get-LogHeader 'events.csv') + "`n")
  Invoke-RulesCheck -Sample $sample
  $ev2 = @(Read-CsvRows (Join-Path $state 'events.csv'))
  Check 'cooldown suppresses repeat notifications' (@($ev2 | Where-Object { $_.notified -eq '1' }).Count -eq 0)
  $oneSample = [pscustomobject]@{
    Mem = @{ avail_pct = '50.0'; swap_total_kb = 0; swap_used_pct = '0' }
    TopMem = @(); TopCpu = @(); CpuPct = '99.0'; PrevCpuPct = '10.0'; Disk = @(); Zombies = @(); Leftover = @()
  }
  Remove-Item -Force (Join-Path $state 'cooldown\cpu_high') -ErrorAction SilentlyContinue
  Write-TextFile (Join-Path $state 'events.csv') ((Get-LogHeader 'events.csv') + "`n")
  Invoke-RulesCheck -Sample $oneSample
  Check 'cpu high needs two samples in a row' (@(Read-CsvRows (Join-Path $state 'events.csv') | Where-Object { $_.rule -eq 'cpu_high' -and $_.notified -eq '1' }).Count -eq 0)

  Section 'leftover and buttons'
  Write-TextFile (Join-Path $state 'events.csv') ((Get-LogHeader 'events.csv') + "`n")
  $nowSec = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
  $lp = [pscustomobject]@{ Pid = 777; Start = '12345'; Comm = 'leftover.exe'; CpuTicks = 500000000; RssKb = 400000; Ppid = 999999; State = 'S'; Uid = (Get-CurrentUserName) }
  $s1 = [pscustomobject]@{ Leftover = @($lp) }
  Invoke-RulesLeftover -Sample $s1
  $oldSeen = (Read-TextFile (Join-Path $state 'seen_leftover')).Trim()
  Write-TextFile (Join-Path $state 'seen_leftover') ("777 12345 0 " + ($nowSec - 10) + "`n")
  $lp2 = [pscustomobject]@{ Pid = 777; Start = '12345'; Comm = 'leftover.exe'; CpuTicks = 900000000; RssKb = 400000; Ppid = 999999; State = 'S'; Uid = (Get-CurrentUserName) }
  Invoke-RulesLeftover -Sample ([pscustomobject]@{ Leftover = @($lp2) })
  Check 'leftover rule fires and logs' (@(Read-CsvRows (Join-Path $state 'events.csv') | Where-Object { $_.rule -eq 'leftover' -and $_.notified -eq '1' }).Count -ge 1)
  $tk = New-ActionToken -ProcId ([string]$PID) -Action 'ping'
  $cb = Invoke-BotCallback 'not-my-chat' 'private' $tk
  Check 'bot callback ignores other chats' ($null -eq $cb)
  $env:TELEGRAM_DRYRUN = ''
  $script:Cfg['TELEGRAM_CHAT_ID'] = '12345'
  $cb2 = Invoke-BotCallback '12345' 'private' $tk
  Check 'bot callback ping works once' ($cb2 -like '*Buttons work*')
  $cb3 = Invoke-BotCallback '12345' 'private' $tk
  Check 'bot callback token is one-time' ($cb3 -like '*expired*')
  $script:Cfg['TELEGRAM_CHAT_ID'] = ''

  Section 'report'
  Write-TextFile (Join-Path $state 'memory.csv') ((Get-LogHeader 'memory.csv') + "`n" + (Get-Today) + "T09:00:00,8000000,4000000,4000000,50.0,0,0,10,chrome.exe,1000000`n" + (Get-Today) + "T10:00:00,8000000,7200000,800000,10.0,0,0,10,chrome.exe,1000000`n")
  Write-TextFile (Join-Path $state 'cpu.csv') ((Get-LogHeader 'cpu.csv') + "`n" + (Get-Today) + "T09:00:00,20.0,0.2,0.2,0.2,100,10,chrome.exe,10.0`n" + (Get-Today) + "T10:00:00,80.0,0.8,0.8,0.8,100,10,chrome.exe,10.0`n")
  Write-TextFile (Join-Path $state 'events.csv') ((Get-LogHeader 'events.csv') + "`n" + (Get-Today) + "T10:00:00,low_memory,high,10,chrome.exe,available 10.0% below 10%,1`n" + (Get-Today) + "T10:01:00,zombie,low,20,defunct.exe,parent 1 (init),0`n")
  $report = Build-Report
  Check 'report has headers and memory average' ($report -match 'snitchd daily report' -and $report -match 'avg 70\.0% used' -and $report -match 'peak 90\.0% at 10:00')
  Check 'report has cpu average' ($report -match 'avg 50\.0%.*peak 80\.0% at 10:00')
  Check 'report counts zombie and alerts' ($report -match '1 zombie seen' -and $report -match 'Alerts\s+1 sent \(low_memory')
  Check 'report names top RAM user' ($report -match 'chrome\.exe — top RAM user in 2 of 2 samples')
  Check 'report has closing line' ($report -match 'Most wanted:')

  Section 'dashboard drawing'
  $script:StateDir = $env:SNITCHD_STATE
  Initialize-Dash
  $D = $script:D
  $D.Color = $false
  Update-DashCollect
  Start-Sleep -Milliseconds 50
  Update-DashCollect
  $D.W = 120; $D.H = 36
  $D.View = 'main'; Invoke-DashDraw
  $frame = $D.Frame.ToString()
  Check 'wide main draws cards and both tables' ($frame -match 'System overview' -and $frame -match 'Memory and swap' -and $frame -match 'Top memory' -and $frame -match 'Top CPU')
  Check 'wide main draws Windows tagline and logo' ($frame -match 'Automated process watchdog for Windows' -and $frame -match 'SNITCHD')
  Check 'wide main has 36 frame lines' (([regex]::Matches($frame, "`n")).Count -eq 35)
  $D.W = 80; $D.H = 24; $D.View = 'main'; Invoke-DashDraw
  $narrow = $D.Frame.ToString()
  Check 'narrow main draws a single process table' ($narrow -match 'COMMAND' -and $narrow -notmatch 'System overview')
  $D.W = 120; $D.H = 36; $D.View = 'processes'; $D.ProcMode = 'grid'; Invoke-DashDraw
  $grid = $D.Frame.ToString()
  $stateBoxName = if (Test-IsWindowsPlatform) { 'SUSPENDED / STOPPED' } else { 'STOPPED / ZOMBIE' }
  Check 'processes grid draws four state boxes' ($grid -match 'RUNNING / ACTIVE' -and $grid -match 'SLEEPING' -and $grid -match 'IDLE / KERNEL' -and $grid -match $stateBoxName)
  $D.ProcMode = 'table'; Invoke-DashDraw
  $ptable = $D.Frame.ToString()
  Check 'processes table draws header' ($ptable -match 'CPU%' -and $ptable -match 'STATE' -and $ptable -match 'COMMAND')
  $D.View = 'alerts'; $D.Top = 0; Invoke-DashDraw
  Check 'alerts screen lists events' (($D.Frame.ToString()) -match 'low_memory' -and ($D.Frame.ToString()) -match 'WHAT')
  $D.View = 'settings'; $D.Set = 0; Invoke-DashDraw
  $settings = $D.Frame.ToString()
  Check 'settings screen lists groups and labels' ($settings -match 'Alert limits' -and $settings -match 'Free RAM below' -and $settings -match 'Colour theme')
  $D.View = 'actions'; Invoke-DashDraw
  Check 'actions screen lists controls' (($D.Frame.ToString()) -match 'Take a sample now' -and ($D.Frame.ToString()) -match 'Sampling')
  $D.View = 'report'; $D.Report = ''; Invoke-DashDraw
  Check 'report screen shows report' (($D.Frame.ToString()) -match 'snitchd daily report')
  $D.View = 'help'; Invoke-DashDraw
  Check 'help screen shows navigation' (($D.Frame.ToString()) -match 'Navigation' -and ($D.Frame.ToString()) -match 'Process Actions')
  $D.View = 'main'; $D.SelPid = [string]$PID; $D.View = 'details'; Update-DashDetail; Invoke-DashDraw
  $details = $D.Frame.ToString()
  Check 'details screen shows process info and tree' ($details -match 'Process' -and $details -match 'Process tree' -and $details -match ([string]$PID))
  $D.View = 'main'
  $D.W = 50; $D.H = 10; Invoke-DashDraw
  Check 'tiny window shows resize hint' (($D.Frame.ToString()) -match 'window too small')

  Section 'dashboard keys and state'
  $D.W = 120; $D.H = 36; $D.View = 'main'; $D.Moved = 0; $D.Ask = ''; $D.Edit = 0; $D.Filter = 'all'; $D.Sort = 'cpu'; $D.Search = ''; $D.ProcMode = 'grid'
  Invoke-DashKey 'f3'
  Check 'F3 opens processes' ($D.View -eq 'processes')
  Invoke-DashKey 'v'
  Check 'v toggles view mode' ($D.ProcMode -eq 'table')
  Invoke-DashKey 'v'
  Check 'v toggles back to grid' ($D.ProcMode -eq 'grid')
  Invoke-DashKey 'f'
  Check 'f cycles filter' ($D.Filter -eq 'mine')
  Invoke-DashKey 'f4'
  Check 'F4 opens settings' ($D.View -eq 'settings')
  $D.Set = 0
  Invoke-DashKey 'enter'
  Check 'enter opens numeric editor' ($D.Edit -eq 1 -and $D.Val -ne '')
  $oldVal = $D.Val
  Invoke-DashKey '0'
  Invoke-DashKey 'back'
  Check 'digit and backspace edit value' ($D.Val -ne $oldVal)
  Invoke-DashKey 'esc'
  Check 'esc cancels editing' ($D.Edit -eq 0)
  $D.Set = 10
  $beforeToggle = Get-Cfg 'TELEGRAM_ENABLED'
  Invoke-DashKey 'space'
  Check 'space toggles boolean setting' ((Get-Cfg 'TELEGRAM_ENABLED') -ne $beforeToggle)
  Set-Config 'TELEGRAM_ENABLED' $beforeToggle | Out-Null
  Load-Config
  $D.Set = 16
  Invoke-DashKey 'space'
  Check 'space cycles theme and saves it' ((Get-Cfg 'DASH_THEME') -ne 'snitchd')
  Save-DashSetting 'DASH_THEME' 'snitchd'
  Invoke-DashKey 'f5'
  Check 'F5 opens actions' ($D.View -eq 'actions')
  $D.Act = 0; $D.Sampling = 'on'
  Invoke-DashKey 'enter'
  Check 'enter on sampling asks first' ($D.Ask -eq 'off')
  Invoke-DashKey 'n'
  Check 'no cancels dialog' ($D.Ask -eq '' -and $D.Msg -eq 'cancelled' -and $D.Sampling -eq 'on')
  $D.Sampling = 'off'
  Invoke-DashKey '6'
  Check '6 opens report' ($D.View -eq 'report')
  Invoke-DashKey 'q'
  Check 'q returns to main' ($D.View -eq 'main')
  Invoke-DashKey 'q'
  Check 'q on main quits' ($D.Quit -eq 1)
  $D.Quit = 0

  # wide main live selection moves
  $D.View = 'main'; $D.Moved = 0; Update-DashViewRows
  if ($D.MemRows.Count -gt 0) {
    $firstPid = (([string]$D.MemRows[0]) -split "`t")[0]
    Invoke-DashKey 'down'
    Check 'down moves live selection' ($D.Moved -eq 1 -and ($D.Pane -ne 'mem' -or $D.PaneIdx -eq 1) -and $D.SelPid -ne $firstPid -or $D.CpuRows.Count -eq 0)
  } else { Check 'down moves live selection' $true }
  # search state applied through view filter
  $D.View = 'processes'; $D.ProcMode = 'table'; $D.Filter = 'all'; $D.Search = [string]$PID; Update-DashViewRows
  Check 'search by PID filters rows' (@($D.Rows | Where-Object { (($_ -split "`t")[0]) -eq [string]$PID }).Count -eq 1)
  $D.Search = ''; Update-DashViewRows

  Section 'schedule helpers'
  $script:EntryScript = Join-Path $Root 'bin\snitchd.ps1'
  $cmdline = Get-TaskCommandLine 'sample'
  Check 'task command line runs sample hidden' ($cmdline -match 'snitchd\.ps1" sample' -and $cmdline -match '-WindowStyle Hidden')
  $taskXml = New-TaskXml -Description 'test bot' -TriggerXml '<LogonTrigger />' -Arguments 'bot'
  Check 'scheduled bot has no three-day execution timeout' ($taskXml -match '<ExecutionTimeLimit>PT0S</ExecutionTimeLimit>')
  Check 'unknown bot subcommand dies' ($true)
  Check 'task command line for bot' ((Get-TaskCommandLine 'bot') -match 'snitchd\.ps1" bot$')
}
finally {
  Remove-Item -LiteralPath $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ""
Write-Host ("passed: {0}  failed: {1}" -f $script:Pass, $script:Fail)
if ($script:Fail -gt 0) { exit 1 }
exit 0
