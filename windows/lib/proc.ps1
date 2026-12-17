# snitchd process collector (Windows). Reads processes with CIM (Win32_Process) or falls back
# to Get-Process on a non-Windows PowerShell for tests. Processes that vanish are skipped.

$script:ProcUserCache = @{}
$script:ProcLastCpu = @{}
$script:ProcLastSnapshot = $null

# Win32_Process.ExecutionState follows CIM_Process: 2=Ready, 3=Running,
# 4=Blocked, 5/6=Suspended, 7=Terminated, 8=Stopped. These are not Linux
# process states; in particular, Suspended Ready (6) is not a zombie.
function Convert-WindowsExecutionState {
  param($ExecutionState)
  if ($null -eq $ExecutionState) { return 'S' }
  switch ([int]$ExecutionState) {
    { $_ -in 2, 3 } { return 'R' }
    { $_ -in 5, 6, 8 } { return 'T' }
    7 { return 'X' }
    default { return 'S' }
  }
}

function Test-ProtectedWindowsProcessName {
  param([string]$Name)
  $base = Get-CleanComm $Name
  return ($base -match '^(System|Idle|Registry|Memory Compression|smss|csrss|wininit|winlogon|services|lsass|svchost|WmiPrvSE)$')
}

function Get-CurrentUserName {
  if (Test-IsWindowsPlatform) {
    try { return [System.Security.Principal.WindowsIdentity]::GetCurrent().Name } catch { }
  }
  if ($env:USER) { return $env:USER }
  if ($env:USERNAME) { return $env:USERNAME }
  return 'user'
}

