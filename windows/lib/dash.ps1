# snitchd terminal dashboard: data, keys and actions (Windows PowerShell port).
# Drawing is in dash_view.ps1. One process scan per refresh. Keys only change state;
# the loop redraws from what was last collected.

$script:DashRefresh = if ($env:SNITCHD_DASH_REFRESH -and $env:SNITCHD_DASH_REFRESH -match '^[0-9]+(\.[0-9]+)?$') { [double]$env:SNITCHD_DASH_REFRESH } else { 2 }
$script:BootTimeCache = $null

function ConvertTo-Pct10 {
  param($Value)
  $s = ([string]$Value).Trim()
  if ($s -match '^([0-9]+)\.([0-9])') { return ([int]$Matches[1] * 10 + [int]$Matches[2]) }
  if ($s -match '^([0-9]+)') { return ([int]$Matches[1] * 10) }
  return 0
}

function Format-Pct10 {
  param([int]$Tenths)
  if ($Tenths -lt 0) { $Tenths = 0 }
  return ('{0}.{1}' -f [int][math]::Floor($Tenths / 10), ($Tenths % 10))
}

function Get-SystemUptime {
  if (Test-IsWindowsPlatform) {
    try {
      if ($null -eq $script:BootTimeCache) {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        $script:BootTimeCache = [DateTime]$os.LastBootUpTime
      }
      return [math]::Max(0, ((Get-Date) - $script:BootTimeCache).TotalSeconds)
    } catch { return 0 }
  }
  if (Test-Path '/proc/uptime') {
    try {
      $parts = ([System.IO.File]::ReadAllText('/proc/uptime')).Split(' ')
      return [double]$parts[0]
    } catch { }
  }
  return 0
}

function Get-SystemKernel {
  if (Test-IsWindowsPlatform) {
    try {
      $v = [System.Environment]::OSVersion.Version
      $name = if ($v.Build -ge 22000) { '11' } else { '10' }
      return ("{0} (build {1})" -f $name, $v.Build)
    } catch { return 'unknown' }
  }
  try {
    if (Test-Path '/proc/sys/kernel/osrelease') { return (Read-TextFile '/proc/sys/kernel/osrelease').Trim() }
  } catch { }
  return 'unknown'
}

function Get-DashSparkFromCsv {
  param([string]$File, [int]$Column, [switch]$Invert)
  $path = if ([System.IO.Path]::IsPathRooted($File)) { $File } else { Join-Path $script:StateDir $File }
  if (-not (Test-Path -LiteralPath $path)) { return '' }
  try {
    $lines = @([System.IO.File]::ReadAllLines($path, $script:Utf8NoBom))
    if ($lines.Count -le 1) { return '' }
    $tail = @($lines | Select-Object -Last 21 | Select-Object -Skip 1)
    $sparks = @($script:D.SparkArr)
    $n = $sparks.Count
    if ($n -lt 1) { return '' }
    $sb = New-Object System.Text.StringBuilder
    foreach ($line in $tail) {
      $f = $line -split ','
      if ($Column -ge $f.Count) { continue }
      $raw = $f[$Column]
      if ($raw -notmatch '^[0-9]+(\.[0-9]+)?$') { continue }
      $v = [double]$raw
      if ($Invert) { $v = 100 - $v }
      if ($v -lt 0) { $v = 0 }
      if ($v -gt 100) { $v = 100 }
      $idx = [int][math]::Floor($v * $n / 100.0)
      if ($idx -ge $n) { $idx = $n - 1 }
      [void]$sb.Append($sparks[$idx])
    }
    return $sb.ToString()
  } catch { return '' }
}

function Update-DashSpark {
  param([string]$Name, [double]$Value)
  $D = $script:D
  $n = @($D.SparkArr).Count
  if ($n -lt 1) { return }
  if ($Value -lt 0) { $Value = 0 }
  if ($Value -gt 100) { $Value = 100 }
  $idx = [int][math]::Floor($Value * ($n - 1) / 100.0)
  if ($idx -gt ($n - 1)) { $idx = $n - 1 }
  $chart = [string]$D[$Name]
  if (-not $chart) {
    $chart = [string]$D.SparkArr[$idx] * 8
  } else {
    $chart += [string]$D.SparkArr[$idx]
  }
  if ($chart.Length -gt 10) { $chart = $chart.Substring($chart.Length - 10) }
  $D[$Name] = $chart
}

function Test-DashWide {
  $D = $script:D
  return ($D.W -ge 112 -and $D.H -ge 24)
}

function Test-DashGrid {
  $D = $script:D
  return ($D.ProcMode -eq 'grid' -and (Test-DashWide))
}

# ---------------------------------------------------------------- init

function Initialize-Dash {
  $script:D = @{
    View = 'main'; PrevView = 'main'; Sort = 'cpu'; Filter = 'all'; Search = ''
    Paused = 0; Quit = 0; Sel = 0; SelPid = ''; Pane = 'mem'; PaneIdx = 0
    LiveRows = 8; Top = 0; Set = 0; Act = 0; ProcMode = 'grid'; QBox = 'R'; GridCols = 3
    Q = @{ R = @(); S = @(); I = @(); TZ = @() }
    QIdx = @{ R = 0; S = 0; I = 0; TZ = 0 }
    QOff = @{ R = 0; S = 0; I = 0; TZ = 0 }
    QStats = @{ R = '0|0.0|0M'; S = '0|0.0|0M'; I = '0|0.0|0M'; TZ = '0|0.0|0M' }
    DispCpu = 0; DispRam = 0; DispSwap = 0; TgtCpu = 0; TgtRam = 0; TgtSwap = 0
    AnimTick = 0; Trans = 0; Animating = 0
    Msg = ''; Ask = ''; AskText = ''; Target = ''; Wait = ''; WaitUntil = [DateTime]::MinValue; WaitSig = ''
    TopMem = ''; Report = ''; Frame = ''; ScanRows = @(); ScanTicks = $null; ScanTime = $null; PrevRows = @{}; PrevTime = $null; LastTime = $null
    Up = 0; Cpu = 0; Tick = 0
    Rows = @(); MemRows = @(); CpuRows = @(); Hits = @()
    Zombies = @(); Total = 0; Counts = @(0, 0, 0, 0, 0, 0, 0); Mem = $null; BufCacheKb = 0
    Load = ''; Runnable = 0; Threads = 0; Cores = [int][Environment]::ProcessorCount; Temp = 'n/a'
    SparkCpu = ''; SparkRam = ''; Sampling = '?'; Bot = 'off'
    H = 24; W = 80; Detail = ''; Disk = @(); Stale = 0; Live = 0; Moved = 0
    Alert = 'none'; Choice = 0; Edit = 0; Val = ''; Typed = 0
    Host = (Get-HostName); Kernel = (Get-SystemKernel); User = @{}; HeldSet = ''
    Color = $true; True = $false; UTF = $true; LivePal = @('', '', '', '', '', '')
    PXF = @{}; PXB = @{}; Logo = @(); LogoSmall = @(); LogoWord = @(); LogoWordSmall = @()
    LogoW = 0; LogoSmallW = 0; LogoWordW = 0; LogoWordSmallW = 0; LogoSize = 0
    Col = 0; Lines = 0; Line = ''; Shown = 0; First = 0; Down = ''; DEG = 'C'
    Full = '#'; Seg = '#'; Empty = '.'; HR = '-'; VL = '|'; TL = '+'; TR = '+'; BL = '+'; BR = '+'
    PTR = '>'; DOT = '*'; OKM = 'ok'; Arrows = 'up/down'; LR = 'left/right'; SparkArr = @()
    SubBlocks = @('', '.', '.', '-', '-', '=', '#', '#')
  }
  $script:MeName = Get-CurrentUserName
  $D = $script:D
  $D.User[$script:MeName] = Get-SessionShortName $script:MeName
  $enc = ''
  try { $enc = [Console]::OutputEncoding.WebName } catch { }
  $loc = (@($env:LC_ALL, $env:LC_CTYPE, $env:LANG) | Where-Object { $_ }) -join ' '
  $D.UTF = ($enc -match 'utf-?8' -or $loc -match 'utf-?8' -or $env:WT_SESSION -or (Test-IsWindowsPlatform -and [Console]::OutputEncoding.CodePage -eq 65001))
  if ($env:SNITCHD_DASH_COLOR -eq '0' -or $env:NO_COLOR) { $D.Color = $false }
  if ($env:SNITCHD_DASH_COLS -match '^[0-9]+$') { $D.W = [int]$env:SNITCHD_DASH_COLS }
  if ($env:SNITCHD_DASH_LINES -match '^[0-9]+$') { $D.H = [int]$env:SNITCHD_DASH_LINES }
  Initialize-DashView
  $D = $script:D
}

