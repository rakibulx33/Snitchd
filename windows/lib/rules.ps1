# snitchd rules engine: thresholds, events and cool-down (Windows).

$script:RuleNotified = 0

function Get-AlertHead {
  return ('snitchd · {0} · {1}' -f (Get-HostName), (Get-Date).ToString('HH:mm'))
}

function Test-RuleCooldownOk {
  param([string]$Rule)
  $f = Join-Path (Join-Path $script:StateDir 'cooldown') $Rule
  if (-not (Test-Path -LiteralPath $f)) { return $true }
  $cd = [int](Get-Cfg 'ALERT_COOLDOWN_MIN')
  if ($cd -le 0) { return $true }
  $item = Get-Item -LiteralPath $f -ErrorAction SilentlyContinue
  if (-not $item) { return $true }
  return (((Get-Date) - $item.LastWriteTime).TotalMinutes -gt $cd)
}

function Invoke-RuleNotify {
  param([string]$Rule, [string]$Message, [string]$Markup = '')
  $script:RuleNotified = 0
  if (-not (Test-RuleCooldownOk $Rule)) { return }
  if (Send-Notify $Message $Markup) {
    $script:RuleNotified = 1
    $dir = Join-Path $script:StateDir 'cooldown'
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    Write-TextFile (Join-Path $dir $Rule) ''
  }
}

function Write-RuleLog {
  param([string]$Rule, [string]$Severity, [string]$ProcId, [string]$Comm, [string]$Detail)
  $row = (Now-Iso) + ',' + $Rule + ',' + $Severity + ',' + $ProcId + ',' + (Clear-CsvValue $Comm) + ',' + (Clear-CsvValue $Detail) + ',' + $script:RuleNotified
  Add-LogRow 'events.csv' $row
}

function Invoke-RuleFire {
  param([string]$Rule, [string]$Severity, [string]$ProcId, [string]$Comm, [string]$Detail, [string]$Message)
  Invoke-RuleNotify $Rule $Message
  Write-RuleLog $Rule $Severity $ProcId $Comm $Detail
}

