# snitchd uninstaller for Windows.
# Usage: powershell -ExecutionPolicy Bypass -File uninstall.ps1          (keeps config and logs)
#        powershell -ExecutionPolicy Bypass -File uninstall.ps1 -Purge   (removes config and logs too)
param([switch]$Purge)
Set-StrictMode -Off
$ErrorActionPreference = 'Stop'

$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$Dest = if ($env:SNITCHD_PREFIX) { $env:SNITCHD_PREFIX } else { Join-Path $env:LOCALAPPDATA 'Programs\snitchd' }
$BinDir = if ($env:SNITCHD_BIN_DIR) { $env:SNITCHD_BIN_DIR } else { Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps' }
$ConfDir = Join-Path $env:USERPROFILE '.config\snitchd'
$StateDir = if ($env:SNITCHD_STATE) { $env:SNITCHD_STATE } else { Join-Path $env:USERPROFILE '.local\state\snitchd' }
$entry = Join-Path $Dest 'bin\snitchd.ps1'

if (-not (Test-Path -LiteralPath $entry)) { $entry = Join-Path $Here 'bin\snitchd.ps1' }

# 1. stop the bot task and resume paused processes
try {
  & schtasks.exe /End /TN 'snitchd-bot' 2>$null | Out-Null
  & schtasks.exe /Delete /TN 'snitchd-bot' /F 2>$null | Out-Null
} catch { }
if (Test-Path -LiteralPath $entry) {
  try { & $entry uninstall } catch { Write-Host ("snitchd uninstall: warning: " + $_.Exception.Message) }
} else {
  try { & schtasks.exe /Delete /TN 'snitchd-sample' /F 2>$null | Out-Null } catch { }
}

# 2. remove the installed program and command shim
$shim = Join-Path $BinDir 'snitchd.cmd'
if (Test-Path -LiteralPath $shim) { Remove-Item -LiteralPath $shim -Force -ErrorAction SilentlyContinue }
if ((Test-Path -LiteralPath $Dest) -and ($Dest.TrimEnd('\') -ine $Here.TrimEnd('\'))) {
  Remove-Item -LiteralPath $Dest -Recurse -Force -ErrorAction SilentlyContinue
  Write-Host ("removed the program from " + $Dest)
}

# 3. config and logs stay unless -Purge was given
if ($Purge) {
  if (Test-Path -LiteralPath $ConfDir) { Remove-Item -LiteralPath $ConfDir -Recurse -Force -ErrorAction SilentlyContinue }
  if (Test-Path -LiteralPath $StateDir) { Remove-Item -LiteralPath $StateDir -Recurse -Force -ErrorAction SilentlyContinue }
  Write-Host 'removed config and logs too'
} else {
  Write-Host ("kept config in " + $ConfDir + " and logs in " + $StateDir)
}