function Get-DashSize {
  $D = $script:D
  $w = 80; $h = 24
  try {
    if (-not [Console]::IsOutputRedirected) {
      $w = [Console]::WindowWidth; $h = [Console]::WindowHeight
    }
  } catch { }
  if ($env:SNITCHD_DASH_COLS -match '^[0-9]+$') { $w = [int]$env:SNITCHD_DASH_COLS }
  if ($env:SNITCHD_DASH_LINES -match '^[0-9]+$') { $h = [int]$env:SNITCHD_DASH_LINES }
  if ($w -lt 1) { $w = 80 }; if ($h -lt 1) { $h = 24 }
  $D.W = $w; $D.H = $h
}

# ---------------------------------------------------------------- data

function Update-DashSlow {
  $D = $script:D
  if (Test-SamplingOn) { $D.Sampling = 'on' } else { $D.Sampling = 'off' }
  if (Test-BotRunning) { $D.Bot = 'on' } else { $D.Bot = 'off' }
  $D.Disk = @(Get-DiskList)
  if (Test-HealthStale) { $D.Stale = 1 } else { $D.Stale = 0 }
  try { Invoke-HoldPrune } catch { }
}

function Update-DashViewRows {
  $D = $script:D
  $D.Zombies = @()
  $D.TopMem = ''
  $D.Total = 0
  $D.Counts = @(0, 0, 0, 0, 0, 0, 0)
  $totalKb = 0.0
  if ($D.Mem) { $totalKb = [double]$D.Mem['total_kb'] }

  $procs = @($D.ScanRows)
  $byPid = @{}
  foreach ($p in $procs) { $byPid[[string]$p.Pid] = $p }
  $heldList = ''
  try {
    $hp = Join-Path $script:StateDir 'held'
    if (Test-Path -LiteralPath $hp) {
      foreach ($line in ((Read-TextFile $hp) -split "`r?`n")) {
        if (-not $line.Trim()) { continue }
        $first = ($line -split '\s+', 2)[0]
        if ($first) { $heldList += " $first " }
      }
    }
  } catch { }
  $D.HeldSet = $heldList
  $me = Get-CurrentUserName
  $meShort = Get-SessionShortName $me

  $dt = 0.0
  if ($D.LastTime -and $D.PrevTime) { $dt = ($D.LastTime - $D.PrevTime).TotalSeconds }
  if ($dt -le 0) { $dt = 1 }
  $ncpu = [int][math]::Max(1, [Environment]::ProcessorCount)

  $counts = @{ total = 0; R = 0; S = 0; D = 0; T = 0; Z = 0; I = 0 }
  $out = New-Object System.Collections.Generic.List[object]
  $search = ([string]$D.Search).ToLowerInvariant()
  $filter = [string]$D.Filter
  $bigRss = 0; $bigPid = ''; $bigComm = ''

  foreach ($p in $procs) {
    $pidStr = [string]$p.Pid
    $start = [string]$p.Start
    $state = [string]$p.State
    if ($state -eq 't') { $state = 'T' }
    $counts.total++
    if ($counts.ContainsKey($state)) { $counts[$state]++ }
    $rss = [long]$p.RssKb
    if ($rss -gt $bigRss) { $bigRss = $rss; $bigPid = $pidStr; $bigComm = [string]$p.Comm }
    if ($state -eq 'Z') {
      $par = [string]$p.Ppid
      $pcomm = if ($par -eq '0') { 'no parent' } elseif ($byPid.ContainsKey($par)) { [string]$byPid[$par].Comm } else { 'unknown' }
      $D.Zombies += [pscustomobject]@{ Pid = $p.Pid; Ppid = $p.Ppid; Comm = $p.Comm; ParentComm = $pcomm }
    }
    if ($filter -eq 'zombie' -and $state -ne 'Z') { continue }
    $uid = if ($p.Uid -and $p.Uid -ne '-') { [string]$p.Uid } else { $me }
    if ($filter -eq 'mine' -and (Get-SessionShortName $uid) -ne $meShort) { continue }
    if ($filter -eq 'paused' -and $state -ne 'T' -and -not ($heldList.Contains(" $pidStr "))) { continue }
    if ($filter -eq 'orphan') {
      $par = [string]$p.Ppid
      if ($p.Pid -le 4 -or $par -eq '0' -or $byPid.ContainsKey($par)) { continue }
    }
    $comm = [string]$p.Comm
    if ($search -and -not ($comm.ToLowerInvariant().Contains($search) -or $pidStr.Contains($search))) { continue }

    $key = $pidStr + '|' + $start
    $cpu = 0.0
    if ($dt -gt 0 -and $D.PrevRows -and $D.PrevRows.ContainsKey($key)) {
      $delta = [double]$p.CpuTicks - [double]$D.PrevRows[$key]
      if ($delta -gt 0) { $cpu = ($delta * 100.0) / (10000000.0 * $dt) }
    }
    $memPct = if ($totalKb -gt 0) { ($rss * 100.0) / $totalKb } else { 0 }
    $uidOut = $uid
    if (-not $D.User.ContainsKey($uidOut)) { $D.User[$uidOut] = Get-SessionShortName $uidOut }
    $out.Add([pscustomobject]@{
      Pid = $p.Pid; Uid = $uidOut; Cpu = $cpu; MemPct = $memPct; State = $state; Rss = $rss;
      Ppid = $p.Ppid; Threads = $p.Threads; Nice = $p.Nice; Comm = $comm; Started = $start
    })
  }
  if ($bigRss -gt 0) { $D.TopMem = ("{0}`t{1}`t{2}" -f $bigPid, $bigRss, $bigComm) }
  $D.Total = $counts.total
  $D.Counts = @($counts.total, $counts.R, $counts.S, $counts.D, $counts.T, $counts.Z, $counts.I)

  $sort = [string]$D.Sort
  $sorted = @($out | Sort-Object @{Expression = {
      switch ($sort) {
        'mem' { -$_.MemPct }
        'pid' { [double]$_.Pid }
        'name' { $_.Comm.ToLowerInvariant() }
        default { -$_.Cpu }
      }
    } }, @{Expression = {
      switch ($sort) {
        'mem' { $_.Pid }
        'pid' { $_.Pid }
        'name' { $_.Comm.ToLowerInvariant() }
        default { $_.Pid }
      }
    } })

  $D.Rows = @($sorted | ForEach-Object {
      ("{0}`t{1}`t{2}`t{3}`t{4}`t{5}`t{6}`t{7}`t{8}`t{9}" -f $_.Pid, $_.Uid, (Get-DeltaText $_.Cpu 1), (Get-DeltaText $_.MemPct 1), $_.State, $_.Rss, $_.Ppid, $_.Threads, $_.Nice, (Clear-CsvValue $_.Comm))
    })
  $D.MemRows = @($out | Sort-Object @{Expression = { $_.Rss }; Descending = $true }, @{Expression = { $_.Pid }; Ascending = $true } | Select-Object -First 100 | ForEach-Object {
      ("{0}`t{1}`t{2}`t{3}`t{4}`t{5}`t{6}`t{7}`t{8}`t{9}" -f $_.Pid, $_.Uid, (Get-DeltaText $_.Cpu 1), (Get-DeltaText $_.MemPct 1), $_.State, $_.Rss, $_.Ppid, $_.Threads, $_.Nice, (Clear-CsvValue $_.Comm))
    })
  $D.CpuRows = @($out | Sort-Object @{Expression = { $_.Cpu }; Descending = $true }, @{Expression = { $_.Rss }; Descending = $true }, @{Expression = { $_.Pid }; Ascending = $true } | Select-Object -First 100 | ForEach-Object {
      ("{0}`t{1}`t{2}`t{3}`t{4}`t{5}`t{6}`t{7}`t{8}`t{9}" -f $_.Pid, $_.Uid, (Get-DeltaText $_.Cpu 1), (Get-DeltaText $_.MemPct 1), $_.State, $_.Rss, $_.Ppid, $_.Threads, $_.Nice, (Clear-CsvValue $_.Comm))
    })
  Update-DashQuads
  Reselect-Dash
}

