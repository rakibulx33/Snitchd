---
description: "The code-level architecture: modules, data flow, function interfaces, CSV schemas and design rules."
---

# Architecture

The user-level view is on [How SnitchD Works](/getting-started/how-it-works). This page is for people reading or changing the code. The authoritative source is `docs/ARCHITECTURE.md` in the repository.

<Diagram name="snitchd-overview" :width="839" :height="686" alt="Architecture diagram of SnitchD: scheduler, collectors, rules, notifications, dashboard and Telegram bot." caption="Overview" />

## Flow

```text
/proc -> collectors (mem.sh, proc.sh, cpu.sh) -> bin/snitchd -> CSV history, alerts, daily report
                                              \-> terminal dashboard (dash.sh, dash_view.sh), Telegram bot
```

The dashboard and bot also read and write the state folder. Disk space comes from `df`, and the optional heartbeat URL is called after each sample.

## One sampling cycle

`cmd_sample` in `bin/snitchd`:

1. `flock -n` on `$STATE_DIR/lock`; exit quietly if held.
2. `collect_sample`: run the collectors, the three timed ones (`cpu_usage`, `cpu_ctxt`, `cpu_top`) in parallel in the background.
3. Append rows to `memory.csv`, `cpu.csv`, `procs.csv`.
4. `rules_check`: compare with settings, write `events.csv`, notify unless in cool-down.
5. `maybe_daily_report`.
6. `heartbeat_ping`.
7. `log_trim` each CSV and `cron.log`.

<Diagram name="sampling-cycle" alt="Diagram of one sampling cycle." caption="One sampling cycle" />

## Interfaces

Functions print to standard output. Summaries are `key=value` lines; lists are tab-separated rows. Sizes are in kB.

| Function | Prints |
| --- | --- |
| `mem_summary` | `total_kb used_kb avail_kb avail_pct swap_total_kb swap_used_kb swap_used_pct` |
| `mem_top N` | `pid rss_kb comm`, largest first |
| `proc_list` | `pid ppid state uid tty_nr comm` |
| `proc_state_counts` | `total R S D T Z I` |
| `proc_zombies` | `pid ppid comm parent_comm` |
| `proc_orphans` | `pid ppid comm` |
| `proc_tree [PID]` | Indented tree |
| `proc_info PID` | `pid ppid state comm uid rss_kb nice threads` |
| `cpu_usage SECONDS` | `cpu_pct ncpu` |
| `cpu_load` | `load1 load5 load15 running total_threads` |
| `cpu_ctxt SECONDS` | `ctxt_per_sec` |
| `cpu_top N SECONDS` | `pid cpu_pct comm`, busiest first |
| `notify "text"` | Sends to every enabled channel; prints instead when `SNITCHD_DRY_RUN=1` |
| `log_row FILE "row"` | Appends a CSV row, writing the header first in a new file |

`proc_scan` is the single reader behind the process functions: one `awk` reads every process's `stat` and `status` and prints `pid ppid state uid tty_nr nice threads rss_kb ticks start comm`.

## CSV schemas

| File | Columns |
| --- | --- |
| `memory.csv` | `timestamp,total_kb,used_kb,avail_kb,avail_pct,swap_used_kb,swap_used_pct,top_pid,top_comm,top_rss_kb` |
| `cpu.csv` | `timestamp,cpu_pct,load1,load5,load15,ctxt_per_sec,top_pid,top_comm,top_cpu_pct` |
| `procs.csv` | `timestamp,total,running,sleeping,disk_wait,stopped,zombie` |
| `events.csv` | `timestamp,rule,severity,pid,comm,detail,notified` |

## Design rules

These come from the repository's contributor rules (`AGENTS.md`):

- Bash with `set -uo pipefail`, **not** `-e`: processes vanish while being read, so failures must not abort.
- Python only in short `python3 -I` JSON snippets (the bot and Telegram setup), standard library only.
- Kernel files are read **only through `$PROC`** (`SNITCHD_PROC`, default `/proc`). No `ps`, `top`, `free` or `pgrep`.
- A process whose `/proc/<pid>` folder disappears is skipped quietly.
- Tests stub `crontab` and `systemctl`; they must never touch the real ones.
- Never commit tokens, passwords or `config/snitchd.conf`.

## Telegram button flow

<Diagram name="telegram-kill-button" alt="Sequence diagram of the Telegram Kill button." caption="The Telegram Kill button" />

A button carries a random single-use token that expires after one hour. The process start time is checked again before any signal, and PID 1, zombies and other users' processes are refused.

## Changing an interface

Other code depends on these functions and columns, so change the callers and tests together. Read `docs/ARCHITECTURE.md` first, and update `CHANGELOG.md` for anything users can see.

## Editing the diagrams

Each diagram in the repository's `docs/diagrams/` has an archify source (`.json`), an interactive page (`.html`) and the `.svg`. Edit the `.json`, then run archify's `finalize` and `export-svg`. This website copies the SVGs from there at build time.
