---
description: One sampling cycle explained step by step, plus how the dashboard and the Telegram bot fit in.
---

# How SnitchD Works

SnitchD has three parts that share one state folder: the **sampler**, the **terminal dashboard** and the optional **Telegram bot**.

<Diagram name="snitchd-overview" :width="839" :height="686" alt="Architecture diagram: cron runs the sampler, which uses collectors, rules and notify; the dashboard and Telegram bot act on processes." caption="Overview: scheduler, collectors, rules, notifications, dashboard and bot" />

## The sampler

Every few minutes cron (or a systemd timer) runs `snitchd sample`. One run is called a **sample** and does this, in order:

1. **Lock.** A `flock` lock on `~/.local/state/snitchd/lock` makes sure two samples never overlap. If the previous run is still going, the new one exits quietly.
2. **Collect.** The collectors read `/proc`. The three that need a time window (CPU usage, context switches, per-process CPU) run at the same time in the background, so a sample takes about two seconds, not six.
3. **Log.** One row is appended to each of `memory.csv`, `cpu.csv` and `procs.csv`.
4. **Check the rules.** Low memory, swap pressure, high CPU, a large process, a full disk, zombies and leftover processes are compared with your limits. A broken rule always writes a row to `events.csv`; a message is sent only if the rule is not in its cool-down.
5. **Daily report.** After `DAILY_REPORT_HOUR` the report is sent once per day.
6. **Heartbeat.** If `HEARTBEAT_URL` is set, it is called.
7. **Trim.** CSV files and `cron.log` over 100,000 lines are cut back to their newest 100,000.

<ShotFigure name="live" alt="The Live screen showing the data the sampler collects." caption="The dashboard reads the same data live" />

### Which rules need two samples?

| Rule | Fires |
| --- | --- |
| `low_memory`, `swap_pressure`, `ram_hog`, `disk_full` | At once. |
| `cpu_high` | Only when CPU is above the limit in **this and the previous** sample. |
| `zombie` | Only when the same zombie PID is seen in **two samples in a row**. |
| `leftover` | Only when the same leftover process is seen in **two samples in a row**. |

A single CPU spike or a briefly lingering zombie is normal, so these rules wait.

## One sampling cycle, drawn

<Diagram name="sampling-cycle" alt="Diagram of one sampling cycle: lock, collect, log, check rules, report, trim." caption="One sampling cycle" />

## The dashboard

`snitchd dashboard` reads `/proc` and the state folder live (refreshing every 2 seconds) and lets you pause or kill a process after you confirm. It can also change settings, switch sampling on or off and send a test alert. See [Dashboard Overview](/user-guide/dashboard-overview).

## The Telegram bot

`snitchd bot install` turns on a small background service that answers your private Telegram chat and handles the buttons in alerts. It is optional; alerts work without it, just without buttons. See [Telegram Bot Setup](/notifications/telegram-bot-setup).

## Where the state lives

Everything is under `~/.local/state/snitchd/` (mode 700). See [Logging Configuration](/configuration/logging) for the file list, and [Architecture](/development/architecture) for the code-level view.