function Update-DashQuads {
  $D = $script:D
  $rRows = New-Object System.Collections.Generic.List[string]
  $sRows = New-Object System.Collections.Generic.List[string]
  $iRows = New-Object System.Collections.Generic.List[string]
  $tzRows = New-Object System.Collections.Generic.List[string]
  $rc = 0; $sc = 0; $ic = 0; $tzc = 0
  $rcpu = 0; $scpu = 0; $icpu = 0; $tzcpu = 0
  $rmem = 0; $smem = 0; $imem = 0; $tzmem = 0
  $maxCpu10 = ConvertTo-Pct10 (Get-Cfg 'CPU_MAX_PCT')
  $maxRss = [long](Get-Cfg 'PROC_RSS_MAX_MB') * 1024
  $heldList = ' ' + [string]$D.HeldSet
  foreach ($r in @($D.Rows)) {
    $f = ([string]$r) -split "`t"
    if ($f.Count -lt 10) { continue }
    $procId = $f[0]; $cpu = $f[2]; $state = $f[4]; $rss = [long]$f[5]
    $c10 = ConvertTo-Pct10 $cpu
    $isTz = ($state -eq 'T' -or $state -eq 't' -or $state -eq 'Z' -or $state -eq 'D' -or $heldList.Contains(" $procId "))
    if ($isTz) {
      $tzRows.Add($r); $tzc++; $tzmem += $rss; $tzcpu += $c10
    } elseif ($state -eq 'R') {
      $rRows.Add($r); $rc++; $rmem += $rss; $rcpu += $c10
      if ($rss -gt $maxRss -or $c10 -gt $maxCpu10) { $tzRows.Add($r); $tzc++; $tzmem += $rss; $tzcpu += $c10 }
    } elseif ($state -eq 'I') {
      $iRows.Add($r); $ic++; $imem += $rss; $icpu += $c10
    } else {
      $sRows.Add($r); $sc++; $smem += $rss; $scpu += $c10
      if ($rss -gt $maxRss -or $c10 -gt $maxCpu10) { $tzRows.Add($r); $tzc++; $tzmem += $rss; $tzcpu += $c10 }
    }
  }
  $D.Q.R = @($rRows); $D.Q.S = @($sRows); $D.Q.I = @($iRows); $D.Q.TZ = @($tzRows)
  $D.QStats.R = ('{0}|{1}|{2}' -f $rc, (Format-Pct10 $rcpu), (Get-SizeText $rmem))
  $D.QStats.S = ('{0}|{1}|{2}' -f $sc, (Format-Pct10 $scpu), (Get-SizeText $smem))
  $D.QStats.I = ('{0}|{1}|{2}' -f $ic, (Format-Pct10 $icpu), (Get-SizeText $imem))
  $D.QStats.TZ = ('{0}|{1}|{2}' -f $tzc, (Format-Pct10 $tzcpu), (Get-SizeText $tzmem))
  foreach ($box in @('R', 'S', 'I', 'TZ')) {
    $arr = @($D.Q[$box])
    $idx = [int]$D.QIdx[$box]
    if ($idx -ge $arr.Count) { $idx = $arr.Count - 1 }
    if ($idx -lt 0) { $idx = 0 }
    $D.QIdx[$box] = $idx
  }
}

function Find-DashPid {
  param([string[]]$Rows, [string]$ProcId)
  for ($i = 0; $i -lt $Rows.Count; $i++) {
    $f = ([string]$Rows[$i]) -split "`t"
    if ($f[0] -eq $ProcId) { return $i }
  }
  return -1
}

function Sync-DashQuad {
  $D = $script:D
  $box = [string]$D.QBox
  $arr = @($D.Q[$box])
  $idx = [int]$D.QIdx[$box]
  if ($arr.Count -gt 0) {
    if ($idx -ge $arr.Count) { $idx = $arr.Count - 1 }
    if ($idx -lt 0) { $idx = 0 }
    $D.QIdx[$box] = $idx
    $D.SelPid = (([string]$arr[$idx]) -split "`t")[0]
    $found = Find-DashPid $D.Rows $D.SelPid
    if ($found -ge 0) { $D.Sel = $found }
  } else {
    $D.SelPid = ''
  }
}

function Follow-DashQuad {
  $D = $script:D
  if (-not $D.SelPid) { return }
  foreach ($box in @([string]$D.QBox, 'R', 'S', 'I', 'TZ')) {
    $arr = @($D.Q[$box])
    $idx = Find-DashPid $arr ([string]$D.SelPid)
    if ($idx -ge 0) { $D.QBox = $box; $D.QIdx[$box] = $idx; return }
  }
}

function Reselect-Dash {
  $D = $script:D
  if ($D.View -eq 'details') {
    $idx = Find-DashPid $D.Rows ([string]$D.SelPid)
    if ($idx -ge 0) { $D.Sel = $idx }
    return
  }
  if ($D.Moved -eq 0) {
    $D.Sel = 0; $D.Pane = 'mem'; $D.PaneIdx = 0
    if ($D.View -eq 'main' -and (Test-DashWide) -and @($D.MemRows).Count -gt 0) {
      $D.SelPid = (([string]$D.MemRows[0]) -split "`t")[0]
    } elseif ($D.View -eq 'processes' -and (Test-DashGrid)) {
      $picked = $false
      foreach ($box in @('R', 'S', 'I', 'TZ')) {
        $arr = @($D.Q[$box])
        if ($arr.Count -gt 0) {
          $D.QBox = $box; $D.QIdx[$box] = 0
          $D.SelPid = (([string]$arr[0]) -split "`t")[0]
          $picked = $true
          break
        }
      }
      if (-not $picked) { $D.SelPid = '' }
    } else {
      if (@($D.Rows).Count -gt 0) { $D.SelPid = (([string]$D.Rows[0]) -split "`t")[0] } else { $D.SelPid = '' }
    }
    Follow-DashQuad
    return
  }
  if ($D.View -eq 'processes' -and (Test-DashGrid)) {
    if (-not $D.SelPid -or (Find-DashPid $D.Rows ([string]$D.SelPid)) -lt 0) {
      $box = [string]$D.QBox
      $arr = @($D.Q[$box])
      $at = [int]$D.QIdx[$box]
      if ($at -ge $arr.Count) { $at = $arr.Count - 1 }
      if ($at -lt 0 -or $arr.Count -eq 0) { $D.SelPid = ''; return }
      $D.SelPid = (([string]$arr[$at]) -split "`t")[0]
      if (-not $D.SelPid) { return }
    }
  }
  $idx = Find-DashPid @($D.Rows) ([string]$D.SelPid)
  if ($idx -ge 0) {
    $D.Sel = $idx
  } else {
    if ($D.Sel -ge @($D.Rows).Count) { $D.Sel = @($D.Rows).Count - 1 }
    if ($D.Sel -lt 0) { $D.Sel = 0 }
    if (@($D.Rows).Count -gt 0) {
      $D.SelPid = (([string]$D.Rows[$D.Sel]) -split "`t")[0]
    } else { $D.SelPid = '' }
  }
  if ($D.Pane -eq 'cpu') {
    $idx = Find-DashPid @($D.CpuRows) ([string]$D.SelPid)
    if ($idx -lt 0) {
      $idx = Find-DashPid @($D.MemRows) ([string]$D.SelPid)
      if ($idx -ge 0) { $D.Pane = 'mem' }
    }
  } else {
    $idx = Find-DashPid @($D.MemRows) ([string]$D.SelPid)
    if ($idx -lt 0) {
      $idx = Find-DashPid @($D.CpuRows) ([string]$D.SelPid)
      if ($idx -ge 0) { $D.Pane = 'cpu' }
    }
  }
  if ($idx -ge 0) { $D.PaneIdx = $idx } else { $D.PaneIdx = 0 }
  Follow-DashQuad
}

function Update-DashAlert {
  $D = $script:D
  $D.Alert = Get-DashAlertLine $D.Mem $D.TopMem ([string]$D.Cpu) @($D.Zombies) @($D.Disk)
}

