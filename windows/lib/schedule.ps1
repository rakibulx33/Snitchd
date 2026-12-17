# snitchd Windows Task Scheduler integration (replaces cron/systemd).

if (-not $script:EntryScript) {
  $script:EntryScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'bin\snitchd.ps1'
}

function Get-PowerShellExe {
  $ps = Get-Command powershell.exe -ErrorAction SilentlyContinue
  if ($ps) { return $ps.Source }
  $pwsh = Get-Command pwsh.exe -ErrorAction SilentlyContinue
  if ($pwsh) { return $pwsh.Source }
  return 'powershell.exe'
}

function Get-TaskArguments {
  param([string]$Arguments)
  return ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}" {1}' -f $script:EntryScript, $Arguments)
}

function Get-TaskCommandLine {
  param([string]$Arguments)
  $ps = Get-PowerShellExe
  return ('{0} {1}' -f $ps, (Get-TaskArguments $Arguments))
}

function Test-ScheduledTaskExists {
  param([string]$Name)
  if (Test-IsWindowsPlatform) {
    try {
      $t = Get-ScheduledTask -TaskName $Name -ErrorAction Stop
      if ($t) { return $true }
    } catch { }
  }
  try {
    & schtasks.exe /Query /TN $Name 2>$null | Out-Null
    return ($LASTEXITCODE -eq 0)
  } catch { return $false }
}

function Invoke-Schtasks {
  param([string[]]$TaskArgs)
  if (-not (Test-IsWindowsPlatform)) {
    return @{ Code = 1; Output = 'Task Scheduler is only available on Windows.' }
  }
  try {
    $out = & schtasks.exe @TaskArgs 2>&1
    return @{ Code = $LASTEXITCODE; Output = (@($out) -join "`n") }
  } catch {
    return @{ Code = 1; Output = $_.Exception.Message }
  }
}

function Get-CurrentTaskUser {
  try { return [System.Security.Principal.WindowsIdentity]::GetCurrent().Name }
  catch { return $env:USERNAME }
}

function New-TaskXml {
  param([string]$Description, [string]$TriggerXml, [string]$Arguments)
  $esc = { param($s) [System.Security.SecurityElement]::Escape([string]$s) }
  $user = & $esc (Get-CurrentTaskUser)
  $cmd = & $esc (Get-PowerShellExe)
  $args = & $esc (Get-TaskArguments $Arguments)
  $desc = & $esc $Description
  return @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo>
    <Description>$desc</Description>
  </RegistrationInfo>
  <Triggers>
$TriggerXml
  </Triggers>
  <Principals>
    <Principal id="Author">
      <UserId>$user</UserId>
      <LogonType>InteractiveToken</LogonType>
      <RunLevel>LeastPrivilege</RunLevel>
    </Principal>
  </Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <ExecutionTimeLimit>PT0S</ExecutionTimeLimit>
    <StartWhenAvailable>true</StartWhenAvailable>
    <Enabled>true</Enabled>
    <Hidden>false</Hidden>
  </Settings>
  <Actions Context="Author">
    <Exec>
      <Command>$cmd</Command>
      <Arguments>$args</Arguments>
    </Exec>
  </Actions>
</Task>
"@
}

function Register-SnitchdTask {
  param([string]$Name, [string]$Xml)
  $path = Join-Path ([System.IO.Path]::GetTempPath()) ('snitchd-task-' + [guid]::NewGuid().ToString('N') + '.xml')
  try {
    [System.IO.File]::WriteAllText($path, $Xml, [System.Text.Encoding]::Unicode)
    return (Invoke-Schtasks @('/Create', '/TN', $Name, '/XML', $path, '/F'))
  } finally {
    Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
  }
}

function Test-SamplingOn {
  return (Test-ScheduledTaskExists 'snitchd-sample')
}

function Install-SamplingTask {
  $interval = [int](Get-Cfg 'SAMPLE_INTERVAL_MIN')
  if ($interval -lt 1 -or $interval -gt 59) { Die 'config: SAMPLE_INTERVAL_MIN must be between 1 and 59' }
  $start = (Get-Date).AddMinutes(1).ToString('yyyy-MM-ddTHH:mm:ss')
  $trigger = @"
    <TimeTrigger>
      <Repetition>
        <Interval>PT${interval}M</Interval>
        <StopAtDurationEnd>false</StopAtDurationEnd>
      </Repetition>
      <StartBoundary>$start</StartBoundary>
      <Enabled>true</Enabled>
    </TimeTrigger>
"@
  $xml = New-TaskXml -Description 'snitchd periodic sample' -TriggerXml $trigger -Arguments 'sample'
  $r = Register-SnitchdTask -Name 'snitchd-sample' -Xml $xml
  if ($r.Code -ne 0) { Die ("could not create the scheduled task: " + $r.Output) }
  Write-Output ("installed: snitchd samples every {0} minutes (Task Scheduler). Logs: {1}" -f $interval, $script:StateDir)
}

function Remove-SamplingTask {
  if (-not (Test-ScheduledTaskExists 'snitchd-sample')) { return $false }
  $r = Invoke-Schtasks @('/Delete', '/TN', 'snitchd-sample', '/F')
  if ($r.Code -ne 0) { Die ("could not remove the scheduled task: " + $r.Output) }
  return $true
}

function Install-BotTask {
  $esc = { param($s) [System.Security.SecurityElement]::Escape([string]$s) }
  $user = & $esc (Get-CurrentTaskUser)
  $trigger = @"
    <LogonTrigger>
      <Enabled>true</Enabled>
      <UserId>$user</UserId>
      <Delay>PT10S</Delay>
    </LogonTrigger>
"@
  $xml = New-TaskXml -Description 'snitchd Telegram control bot' -TriggerXml $trigger -Arguments 'bot'
  $r = Register-SnitchdTask -Name 'snitchd-bot' -Xml $xml
  if ($r.Code -ne 0) { Die ("could not create the bot task: " + $r.Output) }
  [void](Invoke-Schtasks @('/Run', '/TN', 'snitchd-bot'))
}

function Remove-BotTask {
  if (-not (Test-ScheduledTaskExists 'snitchd-bot')) { return $false }
  [void](Invoke-Schtasks @('/End', '/TN', 'snitchd-bot'))
  [void](Invoke-Schtasks @('/Delete', '/TN', 'snitchd-bot', '/F'))
  return $true
}
