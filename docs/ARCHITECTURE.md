# Architecture

```
/proc  ->  collectors (mem.sh, proc.sh, cpu.sh)  ->  bin/snitchd  ->  CSV history, alerts, daily report
                                                  \->  terminal dashboard (dash.sh, dash_view.sh), Telegram bot
```

![System overview](diagrams/snitchd-overview.svg)

The dashboard and the bot also read and write the state folder. Disk space comes from `df`, and an optional
heartbeat URL is called after each sample.

| Path | Role |
| --- | --- |
| `bin/snitchd` | Entry point, sampling cycle, `kill`, cron install |
| `lib/common.sh` | Config, paths, CSV logging and trimming, helpers |
| `lib/mem.sh`, `lib/proc.sh`, `lib/cpu.sh` | Collectors |
| `lib/rules.sh`, `lib/notify.sh`, `lib/report.sh` | Alert rules, Telegram and email, daily report |
| `lib/dash.sh`, `lib/dash_view.sh` | Terminal dashboard: data and keys, drawing |
| `lib/disk.sh` | Disk space, watchdog health, heartbeat |
| `lib/hold.sh` | Pause and resume |
| `lib/buttons.sh` | Telegram action buttons, leftover-process list |
| `lib/tgbot.sh` | Telegram control |
| `c/` | Demo programs that create a zombie, an orphan and CPU load |
| `tests/` | Test suites and fake `/proc` trees in `tests/fixtures/` |

## One sampling cycle

1. cron (or the systemd timer) runs `snitchd sample`.
2. A `flock` lock makes sure two samples never overlap.
3. The collectors run; one row is appended to `memory.csv`, `cpu.csv` and `procs.csv`.
4. The rules are checked (low memory, swap, high CPU, large process, full disk, zombie, leftover process). A broken rule adds a row to
   `events.csv` and sends a message unless the rule is in its cool-down.
5. After `DAILY_REPORT_HOUR` the daily report is sent once.
6. Logs over `SNITCHD_LOG_MAX_ROWS` (default 100000) are trimmed.

![One sampling cycle](diagrams/sampling-cycle.svg)

High CPU, zombie and leftover rules fire only when seen in two samples in a row; memory, swap, large-process and
disk rules fire at once. A rule still in its cool-down logs the event but sends nothing, and the cool-down
starts only after a successful send.

## The Telegram Kill button

![Sequence: a leftover alert, the first press, the confirmation and SIGTERM](diagrams/telegram-kill-button.svg)

A button carries a random single-use token that expires after one hour. The process start time is checked
again before any signal, and PID 1, zombies and other users' processes are refused.

## Editing the diagrams

Each diagram in `docs/diagrams/` has an archify source (`.json`), an interactive page (`.html`, open it from a
clone) and the `.svg` shown above. Edit the `.json`, then run archify's `finalize` and `export-svg`.

## Interfaces

Other code depends on these, so change the callers and tests together with them.

**`/proc` root.** Kernel files are read only through `PROC="${SNITCHD_PROC:-/proc}"`. Tests point it at
fake trees.

**Functions** print to standard output. Summaries are `key=value` lines; lists are tab-separated rows.
Sizes are in kB, percentages have one decimal.

| Function | Prints |
| --- | --- |
| `mem_summary` | `total_kb used_kb avail_kb avail_pct swap_total_kb swap_used_kb swap_used_pct` |
| `mem_top N` | `pid rss_kb comm`, largest first |
| `proc_list` | `pid ppid state uid tty_nr comm` |
| `proc_state_counts` | `total R S D T Z I` |
| `proc_zombies` | `pid ppid comm parent_comm` |
| `proc_orphans` | `pid ppid comm` (has a terminal, parent is PID 1 or `systemd`) |
| `proc_tree [PID]` | Indented tree |
| `proc_info PID` | `pid ppid state comm uid rss_kb nice threads` |
| `cpu_usage SECONDS` | `cpu_pct ncpu` |
| `cpu_load` | `load1 load5 load15 running total_threads` |
| `cpu_ctxt SECONDS` | `ctxt_per_sec` |
| `cpu_top N SECONDS` | `pid cpu_pct comm`, busiest first |
| `notify "text"` | Sends to every enabled channel; prints instead when `SNITCHD_DRY_RUN=1` |
| `log_row FILE "row"` | Appends a CSV row, writing the header first in a new file |

**CSV columns** (timestamps are `YYYY-MM-DDTHH:MM:SS`):

| File | Columns |
| --- | --- |
| `memory.csv` | `timestamp,total_kb,used_kb,avail_kb,avail_pct,swap_used_kb,swap_used_pct,top_pid,top_comm,top_rss_kb` |
| `cpu.csv` | `timestamp,cpu_pct,load1,load5,load15,ctxt_per_sec,top_pid,top_comm,top_cpu_pct` |
| `procs.csv` | `timestamp,total,running,sleeping,disk_wait,stopped,zombie` |
| `events.csv` | `timestamp,rule,severity,pid,comm,detail,notified` |

## Security

- The config file holds the Telegram token. `snitchd` refuses to start if other users can read it, and
  `config set` accepts only known keys with safe values because the file is sourced by the shell.
- The token is passed to `curl` on standard input, never as a command-line argument.
- A Telegram button carries only a random one-time token; process start times are rechecked before every signal.
- The heartbeat URL is secret and, like the token, is never a command-line argument.
- The Telegram bot answers only the configured private chat; `kill` needs a one-time confirm code.
