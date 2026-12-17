# snitchd daily report (Windows).

function Get-ReportClosing {
  $lines = @(
    'Your PC says: "I''m fine. Mostly."',
    'Your PC says: "Nothing to see here. Probably."',
    'Your PC says: "Swap and I are not on speaking terms."',
    'Your PC says: "Please do not open another tab."'
  )
  $idx = ((Get-Date).DayOfYear) % $lines.Count
  return $lines[$idx]
}

function Read-CsvRows {
  param([string]$Path)
  if (-not (Test-Path -LiteralPath $Path)) { return @() }
  try { return @(Import-Csv -LiteralPath $Path -ErrorAction Stop) } catch { return @() }
}

function Build-Report {
  param([string]$Day = '')
  if (-not $Day) { $Day = Get-Today }
  $inv = [System.Globalization.CultureInfo]::InvariantCulture
  $niceDay = $Day
  try {
    $dt = [DateTime]::ParseExact($Day, 'yyyy-MM-dd', $inv)
    $niceDay = $dt.ToString('dd MMM yyyy', $inv)
  } catch { }

  $memRows = @(Read-CsvRows (Join-Path $script:StateDir 'memory.csv') | Where-Object { ([string]$_.timestamp).StartsWith($Day) })
  $cpuRows = @(Read-CsvRows (Join-Path $script:StateDir 'cpu.csv') | Where-Object { ([string]$_.timestamp).StartsWith($Day) })
  $evRows = @(Read-CsvRows (Join-Path $script:StateDir 'events.csv') | Where-Object { ([string]$_.timestamp).StartsWith($Day) })
  $samples = $memRows.Count

  $out = New-Object System.Collections.Generic.List[string]
  $out.Add(('snitchd daily report · {0} · {1}' -f (Get-HostName), $niceDay))
  $out.Add('')
  if ($samples -eq 0) {
    $out.Add('No samples were recorded on this day. Is snitchd installed? (snitchd install)')
    return (($out -join "`n") + "`n")
  }

  # memory
  $n = 0; $sum = 0.0; $minAvail = 0.0; $at = ''
  foreach ($r in $memRows) {
    if ([string]$r.avail_pct -eq '') { continue }
    $v = [double]$r.avail_pct
    $n++
    $sum += $v
    if ($n -eq 1 -or $v -lt $minAvail) { $minAvail = $v; $t = [string]$r.timestamp; if ($t.Length -ge 16) { $at = $t.Substring(11, 5) } }
  }
  $memLine = ''
  if ($n -gt 0) {
    $memLine = ('avg {0:F1}% used · peak {1:F1}% at {2}' -f (100 - ($sum / $n)), (100 - $minAvail), $at)
  }

  # cpu
  $n = 0; $sum = 0.0; $maxCpu = 0.0; $at = ''
  foreach ($r in $cpuRows) {
    if ([string]$r.cpu_pct -eq '') { continue }
    $v = [double]$r.cpu_pct
    $n++
    $sum += $v
    if ($n -eq 1 -or $v -gt $maxCpu) { $maxCpu = $v; $t = [string]$r.timestamp; if ($t.Length -ge 16) { $at = $t.Substring(11, 5) } }
  }
  $cpuLine = ''
  if ($n -gt 0) {
    $cpuLine = ('avg {0:F1}% · peak {1:F1}% at {2}' -f ($sum / $n), $maxCpu, $at)
  }

  # biggest RAM user most often
  $counts = @{}
  foreach ($r in $memRows) {
    $c = [string]$r.top_comm
    if ($c -ne '' -and $c -ne '-') {
      if (-not $counts.ContainsKey($c)) { $counts[$c] = 0 }
      $counts[$c]++
    }
  }
  $topLine = ''
  $best = ''; $m = 0
  foreach ($k in ($counts.Keys | Sort-Object)) {
    if ($counts[$k] -gt $m -or ($counts[$k] -eq $m -and $k -lt $best)) { $m = $counts[$k]; $best = $k }
  }
  if ($m -gt 0) { $topLine = ("{0} — top RAM user in {1} of {2} samples" -f $best, $m, $samples) }

  $zset = @{}
  foreach ($r in $evRows) {
    if ([string]$r.rule -eq 'zombie' -and -not $zset.ContainsKey([string]$r.pid)) { $zset[[string]$r.pid] = $true }
  }
  $zombies = $zset.Count
  $alerts = 0
  $byRule = @{}
  foreach ($r in $evRows) {
    if ([string]$r.notified -eq '1') {
      $alerts++
      $rule = [string]$r.rule
      if (-not $byRule.ContainsKey($rule)) { $byRule[$rule] = 0 }
      $byRule[$rule]++
    }
  }
  $byRuleText = (@($byRule.Keys | Sort-Object | ForEach-Object { '{0} ×{1}' -f $_, $byRule[$_] }) -join ', ')

  $out.Add(('Memory       {0}' -f $(if ($memLine) { $memLine } else { 'no data' })))
  $out.Add(('CPU          {0}' -f $(if ($cpuLine) { $cpuLine } else { 'no data' })))
  if ($zombies -eq 1) { $out.Add('Procs        1 zombie seen') } else { $out.Add(('Procs        {0} zombies seen' -f $zombies)) }
  if ($alerts -gt 0) { $out.Add(('Alerts       {0} sent ({1})' -f $alerts, $byRuleText)) } else { $out.Add('Alerts       0 sent') }
  $heldPath = Join-Path $script:StateDir 'held'
  if ((Test-Path -LiteralPath $heldPath) -and (Read-TextFile $heldPath).Trim()) {
    $out.Add(('Paused       {0}' -f (Get-HeldText)))
  }
  $out.Add('')
  if ($topLine) { $out.Add(('Most wanted: {0}.' -f $topLine)) }
  $out.Add((Get-ReportClosing))
  $out.Add('')
  return (($out -join "`n") + "`n")
}

function Invoke-DailyReportIfDue {
  $stateDir = $script:StateDir
  $yday = (Get-Date).AddDays(-1).ToString('yyyy-MM-dd')
  $lastPath = Join-Path $stateDir 'last_report'
  $last = (Read-TextFile $lastPath).Trim()
  $memPath = Join-Path $stateDir 'memory.csv'
  if ($last -lt $yday -and (Test-Path -LiteralPath $memPath)) {
    $has = $false
    foreach ($line in [System.IO.File]::ReadLines($memPath)) {
      if ($line.StartsWith($yday + 'T')) { $has = $true; break }
    }
    if ($has) {
      if (Send-Notify (Build-Report $yday)) { Write-TextFile $lastPath ($yday + "`n") }
    }
  }
  $day = Get-Today
  $hour = (Get-Date).Hour
  if ($hour -lt [int](Get-Cfg 'DAILY_REPORT_HOUR')) { return }
  $last = (Read-TextFile $lastPath).Trim()
  if ($last -eq $day) { return }
  if (Send-Notify (Build-Report $day)) { Write-TextFile $lastPath ($day + "`n") }
}
