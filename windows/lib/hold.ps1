# snitchd process actions: kill/terminate, pause (suspend) and resume (Windows).
# $StateDir/held has one line per paused process: pid start_time name

$script:ButtonMaxAge = 3600
$script:BotMaxAge = 60

if (-not ('Snitchd.Native' -as [type])) {
  try {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace Snitchd {
  public static class Native {
    [DllImport("ntdll.dll")]
    public static extern int NtSuspendProcess(IntPtr processHandle);
    [DllImport("ntdll.dll")]
    public static extern int NtResumeProcess(IntPtr processHandle);
  }
}
'@ -ErrorAction SilentlyContinue
  } catch { }
}

function Get-CleanComm {
  param([string]$Comm)
  return ($Comm -replace '(?i)\.exe$', '')
}

function Get-ProcAlive {
  param([int]$ProcessId)
  $row = Get-ProcById $ProcessId
  if (-not $row) { return $false }
  return ($row.State -ne 'Z')
}

function Write-KillLog {
  param([int]$ProcessId, [string]$Comm, [string]$Detail)
  $row = (Now-Iso) + ',kill,info,' + $ProcessId + ',' + (Clear-CsvValue $Comm) + ',' + (Clear-CsvValue $Detail) + ',0'
  Write-LockLogEvent $row
}

function Test-IsAdmin {
  if (-not (Test-IsWindowsPlatform)) { return $false }
  try {
    $id = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $pr = New-Object System.Security.Principal.WindowsPrincipal($id)
    return $pr.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
  } catch { return $false }
}

function Get-KillCheck {
  param([string]$ProcessIdArg)
  if ($ProcessIdArg -notmatch '^[0-9]+$') { Die 'usage: snitchd kill PID' }
  $targetPid = [int]$ProcessIdArg
  if ($targetPid -le 4) { Die "refusing to kill pid $targetPid (Windows system process)" }
  if ($targetPid -eq $PID) { Die 'refusing to kill snitchd itself' }
  $myParent = 0
  try {
    $me = Get-ProcById $PID
    if ($me) { $myParent = [int]$me.Ppid }
  } catch { }
  if ($targetPid -eq $myParent) { Die 'refusing to kill the shell that started it' }

  $info = Get-ProcInfoText $targetPid
  if (-not $info) { Die "no such process: $targetPid" }
  $comm = $info.comm
  $state = $info.state
  $uid = $info.uid
  $ppid = $info.ppid

  if ($state -eq 'Z') {
    Die "pid $targetPid ($comm) is a zombie. It is already dead, so killing it does nothing. Kill its parent instead: pid $ppid"
  }
  $meName = Get-SessionShortName (Get-CurrentUserName)
  $ownerName = Get-SessionShortName $uid
  if ($uid -ne '-' -and $ownerName -ne $meName -and -not (Test-IsAdmin)) {
    Die "pid $targetPid ($comm) belongs to another user ($uid). Run as administrator if you really need this."
  }
  $base = Get-CleanComm $comm
  if ($base -match '^(System|Idle|Registry|Memory Compression|smss|csrss|wininit|winlogon|services|lsass)$') {
    Die "refusing to kill pid $targetPid ($comm): it is a Windows system process"
  }
  return $comm
}

function Test-KillSame {
  param([int]$ProcessId, [string]$Start)
  $now = Get-ProcStartTime $ProcessId
  if ($now -ne $Start) { Die "pid $ProcessId changed (another process now). Nothing was done." }
}

function Send-ProcTerminate {
  param([int]$ProcessId, [bool]$Force = $false)
  try {
    if (-not $Force) {
      # On Windows there is no SIGTERM: ask GUI programs to close, then offer force kill if they stay.
      $p = [System.Diagnostics.Process]::GetProcessById($ProcessId)
      try { [void]$p.CloseMainWindow() } catch { }
      return $true
    } else {
      Stop-Process -Id $ProcessId -Force -ErrorAction Stop
      return $true
    }
  } catch {
    return $false
  }
}

