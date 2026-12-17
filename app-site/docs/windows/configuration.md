---
description: "Configure SnitchD on Windows: the config file, alert limits, Telegram alerts and control, email through msmtp and the heartbeat URL."
---

# Configuration and Alerts on Windows

<p class="page-lead">The Windows version reads the same config file format as the Linux version, with the same keys, defaults and limits.</p>

## The config file

Settings live in `%USERPROFILE%\.config\snitchd\snitchd.conf`. Set `SNITCHD_CONFIG` to use another file. The file holds your Telegram token, so the installer, and every change made through SnitchD, limits it to your own account with `icacls`.

```ini
SAMPLE_INTERVAL_MIN=5          # how often Task Scheduler runs "snitchd sample" (1 to 59 minutes)
MEM_AVAIL_MIN_PCT=10           # alert when available RAM drops below this percent
SWAP_USED_MAX_PCT=50           # alert when swap (the page file) used goes above this percent
CPU_MAX_PCT=90                 # must be exceeded in 2 samples in a row
PROC_RSS_MAX_MB=2048           # one process using more than this is a hog
DISK_USED_MAX_PCT=90           # alert when a local disk is fuller than this percent
LEFTOVER_CPU_PCT=5             # a program left by a closed terminal is reported above this CPU percent
LEFTOVER_RSS_MB=200            # ...or above this much memory (MiB)
ALERT_COOLDOWN_MIN=60          # the same alert at most once per hour
DAILY_REPORT_HOUR=21           # send the daily summary after 9 PM (0 to 23)
TELEGRAM_ENABLED=1
TELEGRAM_BOT_TOKEN=""
TELEGRAM_CHAT_ID=""
EMAIL_ENABLED=0
EMAIL_TO=""
HEARTBEAT_URL=""
DASH_THEME=snitchd
```

Each key is explained on [Monitoring Thresholds](/configuration/thresholds), [Notification Settings](/configuration/notification-settings) and [Cooldown Settings](/configuration/cooldown-settings). A change outside a key's allowed range is refused, and SnitchD stops with `config: invalid value for KEY` if the file already holds one.

## Change a setting

Use the dashboard's **Settings** screen (`F4`), or the command line. The value is read from standard input:

```powershell
snitchd config get
'10' | snitchd config set MEM_AVAIL_MIN_PCT
```

`snitchd config get` shows the Telegram token and the heartbeat URL only as `set` or `not set`.

## Telegram alerts

1. In Telegram, message `@BotFather` and run `/newbot` to get a bot token.
2. Open your new bot and send it any message, for example `hi`.
3. Run the helper and follow the prompts. From the `windows` folder of the clone:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\telegram-setup.ps1
```

Or put the token and chat id in the config file yourself. Then check:

```powershell
snitchd test-alert
```

Messages are sent with PowerShell's own `Invoke-RestMethod`, so the token never appears on a command line.

## Telegram control

After alerts work, start the bot:

```powershell
snitchd bot install
```

This adds the Task Scheduler task `snitchd-bot`, which starts when you log on. Send `/help` to your bot. It answers only your own private chat and understands `/status`, `/top`, `/zombies`, `/report`, `/settings`, `/set KEY VALUE`, `/sampling on|off`, and `/kill PID` followed by `/confirm CODE`. Alert buttons work once and expire after one hour.

`snitchd bot uninstall` stops and removes the task. The bot runs only while you are logged on, so add a heartbeat URL if you want an outside service to warn you when the PC or sampling stops.

## Email alerts

Install `msmtp` for Windows, configure it in `%USERPROFILE%\.msmtprc`, then set `EMAIL_ENABLED=1` and `EMAIL_TO`. SnitchD hands the message to `msmtp` on standard input. See [Email Setup](/notifications/email-setup) for the `msmtp` settings.

## Heartbeat

Set `HEARTBEAT_URL` to an `https` address from an outside monitoring service. Every sample pings it, so the service can warn you when the pings stop. See [Heartbeat Configuration](/configuration/heartbeat).

## Folders you can move

| Variable | Default | What it moves |
| --- | --- | --- |
| `SNITCHD_CONFIG` | `%USERPROFILE%\.config\snitchd\snitchd.conf` | The config file |
| `SNITCHD_STATE` | `%USERPROFILE%\.local\state\snitchd` | History and runtime data |
| `SNITCHD_PREFIX` | `%LOCALAPPDATA%\Programs\snitchd` | The installed program (installer only) |
| `SNITCHD_BIN_DIR` | `%LOCALAPPDATA%\Microsoft\WindowsApps` | The `snitchd.cmd` command (installer only) |
