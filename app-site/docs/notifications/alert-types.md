---
description: Every alert SnitchD can send, what triggers it, its severity, its settings and example messages.
---

# Alert Types

SnitchD has **seven alert rules**, plus a few service messages. Each rule has a name that appears in `events.csv`, the History screen and the daily report.

## Summary

| Rule | Severity | Triggers when | Needs 2 samples? | Setting |
| --- | --- | --- | --- | --- |
| `low_memory` | high | Available RAM below limit | No | `MEM_AVAIL_MIN_PCT` |
| `swap_pressure` | medium | Swap used above limit (machine has swap) | No | `SWAP_USED_MAX_PCT` |
| `cpu_high` | medium | CPU above limit | **Yes** | `CPU_MAX_PCT` |
| `ram_hog` | medium | Biggest process above limit | No | `PROC_RSS_MAX_MB` |
| `disk_full` | high | Fullest local disk above limit | No | `DISK_USED_MAX_PCT` |
| `zombie` | low | A zombie lingers | **Yes** | none |
| `leftover` | low | A forgotten terminal program uses CPU or RAM | **Yes** | `LEFTOVER_CPU_PCT`, `LEFTOVER_RSS_MB` |

Severity controls the **color in History** (red, orange, dim). It does not change delivery.

## Example messages

Every message begins with `snitchd · host · HH:MM`.

### Low memory

```text
LOW MEMORY
Only 8.2% of RAM is available (alert below 10%).
Biggest process: search-index (pid 950) uses 1.6 GiB.
Fix: snitchd kill 950
```

### Swap pressure

```text
SWAP PRESSURE
Swap is 63.5% used (alert above 50%). The machine is running out of RAM.
Biggest process: search-index (pid 950) uses 1.6 GiB.
```

### High CPU

```text
HIGH CPU
CPU has been above 90% for two samples in a row (now 94.0%).
Busiest process: api-server (pid 880) at 82.0%.
Fix: snitchd kill 880
```

### RAM hog

```text
RAM HOG
pid 950 (search-index) uses 2.2 GiB (limit 2048 MiB).
Fix: snitchd kill 950
```

### Disk almost full

```text
DISK ALMOST FULL
/data is 91% used (alert above 90%), 12.4 GiB free.
```

### Zombie spotted

```text
ZOMBIE SPOTTED
pid 1400 (thumbnailer) has stayed dead for two samples in a row.
Its parent, pid 902 (queue-worker), never called wait().
Fix: snitchd kill 902
```

With the bot running, this message has **End parent** and **Ignore** buttons. If the parent is init, it says instead "Its parent is init, which should clean it up soon."

### Leftover process

```text
LEFTOVER PROCESS
long-build (pid 3120) was left behind by a closed terminal and still uses 24% CPU and 312 MiB.
```

With the bot: **Pause**, **Kill** and **Keep** buttons. Without it: `Fix: snitchd pause 3120 or snitchd kill 3120` and a hint to run `snitchd bot install`.

(All values above are illustrative; the wording comes from the rule code.)

## Details worth knowing

- **Fix lines are suggestions.** SnitchD never runs them.
- A broken rule **always** writes an event row; the message is sent only outside the cool-down. See [Cooldowns](/notifications/cooldowns).
- `cpu_high`, `zombie` and `leftover` use "two in a row" to avoid false alarms. Old data (older than two sample intervals) does not count as "the previous sample".
- Only the single worst offender is named per rule per sample (the biggest process, the busiest process, the fullest disk, the first zombie, the largest leftover).

## Service messages

| Message | Source |
| --- | --- |
| `TEST ALERT` | `snitchd test-alert` |
| `snitchd daily report ...` | [Daily report](/user-guide/daily-reports) |
| `snitchd stopped sampling: the last sample is N minutes old.` | [Watchdog warning](/notifications/heartbeat-notifications) |
| `snitchd: the config file is broken. The last good settings are still used.` | Telegram bot |

Related: [Monitoring Thresholds](/configuration/thresholds).
