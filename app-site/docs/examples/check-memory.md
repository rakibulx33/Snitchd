---
description: Tutorial 2. Read RAM and swap, find the processes using the most memory, and query memory history.
---

# Check Memory Usage

## Objective

Answer: *how much memory is in use, and which process is using it?*

## Prerequisites

SnitchD installed. At least one sample taken for the history step (`snitchd sample`).

## Steps

### 1. The quick look

```bash
snitchd status
```

Read the first two lines:

```text
memory    7.2 / 10.9 GiB used      available 34.4%
swap      0.4 / 4.0 GiB used
```

(Illustrative.) **Available** is what matters. A healthy machine can use most of its RAM for caching; what counts is how much can still be handed to programs. Below 10% available, SnitchD raises a `low_memory` alert by default.

### 2. Find the biggest users

```bash
snitchd top --mem 5
```

`--mem` sorts by memory and `5` limits the list. The `RSS_MIB` column is the memory each process currently holds in RAM, in MiB.

### 3. Look at it live

```bash
snitchd dashboard
```

On the Live screen, the **Memory and swap** card shows meters, and **Top memory consumers** lists the same processes with `[KILL]` and `[PAUSE]` buttons. Press `Enter` on one to see its command line. Press `q` to quit.

### 4. Look back in time

```bash
tail -n 5 ~/.local/state/snitchd/memory.csv
```

Each row is one sample; column 5 is `avail_pct`. To find today's lowest value:

```bash
awk -F, -v d="$(date +%F)" 'NR>1 && index($1,d)==1 && (m==""||$5<m){m=$5;t=$1} END{print m"% available at "t}' ~/.local/state/snitchd/memory.csv
```

### 5. Test an alert (optional)

Temporarily set the limit absurdly high, take a sample, then restore it:

```bash
echo 99 | snitchd config set MEM_AVAIL_MIN_PCT
snitchd sample
echo 10 | snitchd config set MEM_AVAIL_MIN_PCT
```

If a channel is set up you receive a `LOW MEMORY` message; either way a `low_memory` row appears in History (`F2`).

## What you should see

Memory numbers that agree between `status`, `top` and the dashboard, and a CSV history that grows by one row per sample.

## Troubleshooting

| Problem | Fix |
| --- | --- |
| `snitchd top` shows system processes you do not recognize | Press `Enter` on them in the dashboard to read the command line. |
| Swap line shows `0.0 / 0.0 GiB` | The machine has no swap; the swap rule is skipped. |
| `memory.csv` is missing | No sample yet: run `snitchd sample`. |

Related: [Memory Monitoring](/user-guide/memory-monitoring).
