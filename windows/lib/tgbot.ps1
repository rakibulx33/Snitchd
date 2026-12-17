# snitchd Telegram control (Windows). Message text is only compared, never run as a command.

$script:BotSettings = @(
  'SAMPLE_INTERVAL_MIN', 'MEM_AVAIL_MIN_PCT', 'SWAP_USED_MAX_PCT', 'CPU_MAX_PCT', 'DISK_USED_MAX_PCT',
  'LEFTOVER_CPU_PCT', 'LEFTOVER_RSS_MB', 'PROC_RSS_MAX_MB', 'ALERT_COOLDOWN_MIN', 'DAILY_REPORT_HOUR'
)

function Get-BotHelp {
  return @"
/status  /top  /zombies  /report
/settings
/set KEY VALUE
/sampling on|off
/kill PID  then  /confirm CODE
"@
}

function New-BotAsk {
  param([string]$ProcId, [string]$Stage)
  $code = New-RandomCode
  $start = Get-ProcStartTime ([int]$ProcId)
  if (-not $start) { $start = '-' }
  $expiry = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() + $script:BotMaxAge
  Write-TextFile (Join-Path $script:StateDir 'bot_pending') ("{0} {1} {2} {3} {4}`n" -f $code, $ProcId, $start, $expiry, $Stage)
  return $code
}

function Invoke-BotKill {
  param([string]$ProcId)
  try { $comm = Get-KillCheck $ProcId } catch { return $_.Exception.Message }
  $code = New-BotAsk $ProcId 'TERM'
  return ("Send terminate request to {0} ({1})? Reply within {2}s: /confirm {3}" -f $ProcId, $comm, $script:BotMaxAge, $code)
}

function Invoke-BotConfirm {
  param([string]$Given)
  $file = Join-Path $script:StateDir 'bot_pending'
  if (-not (Test-Path -LiteralPath $file)) { return 'nothing to confirm' }
  $parts = ((Read-TextFile $file).Trim() -split '\s+')
  Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
  if ($parts.Count -lt 5) { return 'wrong or expired code. Nothing was done.' }
  $code = $parts[0]; $procId = $parts[1]; $start = $parts[2]; $expiry = [long]$parts[3]; $stage = $parts[4]
  $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
  if ($Given -ne $code -or $now -gt $expiry) { return 'wrong or expired code. Nothing was done.' }
  try { $comm = Get-KillCheck $procId } catch { return $_.Exception.Message }
  if ((Get-ProcStartTime ([int]$procId)) -ne $start) { return ("pid {0} changed (another process now). Nothing was done." -f $procId) }
  $force = ($stage -eq 'KILL')
  if (-not (Send-ProcTerminate ([int]$procId) $force)) { return ("could not send terminate request to {0}" -f $procId) }
  Invoke-HoldWake $procId
  for ($i = 0; $i -lt 10; $i++) {
    if (-not (Get-ProcAlive ([int]$procId))) { break }
    Start-Sleep -Milliseconds 500
  }
  if (-not (Get-ProcAlive ([int]$procId))) {
    if ($force) {
      Write-KillLog ([int]$procId) $comm 'force kill (Telegram)'
      return ("pid {0} ({1}) was killed" -f $procId, $comm)
    }
    Write-KillLog ([int]$procId) $comm 'terminated (Telegram)'
    return ("pid {0} ({1}) is gone" -f $procId, $comm)
  }
  if (-not $force) {
    Write-KillLog ([int]$procId) $comm 'terminate ignored (Telegram)'
    $newCode = New-BotAsk $procId 'KILL'
    return ("{0} ({1}) is still running. Force kill it? Reply: /confirm {2}" -f $procId, $comm, $newCode)
  }
  Write-KillLog ([int]$procId) $comm 'force kill sent but still alive (Telegram)'
  return ("pid {0} is still alive after force kill" -f $procId)
}

function Invoke-BotSettingSet {
  param([string]$Key, [string]$Value)
  if (($script:BotSettings -notcontains $Key) -or -not $Key) {
    return 'that setting cannot be changed from Telegram. See /settings'
  }
  if (-not (Test-ConfigCheck $Key $Value)) {
    return ("config: refused. Unknown setting or bad value for '{0}'" -f $Key)
  }
  if (-not (Set-Config $Key $Value)) { return ("config: refused. Unknown setting or bad value for '{0}'" -f $Key) }
  if ($Key -eq 'SAMPLE_INTERVAL_MIN' -and (Test-SamplingOn)) {
    try {
      Load-Config
      $out = @(& { Install-SamplingTask } 2>&1)
      return ("saved {0}`n{1}" -f $Key, ((@($out) -join "`n").Trim()))
    } catch {
      return ("saved {0}`n{1}" -f $Key, $_.Exception.Message)
    }
  }
  return ("saved {0}" -f $Key)
}