function Update-DashTargets {
  $D = $script:D
  $total = 0.0; $used = 0.0; $swp = 0.0
  if ($D.Mem) {
    $total = [double]$D.Mem['total_kb']; $used = [double]$D.Mem['used_kb']; $swp = [double]$D.Mem['swap_used_pct']
  }
  $D.TgtCpu = [int]([double]$D.Cpu * 10)
  if ($D.TgtCpu -gt 1000) { $D.TgtCpu = 1000 }
  if ($total -gt 0) { $D.TgtRam = [int](($used * 1000) / $total) } else { $D.TgtRam = 0 }
  if ($D.TgtRam -gt 1000) { $D.TgtRam = 1000 }
  $D.TgtSwap = [int]($swp * 10)
  if ($D.TgtSwap -gt 1000) { $D.TgtSwap = 1000 }
}

function Step-Ease {
  param([int]$Cur, [int]$Tgt)
  $diff = $Tgt - $Cur
  if ($diff -eq 0) { return $Cur }
  if ($diff -gt 0) { $step = [int][math]::Floor(($diff + 2) / 3); if ($step -lt 1) { $step = 1 } }
  else { $step = [int][math]::Truncate(($diff - 2) / 3); if ($step -gt -1) { $step = -1 } }
  return $Cur + $step
}

function Update-DashAnimStep {
  $D = $script:D
  $D.AnimTick = ($D.AnimTick + 1) % 12
  $D.DispCpu = Step-Ease ([int]$D.DispCpu) ([int]$D.TgtCpu)
  $D.DispRam = Step-Ease ([int]$D.DispRam) ([int]$D.TgtRam)
  $D.DispSwap = Step-Ease ([int]$D.DispSwap) ([int]$D.TgtSwap)
  if ($D.Trans -gt 0) { $D.Trans = $D.Trans - 1 }
  if ($D.DispCpu -ne $D.TgtCpu -or $D.DispRam -ne $D.TgtRam -or $D.DispSwap -ne $D.TgtSwap -or $D.Trans -gt 0) {
    $D.Animating = 1
  } else {
    $D.Animating = 0
  }
}

function Snap-DashAnim {
  $D = $script:D
  $D.DispCpu = $D.TgtCpu; $D.DispRam = $D.TgtRam; $D.DispSwap = $D.TgtSwap
  $D.Trans = 0; $D.Animating = 0
}

function Update-DashCollect {
  $D = $script:D
  $D.Up = Get-SystemUptime
  $now = [DateTime]::UtcNow
  $procs = @(Get-ProcSnapshot)
  $D.ScanRows = $procs
  $prevMap = if ($null -ne $D.ScanTicks) { $D.ScanTicks } else { @{} }
  $prevTime = $D.ScanTime
  $dt = 0.0
  if ($prevTime) {
    $dt = ($now - $prevTime).TotalSeconds
    if ($dt -le 0) { $dt = 1.0 }
  }
  $newMap = @{}
  $cpuSum = 0.0
  $running = 0
  $threads = 0
  $ncpu = [int][math]::Max(1, [Environment]::ProcessorCount)
  foreach ($p in $procs) {
    $threads += [int]$p.Threads
    if ($p.State -eq 'R') { $running++ }
    $key = [string]$p.Pid + '|' + [string]$p.Start
    $newMap[$key] = [double]$p.CpuTicks
    if ($prevTime -and $prevMap.ContainsKey($key) -and $dt -gt 0) {
      $delta = [double]$p.CpuTicks - [double]$prevMap[$key]
      if ($delta -gt 0) { $cpuSum += $delta }
    }
  }
  $cpuPct = if ($prevTime) { ($cpuSum / ($dt * 10000000.0 * $ncpu)) * 100.0 } else { 0.0 }
  if ($cpuPct -lt 0) { $cpuPct = 0 }
  if ($cpuPct -gt 100) { $cpuPct = 100 }
  $D.PrevRows = $prevMap
  $D.PrevTime = $prevTime
  $D.LastTime = $now
  $D.ScanTicks = $newMap
  $D.ScanTime = $now
  $D.Cpu = [math]::Round($cpuPct, 1)
  $D.Runnable = $running
  $D.Threads = $threads
  $D.Cores = $ncpu

  $D.Mem = Get-MemSummary
  $D.BufCacheKb = if ($D.Mem) { [long]$D.Mem['cache_kb'] } else { 0 }
  $load1 = if ($D.Cpu -and $ncpu -gt 0) { ($D.Cpu / 100.0) * $ncpu } else { 0 }
  $D.Load = ('{0} {1} {2}' -f (Get-DeltaText $load1 2), (Get-DeltaText $load1 2), (Get-DeltaText $load1 2))

  if (($D.Tick % 15) -eq 0) {
    if (-not $D.SparkCpu) { $D.SparkCpu = Get-DashSparkFromCsv 'cpu.csv' 1 }
    if (-not $D.SparkRam) { $D.SparkRam = Get-DashSparkFromCsv 'memory.csv' 4 -Invert }
    Update-DashSlow
    $D.Temp = Get-CpuTemp
  }
  $D.Tick = $D.Tick + 1
  Update-DashViewRows
  $D.Report = ''
  Update-DashAlert
  Update-DashTargets
  Update-DashSpark 'SparkCpu' ([double]($D.TgtCpu / 10.0))
  Update-DashSpark 'SparkRam' ([double]($D.TgtRam / 10.0))
  if ($D.Live -ne 1) { Snap-DashAnim }
}

# ---------------------------------------------------------------- movement

function Move-DashClamp {
  param([int]$Value, [int]$Count)
  if ($Value -ge $Count) { $Value = $Count - 1 }
  if ($Value -lt 0) { $Value = 0 }
  return $Value
}

function Move-DashLive {
  param([int]$Step)
  $D = $script:D
  $memRows = @($D.MemRows); $cpuRows = @($D.CpuRows)
  if (($memRows.Count + $cpuRows.Count) -eq 0) { return }
  $D.Moved = 1
  if ($D.Pane -eq 'mem') {
    $next = $D.PaneIdx + $Step
    if ($next -ge $memRows.Count -and $cpuRows.Count -gt 0) {
      $D.Pane = 'cpu'; $D.PaneIdx = 0
    } else {
      $D.PaneIdx = Move-DashClamp $next $memRows.Count
    }
    if ($D.Pane -eq 'cpu') { $D.SelPid = (([string]$cpuRows[$D.PaneIdx]) -split "`t")[0] }
    elseif ($memRows.Count -gt 0) { $D.SelPid = (([string]$memRows[$D.PaneIdx]) -split "`t")[0] }
  } else {
    $next = $D.PaneIdx + $Step
    if ($next -lt 0 -and $memRows.Count -gt 0) {
      $D.Pane = 'mem'; $D.PaneIdx = $memRows.Count - 1
    } else {
      $D.PaneIdx = Move-DashClamp $next $cpuRows.Count
    }
    if ($D.Pane -eq 'mem') { $D.SelPid = (([string]$memRows[$D.PaneIdx]) -split "`t")[0] }
    elseif ($cpuRows.Count -gt 0) { $D.SelPid = (([string]$cpuRows[$D.PaneIdx]) -split "`t")[0] }
  }
  $idx = Find-DashPid @($D.Rows) ([string]$D.SelPid)
  if ($idx -ge 0) { $D.Sel = $idx }
}

function Move-DashQuad {
  param([int]$Step)
  $D = $script:D
  $box = [string]$D.QBox
  $arr = @($D.Q[$box])
  if ($arr.Count -eq 0) { return }
  $D.Moved = 1
  $D.QIdx[$box] = Move-DashClamp ([int]$D.QIdx[$box] + $Step) $arr.Count
  Sync-DashQuad
}

function Switch-DashQuad {
  param([int]$Step = 1)
  $D = $script:D
  $boxes = @('R', 'S', 'I', 'TZ')
  $at = 0
  for ($i = 0; $i -lt 4; $i++) { if ($boxes[$i] -eq $D.QBox) { $at = $i; break } }
  $D.QBox = $boxes[($at + $Step + 4) % 4]
  $D.Moved = 1
  Sync-DashQuad
}