function Invoke-RulesCheck {
  param($Sample)
  $mem = $Sample.Mem
  if (-not $mem) { return }
  $availPct = [string]$mem['avail_pct']
  $swapPct = [string]$mem['swap_used_pct']
  $swapTotal = [long]$mem['swap_total_kb']

  $tpid = '-'; $tkb = '0'; $tcomm = '-'
  if ($Sample.TopMem -and @($Sample.TopMem).Count -gt 0) {
    $t = @($Sample.TopMem)[0]
    $tpid = [string]$t.Pid; $tkb = [string]$t.RssKb; $tcomm = [string]$t.Comm
  }
  $cpid = '-'; $cpct = '0'; $ccomm = '-'
  if ($Sample.TopCpu -and @($Sample.TopCpu).Count -gt 0) {
    $c = @($Sample.TopCpu)[0]
    $cpid = [string]$c.Pid; $cpct = (Get-DeltaText $c.CpuPct 1); $ccomm = [string]$c.Comm
  }

  $cpuMax = Get-Cfg 'CPU_MAX_PCT'
  $memMin = Get-Cfg 'MEM_AVAIL_MIN_PCT'
  $swapMax = Get-Cfg 'SWAP_USED_MAX_PCT'
  $rssMax = [int](Get-Cfg 'PROC_RSS_MAX_MB')
  $diskMax = Get-Cfg 'DISK_USED_MAX_PCT'

  if ($availPct -ne '' -and (Test-NumLt $availPct $memMin)) {
    $fix = ''
    if ($tpid -ne '-') { $fix = "`nFix: snitchd kill $tpid" }
    $msg = (Get-AlertHead) + "`nLOW MEMORY`nOnly $availPct% of RAM is available (alert below $memMin%).`nBiggest process: $tcomm (pid $tpid) uses $(Get-MibText $tkb).$fix"
    Invoke-RuleFire 'low_memory' 'high' $tpid $tcomm ("available {0}% below {1}%" -f $availPct, $memMin) $msg
  }

  if ($swapTotal -gt 0 -and $swapPct -ne '' -and (Test-NumGt $swapPct $swapMax)) {
    $msg = (Get-AlertHead) + "`nSWAP PRESSURE`nSwap is $swapPct% used (alert above $swapMax%). The machine is running out of RAM.`nBiggest process: $tcomm (pid $tpid) uses $(Get-MibText $tkb)."
    Invoke-RuleFire 'swap_pressure' 'medium' $tpid $tcomm ("swap {0}% above {1}%" -f $swapPct, $swapMax) $msg
  }

  $curCpu = [string]$Sample.CpuPct
  $prevCpu = [string]$Sample.PrevCpuPct
  if ($curCpu -ne '' -and $prevCpu -ne '' -and (Test-NumGt $curCpu $cpuMax) -and (Test-NumGt $prevCpu $cpuMax)) {
    $fix = ''
    if ($cpid -ne '-') { $fix = "`nFix: snitchd kill $cpid" }
    $msg = (Get-AlertHead) + "`nHIGH CPU`nCPU has been above $cpuMax% for two samples in a row (now $curCpu%).`nBusiest process: $ccomm (pid $cpid) at $cpct%.$fix"
    Invoke-RuleFire 'cpu_high' 'medium' $cpid $ccomm ("cpu {0}% above {1}% twice" -f $curCpu, $cpuMax) $msg
  }

  if ($tkb -match '^[0-9]+$' -and [long]$tkb -gt ($rssMax * 1024)) {
    $msg = (Get-AlertHead) + "`nRAM HOG`npid $tpid ($tcomm) uses $(Get-MibText $tkb) (limit $rssMax MiB).`nFix: snitchd kill $tpid"
    Invoke-RuleFire 'ram_hog' 'medium' $tpid $tcomm ("rss {0} MiB above {1} MiB" -f [int]([long]$tkb / 1024), $rssMax) $msg
  }

  if ($Sample.Disk -and @($Sample.Disk).Count -gt 0) {
    $d = @($Sample.Disk)[0]
    if ($null -ne $d.Pct -and (Test-NumGt $d.Pct $diskMax)) {
      $msg = (Get-AlertHead) + "`nDISK ALMOST FULL`n$($d.Mount) is $($d.Pct)% used (alert above $diskMax%), $(Get-MibText $d.AvailKb) free."
      Invoke-RuleFire 'disk_full' 'high' '-' ([string]$d.Mount) ("disk {0}% above {1}%" -f $d.Pct, $diskMax) $msg
    }
  }

  Invoke-RulesZombies -Sample $Sample
  Invoke-RulesLeftover -Sample $Sample
}

function Invoke-RulesZombies {
  param($Sample)
  $seen = Join-Path $script:StateDir 'seen_zombies'
  $prev = ''
  if (Test-FileFresh $seen) { $prev = Read-TextFile $seen }
  $prevPids = @{}
  foreach ($line in ($prev -split "`r?`n")) { if ($line.Trim()) { $prevPids[$line.Trim()] = $true } }

  $zombies = @($Sample.Zombies)
  $found = @()
  $parents = @()
  $ppids = @()
  $rows = @()
  foreach ($z in $zombies) {
    $zpid = [string]$z.Pid
    if ($prevPids.ContainsKey($zpid)) {
      $start = Get-ProcStartTime ([int]$zpid)
      if (-not (Test-Ignored $zpid $start)) {
        $found += ("pid {0} ({1})" -f $zpid, $z.Comm)
        $parents += ("pid {0} ({1})" -f $z.Ppid, $z.ParentComm)
        $ppids += [int]$z.Ppid
        $rows += [pscustomobject]@{ Pid = $zpid; Comm = $z.Comm; Detail = ("parent {0} ({1})" -f $z.Ppid, $z.ParentComm) }
      }
    }
  }
  $seenLines = @()
  foreach ($z in $zombies) { $seenLines += [string]$z.Pid }
  Write-TextFile $seen (($seenLines -join "`n") + $(if ($seenLines.Count -gt 0) { "`n" } else { '' }))
  if ($found.Count -eq 0) { return }

  $zfirst = $rows[0].Pid
  $msg = (Get-AlertHead) + "`nZOMBIE SPOTTED`n$($found[0]) has stayed dead for two samples in a row."
  if ($found.Count -gt 1) { $msg += "`n($($found.Count) zombies in total, first one shown)" }
  if ($ppids[0] -gt 1) {
    $msg += "`nIts parent, $($parents[0]), never called wait().`nFix: snitchd kill $($ppids[0])"
  } else {
    $msg += "`nIts parent is init, which should clean it up soon."
  }
  $markup = ''
  if ($ppids[0] -gt 1 -and (Test-ButtonsWork)) {
    $markup = New-Buttons ([string]$ppids[0]) @('End parent:kill', "Ignore:keep:$zfirst")
  }
  Invoke-RuleNotify 'zombie' $msg $markup
  foreach ($row in $rows) {
    Write-RuleLog 'zombie' 'low' $row.Pid $row.Comm $row.Detail
    $script:RuleNotified = 0
  }
}

