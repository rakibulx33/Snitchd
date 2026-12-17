---
description: The complete feature list of SnitchD with a link to the guide for each feature.
---

# Key Features

Every feature below exists in the Linux version at release 2.2.0. Click through for how to use it.

::: tip On Windows
The Windows port on the main branch has the same alerts, dashboard, bot, logs and safety checks, with a few differences, such as no zombie states and no mouse in the dashboard. See [SnitchD on Windows](/windows/#what-is-different).
:::

## Monitoring

### Memory and swap monitoring
Tracks real *available* memory rather than "free" memory (which ignores reclaimable cache), swap usage, and the top memory consumers. See [Memory Monitoring](/user-guide/memory-monitoring).

### CPU monitoring
Measures CPU utilization over a short window between two readings, plus load averages, context-switch rate and the busiest processes. See [CPU Monitoring](/user-guide/cpu-monitoring).

### Disk monitoring
Alerts when a local disk is fuller than a limit you set. See [Monitoring Thresholds](/configuration/thresholds).

### Process explorer, tree, zombies and orphans
Lists every process safely (names with spaces or `)` are handled), counts states, draws process trees and finds zombies and orphans. See [Process Explorer](/user-guide/process-explorer), [Process Tree](/user-guide/process-tree), [Zombie Processes](/user-guide/zombie-processes) and [Orphan Processes](/user-guide/orphan-processes).

## Alerts and records

### Telegram and email notifications
Alerts go to your private Telegram chat, by email through `msmtp`, or both. See [Telegram Bot Setup](/notifications/telegram-bot-setup) and [Email Setup](/notifications/email-setup).

### Historical CSV records
Four CSV files in `~/.local/state/snitchd/` keep memory, CPU, process counts and events. See [History](/user-guide/history) and [Logging Configuration](/configuration/logging).

### Daily reports
A short summary of the day, sent once after the hour you choose. See [Daily Reports](/user-guide/daily-reports).

### Cool-down
The same alert is sent at most once per cool-down period (60 minutes by default). See [Cooldown Settings](/configuration/cooldown-settings).

## Acting on problems

### Terminal dashboard
Five screens plus Report and Help, with keyboard and mouse. Every setting can be changed in place. See [Dashboard Overview](/user-guide/dashboard-overview).

### Process control
`snitchd pause PID` stops a process from using the CPU while keeping its memory, `snitchd resume` continues it, and `snitchd kill PID` sends `SIGTERM` first and asks before `SIGKILL`. See [Process Control](/user-guide/process-control).

### Telegram buttons and commands
Leftover-process alerts offer **Pause / Kill / Keep**, zombie alerts offer **End parent / Ignore**, and the bot understands commands such as `/status` and `/top`. See [Telegram Access](/security/telegram-access) and [the bot command](/cli-reference/bot).

## Reliability

### Self-health monitoring
`snitchd health` fails when no sample was taken for three intervals. The dashboard shows a warning, and the Telegram bot warns you when samples stop. See [Sampling Commands](/cli-reference/sampling).

### Optional heartbeat
After each sample SnitchD can call an HTTPS address of an outside service, which then warns you if this machine or SnitchD goes silent. See [Heartbeat Configuration](/configuration/heartbeat).

## Quality

- **Tested against fake `/proc` trees**, so the test suite never touches your real system. See [Testing](/development/testing).
- **Safe by default**: private config file, token never on a command line, confirmation before signals. See [Security](/security/overview).
