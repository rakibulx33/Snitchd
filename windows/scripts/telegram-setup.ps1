# Connect snitchd to your Telegram bot. Run in your own terminal:
#   powershell -ExecutionPolicy Bypass -File .\scripts\telegram-setup.ps1
# The token is typed hidden, saved only in the snitchd config file, never in git.
Set-StrictMode -Off
$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $PSScriptRoot
$Entry = Join-Path $Root 'bin\snitchd.ps1'
$script:EntryScript = $Entry
$script:ExitCode = 0

function Fail { param([string]$Message) throw ("telegram setup: " + $Message) }

if (-not (Test-Path -LiteralPath $Entry)) { Fail ("cannot find " + $Entry) }

. (Join-Path $Root 'lib\common.ps1')

Write-Host 'Before you start:'
Write-Host '  1. In Telegram open @BotFather, send /newbot, and copy the token.'
Write-Host '  2. Open your new bot and send it any message (for example: hi).'
Write-Host

$secure = Read-Host -Prompt 'Paste the bot token (it stays hidden), then press Enter' -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try { $token = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
$token = ([string]$token).Trim()
if ($token -notmatch '^[0-9]+:[A-Za-z0-9_-]+$') { Fail 'that does not look like a bot token' }

$botWasRunning = $false
if (Test-IsWindowsPlatform) {
  try {
    $t = Get-ScheduledTask -TaskName 'snitchd-bot' -ErrorAction Stop
    if ($t -and [string]$t.State -eq 'Running') { $botWasRunning = $true }
  } catch { }
}

try {
  if ($botWasRunning) {
    & schtasks.exe /End /TN 'snitchd-bot' 2>$null | Out-Null
    Start-Sleep -Milliseconds 300
  }

  try {
    $reply = Invoke-RestMethod -Uri ('https://api.telegram.org/bot' + $token + '/getUpdates') -Method Get -TimeoutSec 15 -ErrorAction Stop
  } catch {
    $text = [string]$_.Exception.Message
    if ($text -match '401|Unauthorized') { Fail 'Telegram did not accept the token. Copy it again from @BotFather.' }
    Fail 'cannot reach Telegram. Check your internet.'
  }
  if (-not $reply.ok) { Fail 'Telegram did not accept the token. Copy it again from @BotFather.' }

  $chatId = ''
  $chatName = ''
  foreach ($u in @($reply.result)) {
    $c = $null
    if ($u.message -and $u.message.chat) { $c = $u.message.chat }
    if ($c -and [string]$c.type -eq 'private') {
      $chatId = [string]$c.id
      if ($c.first_name) { $chatName = [string]$c.first_name }
      elseif ($c.username) { $chatName = [string]$c.username }
      else { $chatName = 'your chat' }
    }
  }
  if (-not $chatId) { Fail 'no message found. Send any message to your bot, then run this again.' }

  $answer = Read-Host -Prompt ("Send alerts to the chat with '{0}'? [y/N]" -f $chatName)
  if ($answer -notmatch '^(y|yes)$') { Fail 'cancelled, nothing was saved' }

  $confDir = Split-Path -Parent $script:ConfigFile
  if ($confDir -and -not (Test-Path -LiteralPath $confDir)) {
    New-Item -ItemType Directory -Force -Path $confDir | Out-Null
  }
  if (-not (Test-Path -LiteralPath $script:ConfigFile)) {
    $example = Join-Path $Root 'config\snitchd.conf.example'
    if (-not (Test-Path -LiteralPath $example)) { Fail ("cannot find " + $example) }
    Copy-Item -LiteralPath $example -Destination $script:ConfigFile -Force
  }
  if (-not (Set-Config 'TELEGRAM_ENABLED' '1')) { Fail ('cannot write ' + $script:ConfigFile) }
  if (-not (Set-Config 'TELEGRAM_BOT_TOKEN' $token)) { Fail ('cannot write ' + $script:ConfigFile) }
  if (-not (Set-Config 'TELEGRAM_CHAT_ID' $chatId)) { Fail ('cannot write ' + $script:ConfigFile) }
  Write-Host ('saved: ' + $script:ConfigFile)

  & $Entry test-alert
  if ($LASTEXITCODE -ne 0) { Fail 'the settings were saved, but the test alert failed' }
  Write-Host 'Now check Telegram for the TEST ALERT message.'
} catch {
  $msg = $_.Exception.Message
  if ($msg -notmatch '^telegram setup: ') { $msg = 'telegram setup: ' + $msg }
  [Console]::Error.WriteLine($msg)
  $script:ExitCode = 1
} finally {
  if ($botWasRunning) {
    & schtasks.exe /Run /TN 'snitchd-bot' 2>$null | Out-Null
  }
}
exit ([int]$script:ExitCode)
