# snitchd for Windows

A native Windows port of snitchd — the lightweight process and resource watchdog — written in PowerShell.
It keeps the same commands, config file, CSV logs, alerts, colours and terminal dashboard as the Linux version,
but runs out of the box on Windows 10/11 with nothing extra to install (Windows PowerShell 5.1 is enough;
PowerShell 7 also works).

The original Linux implementation stays unchanged in the repository root.

## Quick start

Run these in PowerShell:

```powershell
git clone https://github.com/rakibulx33/Snitchd.git
cd Snitchd\windows
powershell -ExecutionPolicy Bypass -File .\install.ps1
snitchd dashboard
```

If `snitchd` is not found after installing, add `%LOCALAPPDATA%\Microsoft\WindowsApps` (or the folder you chose
with `SNITCHD_BIN_DIR`) to your `PATH`, or start a new terminal.

## Requirements

- Windows 10 or Windows 11
- Windows PowerShell 5.1 (built in) or PowerShell 7+
- No Bash, `/proc`, cron, `ps`, `top`, `free` or Python needed
- Optional for email alerts: `msmtp` available in `PATH` and configured

## Installation

`install.ps1` does the following:

1. Copies `bin/`, `lib/`, `config/` and `scripts/` to `%LOCALAPPDATA%\Programs\snitchd`
   (override with `SNITCHD_PREFIX`).
2. Creates the `snitchd.cmd` command shim in `%LOCALAPPDATA%\Microsoft\WindowsApps`
   (override with `SNITCHD_BIN_DIR`).
3. Creates `%USERPROFILE%\.config\snitchd\snitchd.conf` from `config\snitchd.conf.example` without overwriting
   an existing config, and restricts its permissions to your account.
4. Registers the Task Scheduler task `snitchd-sample` to run `snitchd sample` every `SAMPLE_INTERVAL_MIN` minutes.

### Update and uninstall

To update, run `git pull` and run `install.ps1` again. Your config and logs are kept.

```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1          # removes the program, task and shim; keeps config and logs
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1 -Purge   # removes config and logs too
```

`snitchd install` and `snitchd uninstall` only add or remove the `snitchd-sample` task.

## Configuration

Settings live in `%USERPROFILE%\.config\snitchd\snitchd.conf` (`SNITCHD_CONFIG` overrides the path). The keys,
defaults and validation rules match the Linux version:

```ini
SAMPLE_INTERVAL_MIN=5          # how often Task Scheduler runs "snitchd sample" (1 to 59 minutes)
MEM_AVAIL_MIN_PCT=10           # alert when available RAM drops below this percent
SWAP_USED_MAX_PCT=50           # alert when swap (page file) used goes above this percent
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

Settings can also be changed from the command line or the dashboard's Settings screen:

```powershell
snitchd config get
'10' | snitchd config set MEM_AVAIL_MIN_PCT
```

`SNITCHD_STATE` overrides the state folder (default `%USERPROFILE%\.local\state\snitchd`).

### Setting up Telegram alerts

1. In Telegram, message `@BotFather` and run `/newbot` to get a bot token.
2. Open your new bot and send it any message (for example `hi`).
3. Run the helper script from the repository or the installed folder and follow the prompts:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\telegram-setup.ps1
```

Or put the token and chat id in the config file yourself and test with:

```powershell
snitchd test-alert
```

### Controlling snitchd from Telegram

After alerts work, turn on the bot task:

```powershell
snitchd bot install
```

This registers the `snitchd-bot` task to start when you log on. Send `/help` to your bot. It understands
`/status`, `/top`, `/zombies`, `/report`, `/settings`, `/set KEY VALUE`, `/sampling on|off`, and
`/kill PID` followed by `/confirm CODE`. Alert buttons work once and expire after one hour.

`snitchd bot uninstall` removes and stops the bot task. On Windows the bot runs while you are logged on; a
heartbeat URL still lets an outside service warn you if the PC or sampling stops.

## Commands

