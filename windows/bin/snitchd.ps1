#!/usr/bin/env pwsh
# snitchd entry point (Windows PowerShell port).
Set-StrictMode -Off
$ErrorActionPreference = 'Stop'

try {
  [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
  $OutputEncoding = New-Object System.Text.UTF8Encoding($false)
} catch { }

$script:PipedInput = @($input)
$script:EntryScript = $PSCommandPath
$script:Root = Split-Path -Parent $PSScriptRoot
$script:ExitCode = 0
$script:DryRun = $false
$script:StateDir = $null
$script:ConfigFile = $null
$script:Cfg = $null

Get-ChildItem -LiteralPath (Join-Path $script:Root 'lib') -Filter '*.ps1' | Sort-Object Name | ForEach-Object {
  . $_.FullName
}

function Show-Usage {
  @"
usage: snitchd <command>
  status | dashboard | sample | top [--mem|--cpu] [N] | zombies | orphans
  tree [PID] | kill PID | pause PID | resume PID|all | held
  report [--dry-run] | test-alert | install | uninstall | health
  config get | config set KEY (value on standard input) | bot [install|uninstall]
  --help | --version
"@
}

function Read-StdinValue {
  if ($script:PipedInput -and $script:PipedInput.Count -gt 0) {
    return ((@($script:PipedInput) | ForEach-Object { [string]$_ }) -join "`n").TrimEnd("`r", "`n")
  }
  try { return [Console]::In.ReadToEnd().TrimEnd("`r", "`n") } catch { return '' }
}

# ---------------------------------------------------------------- collecting one sample

function Invoke-CollectSample {
  param([double]$Seconds = 2)
  $snapshot = Get-ProcSnapshot
  $mem = Get-MemSummary
  $cpu = Measure-CpuSample -Seconds $Seconds
  $topMem = Get-MemTop -Count 5 -Procs $snapshot
  $counts = Get-ProcStateCounts -Procs $snapshot
  $zombies = Get-ProcZombies -Procs $snapshot
  $disk = Get-DiskList
  $leftover = Get-LeftoverList -Procs $snapshot
  return [pscustomobject]@{
    Mem = $mem; Cpu = $cpu; TopMem = @($topMem); TopCpu = @($cpu.Top | Select-Object -First 3);
    Zombies = @($zombies); Counts = $counts; Disk = @($disk); Leftover = @($leftover);
    Snapshot = $snapshot
  }
}

function Get-PrevCpuPct {
  $path = Join-Path $script:StateDir 'cpu.csv'
  if (-not (Test-FileFresh $path)) { return '' }
  $last = ''
  foreach ($line in [System.IO.File]::ReadLines($path)) { if ($line.Trim()) { $last = $line } }
  if (-not $last) { return '' }
  $f = $last -split ','
  if ($f.Count -gt 1) { return $f[1] }
  return ''
}

function Invoke-SampleCommand {
  Initialize-State
  $lock = Enter-FileLock (Join-Path $script:StateDir 'lock') 0
  if (-not $lock) { return }   # a previous run is still going: skip this one
  try {
    $sample = Invoke-CollectSample -Seconds ([double]$(if ($env:SNITCHD_SAMPLE_SECS) { $env:SNITCHD_SAMPLE_SECS } else { '2' }))
    if (-not $sample.Mem) { Die 'cannot read memory information' }
    $mem = $sample.Mem
    $topMem = @($sample.TopMem)
    $topCpu = @($sample.TopCpu)
    $tpid = '-'; $tkb = '0'; $tcomm = '-'
    if ($topMem.Count -gt 0) { $tpid = [string]$topMem[0].Pid; $tkb = [string]$topMem[0].RssKb; $tcomm = [string]$topMem[0].Comm }
    $cpid = '-'; $cpct = '0'; $ccomm = '-'
    if ($topCpu.Count -gt 0) { $cpid = [string]$topCpu[0].Pid; $cpct = Get-DeltaText $topCpu[0].CpuPct 1; $ccomm = [string]$topCpu[0].Comm }
    $ts = Now-Iso
    $cnt = $sample.Counts
    $cpuPct = $sample.Cpu.CpuPctText
    $prevCpu = Get-PrevCpuPct

    Add-LogRow 'memory.csv' ("{0},{1},{2},{3},{4},{5},{6},{7},{8},{9}" -f $ts, $mem['total_kb'], $mem['used_kb'], $mem['avail_kb'], $mem['avail_pct'], $mem['swap_used_kb'], $mem['swap_used_pct'], $tpid, (Clear-CsvValue $tcomm), $tkb)
    Add-LogRow 'cpu.csv' ("{0},{1},{2},{3},{4},{5},{6},{7},{8}" -f $ts, $cpuPct, $sample.Cpu.Load1, $sample.Cpu.Load5, $sample.Cpu.Load15, $sample.Cpu.CtxtPerSec, $cpid, (Clear-CsvValue $ccomm), $cpct)
    Add-LogRow 'procs.csv' ("{0},{1},{2},{3},{4},{5},{6}" -f $ts, $cnt.total, $cnt.R, ([int]$cnt.S + [int]$cnt.I), $cnt.D, $cnt.T, $cnt.Z)

    $ruleSample = [pscustomobject]@{
      Mem = $mem; TopMem = $topMem; TopCpu = $topCpu; Zombies = $sample.Zombies;
      CpuPct = $cpuPct; PrevCpuPct = $prevCpu; Disk = $sample.Disk; Leftover = $sample.Leftover
    }
    Invoke-RulesCheck -Sample $ruleSample
    Invoke-DailyReportIfDue
    Send-Heartbeat
    foreach ($f in @('memory.csv', 'cpu.csv', 'procs.csv', 'events.csv', 'cron.log')) {
      try { Invoke-LogTrim (Join-Path $script:StateDir $f) } catch { }
    }
  } finally {
    Exit-FileLock $lock
  }
}

# ---------------------------------------------------------------- status

function Invoke-StatusCommand {
  $sample = Invoke-CollectSample -Seconds ([double]$(if ($env:SNITCHD_SAMPLE_SECS) { $env:SNITCHD_SAMPLE_SECS } else { '1' }))
  $mem = $sample.Mem
  if (-not $mem) { Die 'cannot read memory information' }
  $ts = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
  Write-Output ('snitchd · {0} · {1}' -f (Get-HostName), $ts)
  Write-Output ''
  $totalG = [double]$mem['total_kb'] / 1048576.0
  $usedG = [double]$mem['used_kb'] / 1048576.0
  $swtG = [double]$mem['swap_total_kb'] / 1048576.0
  $swuG = [double]$mem['swap_used_kb'] / 1048576.0
  Write-Output ('memory    {0:F1} / {1:F1} GiB used      available {2}%' -f $usedG, $totalG, $mem['avail_pct'])
  Write-Output ('swap      {0:F1} / {1:F1} GiB used' -f $swuG, $swtG)
  $cpu = $sample.Cpu
  if ($cpu.Ncpu -gt 0) {
    Write-Output ('cpu       {0}%    load {1} {2} {3}   ({4} cpus)' -f $cpu.CpuPctText, $cpu.Load1, $cpu.Load5, $cpu.Load15, $cpu.Ncpu)
  } else {
    Write-Output 'cpu       unavailable'
  }
  $cnt = $sample.Counts
  Write-Output ('procs     {0} total · R {1} · S {2} · D {3} · T {4} · I {5} · Z {6}' -f $cnt.total, $cnt.R, $cnt.S, $cnt.D, $cnt.T, $cnt.I, $cnt.Z)
  if (@($sample.Zombies).Count -gt 0) {
    $z = @($sample.Zombies)[0]
    Write-Output ('zombie    pid {0} ({1}) parent {2} ({3}) never called wait()' -f $z.Pid, $z.Comm, $z.Ppid, $z.ParentComm)
  }
  foreach ($d in @($sample.Disk | Select-Object -First 3)) {
    Write-Output ('disk      {0}% used  {1} free  {2}' -f $d.Pct, (Get-MibText $d.AvailKb), $d.Mount)
  }
  $heldPath = Join-Path $script:StateDir 'held'
  if ((Test-Path -LiteralPath $heldPath) -and (Read-TextFile $heldPath).Trim()) {
    Write-Output ('paused    {0}' -f (Get-HeldText))
  }
  if (Test-HealthStale) { Write-Output 'WARNING   sampling is stale (snitchd health)' }
  $topRam = @()
  foreach ($p in @($sample.TopMem | Select-Object -First 3)) { $topRam += ('{0} {1:F1} GiB' -f $p.Comm, ([double]$p.RssKb / 1048576.0)) }
  $topCpuText = @()
  foreach ($p in @($cpu.Top | Select-Object -First 3)) { $topCpuText += ('{0} {1}%' -f $p.Comm, (Get-DeltaText $p.CpuPct 1)) }
  Write-Output ('top ram   {0}' -f $(if ($topRam.Count) { $topRam -join ' · ' } else { 'none' }))
  Write-Output ('top cpu   {0}' -f $(if ($topCpuText.Count) { $topCpuText -join ' · ' } else { 'none' }))

  $last = ''
  $memCsv = Join-Path $script:StateDir 'memory.csv'
  if (Test-Path -LiteralPath $memCsv) {
    foreach ($line in [System.IO.File]::ReadLines($memCsv)) {
      if (-not $line.Trim()) { continue }
      $f = $line -split ','
      if ($f.Count -gt 0 -and $f[0] -ne 'timestamp') { $last = $f[0] }
    }
  }
  Write-Output ('last log  {0}' -f $(if ($last) { $last } else { 'never (run: snitchd install)' }))
  $evPath = Join-Path $script:StateDir 'events.csv'
  if ((Test-Path -LiteralPath $evPath) -and (Get-Item -LiteralPath $evPath).Length -gt 0) {
    Write-Output 'alerts    last 3 events:'
    $rows = @([System.IO.File]::ReadAllLines($evPath, $script:Utf8NoBom) | Select-Object -Skip 1)
    $tail = @($rows | Select-Object -Last 3)
    foreach ($line in $tail) {
      $f = $line -split ','
      if ($f.Count -ge 6) {
        Write-Output ('          {0}  {1}  {2}  {3}' -f $f[0], $f[1], $f[4], $f[5])
      }
    }
  } else {
    Write-Output 'alerts    none yet'
  }
}

# ---------------------------------------------------------------- top / zombies / orphans / tree

function Invoke-TopCommand {
  param([string[]]$TopArgs)
  $mode = 'mem'; $n = 5
  foreach ($a in $TopArgs) {
    switch ($a) {
      '--mem' { $mode = 'mem' }
      '--cpu' { $mode = 'cpu' }
      default {
        if ($a -notmatch '^[0-9]+$') { Die 'usage: snitchd top [--mem|--cpu] [N]' }
        $n = [int]$a
      }
    }
  }
  if ($mode -eq 'mem') {
    Write-Output ('{0,-8} {1,10}  {2}' -f 'PID', 'RSS_MIB', 'COMM')
    foreach ($p in @(Get-MemTop -Count $n)) {
      Write-Output ('{0,-8} {1,10:F1}  {2}' -f $p.Pid, ([double]$p.RssKb / 1024.0), $p.Comm)
    }
  } else {
    Write-Output ('{0,-8} {1,10}  {2}' -f 'PID', 'CPU_PCT', 'COMM')
    $sample = Measure-CpuSample -Seconds ([double]$(if ($env:SNITCHD_SAMPLE_SECS) { $env:SNITCHD_SAMPLE_SECS } else { '1' }))
    foreach ($p in @(Get-CpuTop -Count $n -Sample $sample)) {
      Write-Output ('{0,-8} {1,10}  {2}' -f $p.Pid, (Get-DeltaText $p.CpuPct 1), $p.Comm)
    }
  }
}

function Show-Zombies {
  if (Test-IsWindowsPlatform) {
    Write-Output 'Windows does not expose Unix zombie process states.'
    return
  }
  $rows = @(Get-ProcZombies)
  if ($rows.Count -eq 0) { Write-Output 'no zombie processes'; return }
  Write-Output ('{0,-8} {1,-8} {2,-18} {3}' -f 'PID', 'PPID', 'COMM', 'PARENT')
  foreach ($z in $rows) {
    Write-Output ('{0,-8} {1,-8} {2,-18} {3}' -f $z.Pid, $z.Ppid, $z.Comm, $z.ParentComm)
  }
}

function Show-Orphans {
  $rows = @(Get-ProcOrphans)
  if ($rows.Count -eq 0) { Write-Output 'no orphan processes'; return }
  Write-Output ('{0,-8} {1,-8} {2}' -f 'PID', 'PPID', 'COMM')
  foreach ($o in $rows) {
    Write-Output ('{0,-8} {1,-8} {2}' -f $o.Pid, $o.Ppid, $o.Comm)
  }
}

function Show-Tree {
  param([string]$ProcId = '')
  if ($ProcId -and $ProcId -notmatch '^[0-9]+$') { Die 'usage: snitchd tree [PID]' }
  $root = 0
  if ($ProcId) { $root = [int]$ProcId }
  $lines = Get-ProcTree -RootPid $root
  if ($null -eq $lines) { Die "no such process: $ProcId" }
  foreach ($l in $lines) { Write-Output $l }
}

# ---------------------------------------------------------------- report / test-alert

function Invoke-ReportCommand {
  param([string]$Opt = '')
  if ($Opt -eq '--dry-run') { $script:DryRun = $true }
  elseif ($Opt -ne '') { Die 'usage: snitchd report [--dry-run]' }
  $text = Build-Report
  if (-not (Send-Notify $text)) { Die 'the report was built but could not be sent' }
}

function Invoke-TestAlert {
  Initialize-State
  $text = ('snitchd · {0} · {1}' -f (Get-HostName), (Get-Date).ToString('HH:mm')) + "`nTEST ALERT`nIf you can read this, snitchd notifications work."
  $markup = ''
  if (Test-ButtonsWork) {
    $markup = New-Buttons '0' @('Test button:ping')
    $text += "`nPress the button to check that Telegram control works."
  } elseif (Test-TelegramReady) {
    $text += "`nNo button: the bot service is not running (snitchd bot install)."
  }
  if (Send-Notify $text $markup) {
    Write-Output 'test alert sent'
  } else {
    Die 'test alert failed. Check TELEGRAM_BOT_TOKEN, TELEGRAM_CHAT_ID and your internet (or msmtp for email).'
  }
}

# ---------------------------------------------------------------- install / uninstall (Task Scheduler)

function Invoke-InstallCommand {
  Initialize-State
  Install-SamplingTask
}

function Invoke-UninstallCommand {
  [void](Invoke-ResumeProcess 'all')
  if (Remove-SamplingTask) {
    Write-Output ("removed the snitchd scheduled task (your logs in {0} are kept)" -f $script:StateDir)
  } else {
    Write-Output ("no scheduled task here (your logs in {0} are kept)" -f $script:StateDir)
  }
}

# ---------------------------------------------------------------- config

function Invoke-ConfigCommand {
  param([string]$Sub = '', [string]$Key = '')
  switch ($Sub) {
    'get' { foreach ($line in (Get-ConfigReport)) { Write-Output $line } }
    'set' {
      if (-not $Key) { Die 'usage: snitchd config set KEY   (the value is read from standard input)' }
      $value = Read-StdinValue
      if (-not (Set-Config $Key $value)) { Die ("config: refused. Unknown setting or bad value for '{0}'" -f $Key) }
      if ($Key -eq 'SAMPLE_INTERVAL_MIN' -and (Test-SamplingOn)) {
        Load-Config
        [void](Install-SamplingTask)
      }
      Write-Output ('saved {0}' -f $Key)
    }
    default { Die 'usage: snitchd config get | config set KEY' }
  }
}

# ---------------------------------------------------------------- main

function Invoke-Main {
  param([string[]]$CliArgs)
  $cmd = if ($CliArgs.Count -gt 0) { [string]($CliArgs[0]) } else { '' }
  $rest = @(if ($CliArgs.Count -gt 1) { $CliArgs[1..($CliArgs.Count - 1)] })
  switch ($cmd) {
    '' { Show-Usage; return }
    { $_ -in '-h', '--help', 'help' } { Show-Usage; return }
    { $_ -in '-V', '--version', 'version' } { Write-Output ('snitchd {0}' -f $script:SnitchdVersion); return }
    { $_ -in 'status', 'dashboard', 'sample', 'top', 'zombies', 'orphans', 'tree', 'kill', 'report', 'test-alert', 'install', 'uninstall', 'health', 'pause', 'resume', 'held', 'config', 'bot' } { }
    default {
      [Console]::Error.WriteLine((Show-Usage))
      $script:ExitCode = 1
      return
    }
  }
  Load-Config

  switch ($cmd) {
    'status' { Invoke-StatusCommand }
    'sample' { Invoke-SampleCommand }
    'top' { Invoke-TopCommand -TopArgs $rest }
    'zombies' { Show-Zombies }
    'orphans' { Show-Orphans }
    'tree' { Show-Tree -ProcId $(if ($rest.Count -gt 0) { [string]$rest[0] } else { '' }) }
    'kill' { Invoke-StopProcess -ProcessIdArg $(if ($rest.Count -gt 0) { [string]$rest[0] } else { '' }) }
    'report' { Invoke-ReportCommand -Opt $(if ($rest.Count -gt 0) { [string]$rest[0] } else { '' }) }
    'test-alert' { Invoke-TestAlert }
    'install' { Invoke-InstallCommand }
    'uninstall' { Invoke-UninstallCommand }
    'health' { Invoke-HealthCommand }
    'pause' { Invoke-PauseProcess -ProcessIdArg $(if ($rest.Count -gt 0) { [string]$rest[0] } else { '' }) }
    'resume' { Invoke-ResumeProcess -Want $(if ($rest.Count -gt 0) { [string]$rest[0] } else { '' }) }
    'held' { Show-HeldProcesses }
    'config' {
      Invoke-ConfigCommand -Sub $(if ($rest.Count -gt 0) { [string]$rest[0] } else { '' }) -Key $(if ($rest.Count -gt 1) { [string]$rest[1] } else { '' })
    }
    'bot' {
      $sub = if ($rest.Count -gt 0) { [string]$rest[0] } else { '' }
      switch ($sub) {
        '' { Invoke-BotRun }
        'install' { Install-Bot }
        'uninstall' { Uninstall-Bot }
        default { Die 'usage: snitchd bot [install|uninstall]' }
      }
    }
    'dashboard' {
      $r = @(Invoke-DashMain -DashArgs $rest)
      foreach ($l in $r) {
        if ($l -is [int] -or $l -is [long]) {
          if ($l -ne 0) { $script:ExitCode = [int]$l }
        } elseif ($null -ne $l) { Write-Output $l }
      }
    }
  }
  return
}

try {
  Invoke-Main -CliArgs @($args)
} catch {
  $msg = $_.Exception.Message
  if ($msg -notmatch '^snitchd: ') { $msg = 'snitchd: ' + $msg }
  [Console]::Error.WriteLine($msg)
  $script:ExitCode = 1
  try {
    if ($args.Count -gt 0 -and [string]$args[0] -eq 'sample') {
      $logDir = if ($env:SNITCHD_STATE) { $env:SNITCHD_STATE } elseif ($script:StateDir) { $script:StateDir } else { Join-Path $HOME '.local/state/snitchd' }
      Append-TextFile (Join-Path $logDir 'cron.log') ((Now-Iso) + ' ' + $msg + "`n")
    }
  } catch { }
}
exit ([int]$script:ExitCode)