function Invoke-StopProcess {
  param([string]$ProcessIdArg)
  $comm = Get-KillCheck $ProcessIdArg
  $targetPid = [int]$ProcessIdArg
  $start = Get-ProcStartTime $targetPid

  $answer = Read-Host ("Send terminate request to {0} ({1})? [y/N]" -f $targetPid, $comm)
  if ($answer -notmatch '^(y|yes)$') {
    Write-Output 'cancelled'
    Write-KillLog $targetPid $comm 'cancelled by user'
    $script:ExitCode = 1
    return
  }
  Test-KillSame $targetPid $start
  if (-not (Send-ProcTerminate $targetPid $false)) { Die "could not terminate pid $targetPid" }
  Hold-Wake $targetPid

  for ($i = 0; $i -lt 10; $i++) {
    if (-not (Get-ProcAlive $targetPid)) { break }
    Start-Sleep -Milliseconds 500
  }
  if (-not (Get-ProcAlive $targetPid)) {
    Write-Output ("pid {0} ({1}) is gone" -f $targetPid, $comm)
    Write-KillLog $targetPid $comm 'terminated'
    return
  }
  $answer = Read-Host ("pid {0} is still running after 5 s. Force kill it? [y/N]" -f $targetPid)
  if ($answer -notmatch '^(y|yes)$') {
    Write-Output 'left running'
    Write-KillLog $targetPid $comm 'terminate ignored; force kill declined'
    $script:ExitCode = 1
    return
  }
  Test-KillSame $targetPid $start
  if (-not (Send-ProcTerminate $targetPid $true)) { Die "could not force kill pid $targetPid" }
  Start-Sleep -Milliseconds 500
  if (Get-ProcAlive $targetPid) {
    Write-KillLog $targetPid $comm 'force kill sent but still alive'
    Die "pid $targetPid is still alive after force kill"
  }
  Write-Output ("pid {0} ({1}) was killed" -f $targetPid, $comm)
  Write-KillLog $targetPid $comm 'terminate ignored; force kill'
  return
}

# ---------------------------------------------------------------- pause / resume

function Suspend-Proc {
  param([int]$ProcessId)
  if (-not (Test-IsWindowsPlatform)) { return $false }
  try {
    $p = [System.Diagnostics.Process]::GetProcessById($ProcessId)
    $rc = [Snitchd.Native]::NtSuspendProcess($p.Handle)
    return ($rc -eq 0)
  } catch { return $false }
}

function Resume-Proc {
  param([int]$ProcessId)
  if (-not (Test-IsWindowsPlatform)) {
    try { & kill -CONT $ProcessId 2>$null; return ($LASTEXITCODE -eq 0) } catch { return $false }
  }
  try {
    $p = [System.Diagnostics.Process]::GetProcessById($ProcessId)
    $rc = [Snitchd.Native]::NtResumeProcess($p.Handle)
    return ($rc -eq 0)
  } catch { return $false }
}

function Get-HoldCheck {
  param([string]$ProcessIdArg)
  $comm = Get-KillCheck $ProcessIdArg
  $base = Get-CleanComm $comm
  if ($base -match '^(System|Idle|Registry|smss|csrss|wininit|winlogon|services|lsass|svchost|explorer|dwm|sihost|taskhostw|snitchd|sshd|tmux|screen|bash|zsh|fish|sh|dash|gnome-shell|Xorg|Xwayland|kwin|sway|dbus|powershell|pwsh|cmd|conhost|WindowsTerminal|Microsoft\.Windows\.Terminal)$') {
    Die "not pausing $ProcessIdArg ($comm): it could freeze your session or lock you out"
  }
  $targetPid = [int]$ProcessIdArg
  $up = $PID
  $guard = 0
  while ($up -gt 4 -and $guard -lt 64) {
    if ($up -eq $targetPid) { Die "not pausing $ProcessIdArg ($comm): snitchd runs inside it, it would lock you out" }
    $info = Get-ProcById $up
    if (-not $info) { break }
    if ($info.Ppid -le 0 -or $info.Ppid -eq $up) { break }
    $up = [int]$info.Ppid
    $guard++
  }
  return $comm
}

function Test-HoldIs {
  param([string]$ProcessId)
  $path = Join-Path $script:StateDir 'held'
  if (-not (Test-Path -LiteralPath $path)) { return $false }
  $text = Read-TextFile $path
  if (-not $text.Trim()) { return $false }
  foreach ($line in ($text -split "`r?`n")) {
    if (-not $line.Trim()) { continue }
    $p = ($line -split '\s+', 2)[0]
    if ($p -eq $ProcessId) { return $true }
  }
  return $false
}

function Update-HoldList {
  param([string]$ProcessId, [string]$NewLine = '')
  Initialize-State
  $path = Join-Path $script:StateDir 'held'
  $lock = Enter-FileLock (Join-Path $script:StateDir 'held.lock') 5
  try {
    $lines = @()
    if (Test-Path -LiteralPath $path) {
      foreach ($line in ((Read-TextFile $path) -split "`r?`n")) {
        if (-not $line.Trim()) { continue }
        $p = ($line -split '\s+', 2)[0]
        if ($p -eq $ProcessId) { continue }
        $lines += $line
      }
    }
    if ($NewLine) { $lines += $NewLine }
    Write-TextFile $path (($lines -join "`n") + $(if ($lines.Count -gt 0) { "`n" } else { '' }))
  } finally {
    Exit-FileLock $lock
  }
}