| Command | Description |
| --- | --- |
| `snitchd status` | One-screen summary of memory, swap, CPU, processes, disks and recent alerts |
| `snitchd dashboard` | The terminal dashboard (see below) |
| `snitchd sample` | Run one locked collection, CSV logging, rule check, daily report check and heartbeat |
| `snitchd top [--mem\|--cpu] [N]` | Show top `N` (default 5) processes by RAM or CPU |
| `snitchd zombies` | Explain that Unix zombie states are not exposed by Windows |
| `snitchd orphans` | List processes whose parent process no longer exists |
| `snitchd tree [PID]` | Show indented process tree (all processes or subtree of `PID`) |
| `snitchd kill PID` | Close the process window first, then terminate it (asks for confirmation and offers force kill if still running) |
| `snitchd pause PID` / `resume PID\|all` / `held` | Suspend a process, let it run again, list paused ones |
| `snitchd health` | Fails when sampling is off or the last sample is older than three intervals |
| `snitchd report [--dry-run]` | Build and send (or print with `--dry-run`) today's summary report |
| `snitchd test-alert` | Send a test notification to check Telegram/email configuration |
| `snitchd install` | Register the `snitchd-sample` Task Scheduler task |
| `snitchd uninstall` | Remove the `snitchd-sample` task and resume paused processes (keeps logs) |
| `snitchd config get` | Show the current settings (secrets are hidden) |
| `snitchd config set KEY` | Change one setting (the value is read from standard input) |
| `snitchd bot [install\|uninstall]` | Run Telegram control, or turn its logon task on or off |
| `snitchd --help` / `--version` | Show the command list / the version |

## Terminal dashboard

```powershell
snitchd dashboard
```

The dashboard is the same design as the Linux version: the logo, themes, header, alert banner, system/memory/CPU
cards, state-box process grid, tables, settings, history, actions, report, help and process-details screens,
with the same keys and colours.

- **F1 Live**, **F2 History**, **F3 Processes**, **F4 Settings**, **F5 Control**, **Report** (`6`), **Help** (`h`).
- `F1`-`F5` or `1`-`5`, arrows, Tab switch screens; Enter opens details/changes settings/runs actions;
  `k` kills, `z` pauses/resumes, `s` sorts, `f`/`/` filter and search, `v` toggles Processes grid/table,
  `p`/`F6` freezes, `F7` refreshes, `q`/Esc goes back or quits.