function Walk-DashQuad {
  param([int]$Step)
  $D = $script:D
  $boxes = @('R', 'S', 'I', 'TZ')
  $here = @($D.Q[[string]$D.QBox])
  $at = [int]$D.QIdx[[string]$D.QBox]
  $to = $at + $Step
  if ($to -ge 0 -and $to -lt $here.Count) { Move-DashQuad $Step; return }
  $i = 0
  for ($k = 0; $k -lt 4; $k++) { if ($boxes[$k] -eq $D.QBox) { $i = $k; break } }
  for ($k = $i + $Step; $k -ge 0 -and $k -lt 4; $k += $Step) {
    $next = @($D.Q[$boxes[$k]])
    if ($next.Count -eq 0) { continue }
    $D.QBox = $boxes[$k]; $D.Moved = 1
    $D.QIdx[$D.QBox] = if ($Step -gt 0) { 0 } else { $next.Count - 1 }
    Sync-DashQuad
    return
  }
}

function Move-Dash {
  param([int]$Step)
  $D = $script:D
  switch ($D.View) {
    'settings' { $D.Set = Move-DashClamp ($D.Set + $Step) $script:DashSettings.Count }
    'actions' { $D.Act = Move-DashClamp ($D.Act + $Step) $script:DashActions.Count }
    'main' {
      if (Test-DashWide) { Move-DashLive $Step; return }
      $rows = @($D.Rows)
      if ($rows.Count -eq 0) { return }
      $D.Moved = 1
      $D.Sel = Move-DashClamp ($D.Sel + $Step) $rows.Count
      $D.SelPid = (([string]$rows[$D.Sel]) -split "`t")[0]
    }
    'processes' {
      if (Test-DashGrid) { Walk-DashQuad $Step; return }
      $rows = @($D.Rows)
      if ($rows.Count -eq 0) { return }
      $D.Moved = 1
      $D.Sel = Move-DashClamp ($D.Sel + $Step) $rows.Count
      $D.SelPid = (([string]$rows[$D.Sel]) -split "`t")[0]
    }
    default {
      $D.Top = Move-DashClamp ($D.Top + $Step) 100000
    }
  }
}

function Open-DashView {
  param([string]$View)
  $D = $script:D
  if ($View -eq 'details' -and $D.View -ne 'details') { $D.PrevView = $D.View }
  if ($D.Live -eq 1 -and $View -ne $D.View) { $D.Trans = 3; $D.Animating = 1 }
  $D.View = $View; $D.Top = 0; $D.Msg = ''
}

function Step-DashTab {
  param([int]$Step)
  $D = $script:D
  $n = $script:DashTabs.Count
  $i = 0
  for ($k = 0; $k -lt $n; $k++) { if ($script:DashViews[$k] -eq $D.View) { $i = $k; break } }
  if ($i -ge $n) { $i = if ($Step -gt 0) { -1 } else { $n } }
  Open-DashView $script:DashViews[(($i + $Step + $n) % $n)]
}

function Update-DashDetail {
  $D = $script:D
  $info = Get-ProcInfoText ([int]$D.SelPid)
  if (-not $info) { $D.Detail = 'This process is gone.'; return }
  $pinfo = Get-ProcById ([int]$info['ppid'])
  $pcomm = if ($pinfo) { [string]$pinfo.Comm } else { '' }
  $age = 'unknown'
  $startRaw = [string]$info['start']
  if ($startRaw -match '^\d+$') {
    try {
      $startTime = [DateTime]::FromFileTimeUtc([long]$startRaw)
      $secs = [int](([DateTime]::UtcNow - $startTime).TotalSeconds)
      if ($secs -lt 0) { $secs = 0 }
      $age = ('{0}h {1}m ago' -f [int]($secs / 3600), [int](($secs % 3600) / 60))
    } catch { }
  }
  $word = Get-StateWord ([string]$info['state'])
  $rs = Get-SizeText ([long]$info['rss_kb'])
  $user = [string]$info['uid']
  $lines = @(
    ('{0,-14} {1}' -f 'Name', $info['comm']),
    ('{0,-14} {1}' -f 'State', $word),
    ('{0,-14} {1}' -f 'User', $user),
    ('{0,-14} {1} {2}' -f 'Parent', $info['ppid'], $pcomm),
    ('{0,-14} {1}' -f 'Memory', $rs),
    ('{0,-14} {1}' -f 'Threads', $info['threads']),
    ('{0,-14} {1}' -f 'Nice', $info['nice']),
    ('{0,-14} {1}' -f 'Started', $age),
    ('{0,-14} {1}' -f 'Command line', $(if ([string]$info['cmd']) { [string]$info['cmd'] } else { '(none)' })),
    '',
    'Process tree'
  )
  $tree = Get-ProcTree -RootPid ([int]$D.SelPid)
  if ($tree) { $lines += @($tree) }
  $D.Detail = ($lines -join "`n")
}

# ---------------------------------------------------------------- actions

function Set-DashConfirm {
  param([string]$Action, [string]$Question)
  $D = $script:D
  $D.Ask = $Action; $D.AskText = $Question; $D.Choice = 0
}

function Invoke-DashRun {
  param([scriptblock]$Action)
  $D = $script:D
  $D.Msg = 'working...'
  if ($D.Live -eq 1) { Invoke-DashPaint }
  $out = @()
  try {
    $out = @(& $Action *>&1 | ForEach-Object { [string]$_ })
  } catch {
    $out += $_.Exception.Message
  }
  $lines = @($out | Where-Object { $_ -ne '' })
  if ($lines.Count -gt 0) { $D.Msg = $lines[$lines.Count - 1] } else { $D.Msg = '' }
  try { Update-DashSlow } catch { }
}

function Start-DashKill {
  $D = $script:D
  $procId = [string]$D.SelPid
  if (-not $procId) { return }
  $info = Get-ProcInfoText ([int]$procId)
  if (-not $info) { $D.Msg = "pid $procId is gone"; return }
  if ([string]$info['state'] -eq 'Z') {
    $ppid = [int]$info['ppid']
    if ($ppid -le 1) { $D.Msg = "zombie $procId has parent $ppid; Windows cleans it up"; return }
    try { $pcomm = Get-KillCheck ([string]$ppid) } catch { $D.Msg = $_.Exception.Message -replace '^snitchd: ', ''; return }
    $D.Target = ("{0} {1} {2}" -f $ppid, (Get-ProcStartTime $ppid), $pcomm)
    Set-DashConfirm 'TERM' ("Zombie {0}: send terminate request to parent {1} ({2})?" -f $procId, $ppid, $pcomm)
    return
  }
  try { $comm = Get-KillCheck $procId } catch { $D.Msg = $_.Exception.Message -replace '^snitchd: ', ''; return }
  $D.Target = ("{0} {1} {2}" -f $procId, (Get-ProcStartTime ([int]$procId)), $comm)
  Set-DashConfirm 'TERM' ("Send terminate request to {0} ({1})?" -f $procId, $comm)
}

function Start-DashHold {
  $D = $script:D
  $procId = [string]$D.SelPid
  if (-not $procId) { return }
  if (Test-HoldIs $procId) { Invoke-DashRun { Invoke-ResumeProcess $procId }; return }
  $info = Get-ProcInfoText ([int]$procId)
  if (-not $info) { $D.Msg = "pid $procId is gone"; return }
  $st = [string]$info['state']
  if ($st -eq 'T' -or $st -eq 't') {
    $comm = [string]$info['comm']
    if (Resume-Proc ([int]$procId)) {
      Write-KillLog ([int]$procId) $comm 'resumed'
      $D.Msg = "resumed $procId ($comm)"
    } else {
      $D.Msg = "could not resume pid $procId"
    }
    return
  }
  try { $comm = Get-HoldCheck $procId } catch { $D.Msg = $_.Exception.Message -replace '^snitchd: ', ''; return }
  $D.Target = ("{0} {1} {2}" -f $procId, (Get-ProcStartTime ([int]$procId)), $comm)
  Set-DashConfirm 'pause' ("Pause {0} ({1})? It stops using the CPU until you resume it with z." -f $procId, $comm)
}

