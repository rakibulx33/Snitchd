---
description: Every SnitchD command in one table, with global behavior, exit codes and links to detailed pages.
---

# CLI Reference

The `snitchd` command has **17 commands**. This section documents each one with syntax, arguments, examples, behavior and related commands.

```text
usage: snitchd <command>
  status | dashboard | sample | top [--mem|--cpu] [N] | zombies | orphans
  tree [PID] | kill PID | pause PID | resume PID|all | held
  report [--dry-run] | test-alert | install | uninstall | health
  config get | config set KEY (value on standard input) | bot [install|uninstall]
  --help | --version
```

That is the program's own `--help` output.

## All commands

| Command | What it does | Page |
| --- | --- | --- |
| `snitchd status` | One-screen summary of memory, swap, CPU, processes, disks and recent alerts. | [Monitoring](/cli-reference/monitoring#status) |
| `snitchd top [--mem\|--cpu] [N]` | Top `N` processes by RAM or CPU. | [Monitoring](/cli-reference/monitoring#top) |
| `snitchd zombies` | List zombie processes. | [Monitoring](/cli-reference/monitoring#zombies) |
| `snitchd orphans` | List likely orphan processes. | [Monitoring](/cli-reference/monitoring#orphans) |
| `snitchd tree [PID]` | Print the process tree. | [Monitoring](/cli-reference/monitoring#tree) |
| `snitchd dashboard` | Open the terminal dashboard. | [dashboard](/cli-reference/dashboard) |
| `snitchd kill PID` | Safe termination with confirmation. | [Process control](/cli-reference/process-control#kill) |
| `snitchd pause PID` | Pause a process (`SIGSTOP`). | [Process control](/cli-reference/process-control#pause) |
| `snitchd resume PID\|all` | Resume paused processes. | [Process control](/cli-reference/process-control#resume) |
| `snitchd held` | List processes SnitchD paused. | [Process control](/cli-reference/process-control#held) |
| `snitchd sample` | Take one sample, log it, check rules. | [Sampling](/cli-reference/sampling#sample) |
| `snitchd install` | Add the cron job (or update the timer). | [Sampling](/cli-reference/sampling#install) |
| `snitchd uninstall` | Remove the cron job or disable the timer. | [Sampling](/cli-reference/sampling#uninstall) |
| `snitchd health` | Is sampling still running? | [Sampling](/cli-reference/sampling#health) |
| `snitchd report [--dry-run]` | Build and send (or print) today's report. | [Reports](/cli-reference/reports#report) |
| `snitchd test-alert` | Send a test notification. | [Reports](/cli-reference/reports#test-alert) |
| `snitchd config get` / `config set KEY` | Show or change settings. | [config](/cli-reference/config) |
| `snitchd bot [install\|uninstall]` | Run or manage Telegram control. | [bot](/cli-reference/bot) |
| `snitchd --help`, `--version` | Show the command list or version. | below |

## Help and version

| Form | Output |
| --- | --- |
| `snitchd`, `snitchd --help`, `-h`, `help` | The usage text above, exit status `0`. |
| `snitchd --version`, `-V`, `version` | `snitchd 2.1.0` |
| `snitchd <unknown>` | The usage text on standard error, exit status `1`. |

## Behavior shared by every command

- **The config is loaded first.** Every command except help and version reads `~/.config/snitchd/snitchd.conf`. If it is readable by others or contains a bad value, the command stops with a message. See [Configuration File](/configuration/config-file).
- **Errors** are printed as `snitchd: <message>` on standard error, with exit status `1`.
- **No root needed.** Commands that signal processes can only affect processes you own.
- **Process names are cleaned.** Control characters are replaced with spaces in every output.
- **The kernel is read through `/proc`** (or `SNITCHD_PROC` in tests), never through `ps`, `top` or `free`.

## Environment variables

See [Logging Configuration](/configuration/logging#advanced-environment-variables).

## Commands that change things

Most commands only read. These change something, and the first three ask for confirmation:

| Command | Changes |
| --- | --- |
| `kill` | Sends signals. Asks first. |
| `pause` | Sends `SIGSTOP`. |
| `resume` | Sends `SIGCONT`. |
| `install`, `uninstall` | Your crontab (or the systemd timer). `uninstall` also resumes paused processes. |
| `config set` | The config file. |
| `bot install`, `bot uninstall` | A systemd user service. |
| `sample` | Appends to the CSV files, may send alerts. |
| `report`, `test-alert` | Send messages. |