function Invoke-RulesLeftover {
  param($Sample)
  $seen = Join-Path $script:StateDir 'seen_leftover'
  $prev = ''
  if (Test-FileFresh $seen) { $prev = Read-TextFile $seen }
  $prevMap = @{}
  foreach ($line in ($prev -split "`r?`n")) {
    if (-not $line.Trim()) { continue }
    $f = $line -split '\s+'
    if ($f.Count -ge 4) { $prevMap[$f[0] + '|' + $f[1]] = @{ Ticks = [long]$f[2]; Time = [long]$f[3] } }
  }
  $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
  $newLines = @()
  $best = $null
  $bestRss = 0
  $bestCpu = 0
  foreach ($p in @($Sample.Leftover)) {
    $pidStr = [string]$p.Pid
    $start = [string]$p.Start
    $ticks = [long]$p.CpuTicks
    $rss = [long]$p.RssKb
    $newLines += ("{0} {1} {2} {3}" -f $pidStr, $start, $ticks, $now)
    $key = $pidStr + '|' + $start
    if (-not $prevMap.ContainsKey($key)) { continue }
    if (Test-Ignored $pidStr $start) { continue }
    $old = $prevMap[$key]
    $dt = $now - $old.Time
    if ($dt -le 0) { $dt = 1 }
    $dticks = $ticks - $old.Ticks
    if ($dticks -lt 0) { $dticks = 0 }
    # ticks are 100 ns (10,000,000 per second)
    $cpu = [int][math]::Floor(($dticks * 100.0) / (10000000.0 * $dt))
    $limitCpu = [int][math]::Floor([double](Get-Cfg 'LEFTOVER_CPU_PCT'))
    if ($cpu -gt $limitCpu -or $rss -gt ([long](Get-Cfg 'LEFTOVER_RSS_MB') * 1024)) {
      if ($rss -ge $bestRss) {
        $bestRss = $rss
        $best = [pscustomobject]@{ Pid = $pidStr; Cpu = $cpu; Comm = $p.Comm; Start = $start }
      }
    }
  }
  Write-TextFile $seen (($newLines -join "`n") + $(if ($newLines.Count -gt 0) { "`n" } else { '' }))
  if (-not $best) { return }

  $msg = (Get-AlertHead) + "`nLEFTOVER PROCESS`n$($best.Comm) (pid $($best.Pid)) was left behind by a closed terminal and still uses $($best.Cpu)% CPU and $(Get-MibText $bestRss)."
  $markup = ''
  if (Test-ButtonsWork) {
    $markup = New-Buttons $best.Pid @('Pause:pause', 'Kill:kill', 'Keep:keep')
  } else {
    $msg += "`nFix: snitchd pause $($best.Pid)   or   snitchd kill $($best.Pid)`nButtons in Telegram: snitchd bot install"
  }
  Invoke-RuleNotify 'leftover' $msg $markup
  Write-RuleLog 'leftover' 'low' $best.Pid $best.Comm ("cpu {0}% rss {1} MiB" -f $best.Cpu, [int]($bestRss / 1024))
}