function Send-DashSignal {
  param([string]$Sig)
  $D = $script:D
  $parts = ([string]$D.Target) -split ' ', 3
  $procId = $parts[0]; $start = if ($parts.Count -gt 1) { $parts[1] } else { '' }; $comm = if ($parts.Count -gt 2) { $parts[2] } else { '' }
  if ((Get-ProcStartTime ([int]$procId)) -ne $start) {
    $D.Msg = "pid $procId is gone or changed. Nothing was done."; return
  }
  $force = ($Sig -eq 'KILL')
  if (-not (Send-ProcTerminate ([int]$procId) $force)) {
    $D.Msg = "could not send terminate request to $procId"; return
  }
  Invoke-HoldWake $procId
  $label = if ($force) { 'force kill (dashboard)' } else { 'terminate (dashboard)' }
  Write-KillLog ([int]$procId) $comm $label
  $D.Msg = if ($force) { "force kill sent to $procId ($comm)..." } else { "terminate request sent to $procId ($comm)..." }
  $D.Wait = [string]$D.Target
  $D.WaitSig = $Sig
  $D.WaitUntil = (Get-Date).AddSeconds(5)
}

function Invoke-DashTick {
  $D = $script:D
  if (-not $D.Wait -or $D.Ask) { return }
  $parts = ([string]$D.Wait) -split ' ', 3
  $procId = $parts[0]; $start = if ($parts.Count -gt 1) { $parts[1] } else { '' }; $comm = if ($parts.Count -gt 2) { $parts[2] } else { '' }
  if (-not (Get-ProcAlive ([int]$procId)) -or (Get-ProcStartTime ([int]$procId)) -ne $start) {
    $D.Msg = "pid $procId ($comm) is gone"; $D.Wait = ''
  } elseif ((Get-Date) -ge $D.WaitUntil) {
    if ($D.WaitSig -eq 'TERM') {
      $D.Target = $D.Wait
      Set-DashConfirm 'KILL' ("{0} ({1}) is still running. Force kill it?" -f $procId, $comm)
    } else {
      $D.Msg = "pid $procId is still alive after force kill"
    }
    $D.Wait = ''
  }
}

function Invoke-DashAnswer {
  param([string]$Answer)
  $D = $script:D
  $ask = [string]$D.Ask
  $D.Ask = ''; $D.AskText = ''
  if ($Answer -ne 'y' -and $Answer -ne 'Y') { $D.Msg = 'cancelled'; return }
  switch ($ask) {
    'TERM' { Send-DashSignal 'TERM' }
    'KILL' { Send-DashSignal 'KILL' }
    'pause' {
      $parts = ([string]$D.Target) -split ' ', 3
      $procId = $parts[0]; $start = if ($parts.Count -gt 1) { $parts[1] } else { '' }
      if ((Get-ProcStartTime ([int]$procId)) -eq $start) { Invoke-DashRun { Invoke-PauseProcess $procId } }
      else { $D.Msg = "pid $procId changed. Nothing was done." }
    }
    'off' { Invoke-DashRun { Invoke-UninstallCommand } }
    'botoff' { Invoke-DashRun { Uninstall-Bot } }
    'report' { Invoke-DashRun { Invoke-ReportCommand } }
  }
}

function Invoke-DashAction {
  param([string]$ActionId)
  $D = $script:D
  switch ($ActionId) {
    'sampling' {
      if ($D.Sampling -eq 'on') { Set-DashConfirm 'off' 'Switch sampling off? No alerts; paused processes resume.' }
      else { Invoke-DashRun { Invoke-InstallCommand } }
    }
    'sample' { Invoke-DashRun { [void](Invoke-SampleCommand); Write-Output 'sample taken' } }
    'test' { Invoke-DashRun { Invoke-TestAlert } }
    'report' { Set-DashConfirm 'report' "Send today's report now?" }
    'bot' {
      if ($D.Bot -eq 'on') { Set-DashConfirm 'botoff' 'Switch Telegram control off?' }
      else { Invoke-DashRun { Install-Bot } }
    }
    'resume' { Invoke-DashRun { Invoke-ResumeProcess 'all' } }
    'health' { Invoke-DashRun { Invoke-HealthCommand } }
  }
}

function Save-DashSetting {
  param([string]$Key, [string]$Value)
  $D = $script:D
  if (Set-Config $Key $Value) {
    Load-Config
    $D.Msg = "saved $Key"
    try { Update-DashSlow } catch { }
    Update-DashAlert
    if ($Key -eq 'DASH_THEME') { Update-DashTheme }
  } else {
    $D.Msg = ("config: refused. Unknown setting or bad value for '{0}'" -f $Key)
  }
}

function Get-DashSettingSpec {
  param([int]$Index)
  $s = $script:DashSettings[$Index]
  return @{ Key = $s[0]; Group = $s[1]; Label = $s[2]; Unit = $s[3]; Step = $s[4]; Help = $s[5] }
}

function Step-DashSettingValue {
  param([string]$Value, [int]$Direction)
  $D = $script:D
  $spec = Get-DashSettingSpec $D.Set
  $key = $spec.Key
  $step = [int]$spec.Step
  if (-not $step) { $step = 1 }
  $whole = ([string]$Value) -replace '\..*$', ''
  if ($whole -notmatch '^[0-9]+$') { $whole = '0' }
  $new = [int]$whole + $Direction * $step
  if ($new -lt 0) { $new = 0 }
  if (Test-ConfigCheck $key ([string]$new)) { return [string]$new }
  return [string]$Value
}

function Set-DashNextTheme {
  param([int]$Direction = 1)
  $D = $script:D
  $cur = [string](Get-Cfg 'DASH_THEME'); if (-not $cur) { $cur = 'snitchd' }
  $names = @()
  foreach ($r in $script:DashThemes) { $names += (($r -split '\s+')[0]) }
  $at = 0
  for ($i = 0; $i -lt $names.Count; $i++) { if ($names[$i] -eq $cur) { $at = $i } }
  $next = $names[(($at + $Direction + $names.Count) % $names.Count)]
  Save-DashSetting 'DASH_THEME' $next
}

function Invoke-DashAdjust {
  param([int]$Direction)
  $D = $script:D
  $spec = Get-DashSettingSpec $D.Set
  $key = $spec.Key
  if ($spec.Unit -eq 'toggle') {
    $cur = Get-Cfg $key
    $nv = if ($cur -eq '1') { '0' } else { '1' }
    Save-DashSetting $key $nv
    return
  }
  if ($spec.Unit -eq 'choice') { Set-DashNextTheme $Direction; return }
  if (-not $spec.Step) { $D.Msg = 'press Enter to type a value'; return }
  $curVal = [string](Get-Cfg $key)
  Save-DashSetting $key (Step-DashSettingValue $curVal $Direction)
}

function Invoke-DashEditing {
  param([string]$KeyName)
  $D = $script:D
  $spec = Get-DashSettingSpec $D.Set
  $key = $spec.Key
  switch ($KeyName) {
    { $_ -in 'right', 'up' } { $D.Val = Step-DashSettingValue ([string]$D.Val) 1; $D.Typed = 0 }
    { $_ -in 'left', 'down' } { $D.Val = Step-DashSettingValue ([string]$D.Val) -1; $D.Typed = 0 }
    { $_ -in '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '.' } {
      if ($D.Typed -ne 1) { $D.Val = '' }
      $D.Val = [string]$D.Val + $KeyName
      $D.Typed = 1
    }
    'back' { if ([string]$D.Val) { $D.Val = ([string]$D.Val).Substring(0, ([string]$D.Val).Length - 1) }; $D.Typed = 1 }
    'enter' {
      $D.Edit = 0
      if ([string]$D.Val -ne [string](Get-Cfg $key)) { Save-DashSetting $key ([string]$D.Val) }
    }
    { $_ -in 'esc', 'q' } { $D.Edit = 0; $D.Msg = 'not changed' }
  }
}

function Reset-DashSetting {
  $D = $script:D
  $spec = Get-DashSettingSpec $D.Set
  $key = $spec.Key
  if (Test-DashIsSecret $key) { $D.Msg = 'press Enter and type - to remove it'; return }
  $defs = Get-ConfigDefaults
  Save-DashSetting $key ([string]$defs[$key])
}

function Read-DashLineInput {
  param([string]$PromptText, [bool]$Hidden = $false)
  $D = $script:D
  $val = ''
  try {
    [Console]::CursorVisible = $true
  } catch { }
  while ($true) {
    try {
      $line = [string]$D.H
      [Console]::SetCursorPosition(0, [int]$D.H - 1)
      [Console]::Write(("$($script:ESC)[K " + $PromptText + ": " + $(if ($Hidden) { '*' * $val.Length } else { $val })))
    } catch { }
    $ki = [Console]::ReadKey($true)
    if ($ki.Key -eq [ConsoleKey]::Escape) { $val = $null; break }
    if ($ki.Key -eq [ConsoleKey]::Enter) { break }
    if ($ki.Key -eq [ConsoleKey]::Backspace) {
      if ($val.Length -gt 0) { $val = $val.Substring(0, $val.Length - 1) }
      continue
    }
    $ch = $ki.KeyChar
    if ($ch -and [int]$ch -ge 32) { $val += $ch }
  }
  try { [Console]::CursorVisible = $false } catch { }
  return $val
}

