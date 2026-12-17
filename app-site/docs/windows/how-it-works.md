---
description: "Which Windows interfaces SnitchD uses for processes, memory, CPU, disks, scheduling, pausing and alerts, and where it keeps its data."
---

# How It Works on Windows

<p class="page-lead">The Windows port follows the same cycle as the Linux version: a short sample every few minutes, rules that decide what is worth telling you, and a dashboard and bot that let you act. Only the sources change.</p>

Task Scheduler runs `snitchd sample` every few minutes. The sample reads the system, writes a line to each CSV file, checks the rules and sends any alert. Nothing stays running between samples except the optional Telegram bot.

## Where each reading comes from

| Part | Windows source |
| --- | --- |
| Processes | CIM `Win32_Process`: PID, parent, command line, threads, working set, and kernel and user CPU time. Whether a process is running is worked out from its CPU time between two snapshots. |
| Memory and swap | `Win32_OperatingSystem`, `Win32_PerfFormattedData_PerfOS_Memory` and `Win32_PageFileUsage`. The page file counts as swap. |
| CPU | Two `Get-Process` snapshots. Load averages are derived from CPU use and the number of cores. Context switches come from `Win32_PerfFormattedData_PerfOS_System`; temperature from `MSAcpi_ThermalZoneTemperature` when the firmware offers it, otherwise `n/a`. |
| Disks | Fixed drives, through .NET `DriveInfo`. |
| Scheduling | Task Scheduler tasks `snitchd-sample` (every `SAMPLE_INTERVAL_MIN` minutes) and `snitchd-bot` (at logon), created with `schtasks.exe` from XML. |
| Pause and resume | `NtSuspendProcess` and `NtResumeProcess` from `ntdll.dll`. The paused PIDs are kept in the state folder and checked before resuming. |
| Kill | `CloseMainWindow()` first, then the process is ended; a forced end is offered if it is still running. |
| Locking | An exclusive lock file for samples and actions, and a lock around config changes. |
| Telegram | `Invoke-RestMethod` to the Telegram Bot API. |
| Email | `msmtp`, with the message on standard input. |

## Data files

Everything is written under `%USERPROFILE%\.local\state\snitchd\` (`SNITCHD_STATE` moves it), with the same names and columns as on Linux:

| File | Contents |
| --- | --- |
| `memory.csv` | Time, RAM totals and available %, swap use, top RAM process |
| `cpu.csv` | Time, CPU %, load averages, context switches per second, top CPU process |
| `procs.csv` | Time, process totals and state counts |
| `events.csv` | Time, rule, severity, PID, command, detail, whether it was sent |
| `cooldown\<rule>` | When each rule last alerted |
| `actions\` | One-time tokens for Telegram buttons |
| `held` | Processes paused by SnitchD |
| `seen_leftover` | Candidates from the previous sample |
| `last_report` | Date of the last daily report |
| `cron.log` | Errors from scheduled samples |
| `stale_since` | Marker used by the bot's warning when samples stop |

A CSV file or `cron.log` that grows 10% past 100000 lines is trimmed back to its newest 100000. Add `SNITCHD_LOG_MAX_ROWS` to the config to change the limit.

## Tests

The Windows port has its own suite, which GitHub Actions runs on a Windows runner for every pull request and every push to `main`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\tests\run-tests.ps1
```

It covers config parsing and validation, locks and log trimming, the collectors, rules and cool-downs, Telegram buttons and callbacks, the daily report, and the dashboard's drawing and keys.
