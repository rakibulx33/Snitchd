---
description: Four quick checks that prove the command, config, schedule and first sample are working.
---

# Verify the Installation

**Objective:** confirm that SnitchD is installed and sampling.

## 1. The command is found

```bash
snitchd --version
```

Expected output (for this release):

```text
snitchd 2.1.0
```

`snitchd: command not found` means `~/.local/bin` is not on your `PATH`; see [Command Not Found](/troubleshooting/permissions).

## 2. The config is private and readable

```bash
ls -l ~/.config/snitchd/snitchd.conf
snitchd config get
```

The first line of `ls` output should begin with `-rw-------` (mode `600`). `snitchd config get` lists all 16 settings. The bot token and heartbeat URL are shown only as `set` or `not set`. See [Configuration File](/configuration/config-file).

## 3. The schedule exists

```bash
crontab -l | grep snitchd-sample
```

You should see one line like this (paths are yours):

```text
*/5 * * * * "/home/you/.local/share/snitchd/bin/snitchd" sample >> "/home/you/.local/state/snitchd/cron.log" 2>&1 # snitchd-sample
```

## 4. A sample has been taken

Samples run every 5 minutes by default, so wait up to that long, or force one now:

```bash
snitchd sample
snitchd health
```

`snitchd sample` prints nothing when it works. Then `snitchd health` should print:

```text
ok: last sample 3 seconds ago
```

(The number of seconds varies.) The files `memory.csv`, `cpu.csv`, `procs.csv` should now exist:

```bash
ls ~/.local/state/snitchd/
```

## Quick summary check

```bash
snitchd status
```

prints memory, swap, CPU, process counts, disks, top processes and the last three events in one screen. See [Monitoring Commands](/cli-reference/monitoring).

## If a check fails

| Check | Failure | Go to |
| --- | --- | --- |
| 1 | command not found | [Command Not Found](/troubleshooting/permissions) |
| 2 | `refuses to start` / permissions | [Command Not Found and Permissions](/troubleshooting/permissions) |
| 3 | no cron line | [Scheduling Failures](/troubleshooting/scheduling) |
| 4 | `stale: ...` | [Scheduling Failures](/troubleshooting/scheduling) |

Next: [First Run](/installation/first-run).