function Invoke-HoldWake {
  param([string]$ProcessId)
  if (-not (Test-HoldIs $ProcessId)) { return }
  [void](Resume-Proc ([int]$ProcessId))
  Update-HoldList $ProcessId
}

function Invoke-HoldPrune {
  $path = Join-Path $script:StateDir 'held'
  if (-not (Test-Path -LiteralPath $path)) { return }
  $text = Read-TextFile $path
  if (-not $text.Trim()) { return }
  foreach ($line in ($text -split "`r?`n")) {
    if (-not $line.Trim()) { continue }
    $parts = $line -split '\s+', 3
    $p = $parts[0]
    $start = if ($parts.Count -gt 1) { $parts[1] } else { '' }
    $cur = Get-ProcStartTime ([int]$p)
    if ($cur -ne $start) { Update-HoldList $p }
  }
}

function Get-HeldText {
  $path = Join-Path $script:StateDir 'held'
  if (-not (Test-Path -LiteralPath $path)) { return '' }
  $parts = @()
  foreach ($line in ((Read-TextFile $path) -split "`r?`n")) {
    if (-not $line.Trim()) { continue }
    $pieces = $line -split '\s+', 3
    $p = $pieces[0]
    $name = if ($pieces.Count -gt 2) { $pieces[2] } else { '' }
    $parts += ("{0} ({1})" -f $p, $name)
  }
  return ($parts -join ', ')
}

function Invoke-PauseProcess {
  param([string]$ProcessIdArg)
  $comm = Get-HoldCheck $ProcessIdArg
  $targetPid = [int]$ProcessIdArg
  $start = Get-ProcStartTime $targetPid
  if (-not (Suspend-Proc $targetPid)) { Die "could not pause pid $targetPid" }
  Update-HoldList $ProcessIdArg ("{0} {1} {2}" -f $targetPid, $start, (Clear-CsvValue $comm))
  Write-KillLog $targetPid $comm 'paused'
  Write-Output ("paused {0} ({1}). Undo: snitchd resume {0}" -f $targetPid, $comm)
}

function Invoke-ResumeProcess {
  param([string]$Want)
  if ($Want -notmatch '^([0-9]+|all)$') { Die 'usage: snitchd resume PID|all' }
  if ($Want -ne 'all' -and -not (Test-HoldIs $Want)) { Die "pid $Want was not paused by snitchd (see: snitchd held)" }
  $path = Join-Path $script:StateDir 'held'
  if (-not (Test-Path -LiteralPath $path)) { Write-Output 'nothing is paused'; return }
  $found = 0
  $failed = 0
  $text = Read-TextFile $path
  foreach ($line in ($text -split "`r?`n")) {
    if (-not $line.Trim()) { continue }
    $parts = $line -split '\s+', 3
    $p = $parts[0]
    $start = if ($parts.Count -gt 1) { $parts[1] } else { '' }
    $comm = if ($parts.Count -gt 2) { $parts[2] } else { '' }
    if ($Want -ne 'all' -and $Want -ne $p) { continue }
    $found = 1
    if ((Get-ProcStartTime ([int]$p)) -eq $start -and (Resume-Proc ([int]$p))) {
      Write-Output ("resumed {0} ({1})" -f $p, $comm)
      Write-KillLog ([int]$p) $comm 'resumed'
    } else {
      Write-Output ("pid {0} ({1}) is gone or changed" -f $p, $comm)
      $failed = 1
    }
    Update-HoldList $p
  }
  if ($found -eq 0) { Write-Output 'nothing is paused' }
  if ($failed -ne 0) { $script:ExitCode = 1 }
  return
}

function Show-HeldProcesses {
  Invoke-HoldPrune
  $path = Join-Path $script:StateDir 'held'
  if (-not (Test-Path -LiteralPath $path) -or -not (Read-TextFile $path).Trim()) {
    Write-Output 'nothing is paused'
    return
  }
  Write-Output ("{0,-8} {1}" -f 'PID', 'COMMAND')
  foreach ($line in ((Read-TextFile $path) -split "`r?`n")) {
    if (-not $line.Trim()) { continue }
    $parts = $line -split '\s+', 3
    $comm = if ($parts.Count -gt 2) { $parts[2] } else { '' }
    Write-Output ("{0,-8} {1}" -f $parts[0], $comm)
  }
}
