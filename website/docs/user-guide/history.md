---
description: "The History screen and the four CSV files: what is recorded, how to read it, and how to query it from the shell."
---

# History

SnitchD keeps two kinds of history: a readable **alert list** in the dashboard, and plain **CSV files** you can open with anything.

## The History screen (F2)

<ShotFigure name="history" alt="History screen: a list of alerts with time, rule, process and detail, newest first." caption="History: what SnitchD noticed, newest first" />

| Column | Meaning |
| --- | --- |
| **TIME** | When the event was logged (`YYYY-MM-DD HH:MM:SS`). |
| **WHAT** | The rule that fired, e.g. `low_memory`, `cpu_high`, `zombie`, or `kill` for an action you took. |
| **PROCESS** | The process (or mount point, for `disk_full`). |
| **DETAIL** | What was measured, e.g. `cpu 94% above 90% twice`. |

- The newest events are on top. The screen reads the **last 500** events.
- **Repeats are grouped.** The same rule for the same process in a row becomes one line, ending in `(x2; sent 1)`: it happened twice, and one message was actually sent (the rest were held back by the cool-down).
- Colors follow severity: **red** high, **orange** medium, **dim** low, normal for information.
- If you paused something, a line `Paused by you: 1600 (video-encode)` appears above the list.
- `↑` `↓` scroll. With no events it says `no alerts yet`.

## The CSV files

All live in `~/.local/state/snitchd/`. Each has a header row. Timestamps are local time in ISO form.

| File | Columns |
| --- | --- |
| `memory.csv` | `timestamp,total_kb,used_kb,avail_kb,avail_pct,swap_used_kb,swap_used_pct,top_pid,top_comm,top_rss_kb` |
| `cpu.csv` | `timestamp,cpu_pct,load1,load5,load15,ctxt_per_sec,top_pid,top_comm,top_cpu_pct` |
| `procs.csv` | `timestamp,total,running,sleeping,disk_wait,stopped,zombie` |
| `events.csv` | `timestamp,rule,severity,pid,comm,detail,notified` |

In `events.csv`, `notified` is `1` if a message was sent and `0` if not (cool-down, or no channel configured). Manual actions are logged too, with rule `kill`, severity `info` and a detail such as `SIGTERM`, `paused`, `resumed` or `cancelled by user`.

Commas and quotes inside process names are replaced with spaces and apostrophes, so every row stays valid CSV.

## Look at the data from the shell

Last five memory samples:

```bash
tail -n 5 ~/.local/state/snitchd/memory.csv
```

Lowest available memory today (column 5 is `avail_pct`):

```bash
awk -F, -v d="$(date +%F)" 'NR>1 && index($1,d)==1 && (m==""||$5<m){m=$5;t=$1} END{print m"% at "t}' ~/.local/state/snitchd/memory.csv
```

Highest CPU today (column 2 is `cpu_pct`):

```bash
awk -F, -v d="$(date +%F)" 'NR>1 && index($1,d)==1 && $2>m{m=$2;t=$1} END{print m"% at "t}' ~/.local/state/snitchd/cpu.csv
```

Count alerts by rule:

```bash
awk -F, 'NR>1{c[$2]++} END{for(k in c) print c[k], k}' ~/.local/state/snitchd/events.csv | sort -rn
```

Because they are plain CSV, the files also open directly in a spreadsheet or a plotting tool.

## Size and trimming

A file that grows 10% past **100,000 lines** is trimmed back to its newest 100,000. At the default 5-minute interval that is about 347 days of samples. To change the limit see [Logging Configuration](/configuration/logging).

Related: [Review Historical Data (tutorial)](/examples/review-history), [Daily Reports](/user-guide/daily-reports).