function Invoke-DashEdit {
  $D = $script:D
  $spec = Get-DashSettingSpec $D.Set
  $key = $spec.Key
  $unit = $spec.Unit
  if ($unit -eq 'toggle' -or $unit -eq 'choice') { Invoke-DashAdjust 1; return }
  if ($unit -ne 'secret' -and $unit -ne 'text') {
    $D.Edit = 1; $D.Typed = 0; $D.Val = [string](Get-Cfg $key)
    return
  }
  $hide = ($unit -eq 'secret')
  $value = Read-DashLineInput (" " + $spec.Label) $hide
  if ($null -eq $value) { $D.Msg = 'not changed'; return }
  if ($value -eq '') { $D.Msg = 'not changed' }
  elseif ($value -eq '-') { Save-DashSetting $key '' }
  else { Save-DashSetting $key $value }
}

function Invoke-DashSearch {
  $D = $script:D
  $q = ''
  try {
    [Console]::CursorVisible = $true
    while ($true) {
      [Console]::SetCursorPosition(0, [int]$D.H - 1)
      [Console]::Write("$($script:ESC)[K search name or PID (esc cancels): $q")
      $ki = [Console]::ReadKey($true)
      if ($ki.Key -eq [ConsoleKey]::Enter) { break }
      if ($ki.Key -eq [ConsoleKey]::Escape) { $q = [string]$D.Search; break }
      if ($ki.Key -eq [ConsoleKey]::Backspace) {
        if ($q.Length -gt 0) { $q = $q.Substring(0, $q.Length - 1) }
        continue
      }
      $ch = $ki.KeyChar
      if ($ch -and [int]$ch -ge 32) { $q += $ch }
    }
  } catch { }
  try { [Console]::CursorVisible = $false } catch { }
  $D.Search = $q
}

# ---------------------------------------------------------------- keys

function Invoke-DashKey {
  param([string]$KeyName)
  $D = $script:D
  if ($D.Ask) {
    switch ($KeyName) {
      { $_ -in 'left', 'right', 'up', 'down', 'tab', 'btab' } { $D.Choice = 1 - $D.Choice }
      'enter' { if ($D.Choice -eq 1) { Invoke-DashAnswer 'y' } else { Invoke-DashAnswer 'n' } }
      default { Invoke-DashAnswer $KeyName }
    }
    return
  }
  $D.Msg = ''
  if ($D.Edit -eq 1) { Invoke-DashEditing $KeyName; return }
  switch -Regex ($KeyName) {
    '^(q|esc)$' {
      if ($D.View -eq 'details') { Open-DashView $(if ($D.PrevView) { $D.PrevView } else { 'main' }) }
      elseif ($D.View -ne 'main') { Open-DashView 'main' }
      elseif ($KeyName -eq 'q') { $D.Quit = 1 }
      else {
        $D.Search = ''; $D.Filter = 'all'; $D.Moved = 0
        Update-DashViewRows
      }
      return
    }
    '^(f1|1)$' { Open-DashView 'main'; return }
    '^(f2|2)$' { Open-DashView 'alerts'; return }
    '^(f3|3)$' { Open-DashView 'processes'; return }
    '^(f4|4)$' { Open-DashView 'settings'; return }
    '^(f5|5)$' { Open-DashView 'actions'; return }
    '^6$' { Open-DashView 'report'; return }
    '^f6$' { $D.Paused = 1 - $D.Paused; $D.Msg = if ($D.Paused -eq 1) { 'screen frozen' } else { 'live' }; return }
    '^f7$' { Update-DashCollect; $D.Msg = 'refreshed'; return }
    '^(h|\?)$' { Open-DashView 'help'; return }
    '^T$' { Set-DashNextTheme 1; return }
    '^tab$' {
      if ($D.View -eq 'processes' -and (Test-DashGrid)) { Switch-DashQuad 1 } else { Step-DashTab 1 }
      return
    }
    '^btab$' {
      if ($D.View -eq 'processes' -and (Test-DashGrid)) { Switch-DashQuad -1 } else { Step-DashTab -1 }
      return
    }
    '^left$' {
      if ($D.View -eq 'details') { Open-DashView $(if ($D.PrevView) { $D.PrevView } else { 'main' }) } else { Step-DashTab -1 }
      return
    }
    '^right$' { Step-DashTab 1; return }
    '^back$' {
      if ($D.View -eq 'details') { Open-DashView $(if ($D.PrevView) { $D.PrevView } else { 'main' }) } else { Open-DashView 'main' }
      return
    }
    '^up$' { Move-Dash -1; return }
    '^down$' { Move-Dash 1; return }
    '^pgup$' {
      if ($D.View -eq 'processes' -and (Test-DashGrid)) { Move-DashQuad (-([int]$D.GridCols * 2)) } else { Move-Dash -10 }
      return
    }
    '^pgdn$' {
      if ($D.View -eq 'processes' -and (Test-DashGrid)) { Move-DashQuad ([int]$D.GridCols * 2) } else { Move-Dash 10 }
      return
    }
  }
  $combo = $D.View + ':' + $KeyName
  switch -Regex ($combo) {
    '^(main|processes):p$' { $D.Paused = 1 - $D.Paused; return }
    '^processes:v$' {
      if ($D.ProcMode -eq 'grid') { $D.ProcMode = 'table' } else { $D.ProcMode = 'grid' }
      return
    }
    '^(main|processes):s$' {
      if ($D.View -eq 'main' -and (Test-DashWide)) { return }
      switch ($D.Sort) {
        'cpu' { $D.Sort = 'mem' }
        'mem' { $D.Sort = 'pid' }
        'pid' { $D.Sort = 'name' }
        default { $D.Sort = 'cpu' }
      }
      Update-DashViewRows
      return
    }
    '^(main|processes):f$' {
      $filters = if (Test-IsWindowsPlatform) { @('all', 'mine', 'orphan', 'paused') } else { @('all', 'mine', 'zombie', 'orphan', 'paused') }
      $filterIdx = [Array]::IndexOf($filters, [string]$D.Filter)
      if ($filterIdx -lt 0 -or $filterIdx -ge ($filters.Count - 1)) { $D.Filter = $filters[0] }
      else { $D.Filter = $filters[$filterIdx + 1] }
      Update-DashViewRows
      return
    }
    '^(main|processes):/$' { Invoke-DashSearch; Update-DashViewRows; return }
    '^(main|processes|details):k$' { Start-DashKill; return }
    '^(main|processes|details):z$' {
      Start-DashHold
      Update-DashViewRows
      if ($D.View -eq 'details') { Update-DashDetail }
      return
    }
    '^(main|processes):enter$' {
      if ($D.SelPid) { $D.Moved = 1; Open-DashView 'details'; Update-DashDetail }
      return
    }
    '^settings:enter$' { Invoke-DashEdit; return }
    '^settings:(\+|call|=)$' { Invoke-DashAdjust 1; return }
    '^settings:-$' { Invoke-DashAdjust -1; return }
    '^settings:space$' { Invoke-DashAdjust 1; return }
    '^settings:r$' { Reset-DashSetting; return }
    '^report:r$' { Invoke-DashAction 'report'; return }
    '^actions:enter$' {
      $id = $script:DashActions[$D.Act][1]
      Invoke-DashAction $id
      return
    }
    '^actions:.$' {
      $ch = $KeyName
      for ($i = 0; $i -lt $script:DashActions.Count; $i++) {
        if ($script:DashActions[$i][0] -eq $ch) { $D.Act = $i; Invoke-DashAction $script:DashActions[$i][1]; break }
      }
      return
    }
  }
}

