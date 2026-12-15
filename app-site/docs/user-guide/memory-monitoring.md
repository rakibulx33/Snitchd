---
description: How SnitchD measures RAM and swap, what "available" means, and how to respond to a low-memory alert.
---

# Memory Monitoring

## RAM: available, not free

Linux uses spare memory for caching files, so "free" memory is always small and misleading. SnitchD reports **available** memory: what the kernel says can be given to programs without swapping (`MemAvailable` in `/proc/meminfo`). On older kernels without that line it uses `MemFree + Buffers + Cached`.

| Value | Formula |
| --- | --- |
| Available % | `available / total x 100` |
| Used | `total - available` |
| Swap used | `SwapTotal - SwapFree` |
| Swap used % | `swap used / swap total x 100` (0 if there is no swap) |

## What you can see

| Where | What |
| --- | --- |
| Live screen (`F1`) | RAM and swap meters, available RAM, buffer/cache, swap total. |
| `snitchd status` | Memory and swap lines, and the top three RAM users. |
| `snitchd top --mem [N]` | The `N` largest processes by resident memory (default 5). |
| `~/.local/state/snitchd/memory.csv` | One row per sample. |

`snitchd top --mem 3` prints a table like this (illustrative values):

```text
PID         RSS_MIB  COMM
950          1638.4  search-index
880           742.0  api-server
610           412.3  postgres
```

RSS is **resident set size**: memory a process currently holds in RAM, read from `VmRSS`. Kernel threads have none and are skipped.

## Alerts

| Rule | Severity | Fires when | Setting |
| --- | --- | --- | --- |
| `low_memory` | high | Available RAM is below the limit | `MEM_AVAIL_MIN_PCT` (default 10) |
| `swap_pressure` | medium | Swap used is above the limit (only if the machine has swap) | `SWAP_USED_MAX_PCT` (default 50) |
| `ram_hog` | medium | The biggest process uses more than the limit | `PROC_RSS_MAX_MB` (default 2048) |

A low-memory alert looks like this (from the rule's message template):

```text
snitchd · myhost · 14:35
LOW MEMORY
Only 8.2% of RAM is available (alert below 10%).
Biggest process: search-index (pid 950) uses 1.6 GiB.
Fix: snitchd kill 950
```

::: warning "Fix" is a suggestion
SnitchD never runs the fix for you. Check what the process is before you kill it. If it is something you want to keep, consider `snitchd pause` first. See [Process Control](/user-guide/process-control).
:::

## When memory is low: a checklist

1. `snitchd top --mem` to see the biggest users.
2. Open the dashboard, press `Enter` on the top process to read its command line.
3. Decide: restart it, pause it, or leave it.
4. If this keeps happening, raise `PROC_RSS_MAX_MB` or lower the load. See [Monitoring Thresholds](/configuration/thresholds).

Related: [Check Memory Usage (tutorial)](/examples/check-memory).
