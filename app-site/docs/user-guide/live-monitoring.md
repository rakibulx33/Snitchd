---
description: "The Live screen explained: every card, meter and table, and how it adapts to terminal size."
---

# Live Monitoring

The **Live** screen (`F1`) is the default view. It answers: *how is the machine doing right now, and who is using the resources?*

<ShotFigure name="live" alt="Live screen with the SnitchD logo, the system overview, memory and swap, and CPU and processes cards and two process tables." caption="Live screen on a wide terminal" />

## Wide terminals (112 x 24 and larger)

### Cards

| Card | Shows |
| --- | --- |
| **System overview** | Host, uptime, kernel, load average (1, 5 and 15 minutes) with a small trend chart, and runnable / total threads. |
| **Memory and swap** | RAM and swap percent with bars and sizes, available RAM, cache and total swap. |
| **CPU and processes** | CPU use with a bar, core count, and process counts: disk wait, total, running, sleeping, idle, stopped, zombie. Also a temperature if a sensor is found, otherwise `n/a`. |

### Tables

- **Top memory consumers**: PID, user, command, RSS (resident memory), a small bar, and `[KILL]` / `[PAUSE]` buttons.
- **Top CPU consumers**: PID, user, command, CPU %, a bar and the same buttons.

The highlighted row (`▶`) is the **selected process**. Keys `k`, `z` and `Enter` act on it. A row that is paused shows `[RESUME]` instead of `[PAUSE]`.

## Narrower terminals

Below 112 x 24 the cards become compact meters (CPU, RAM, swap) and Live shows **one process table** instead of two. You can sort it with `s`, filter with `f` and search with `/`. On wide terminals sorting is not offered on Live because each table has its own fixed order; use the Processes screen to sort.

## Reading the numbers

| You see | It means |
| --- | --- |
| RAM `72.0%` | Share of memory that is **not** available: `100 - Available RAM %`. |
| Available RAM `28.0% (4.4 GiB)` | Memory that can be handed out without swapping. See [Memory Monitoring](/user-guide/memory-monitoring). |
| Load Avg `2.14 1.86 1.42` | Average runnable tasks over 1, 5 and 15 minutes. Compare it with the number of cores. |
| CPU Utilisation `50.0%` | Busy share of all cores since the previous refresh. See [CPU Monitoring](/user-guide/cpu-monitoring). |
| `Zombie: 1` in red | A finished process nobody collected. See [Zombie Processes](/user-guide/zombie-processes). |

## Tips

- Press `p` to freeze the screen while you read it.
- Press `Enter` on a process for its command line and tree.
- Press `f` once to show only **your** processes.

Next: [Memory Monitoring](/user-guide/memory-monitoring)