- The keyboard controls are fully implemented. Mouse clicks are not handled in the Windows port (the Linux
  version's mouse support is the only interaction difference).
- When output is redirected or input is not a terminal, `snitchd dashboard` prints a single plain snapshot
  (colour off) and exits.

Themes: `snitchd`, `dracula`, `nord`, `gruvbox`, `catppuccin`, `tokyonight` (config key `DASH_THEME` or the
`T` key in the dashboard). Set `NO_COLOR=1` or `SNITCHD_DASH_COLOR=0` for plain text.

## How it works on Windows

- **Processes**: read through WMI/CIM (`Win32_Process`) for PID, parent, command line, threads, working set and
  kernel/user CPU time; running state is inferred from CPU-time deltas between snapshots. `Get-Process` is used
  for the CPU sampling loop. Windows CIM execution states are mapped to running, sleeping or suspended/stopped;
  Windows does not expose Unix zombie states, so zombie alerts are unavailable on the native Windows port.
- **Memory and swap**: `Win32_OperatingSystem`, `Win32_PerfFormattedData_PerfOS_Memory` and
  `Win32_PageFileUsage` (page file acts as swap).
- **CPU**: two `Get-Process` snapshots using 100 ns CPU times; load averages are derived from CPU use and core
  count; context switches come from `Win32_PerfFormattedData_PerfOS_System`; temperature from
  `MSAcpi_ThermalZoneTemperature` when the firmware exposes it, otherwise `n/a`.
- **Disks**: fixed drives via `DriveInfo`.
- **Scheduling**: Task Scheduler tasks `snitchd-sample` and `snitchd-bot` (created with `schtasks.exe` from XML,
  so paths with spaces and quoting work).
- **Pause/resume**: `NtSuspendProcess` / `NtResumeProcess` from `ntdll.dll`; the list of paused PIDs is kept in
  the state folder and checked before resuming.
- **Kill**: asks first, tries `CloseMainWindow()`, then terminates the process; offers a force kill if still
  alive. Never kills PID 0/4 or System processes it checks as protected.
- **Locking**: exclusive lock file for samples/actions, and a lock around config edits.
- **Notifications**: `Invoke-RestMethod` to the Telegram Bot API and optional `msmtp` via standard input.

## State and CSV logs

All runtime data is written under `%USERPROFILE%\.local\state\snitchd\` (`SNITCHD_STATE` overrides):

- `memory.csv` — timestamp, RAM totals/available %, swap usage, top RAM process
- `cpu.csv` — timestamp, CPU %, load averages, context switches/sec, top CPU process
- `procs.csv` — timestamp, process totals and state counts
- `events.csv` — timestamp, fired rule, severity, PID, command, detail, notified (`0`/`1`)
- `cooldown/<rule>` — marker files tracking when each rule last alerted
- `actions/` — one-time Telegram button tokens
- `held` — processes paused by snitchd
- `seen_leftover`, `seen_zombies` — previous sample candidates
- `last_report` — `YYYY-MM-DD` date of the last sent daily report
- `cron.log` — errors from scheduled `snitchd sample` runs
- `stale_since` — watchdog staleness marker used by the Telegram bot warning

CSV files and `cron.log` are trimmed like the Linux version (10% past 100000 rows back to 100000;
`SNITCHD_LOG_MAX_ROWS` changes the limit).

## Testing

Run the Windows PowerShell test suite (it uses the cross-platform fallback paths when run on Linux as well):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\run-tests.ps1
```

The suite covers config parsing/validation, file locks and log trimming, collectors, rules and cool-downs,
leftover/buttons/Telegram callbacks, the daily report, dashboard drawing for every screen and key handling.

## Troubleshooting

| Problem | What to check |
| --- | --- |
| `snitchd` is not recognised | Add `%LOCALAPPDATA%\Microsoft\WindowsApps` (or `SNITCHD_BIN_DIR`) to `PATH`, then open a new terminal. |
| No new samples, or "sampling is off" | `snitchd health`, then open Task Scheduler and check `snitchd-sample`. Errors are in `%USERPROFILE%\.local\state\snitchd\cron.log`. Run `snitchd install` to recreate the task. |
| Task Scheduler cannot create a task | Make sure the task is not disabled by policy; run PowerShell normally (no admin needed for your own logon task), and check that `powershell.exe` is available. |
| No alerts arrive | `snitchd test-alert`. Check the token and chat id in the config, and that you sent your bot a message first. |
| The bot does not answer | `Get-ScheduledTask snitchd-bot` and check its Last Run Result / history. Run `snitchd bot` in a terminal to see errors. It only answers your own private chat. |
| `snitchd` refuses to start | The config file is not readable/writable by your account; fix permissions with `icacls` or recreate it with the installer. |
| "window too small" | The dashboard needs 60x16. Side-by-side cards need 112x24, the logo 30 rows (full size at 36). |
| Colours or symbols look wrong | Use Windows Terminal or a console with VT support; the dashboard enables ANSI mode automatically. Set `NO_COLOR=1` for plain text. |
| Email alerts fail | Install `msmtp` for Windows, configure `~/.msmtprc` or `%USERPROFILE%\.msmtprc`, set `EMAIL_ENABLED=1` and `EMAIL_TO`. |

## Security

- Nothing is killed or paused automatically. Every action is yours.
- The config file holds the Telegram token: restricted to your account, never in git, never passed as a
  command-line argument.
- The bot answers only the configured private chat. `/kill` needs a one-time confirm code, alert buttons work
  once and expire, and a process's start time is checked again before any action.
- Logs are private to your user account.
- `snitchd` runs as your user and never needs administrator rights.
