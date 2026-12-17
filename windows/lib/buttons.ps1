# snitchd Telegram action buttons and one-time tokens (Windows).

function New-RandomToken {
  $bytes = New-Object byte[] 8
  $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
  $rng.GetBytes($bytes)
  $rng.Dispose()
  return (($bytes | ForEach-Object { $_.ToString('x2') }) -join '')
}

function New-RandomCode {
  $bytes = New-Object byte[] 4
  $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
  $rng.GetBytes($bytes)
  $rng.Dispose()
  $n = [BitConverter]::ToUInt32($bytes, 0) % 1000000
  return $n.ToString('000000')
}

function New-ActionToken {
  param([string]$ProcId, [string]$Action)
  Initialize-State
  $actionsDir = Join-Path $script:StateDir 'actions'
  if (-not (Test-Path -LiteralPath $actionsDir)) { New-Item -ItemType Directory -Force -Path $actionsDir | Out-Null }
  # drop expired action files
  try {
    $cut = (Get-Date).AddSeconds(-$script:ButtonMaxAge)
    Get-ChildItem -LiteralPath $actionsDir -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt $cut } | Remove-Item -Force -ErrorAction SilentlyContinue
  } catch { }
  $token = New-RandomToken
  $start = Get-ProcStartTime ([int]$ProcId)
  if (-not $start) { $start = '-' }
  $expiry = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() + $script:ButtonMaxAge
  Write-TextFile (Join-Path $actionsDir $token) ("{0} {1} {2} {3}`n" -f $ProcId, $start, $Action, $expiry)
  return $token
}

function New-Buttons {
  param([string]$ProcId, [string[]]$Specs)
  $keyboard = @()
  foreach ($spec in $Specs) {
    $parts = $spec -split ':', 3
    $label = $parts[0]
    $action = if ($parts.Count -gt 1) { $parts[1] } else { '' }
    $other = if ($parts.Count -gt 2 -and $parts[2]) { $parts[2] } else { $ProcId }
    $token = New-ActionToken -ProcId $other -Action $action
    $keyboard += [ordered]@{ text = $label; callback_data = $token }
  }
  $obj = @{ inline_keyboard = @(, $keyboard) }
  return (ConvertTo-Json $obj -Depth 5 -Compress)
}

function Test-BotRunning {
  if (-not (Test-IsWindowsPlatform)) { return $false }
  try {
    $task = Get-ScheduledTask -TaskName 'snitchd-bot' -ErrorAction Stop
    if ($task.State -eq 'Running') { return $true }
  } catch { }
  try {
    $out = & schtasks.exe /Query /TN 'snitchd-bot' /FO LIST /V 2>$null
    if ($LASTEXITCODE -eq 0 -and (($out -join "`n") -match '(?m)^Status:\s*Running')) { return $true }
  } catch { }
  return $false
}

function Test-ButtonsWork {
  return ((Test-TelegramReady) -and (Test-BotRunning))
}

function Test-Ignored {
  param([string]$ProcId, [string]$Start)
  $path = Join-Path $script:StateDir 'ignored'
  if (-not (Test-Path -LiteralPath $path)) { return $false }
  foreach ($line in ((Read-TextFile $path) -split "`r?`n")) {
    if ($line.Trim() -eq ("{0} {1}" -f $ProcId, $Start)) { return $true }
  }
  return $false
}

function Add-Ignored {
  param([string]$ProcId, [string]$Start)
  Initialize-State
  Append-TextFile (Join-Path $script:StateDir 'ignored') ("{0} {1}`n" -f $ProcId, $Start)
}

function New-BotReply {
  param([string]$Text, [string]$Markup = '')
  if ($Markup) { return ($Text + [char]30 + $Markup) }
  return $Text
}

function Invoke-BotCallback {
  param([string]$Chat, [string]$ChatType, [string]$Token)
  if ($Chat -ne (Get-Cfg 'TELEGRAM_CHAT_ID') -or $ChatType -ne 'private') { return $null }
  $file = Join-Path (Join-Path $script:StateDir 'actions') $Token
  if ($Token -notmatch '^[0-9a-f]{16}$' -or -not (Test-Path -LiteralPath $file)) {
    return (New-BotReply 'That button has expired or was already used.')
  }
  $parts = ((Read-TextFile $file).Trim() -split '\s+')
  Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
  if ($parts.Count -lt 4) { return (New-BotReply 'That button has expired.') }
  $procId = $parts[0]; $start = $parts[1]; $action = $parts[2]; $expiry = [long]$parts[3]
  $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
  if ($now -gt $expiry) { return (New-BotReply 'That button has expired.') }
  if ($action -eq 'no') { return (New-BotReply 'Nothing was done.') }
  if ($action -eq 'ping') { return (New-BotReply 'Buttons work.') }
  if ((Get-ProcStartTime ([int]$procId)) -ne $start) { return (New-BotReply ("pid {0} is gone or changed. Nothing was done." -f $procId)) }

  switch ($action) {
    'pause' {
      $ok = $false
      $out = & {
        try {
          $r = Invoke-PauseProcess $procId
          $script:__botOk = $true
          $r
        } catch {
          $script:__botOk = $false
          $_.Exception.Message
        }
      }
      $ok = $script:__botOk
      $text = (@($out) -join "`n").Trim()
      if ($ok) { return (New-BotReply $text (New-Buttons $procId @('Resume:resume'))) }
      return (New-BotReply $text)
    }
    'resume' {
      $out = & { try { Invoke-ResumeProcess $procId } catch { $_.Exception.Message } }
      return (New-BotReply ((@($out) -join "`n").Trim()))
    }
    'keep' {
      Add-Ignored $procId $start
      return (New-BotReply ("Kept. No more alerts for pid {0}." -f $procId))
    }
    'kill' {
      try { $comm = Get-KillCheck $procId } catch { return (New-BotReply $_.Exception.Message) }
      return (New-BotReply ("Really kill {0} ({1})?" -f $procId, $comm) (New-Buttons $procId @('Yes:term', 'No:no')))
    }
    { $_ -in 'term', 'force' } {
      try { $comm = Get-KillCheck $procId } catch { return (New-BotReply $_.Exception.Message) }
      $force = ($action -eq 'force')
      $label = if ($force) { 'force kill' } else { 'terminate' }
      if (-not (Send-ProcTerminate ([int]$procId) $force)) { return (New-BotReply ("could not send {0} to {1}" -f $label, $procId)) }
      Invoke-HoldWake $procId
      Write-KillLog ([int]$procId) $comm ($label + ' (Telegram button)')
      for ($i = 0; $i -lt 10; $i++) {
        if (-not (Get-ProcAlive ([int]$procId))) { break }
        Start-Sleep -Milliseconds 500
      }
      if (-not (Get-ProcAlive ([int]$procId))) { return (New-BotReply ("pid {0} ({1}) is gone" -f $procId, $comm)) }
      if (-not $force) {
        return (New-BotReply ("pid {0} ({1}) is still running." -f $procId, $comm) (New-Buttons $procId @('Force kill:force', 'No:no')))
      }
      return (New-BotReply ("pid {0} is still alive after force kill" -f $procId))
    }
    default { return (New-BotReply 'Unknown action.') }
  }
}
