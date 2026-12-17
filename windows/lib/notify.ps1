# snitchd notifications: Telegram and email (Windows).

function Test-TelegramReady {
  return ((Get-Cfg 'TELEGRAM_ENABLED') -eq '1' -and (Get-Cfg 'TELEGRAM_BOT_TOKEN') -ne '' -and (Get-Cfg 'TELEGRAM_CHAT_ID') -ne '')
}

function Test-EmailReady {
  return ((Get-Cfg 'EMAIL_ENABLED') -eq '1' -and (Get-Cfg 'EMAIL_TO') -ne '')
}

function Send-Telegram {
  param([string]$Text, [string]$Markup = '')
  if (-not $Text) { return $false }
  if ($Text.Length -gt 4000) { $Text = $Text.Substring(0, 4000) }
  try {
    $token = Get-Cfg 'TELEGRAM_BOT_TOKEN'
    $uri = 'https://api.telegram.org/bot' + $token + '/sendMessage'
    $body = @{ chat_id = (Get-Cfg 'TELEGRAM_CHAT_ID'); text = $Text }
    if ($Markup) { $body['reply_markup'] = $Markup }
    $res = Invoke-RestMethod -Uri $uri -Method Post -Body $body -TimeoutSec 10 -ErrorAction Stop
    return ($null -ne $res -and $res.ok -eq $true)
  } catch {
    return $false
  }
}

function Send-Email {
  param([string]$Text)
  $msmtp = Get-Command msmtp -ErrorAction SilentlyContinue
  if (-not $msmtp) { return $false }
  $to = Get-Cfg 'EMAIL_TO'
  $lines = $Text -split "`r?`n"
  $subj = if ($lines.Count -gt 0) { $lines[0] } else { 'snitchd' }
  $subj = $subj -replace "`r", ''
  if ($subj.Length -gt 100) { $subj = $subj.Substring(0, 100) }
  $msg = "To: $to`nSubject: [snitchd] $subj`n`n$Text`n"
  try {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $msmtp.Source
    $psi.Arguments = '-- ' + $to
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $proc = [System.Diagnostics.Process]::Start($psi)
    $proc.StandardInput.Write($msg)
    $proc.StandardInput.Close()
    $proc.WaitForExit(10000) | Out-Null
    return ($proc.ExitCode -eq 0)
  } catch {
    return $false
  }
}

function Send-Notify {
  param([string]$Text, [string]$Markup = '')
  if (-not $Text) { return $false }
  if ($env:SNITCHD_DRY_RUN -eq '1' -or $script:DryRun) {
    [Console]::Out.WriteLine("[dry-run] " + $Text)
    return $true
  }
  $tried = 0
  $sent = 0
  if (Test-TelegramReady) {
    $tried++
    if (Send-Telegram $Text $Markup) { $sent++ }
  }
  if (Test-EmailReady) {
    $tried++
    if (Send-Email $Text) { $sent++ }
  }
  if ($tried -eq 0) {
    [Console]::Error.WriteLine('snitchd: no notification channel is set up (see TELEGRAM_* / EMAIL_* in the config file)')
    return $false
  }
  return ($sent -gt 0)
}