function Invoke-BotHandle {
  param([string]$Chat, [string]$ChatType, [long]$Sent, [string]$Text)
  if ($Chat -ne (Get-Cfg 'TELEGRAM_CHAT_ID') -or $ChatType -ne 'private') { return $null }
  $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
  if (($now - $Sent) -gt $script:BotMaxAge) { return $null }
  $words = $Text.Trim() -split '\s+'
  $cmd = if ($words.Count -gt 0) { $words[0] } else { '' }
  $a1 = if ($words.Count -gt 1) { $words[1] } else { '' }
  $a2 = if ($words.Count -gt 2) { $words[2] } else { '' }
  $cmd = $cmd -replace '@.*$', ''
  switch ($cmd) {
    '/help' { return (Get-BotHelp) }
    '/start' { return (Get-BotHelp) }
    '/status' { return ((@(& { try { Invoke-StatusCommand } catch { $_.Exception.Message } } 2>&1) -join "`n").Trim()) }
    '/top' {
      $out = @(& {
        try { Invoke-TopCommand @('--mem', '5') } catch { $_.Exception.Message }
        try { Invoke-TopCommand @('--cpu', '5') } catch { $_.Exception.Message }
      } 2>&1)
      return ((@($out) -join "`n").Trim())
    }
    '/zombies' { return ((@(& { try { Show-Zombies } catch { $_.Exception.Message } } 2>&1) -join "`n").Trim()) }
    '/report' { return ((@(& { try { Build-Report } catch { $_.Exception.Message } } 2>&1) -join "`n").Trim()) }
    '/settings' {
      $lines = @()
      foreach ($k in $script:BotSettings) { $lines += ("{0}={1}" -f $k, (Get-Cfg $k)) }
      return ($lines -join "`n")
    }
    '/set' { return (Invoke-BotSettingSet $a1 $a2) }
    '/sampling' {
      if ($a1 -eq 'on') {
        try { return ((@(& { Install-SamplingTask } 2>&1) -join "`n").Trim()) } catch { return $_.Exception.Message }
      } elseif ($a1 -eq 'off') {
        try { return ((@(& { Invoke-UninstallCommand } 2>&1) -join "`n").Trim()) } catch { return $_.Exception.Message }
      }
      return 'usage: /sampling on|off'
    }
    '/kill' { return (Invoke-BotKill $a1) }
    '/confirm' { return (Invoke-BotConfirm $a1) }
    default { return 'unknown command. Send /help' }
  }
}

function Send-TelegramCallbackAnswer {
  param([string]$QueryId)
  try {
    $token = Get-Cfg 'TELEGRAM_BOT_TOKEN'
    $uri = 'https://api.telegram.org/bot' + $token + '/answerCallbackQuery'
    Invoke-RestMethod -Uri $uri -Method Post -Body @{ callback_query_id = $QueryId } -TimeoutSec 10 -ErrorAction Stop | Out-Null
  } catch { }
}

function Invoke-BotPollOnce {
  $offsetPath = Join-Path $script:StateDir 'bot_offset'
  $offset = (Read-TextFile $offsetPath).Trim()
  if (-not $offset) { $offset = '0' }
  $token = Get-Cfg 'TELEGRAM_BOT_TOKEN'
  $uri = 'https://api.telegram.org/bot' + $token + '/getUpdates'
  try {
    $data = Invoke-RestMethod -Uri $uri -Method Post -Body @{ timeout = 30; offset = $offset } -TimeoutSec 40 -ErrorAction Stop
  } catch {
    return $false
  }
  if (-not $data.ok) {
    [Console]::Error.WriteLine(('snitchd bot: Telegram rejected the request (check TELEGRAM_BOT_TOKEN): ' + $data.description))
    return $false
  }
  foreach ($u in @($data.result)) {
    if (-not $u) { continue }
    $id = [string]$u.update_id
    Write-TextFile $offsetPath (([long]$u.update_id + 1).ToString() + "`n")
    $reply = $null
    $markup = ''
    if ($u.callback_query) {
      $q = $u.callback_query
      $m = $q.message
      if (-not $m) { continue }
      $chat = $m.chat
      $dataStr = [string]$q.data
      Send-TelegramCallbackAnswer ([string]$q.id)
      $raw = Invoke-BotCallback ([string]$chat.id) ([string]$chat.type) $dataStr
      if ($null -eq $raw) { continue }
      $sep = [char]30
      $idx = $raw.IndexOf($sep)
      if ($idx -ge 0) {
        $reply = $raw.Substring(0, $idx)
        $markup = $raw.Substring($idx + 1)
      } else { $reply = $raw }
    } elseif ($u.message) {
      $m = $u.message
      $chat = $m.chat
      $text = [string]$m.text
      $sent = [long]$m.date
      $reply = Invoke-BotHandle ([string]$chat.id) ([string]$chat.type) $sent $text
    }
    if ($reply) { [void](Send-Telegram $reply $markup) }
  }
  return $true
}

function Invoke-BotRun {
  Initialize-State
  $lockPath = Join-Path $script:StateDir 'bot.lock'
  $lock = Enter-FileLock $lockPath 0
  if (-not $lock) { Die 'the bot is already running' }
  try {
    while ($true) {
      $bad = Join-Path $script:StateDir 'bad_config'
      $ok = $true
      try {
        $saved = $script:Cfg
        Load-Config
      } catch {
        $ok = $false
        $script:Cfg = $saved
      }
      if ($ok) {
        if (Test-Path -LiteralPath $bad) { Remove-Item -LiteralPath $bad -Force -ErrorAction SilentlyContinue }
      } elseif (-not (Test-Path -LiteralPath $bad)) {
        Write-TextFile $bad ''
        [void](Send-Telegram 'snitchd: the config file is broken. The last good settings are still used.')
      }
      $warning = Get-HealthWatch
      if ($warning) { [void](Send-Telegram $warning) }
      if (Test-TelegramReady) {
        if (-not (Invoke-BotPollOnce)) { Start-Sleep -Seconds 5 }
      } else {
        Start-Sleep -Seconds 30
      }
    }
  } finally {
    Exit-FileLock $lock
  }
}

function Install-Bot {
  Initialize-State
  Install-BotTask
  Write-Output 'Telegram control is on. Send /help to your bot.'
  Write-Output 'It starts at sign-in through the snitchd-bot scheduled task.'
}

function Uninstall-Bot {
  [void](Remove-BotTask)
  Write-Output 'Telegram control is off'
}