function Get-SessionShortName {
  param([string]$Name)
  if (-not $Name) { return '' }
  $i = $Name.LastIndexOf('\')
  if ($i -ge 0) { return $Name.Substring($i + 1) }
  return $Name
}

function Get-ProcUser {
  param($Proc)
  if (-not $Proc) { return '-' }
  $key = [string]$Proc.Pid + '|' + [string]$Proc.Start
  if ($script:ProcUserCache.ContainsKey($key)) { return $script:ProcUserCache[$key] }
  $user = '-'
  if ($Proc.Cim) {
    try {
      $owner = Invoke-CimMethod -InputObject $Proc.Cim -MethodName GetOwner -ErrorAction Stop
      if ($owner.ReturnValue -eq 0 -and $owner.User) {
        if ($owner.Domain) { $user = $owner.Domain + '\' + $owner.User } else { $user = $owner.User }
      }
    } catch { }
  } elseif ($Proc.Uid -and $Proc.Uid -ne '-') {
    $user = $Proc.Uid
  } elseif (Test-IsWindowsPlatform) {
    try {
      $w = Get-CimInstance -ClassName Win32_Process -Filter ("ProcessId=" + [int]$Proc.Pid) -ErrorAction Stop
      $owner = Invoke-CimMethod -InputObject $w -MethodName GetOwner -ErrorAction Stop
      if ($owner.ReturnValue -eq 0 -and $owner.User) {
        if ($owner.Domain) { $user = $owner.Domain + '\' + $owner.User } else { $user = $owner.User }
      }
    } catch { }
  }
  $script:ProcUserCache[$key] = $user
  return $user
}

function Get-HeldPidSet {
  $set = @{}
  $path = Join-Path $script:StateDir 'held'
  if (Test-Path -LiteralPath $path) {
    foreach ($line in ((Read-TextFile $path) -split "`r?`n")) {
      if ($line.Trim() -eq '') { continue }
      $p = ($line -split '\s+', 2)[0]
      if ($p) { $set[$p] = $true }
    }
  }
  return $set
}

function Get-ProcSnapshot {
  $now = [DateTime]::UtcNow
  $elapsed = 0.0
  if ($script:ProcLastSnapshot) { $elapsed = ($now - $script:ProcLastSnapshot.Time).TotalSeconds }
  $heldSet = Get-HeldPidSet
  $rows = New-Object System.Collections.Generic.List[object]
  $newCpu = @{}

  if (Test-IsWindowsPlatform) {
    try {
      $cims = @(Get-CimInstance -ClassName Win32_Process -ErrorAction Stop)
    } catch { $cims = @() }
    foreach ($c in $cims) {
      try {
        $pidNum = [int]$c.ProcessId
        $start = if ($c.CreationDate) { ([DateTime]$c.CreationDate).ToFileTimeUtc().ToString() } else { '-' }
        $comm = [string]$c.Name
        if (-not $comm) { $comm = 'unknown' }
        $comm = ($comm -replace '[\x00-\x1f\x7f]', ' ')
        $kern = if ($null -ne $c.KernelModeTime) { [double]$c.KernelModeTime } else { 0 }
        $userT = if ($null -ne $c.UserModeTime) { [double]$c.UserModeTime } else { 0 }
        $ticks = [long]($kern + $userT)
        $rss = if ($null -ne $c.WorkingSetSize) { [long]([double]$c.WorkingSetSize / 1024) } else { 0 }
        $ppid = [int]$c.ParentProcessId
        $threads = if ($null -ne $c.ThreadCount) { [int]$c.ThreadCount } else { 0 }
        $session = if ($null -ne $c.SessionId) { [int]$c.SessionId } else { 0 }
        $cmd = [string]$c.CommandLine
        if ($cmd) { $cmd = ($cmd -replace '[\x00-\x1f\x7f]', ' ') }
        $state = Convert-WindowsExecutionState $c.ExecutionState
        if ($state -eq 'X') { continue }
        $key = [string]$pidNum + '|' + $start
        $old = $null
        if ($script:ProcLastCpu.ContainsKey($key)) { $old = $script:ProcLastCpu[$key] }
        if ($state -eq 'S' -and $null -ne $old -and $elapsed -gt 0) {
          if ($ticks -gt $old) { $state = 'R' }
        }
        if ($heldSet.ContainsKey([string]$pidNum)) { $state = 'T' }
        $newCpu[$key] = $ticks
        $rows.Add([pscustomobject]@{
          Pid = $pidNum; Ppid = $ppid; State = $state; Uid = '-'; Tty = $session; Nice = 0;
          Threads = $threads; RssKb = $rss; CpuTicks = $ticks; Start = $start; Comm = $comm;
          Cmd = $cmd; Cim = $c
        })
      } catch { }
    }
  } else {
    # Non-Windows fallback so the PowerShell port can be exercised in tests and previews.
    $me = Get-CurrentUserName
    foreach ($p in @(Get-Process -ErrorAction SilentlyContinue)) {
      try {
        $start = '-'
        try { if ($p.StartTime) { $start = $p.StartTime.ToFileTimeUtc().ToString() } } catch { }
        $ticks = 0
        try { if ($p.TotalProcessorTime) { $ticks = [long]$p.TotalProcessorTime.Ticks } } catch { }
        $comm = [string]$p.ProcessName
        $comm = ($comm -replace '[\x00-\x1f\x7f]', ' ')
        $state = 'S'
        $key = [string]$p.Id + '|' + $start
        $old = $null
        if ($script:ProcLastCpu.ContainsKey($key)) { $old = $script:ProcLastCpu[$key] }
        if ($null -ne $old -and $elapsed -gt 0) {
          if ($ticks -gt $old) { $state = 'R' }
        }
        if ($heldSet.ContainsKey([string]$p.Id)) { $state = 'T' }
        $newCpu[$key] = $ticks
        $rows.Add([pscustomobject]@{
          Pid = [int]$p.Id; Ppid = 0; State = $state; Uid = $me; Tty = 1; Nice = 0;
          Threads = if ($p.Threads) { $p.Threads.Count } else { 0 };
          RssKb = [long]($p.WorkingSet64 / 1024); CpuTicks = $ticks; Start = $start;
          Comm = $comm; Cmd = ''; Cim = $null
        })
      } catch { }
    }
    # Parent relationships come from /proc on Linux (only used in local previews/tests).
    if (Test-Path '/proc') {
      $ppidMap = @{}
      foreach ($d in @(Get-ChildItem '/proc' -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^\d+$' })) {
        try {
          $stat = [System.IO.File]::ReadAllText((Join-Path $d.FullName 'stat'))
          $rp = $stat.LastIndexOf(')')
          if ($rp -lt 0) { continue }
          $fields = $stat.Substring($rp + 2) -split '\s+'
          if ($fields.Count -ge 2) { $ppidMap[[int]$d.Name] = [int]$fields[1] }
        } catch { }
      }
      foreach ($r in $rows) {
        if ($ppidMap.ContainsKey($r.Pid)) { $r.Ppid = $ppidMap[$r.Pid] }
      }
    }
  }

  $script:ProcLastCpu = $newCpu
  $script:ProcLastSnapshot = @{ Time = $now; Rows = $rows }
  return $rows.ToArray()
}

function Get-ProcById {
  param([int]$ProcessId)
  if (Test-IsWindowsPlatform) {
    try {
      $c = Get-CimInstance -ClassName Win32_Process -Filter ("ProcessId=" + $ProcessId) -ErrorAction Stop | Select-Object -First 1
      if (-not $c) { return $null }
      $start = if ($c.CreationDate) { ([DateTime]$c.CreationDate).ToFileTimeUtc().ToString() } else { '-' }
      $kern = if ($null -ne $c.KernelModeTime) { [double]$c.KernelModeTime } else { 0 }
      $userT = if ($null -ne $c.UserModeTime) { [double]$c.UserModeTime } else { 0 }
      $state = Convert-WindowsExecutionState $c.ExecutionState
      if ($state -eq 'X') { return $null }
      if ((Get-HeldPidSet).ContainsKey([string]$ProcessId)) { $state = 'T' }
      $comm = [string]$c.Name
      if (-not $comm) { $comm = 'unknown' }
      $comm = ($comm -replace '[\x00-\x1f\x7f]', ' ')
      $cmd = [string]$c.CommandLine
      if ($cmd) { $cmd = ($cmd -replace '[\x00-\x1f\x7f]', ' ') }
      return [pscustomobject]@{
        Pid = [int]$c.ProcessId; Ppid = [int]$c.ParentProcessId; State = $state; Uid = '-';
        Tty = if ($null -ne $c.SessionId) { [int]$c.SessionId } else { 0 }; Nice = 0;
        Threads = if ($null -ne $c.ThreadCount) { [int]$c.ThreadCount } else { 0 };
        RssKb = [long]([double]$c.WorkingSetSize / 1024);
        CpuTicks = [long]($kern + $userT); Start = $start; Comm = $comm; Cmd = $cmd; Cim = $c
      }
    } catch { return $null }
  } else {
    try {
      $p = Get-Process -Id $ProcessId -ErrorAction Stop
      $start = '-'
      try { if ($p.StartTime) { $start = $p.StartTime.ToFileTimeUtc().ToString() } } catch { }
      $ticks = 0
      try { if ($p.TotalProcessorTime) { $ticks = [long]$p.TotalProcessorTime.Ticks } } catch { }
      $state = if ((Get-HeldPidSet).ContainsKey([string]$ProcessId)) { 'T' } else { 'S' }
      return [pscustomobject]@{
        Pid = [int]$p.Id; Ppid = 0; State = $state; Uid = (Get-CurrentUserName); Tty = 1; Nice = 0;
        Threads = if ($p.Threads) { $p.Threads.Count } else { 0 };
        RssKb = [long]($p.WorkingSet64 / 1024); CpuTicks = $ticks; Start = $start;
        Comm = [string]$p.ProcessName; Cmd = ''; Cim = $null
      }
    } catch { return $null }
  }
}

function Get-ProcStartTime {
  param([int]$ProcessId)
  $row = Get-ProcById $ProcessId
  if (-not $row) { return $null }
  return $row.Start
}

function Get-ProcCmdline {
  param([int]$ProcessId)
  $row = Get-ProcById $ProcessId
  if (-not $row) { return '' }
  return $row.Cmd
}

function Get-ProcStateCounts {
  param($Procs = $null)
  if ($null -eq $Procs) { $Procs = Get-ProcSnapshot }
  $c = @{ total = 0; R = 0; S = 0; D = 0; T = 0; Z = 0; I = 0 }
  foreach ($p in $Procs) {
    $c.total++
    $st = [string]$p.State
    if ($st -eq 't') { $st = 'T' }
    if ($c.ContainsKey($st)) { $c[$st]++ }
  }
  return $c
}

function Get-ProcZombies {
  param($Procs = $null)
  if ($null -eq $Procs) { $Procs = Get-ProcSnapshot }
  $map = @{}
  foreach ($p in $Procs) { $map[[string]$p.Pid] = $p }
  $out = @()
  foreach ($p in $Procs) {
    if ($p.State -eq 'Z') {
      $par = [string]$p.Ppid
      $pcomm = if ($par -eq '0') { 'no parent' } elseif ($map.ContainsKey($par)) { $map[$par].Comm } else { 'unknown' }
      $out += [pscustomobject]@{ Pid = $p.Pid; Ppid = $p.Ppid; Comm = $p.Comm; ParentComm = $pcomm }
    }
  }
  return $out
}

function Get-ProcOrphans {
  param($Procs = $null)
  if ($null -eq $Procs) { $Procs = Get-ProcSnapshot }
  $map = @{}
  foreach ($p in $Procs) { $map[[string]$p.Pid] = $p }
  $out = @()
  foreach ($p in $Procs) {
    if ($p.Pid -le 1) { continue }
    $par = [string]$p.Ppid
    if ($par -eq '0') { continue }
    if (-not $map.ContainsKey($par)) {
      $out += [pscustomobject]@{ Pid = $p.Pid; Ppid = $p.Ppid; Comm = $p.Comm }
    }
  }
  return $out
}

function Get-ProcTree {
  param([int]$RootPid = 0, $Procs = $null)
  if ($null -eq $Procs) { $Procs = Get-ProcSnapshot }
  $map = @{}
  $children = @{}
  $order = @()
  foreach ($p in $Procs) {
    $map[[string]$p.Pid] = $p
    $order += $p
    $par = [string]$p.Ppid
    if ($par -ne '0' -and $par -ne [string]$p.Pid) {
      if (-not $children.ContainsKey($par)) { $children[$par] = New-Object System.Collections.ArrayList }
      [void]$children[$par].Add([string]$p.Pid)
    }
  }
  $lines = New-Object System.Collections.Generic.List[string]
  $seen = @{}
  $printNode = {
    param($nodePid, $depth)
    if ($seen.ContainsKey($nodePid)) { return }
    $seen[$nodePid] = $true
    if (-not $map.ContainsKey($nodePid)) { return }
    $p = $map[$nodePid]
    $pad = '  ' * $depth
    $lines.Add(('{0}{1} {2} [{3}]' -f $pad, $p.Pid, $p.Comm, $p.State))
    if ($children.ContainsKey($nodePid)) {
      foreach ($ch in $children[$nodePid]) {
        & $printNode $ch ($depth + 1)
      }
    }
  }
  if ($RootPid -gt 0) {
    if (-not $map.ContainsKey([string]$RootPid)) { return $null }
    & $printNode ([string]$RootPid) 0
  } else {
    foreach ($p in $order) {
      $par = [string]$p.Ppid
      if ($par -eq '0' -or -not $map.ContainsKey($par)) {
        & $printNode ([string]$p.Pid) 0
      }
    }
  }
  return $lines.ToArray()
}

function Get-ProcInfoText {
  param([int]$ProcessId)
  $p = Get-ProcById $ProcessId
  if (-not $p) { return $null }
  $user = Get-ProcUser $p
  $p.Uid = $user
  return [ordered]@{
    pid = $p.Pid; ppid = $p.Ppid; state = $p.State; comm = $p.Comm; uid = $user;
    rss_kb = $p.RssKb; nice = $p.Nice; threads = $p.Threads; start = $p.Start; cmd = $p.Cmd;
    proc = $p
  }
}

function Get-LeftoverList {
  param($Procs = $null)
  if ($null -eq $Procs) { $Procs = Get-ProcSnapshot }
  $me = Get-CurrentUserName
  $meShort = Get-SessionShortName $me
  $map = @{}
  foreach ($p in $Procs) { $map[[string]$p.Pid] = $p }
  $exclude = '^(System|Idle|Registry|Memory Compression|smss|csrss|wininit|services|lsass|svchost|explorer|dwm|sihost|taskhostw|RuntimeBroker|StartMenuExperienceHost|SearchHost|TextInputHost|conhost|WindowsTerminal|powershell|pwsh|cmd|bash|wsl|wslhost|snitchd|Microsoft\.Windows\.Terminal|ShellExperienceHost|ApplicationFrameHost|SearchApp|SecurityHealthService|MsMpEng|NisSrv|Widgets|WidgetService|PhoneExperienceHost|SystemSettings|UWP)$'
  $out = @()
  foreach ($p in $Procs) {
    if ($p.Pid -le 4) { continue }
    if ($p.State -eq 'T' -or $p.State -eq 'Z') { continue }
    if ($p.Comm -match $exclude) { continue }
    $par = [string]$p.Ppid
    # A closed terminal leaves children with a parent PID that no longer exists.
    if ($par -ne '0' -and $map.ContainsKey($par)) { continue }
    $u = Get-ProcUser $p
    $p.Uid = $u
    $short = Get-SessionShortName $u
    if ($short -ne $meShort -and $u -ne $me -and -not ($u -eq '-' -and -not (Test-IsWindowsPlatform))) { continue }
    $out += $p
  }
  return $out
}
