---
description: "Tutorial 7. Review what SnitchD recorded: the History screen, events.csv, and memory and CPU samples."
---

# Review Historical Monitoring Data

## Objective

Answer *what happened, and when?* after a slowdown or an alert.

## Prerequisites

SnitchD sampling for a while (a day gives the best picture).

## Steps

### 1. Open the History screen

```bash
snitchd dashboard
```

Press `F2`. Events are newest first. A line ending `(x4; sent 1)` means the same alert fired four times and one message was sent (the cool-down held the rest back). Use `↑` `↓` to scroll.

<ShotFigure name="history" alt="History screen with alerts listed newest first." caption="History screen" />

### 2. Read the raw events

```bash
tail -n 20 ~/.local/state/snitchd/events.csv
```

Columns: `timestamp,rule,severity,pid,comm,detail,notified`.

### 3. Count alerts by rule

```bash
awk -F, 'NR>1{c[$2]++} END{for(k in c) print c[k], k}' ~/.local/state/snitchd/events.csv | sort -rn
```

`awk -F,` splits on commas; the script counts rows per rule (column 2); `sort -rn` puts the most frequent first.

### 4. Zoom in on a time window

Suppose something happened around 14:20 today:

```bash
grep "$(date +%F)T14:" ~/.local/state/snitchd/cpu.csv
grep "$(date +%F)T14:" ~/.local/state/snitchd/memory.csv
```

Compare CPU (`cpu.csv`), memory (`memory.csv`) and process counts (`procs.csv`) around the same time. `top_comm` in `cpu.csv` and `memory.csv` names the busiest and biggest process in each sample.

### 5. Find the worst moments

```bash
awk -F, -v d="$(date +%F)" 'NR>1 && index($1,d)==1 && $2>m{m=$2;t=$1;p=$8} END{print m"% at "t" ("p")"}' ~/.local/state/snitchd/cpu.csv
```

### 6. Use a spreadsheet (optional)

Copy a file somewhere and open it: the files are plain CSV with a header row.

## What you should see

A story: for example, `cpu_high` at 12:56 from `api-server`, `ram_hog` at 12:16 from `search-index`, a `kill` event at 13:51 from you.

## Troubleshooting

| Problem | Fix |
| --- | --- |
| `no alerts yet` | Nothing has fired. Good news. |
| Files are small | Sampling started recently; each sample adds one row. |
| Gaps in the data | The machine was off or cron was stopped. |

Related: [History](/user-guide/history), [Logging Configuration](/configuration/logging).
