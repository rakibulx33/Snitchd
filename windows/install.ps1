# snitchd installer for Windows.
# Usage: powershell -ExecutionPolicy Bypass -File install.ps1
# Run it again any time to update; it never overwrites your config.
Set-StrictMode -Off
$ErrorActionPreference = 'Stop'

$Src = Split-Path -Parent $MyInvocation.MyCommand.Path
$Dest = if ($env:SNITCHD_PREFIX) { $env:SNITCHD_PREFIX } else { Join-Path $env:LOCALAPPDATA 'Programs\snitchd' }
$BinDir = if ($env:SNITCHD_BIN_DIR) { $env:SNITCHD_BIN_DIR } else { Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps' }
$ConfDir = Join-Path $env:USERPROFILE '.config\snitchd'
$Conf = Join-Path $ConfDir 'snitchd.conf'

function Say { param([string]$Text) Write-Host ("snitchd install: " + $Text) }
function Fail { param([string]$Text) [Console]::Error.WriteLine("snitchd install: " + $Text); exit 1 }

if ($Dest.TrimEnd('\') -ieq $Src.TrimEnd('\')) { Fail 'SNITCHD_PREFIX is the source folder itself: choose another folder' }

if (-not (Get-Command powershell.exe -ErrorAction SilentlyContinue) -and -not (Get-Command pwsh.exe -ErrorAction SilentlyContinue)) {
  Fail 'PowerShell was not found (Windows 10/11 includes powershell.exe).'
}

# 1. copy the program (bin, lib, config), never tests or git files
try {
  New-Item -ItemType Directory -Force -Path $Dest | Out-Null
  New-Item -ItemType Directory -Force -Path $BinDir | Out-Null
  foreach ($d in @('bin', 'lib', 'config', 'scripts')) {
    $target = Join-Path $Dest $d
    if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
    Copy-Item -LiteralPath (Join-Path $Src $d) -Destination $target -Recurse -Force
  }
} catch {
  Fail ("could not copy the program: " + $_.Exception.Message)
}
Say ("program copied to " + $Dest)

# 2. command shim: snitchd.cmd in a folder that is already on PATH (WindowsApps) or your chosen bin folder
$shim = Join-Path $BinDir 'snitchd.cmd'
$entry = Join-Path $Dest 'bin\snitchd.ps1'
$shimText = @"
@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$entry" %*
"@
try {
  [System.IO.File]::WriteAllText($shim, $shimText, (New-Object System.Text.UTF8Encoding($false)))
} catch {
  Fail ("could not create the command shim " + $shim + ": " + $_.Exception.Message)
}
Say ("command installed: " + $shim)

# 3. the config file, restricted to the current user (it will hold the Telegram token)
try {
  New-Item -ItemType Directory -Force -Path $ConfDir | Out-Null
  if (Test-Path -LiteralPath $Conf) {
    Say ("config kept as it is: " + $Conf)
  } else {
    Copy-Item -LiteralPath (Join-Path $Src 'config\snitchd.conf.example') -Destination $Conf -Force
    Say ("config created: " + $Conf)
  }
  $who = try { [System.Security.Principal.WindowsIdentity]::GetCurrent().Name } catch { $env:USERNAME }
  & icacls.exe $Conf /inheritance:r /grant:r "${who}:(R,W)" 2>$null | Out-Null
} catch {
  Say ("warning: could not set up the config file: " + $_.Exception.Message)
}

# 4. switch sampling on (Task Scheduler)
try {
  & $entry install
  if ($LASTEXITCODE -ne 0) { throw "snitchd install exited with $LASTEXITCODE" }
} catch {
  Say ("warning: could not switch sampling on: " + $_.Exception.Message)
}

# 5. check PATH
$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if (-not $userPath) { $userPath = '' }
$onPath = (($env:Path -split ';') -contains $BinDir) -or (($userPath -split ';') -contains $BinDir)
if (-not $onPath) {
  Say ("note: " + $BinDir + " is not in your PATH. Add it with: setx PATH `"%PATH%;" + $BinDir + "`"")
}

$confText = ''
if (Test-Path -LiteralPath $Conf) { $confText = [System.IO.File]::ReadAllText($Conf) }
if ($confText -match '(?m)^TELEGRAM_BOT_TOKEN=""') {
  Say ("done. Next: put your Telegram token and chat id in " + $Conf + ", then run: snitchd test-alert")
} else {
  Say 'done.'
}
