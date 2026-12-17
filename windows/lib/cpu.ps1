# snitchd CPU collector (Windows). Uses two Get-Process snapshots (100 ns CPU times) and
# Win32 performance counters where available.

function Get-CpuProcessSnapshot {
  $procs = @{}
  $threads = 0
  $time = [DateTime]::UtcNow
  foreach ($p in @(Get-Process -ErrorAction SilentlyContinue)) {
    try {
      $ticks = 0
      try { if ($p.TotalProcessorTime) { $ticks = [long]$p.TotalProcessorTime.Ticks } } catch { }
      $start = '-'
      try { if ($p.StartTime) { $start = $p.StartTime.ToFileTimeUtc().ToString() } } catch { }
      $comm = [string]$p.ProcessName
      $comm = ($comm -replace '[\x00-\x1f\x7f]', ' ')
      $key = [string]$p.Id + '|' + $start
      $procs[$key] = @{ Pid = [int]$p.Id; Ticks = $ticks; Comm = $comm; Start = $start }
      if ($p.Threads) { $threads += $p.Threads.Count }
    } catch { }
  }
  return @{ Time = $time; Procs = $procs; Threads = $threads; Ncpu = [int][Environment]::ProcessorCount }
}

function Measure-CpuSample {
  param([double]$Seconds = 1)
  if ($Seconds -lt 0.1) { $Seconds = 0.1 }
  $s1 = Get-CpuProcessSnapshot
  Start-Sleep -Milliseconds ([int]($Seconds * 1000))
  $s2 = Get-CpuProcessSnapshot
  $elapsed = ($s2.Time - $s1.Time).TotalSeconds
  if ($elapsed -le 0) { $elapsed = $Seconds }
  $ncpu = $s2.Ncpu
  if ($ncpu -lt 1) { $ncpu = 1 }
  $rows = New-Object System.Collections.Generic.List[object]
  $deltaByPid = @{}
  $totalDelta = 0.0
  $running = 0
  foreach ($key in $s2.Procs.Keys) {
    $cur = $s2.Procs[$key]
    if (-not $s1.Procs.ContainsKey($key)) { continue }
    $old = $s1.Procs[$key]
    $delta = [double]$cur.Ticks - [double]$old.Ticks
    if ($delta -lt 0) { $delta = 0 }
    if ($delta -gt 0) { $running++ }
    $totalDelta += $delta
    $pct = ($delta / ($elapsed * 10000000.0)) * 100.0
    $deltaByPid[[string]$cur.Pid] = $pct
    $rows.Add([pscustomobject]@{ Pid = $cur.Pid; CpuPct = $pct; Comm = $cur.Comm; Start = $cur.Start; Ticks = $cur.Ticks })
  }
  $cpuPct = ($totalDelta / ($elapsed * 10000000.0 * $ncpu)) * 100.0
  if ($cpuPct -gt 100) { $cpuPct = 100 }
  if ($cpuPct -lt 0) { $cpuPct = 0 }
  $load = ($cpuPct / 100.0) * $ncpu
  $ctxt = 0.0
  if (Test-IsWindowsPlatform) {
    try {
      $perf = Get-CimInstance -ClassName Win32_PerfFormattedData_PerfOS_System -ErrorAction Stop
      if ($null -ne $perf.ContextSwitchesPersec) { $ctxt = [double]$perf.ContextSwitchesPersec }
    } catch { }
  }
  return [pscustomobject]@{
    CpuPct       = [math]::Round($cpuPct, 1)
    CpuPctText   = (Get-DeltaText $cpuPct 1)
    Ncpu         = $ncpu
    Load1        = (Get-DeltaText $load 2)
    Load5        = (Get-DeltaText $load 2)
    Load15       = (Get-DeltaText $load 2)
    Running      = $running
    Threads      = $s2.Threads
    CtxtPerSec   = (Get-DeltaText $ctxt 1)
    Top          = @($rows | Sort-Object @{Expression = { $_.CpuPct }; Descending = $true }, @{Expression = { $_.Pid }; Ascending = $true })
    DeltaByPid   = $deltaByPid
    Elapsed      = $elapsed
  }
}

function Get-CpuTop {
  param([int]$Count = 5, [double]$Seconds = 1, $Sample = $null)
  if ($Count -le 0) { return @() }
  if ($null -eq $Sample) { $Sample = Measure-CpuSample -Seconds $Seconds }
  return @($Sample.Top | Select-Object -First $Count)
}

function Get-CpuLoad {
  param($Sample = $null)
  if ($null -eq $Sample) { $Sample = Measure-CpuSample -Seconds 1 }
  return [ordered]@{
    load1 = $Sample.Load1; load5 = $Sample.Load5; load15 = $Sample.Load15;
    running = $Sample.Running; total_threads = $Sample.Threads
  }
}

function Get-CpuTemp {
  if (Test-IsWindowsPlatform) {
    try {
      $tz = @(Get-CimInstance -Namespace 'root/WMI' -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop)
      if ($tz.Count -gt 0) {
        $c = ($tz[0].CurrentTemperature / 10.0) - 273.15
        if ($c -gt -50 -and $c -lt 200) { return [string][int][math]::Round($c) }
      }
    } catch { }
  }
  return 'n/a'
}