# Map a ConsoleKeyInfo into the dashboard's key names.
function ConvertTo-DashKeyName {
  param($Ki)
  if (-not $Ki) { return '' }
  switch ($Ki.Key) {
    ([ConsoleKey]::F1) { return 'f1' }
    ([ConsoleKey]::F2) { return 'f2' }
    ([ConsoleKey]::F3) { return 'f3' }
    ([ConsoleKey]::F4) { return 'f4' }
    ([ConsoleKey]::F5) { return 'f5' }
    ([ConsoleKey]::F6) { return 'f6' }
    ([ConsoleKey]::F7) { return 'f7' }
    ([ConsoleKey]::UpArrow) { return 'up' }
    ([ConsoleKey]::DownArrow) { return 'down' }
    ([ConsoleKey]::LeftArrow) { return 'left' }
    ([ConsoleKey]::RightArrow) { return 'right' }
    ([ConsoleKey]::PageUp) { return 'pgup' }
    ([ConsoleKey]::PageDown) { return 'pgdn' }
    ([ConsoleKey]::Escape) { return 'esc' }
    ([ConsoleKey]::Enter) { return 'enter' }
    ([ConsoleKey]::Spacebar) { return 'space' }
    ([ConsoleKey]::Backspace) { return 'back' }
    ([ConsoleKey]::Tab) {
      if (($Ki.Modifiers -band [ConsoleModifiers]::Shift) -ne 0) { return 'btab' }
      return 'tab'
    }
  }
  if ($Ki.KeyChar) {
    $ch = [string]$Ki.KeyChar
    if ($ch -eq '+') { return '+' }
    if ($ch -eq '=') { return '=' }
    if ($ch -eq '-') { return '-' }
    if ($ch -eq '/') { return '/' }
    if ($ch -eq '?') { return '?' }
    if ($ch -eq ' ') { return 'space' }
    return $ch
  }
  return 'other'
}

function Read-DashKeyNonBlocking {
  try {
    if ([Console]::KeyAvailable) {
      $ki = [Console]::ReadKey($true)
      return (ConvertTo-DashKeyName $ki)
    }
  } catch { }
  return ''
}

function Read-DashKeyWait {
  param([int]$Milliseconds)
  $deadline = (Get-Date).AddMilliseconds($Milliseconds)
  while ((Get-Date) -lt $deadline) {
    $k = Read-DashKeyNonBlocking
    if ($k) { return $k }
    Start-Sleep -Milliseconds 10
  }
  return ''
}

# ---------------------------------------------------------------- painting / loop

function Enable-DashAnsi {
  if (-not (Test-IsWindowsPlatform)) { return }
  try {
    if (-not ('Snitchd.ConsoleMode' -as [type])) {
      Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace Snitchd {
  public static class ConsoleMode {
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern IntPtr GetStdHandle(int nStdHandle);
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool GetConsoleMode(IntPtr hConsoleHandle, out uint lpMode);
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool SetConsoleMode(IntPtr hConsoleHandle, uint dwMode);
    public static void Enable() {
      IntPtr h = GetStdHandle(-11);
      uint mode = 0;
      if (GetConsoleMode(h, out mode)) {
        SetConsoleMode(h, mode | 0x0004);
      }
    }
  }
}
'@ -ErrorAction SilentlyContinue
    }
    if ('Snitchd.ConsoleMode' -as [type]) { [Snitchd.ConsoleMode]::Enable() }
  } catch { }
}

function Invoke-DashPaint {
  $D = $script:D
  Get-DashSize
  Invoke-DashDraw
  $E = $script:ESC
  try {
    if ($D.Live -eq 1) {
      [Console]::Out.Write("${E}[?2026h${E}[H" + [string]$D.Frame + "${E}[J${E}[?2026l")
    } else {
      $out = ([string]$D.Frame) -replace ([regex]::Escape("${E}[K")), ''
      [Console]::Out.Write($out + "`n")
    }
  } catch {
    Write-Output $D.Frame
  }
}

function Restore-DashScreen {
  $E = $script:ESC
  try {
    [Console]::Out.Write("${E}[?2026l${E}[0m${E}[?1006l${E}[?1000l${E}[?25h${E}[?1049l")
    [Console]::CursorVisible = $true
  } catch { }
}

function Invoke-DashLoop {
  $D = $script:D
  Enable-DashAnsi
  $E = $script:ESC
  $D.Live = 1
  $oldCursor = $true
  try { $oldCursor = [Console]::CursorVisible; [Console]::CursorVisible = $false } catch { }
  try {
    [Console]::Out.Write("${E}[?1049h${E}[?25l${E}[2J")
  } catch { }
  $prevW = 0; $prevH = 0
  try {
    Get-DashSize
    $prevW = $D.W; $prevH = $D.H
    Update-DashCollect; Snap-DashAnim; Invoke-DashPaint
    Start-Sleep -Milliseconds 200
    Update-DashCollect
    Update-DashAnimStep
    Invoke-DashPaint
    $nextSample = (Get-Date).AddSeconds($script:DashRefresh)
    $nextAnim = (Get-Date).AddMilliseconds(40)
    while ($D.Quit -eq 0) {
      $now = Get-Date
      if ($now -ge $nextSample) {
        Invoke-DashRefresh
        Invoke-DashPaint
        $nextSample = (Get-Date).AddSeconds($script:DashRefresh)
        $nextAnim = (Get-Date).AddMilliseconds($(if ($D.Animating) { 40 } else { 500 }))
      } elseif ($now -ge $nextAnim) {
        if ($D.Paused -eq 0) {
          Update-DashAnimStep
          Invoke-DashPaint
        }
        $nextAnim = (Get-Date).AddMilliseconds($(if ($D.Animating) { 40 } else { 500 }))
      }
      Get-DashSize
      if ($D.W -ne $prevW -or $D.H -ne $prevH) {
        $prevW = $D.W; $prevH = $D.H
        Invoke-DashPaint
      }
      $k = Read-DashKeyNonBlocking
      if ($k) {
        Invoke-DashKey $k
        $guard = 0
        while ($D.Quit -eq 0 -and -not $D.Ask -and $guard -lt 20) {
          $k2 = Read-DashKeyNonBlocking
          if (-not $k2) { break }
          Invoke-DashKey $k2
          $guard++
        }
        if ($D.Quit -eq 0) {
          Invoke-DashPaint
          if ($D.Animating -ne 0) { $nextAnim = (Get-Date).AddMilliseconds(35) }
        }
      } else {
        Start-Sleep -Milliseconds 15
      }
    }
  } finally {
    Restore-DashScreen
    try { [Console]::CursorVisible = $oldCursor } catch { }
  }
}

function Invoke-DashRefresh {
  $D = $script:D
  if ($D.Paused -ne 1) {
    Update-DashCollect
    Update-DashAnimStep
  }
  $asked = [string]$D.Ask
  Invoke-DashTick
  if (-not $asked -and $D.Ask) {
    # discard keys typed before the dialog appeared
    $guard = 0
    while ($guard -lt 10) {
      $k = Read-DashKeyNonBlocking
      if (-not $k) { break }
      $guard++
    }
  }
}

function Invoke-DashMain {
  param([string[]]$DashArgs)
  $a = if ($DashArgs -and $DashArgs.Count -gt 0) { [string]$DashArgs[0] } else { '' }
  switch ($a) {
    '' { }
    { $_ -in '--terminal', '-t' } { }
    { $_ -in '-h', '--help' } { Write-Output 'usage: snitchd dashboard'; return 0 }
    { $_ -in '--port', '--no-browser' } {
      [Console]::Error.WriteLine('snitchd: the web dashboard was removed in 2.0.0. Run: snitchd dashboard')
      return 1
    }
    default {
      [Console]::Error.WriteLine('usage: snitchd dashboard')
      return 1
    }
  }
  $interactive = $false
  try {
    $interactive = (-not [Console]::IsInputRedirected) -and (-not [Console]::IsOutputRedirected)
  } catch { $interactive = $false }
  if (-not $interactive) {
    $env:SNITCHD_DASH_COLOR = '0'
  }
  Initialize-Dash
  Get-DashSize
  if ($interactive) {
    Invoke-DashLoop
    return 0
  }
  Update-DashCollect
  if ($env:SNITCHD_DASH_SLEEP -match '^[0-9]+$') { Start-Sleep -Milliseconds ([int]$env:SNITCHD_DASH_SLEEP) } else { Start-Sleep -Milliseconds 200 }
  Update-DashCollect
  Invoke-DashDraw
  $out = ([string]$script:D.Frame) -replace ([regex]::Escape("${script:ESC}[K")), ''
  Write-Output $out
  return 0
}
