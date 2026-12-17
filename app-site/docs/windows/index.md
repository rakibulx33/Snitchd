---
description: "SnitchD on Windows: a native PowerShell port for Windows 10 and 11 with the same commands, config, alerts and terminal dashboard as the Linux version."
---

# SnitchD on Windows

<p class="page-lead">SnitchD has a native Windows version, written in PowerShell. It keeps the Linux version's commands, config file, CSV history, alerts, colour themes and terminal dashboard, and runs on Windows 10 and 11 with nothing extra to install.</p>

::: info New on the main branch
The Windows port lives in the [`windows/`](https://github.com/rakibulx33/Snitchd/tree/main/windows) folder of the repository. It arrived after the 2.2.0 release, so clone the `main` branch to get it; the `v2.2.0` tag has the Linux version only.
:::

## The quick path

Run these in PowerShell:

```powershell
git clone https://github.com/rakibulx33/Snitchd.git
cd Snitchd\windows
powershell -ExecutionPolicy Bypass -File .\install.ps1
snitchd dashboard
```

The installer works inside your user profile and never needs administrator rights. [Installation on Windows](/windows/installation) explains every step.

## What is the same

- The commands: `status`, `dashboard`, `sample`, `top`, `orphans`, `tree`, `kill`, `pause`, `resume`, `held`, `health`, `report`, `test-alert`, `config`, `bot` and the rest. See [Commands and dashboard](/windows/commands).
- The config file format, its 17 keys, their defaults and their limits. See [Configuration and alerts](/windows/configuration).
- The alert rules and cool-downs: low memory, swap (the page file), high CPU for two samples in a row, a full disk, a RAM hog and a program left behind by a closed terminal.
- Telegram alerts with buttons, Telegram control (`/status`, `/kill` with a confirm code and so on), email through `msmtp`, the daily report and the heartbeat URL.
- The same CSV history files and the same trimming of old rows.
- The dashboard screens, keys and the six colour themes.
- Nothing is paused or killed on its own. Every action is yours.

## What is different

| | Linux | Windows |
| --- | --- | --- |
| Written in | Bash | PowerShell (Windows PowerShell 5.1 or PowerShell 7+) |
| Reads the system from | `/proc` | CIM/WMI (`Win32_Process`, `Win32_OperatingSystem`, performance counters) and `Get-Process` |
| Runs the sample | cron or a systemd user timer | Task Scheduler task `snitchd-sample` |
| Telegram bot runs as | a systemd user service | Task Scheduler task `snitchd-bot`, started when you log on |
| Pause and resume | `SIGSTOP` and `SIGCONT` | `NtSuspendProcess` and `NtResumeProcess` |
| Kill | `SIGTERM`, then `SIGKILL` only if you agree | asks the window to close, then ends the process; offers a forced end if it is still running |
| Zombie processes | detected and alerted | not available: Windows has no Unix zombie state |
| Orphans | parent is PID 1 or `systemd` | the parent process no longer exists |
| Dashboard | keyboard and mouse | keyboard only |
| Protected from kill and pause | PID 1 | core Windows processes such as `System`, `csrss`, `lsass`, `svchost` and `WmiPrvSE` |
| Config file | `~/.config/snitchd/snitchd.conf`, mode `600`; SnitchD refuses to start if others can read it | `%USERPROFILE%\.config\snitchd\snitchd.conf`, limited to your account with `icacls` when it is created and on every change |
| History | `~/.local/state/snitchd/` | `%USERPROFILE%\.local\state\snitchd\` |
| Needs | Bash 5, `gawk`, `flock`, `curl`, `cron`; `python3` for Telegram control | nothing beyond Windows; `msmtp` only for email |

The rest of this site describes the Linux version. Its pages on [alert types](/notifications/alert-types), [cool-downs](/notifications/cooldowns), [thresholds](/configuration/thresholds) and the [dashboard screens](/user-guide/dashboard-overview) apply to Windows too, apart from the differences above.

## Pages in this section

| Page | Read it when you want to... |
| --- | --- |
| [Installation on Windows](/windows/installation) | Install, check, update or remove SnitchD on Windows. |
| [Configuration and alerts](/windows/configuration) | Change settings and set up Telegram, email and the heartbeat. |
| [Commands and dashboard](/windows/commands) | Look up a command or a dashboard key. |
| [How it works on Windows](/windows/how-it-works) | See which Windows interfaces each part uses, and where data is kept. |
| [Troubleshooting on Windows](/windows/troubleshooting) | Fix a problem you are seeing right now. |

The full guide is also in the repository as [windows/README.md](https://github.com/rakibulx33/Snitchd/blob/main/windows/README.md).
