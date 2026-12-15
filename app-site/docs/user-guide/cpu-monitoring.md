---
description: How SnitchD measures CPU utilization, load average and context switches, and what the high-CPU alert means.
---

# CPU Monitoring

## What is measured

| Measure | How |
| --- | --- |
| **CPU %** | Two readings of the `cpu` line in `/proc/stat`, a short time apart. Busy share = `(total change - idle change) / total change`, where idle includes `iowait`. |
| **Load average** | The three numbers from `/proc/loadavg` (1, 5 and 15 minutes). |
| **Context switches per second** | The change of the `ctxt` counter over the same window. |
| **Per-process CPU %** | For each process, the change in `utime + stime` (in clock ticks) divided by the window. A process using one full core shows 100%. |

A sample uses a 2-second window; `snitchd status` and `snitchd top --cpu` use 1 second. Because the three measurements run at the same time, taking a sample is fast.

## Where to see it

| Where | What |
| --- | --- |
| Live screen (`F1`) | CPU bar, cores, load average with a trend chart, top CPU consumers. |
| `snitchd status` | CPU %, load and core count, top three CPU users. |
| `snitchd top --cpu [N]` | The `N` busiest processes (default 5), measured over 1 second. |
| `cpu.csv` | `timestamp,cpu_pct,load1,load5,load15,ctxt_per_sec,top_pid,top_comm,top_cpu_pct` |

```text
PID         CPU_PCT  COMM
880            82.0  api-server
902            35.5  queue-worker
1002           26.0  report-job
```

(Illustrative values.)

## The high-CPU alert

| Rule | Severity | Fires when | Setting |
| --- | --- | --- | --- |
| `cpu_high` | medium | CPU % is above the limit in **this sample and the previous one** | `CPU_MAX_PCT` (default 90) |

One spike is normal (a compile, a backup), so SnitchD waits for a second sample. "Previous" means the last row of `cpu.csv`, and only if it is recent (written within two sample intervals); older data from before a pause or reboot is ignored.

```text
snitchd · myhost · 14:35
HIGH CPU
CPU has been above 90% for two samples in a row (now 94.0%).
Busiest process: api-server (pid 880) at 82.0%.
Fix: snitchd kill 880
```

::: tip Reading load average
On a machine with 4 cores, a load of 4.0 means every core is busy. A load of 8.0 means work is queueing. Compare load to the core count shown on the Live screen.
:::

## Lowering a runaway process's impact

If a process hogs the CPU but you do not want to kill it, `snitchd pause PID` stops it using the CPU until you resume it. (The demo program `cpu_burner` is a busy loop you can use to try this.) See [Inspect CPU Behavior (tutorial)](/examples/inspect-cpu).
