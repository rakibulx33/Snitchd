# snitchd memory collector (Windows). Uses CIM for RAM and pagefile (swap) numbers.

function ConvertTo-MemSummary {
  param([double]$TotalKb, [double]$AvailKb, [double]$SwapTotalKb, [double]$SwapUsedKb, [double]$CacheKb = 0)
  $used = $TotalKb - $AvailKb
  if ($used -lt 0) { $used = 0 }
  $availPct = if ($TotalKb -gt 0) { ($AvailKb / $TotalKb) * 100 } else { 0 }
  $swapUsed = $SwapUsedKb
  if ($swapUsed -lt 0) { $swapUsed = 0 }
  if ($swapUsed -gt $SwapTotalKb) { $swapUsed = $SwapTotalKb }
  $swapPct = if ($SwapTotalKb -gt 0) { ($swapUsed / $SwapTotalKb) * 100 } else { 0 }
  return [ordered]@{
    total_kb       = [long][math]::Round($TotalKb)
    used_kb        = [long][math]::Round($used)
    avail_kb       = [long][math]::Round($AvailKb)
    avail_pct      = (Get-DeltaText $availPct 1)
    swap_total_kb  = [long][math]::Round($SwapTotalKb)
    swap_used_kb   = [long][math]::Round($swapUsed)
    swap_used_pct  = (Get-DeltaText $swapPct 1)
    cache_kb       = [long][math]::Round($CacheKb)
  }
}

function Get-MemSummary {
  if (-not (Test-IsWindowsPlatform) -and (Test-Path '/proc/meminfo')) {
    try {
      $kv = @{}
      foreach ($line in [System.IO.File]::ReadAllLines('/proc/meminfo')) {
        if ($line -match '^([A-Za-z_()0-9]+):\s+([0-9]+)') { $kv[$Matches[1]] = [double]$Matches[2] }
      }
      $total = if ($kv.ContainsKey('MemTotal')) { $kv['MemTotal'] } else { 0 }
      if ($kv.ContainsKey('MemAvailable')) {
        $avail = $kv['MemAvailable']
      } else {
        $avail = if ($kv.ContainsKey('MemFree')) { $kv['MemFree'] } else { 0 }
        if ($kv.ContainsKey('Buffers')) { $avail += $kv['Buffers'] }
        if ($kv.ContainsKey('Cached')) { $avail += $kv['Cached'] }
      }
      $swapTotal = if ($kv.ContainsKey('SwapTotal')) { $kv['SwapTotal'] } else { 0 }
      $swapFree = if ($kv.ContainsKey('SwapFree')) { $kv['SwapFree'] } else { 0 }
      $cache = 0
      if ($kv.ContainsKey('Buffers')) { $cache += $kv['Buffers'] }
      if ($kv.ContainsKey('Cached')) { $cache += $kv['Cached'] }
      return (ConvertTo-MemSummary -TotalKb $total -AvailKb $avail -SwapTotalKb $swapTotal -SwapUsedKb ($swapTotal - $swapFree) -CacheKb $cache)
    } catch { }
  }
  try {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $totalKb = [double]$os.TotalVisibleMemorySize
    $availKb = [double]$os.FreePhysicalMemory
    $cacheKb = 0
    try {
      $perf = Get-CimInstance -ClassName Win32_PerfFormattedData_PerfOS_Memory -ErrorAction Stop
      if ($null -ne $perf.AvailableKBytes) { $availKb = [double]$perf.AvailableKBytes }
      if ($null -ne $perf.CacheBytes) { $cacheKb = [double]$perf.CacheBytes / 1024 }
    } catch { }
    $swapTotalKb = 0
    $swapUsedKb = 0
    try {
      $pages = @(Get-CimInstance -ClassName Win32_PageFileUsage -ErrorAction Stop)
      foreach ($pg in $pages) {
        $swapTotalKb += [double]$pg.AllocatedBaseSize * 1024
        $swapUsedKb += [double]$pg.CurrentUsage * 1024
      }
    } catch { }
    return (ConvertTo-MemSummary -TotalKb $totalKb -AvailKb $availKb -SwapTotalKb $swapTotalKb -SwapUsedKb $swapUsedKb -CacheKb $cacheKb)
  } catch {
    return $null
  }
}

function Get-MemTop {
  param([int]$Count = 5, $Procs = $null)
  if ($Count -le 0) { return @() }
  if ($null -eq $Procs) { $Procs = Get-ProcSnapshot }
  return @($Procs | Where-Object { $_.RssKb -gt 0 } | Sort-Object @{Expression = { $_.RssKb }; Descending = $true }, @{Expression = { $_.Pid }; Ascending = $true } | Select-Object -First $Count)
}
