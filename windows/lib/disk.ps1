# snitchd disk space and dead-watchdog checks (Windows).

function Get-DiskList {
  $out = @()
  try {
    foreach ($d in [System.IO.DriveInfo]::GetDrives()) {
      try {
        if ($d.DriveType -ne [System.IO.DriveType]::Fixed) { continue }
        if (-not $d.IsReady) { continue }
        $total = [double]$d.TotalSize
        if ($total -le 0) { continue }
        $free = [double]$d.AvailableFreeSpace
        $usedPct = [int][math]::Round((($total - $free) / $total) * 100)
        if ($usedPct -lt 0) { $usedPct = 0 }
        $mount = $d.RootDirectory.FullName
        $out += [pscustomobject]@{
          Pct = $usedPct; AvailKb = [long]($free / 1024); Mount = $mount
        }
      } catch { }
    }
  } catch { }
  return @($out | Sort-Object @{Expression = { $_.Pct }; Descending = $true }, @{Expression = { $_.Mount }; Ascending = $true })
}

function Get-HealthAge {
  $path = Join-Path $script:StateDir 'memory.csv'
  if (-not (Test-Path -LiteralPath $path)) { return $null }
  $item = Get-Item -LiteralPath $path -ErrorAction SilentlyContinue
  if (-not $item) { return $null }
  return [int][math]::Floor(((Get-Date) - $item.LastWriteTime).TotalSeconds)
}

function Test-HealthStale {
  if (-not (Test-SamplingOn)) { return $false }
  $age = Get-HealthAge
  if ($null -eq $age) { return $false }
  $limit = 3 * [int](Get-Cfg 'SAMPLE_INTERVAL_MIN') * 60
  return ($age -gt $limit)
}

function Get-HealthWatch {
  $since = Join-Path $script:StateDir 'stale_since'
  if (-not (Test-HealthStale)) {
    if (Test-Path -LiteralPath $since) { Remove-Item -LiteralPath $since -Force -ErrorAction SilentlyContinue }
    return $null
  }
  if (-not (Test-Path -LiteralPath $since)) {
    Write-TextFile $since ''
    return $null
  }
  $item = Get-Item -LiteralPath $since
  $ageSince = ((Get-Date) - $item.LastWriteTime).TotalSeconds
  if ($ageSince -lt ([int](Get-Cfg 'SAMPLE_INTERVAL_MIN') * 60)) { return $null }
  if (-not (Test-RuleCooldownOk 'watchdog')) { return $null }
  $cd = Join-Path $script:StateDir 'cooldown'
  if (-not (Test-Path -LiteralPath $cd)) { New-Item -ItemType Directory -Force -Path $cd | Out-Null }
  Write-TextFile (Join-Path $cd 'watchdog') ''
  $age = Get-HealthAge
  $mins = if ($null -ne $age) { [int]($age / 60) } else { 0 }
  return @"
$(Get-AlertHead)
snitchd stopped sampling: the last sample is $mins minutes old.
Check: snitchd status
"@
}

function Invoke-HealthCommand {
  if (-not (Test-SamplingOn)) {
    Write-Output 'stale: sampling is off (snitchd install)'
    $script:ExitCode = 1
    return
  }
  $age = Get-HealthAge
  if ($null -eq $age) {
    Write-Output 'stale: no sample yet'
    $script:ExitCode = 1
    return
  }
  if (Test-HealthStale) {
    Write-Output ("stale: last sample {0} minutes ago" -f [int]($age / 60))
    $script:ExitCode = 1
    return
  }
  Write-Output ("ok: last sample {0} seconds ago" -f $age)
  return
}

function Send-Heartbeat {
  $url = Get-Cfg 'HEARTBEAT_URL'
  if (-not $url) { return }
  if ($env:SNITCHD_DRY_RUN -eq '1') { return }
  try {
    $req = [System.Net.HttpWebRequest]::Create($url)
    $req.Timeout = 10000
    $req.Method = 'GET'
    $resp = $req.GetResponse()
    $resp.Close()
  } catch { }
}
