---
description: "Reference for status, top, zombies, orphans and tree: syntax, arguments, examples and expected output."
---

# Monitoring Commands

These five commands only **read** the system. They are safe to run any time and never change anything.

## status

**Syntax:** `snitchd status`

**Description:** A one-screen summary: memory, swap, CPU, process counts, the first zombie, up to three disks, paused processes, top memory and CPU users, the last log time, and the last three events.

**Arguments:** none.

**Example:**

```bash
snitchd status
```

**Expected output** (illustrative values; the layout comes from the code):

```text
snitchd · myhost · 2026-12-15 14:35:02

memory    7.2 / 10.9 GiB used      available 34.4%
swap      0.4 / 4.0 GiB used
cpu       26.1%    load 1.45 1.01 0.89   (8 cpus)
procs     218 total · R 1 · S 150 · D 0 · T 0 · I 66 · Z 1
zombie    pid 1400 (thumbnailer) parent 902 (queue-worker) never called wait()
disk      80% used  44.8 GiB free  /
top ram   search-index 1.6 GiB · api-server 0.7 GiB · postgres 0.4 GiB
top cpu   api-server 82.0% · queue-worker 35.5% · report-job 26.0%
last log  2026-12-15T14:30:01
alerts    last 3 events:
          2026-12-15T12:56:36  cpu_high  api-server  cpu 94% above 90% twice
```

**Behavior:** Takes a 1-second CPU measurement, so it needs about a second. A `paused` line appears only if something is paused, and `WARNING   sampling is stale (snitchd health)` only when sampling should be running but is not. With no history yet it says `last log  never (run: snitchd install)` and `alerts    none yet`. If `/proc/stat` cannot be read it prints `cpu       unavailable`.

**Related:** [Live Monitoring](/user-guide/live-monitoring), `health`.

## top

**Syntax:** `snitchd top [--mem|--cpu] [N]`

**Description:** The `N` biggest processes by resident memory (default), or the `N` busiest by CPU.

**Arguments:**

| Argument | Meaning |
| --- | --- |
| `--mem` | Sort by memory (the default). Columns: `PID`, `RSS_MIB`, `COMM`. |
| `--cpu` | Sort by CPU over a 1-second window. Columns: `PID`, `CPU_PCT`, `COMM`. |
| `N` | How many rows. Default `5`. Whole numbers only. |

**Examples:**

```bash
snitchd top                # five biggest by memory
snitchd top --cpu 10       # ten busiest by CPU
snitchd top 3 --mem
```

**Expected output:**

```text
PID         RSS_MIB  COMM
950          1638.4  search-index
880           742.0  api-server
610           412.3  postgres
```

**Behavior:** Any other argument prints `usage: snitchd top [--mem|--cpu] [N]`. If both `--mem` and `--cpu` are given, the last one wins. The CPU figure is per core (100% is one full core).

**Related:** [Memory Monitoring](/user-guide/memory-monitoring), [CPU Monitoring](/user-guide/cpu-monitoring).

## zombies

**Syntax:** `snitchd zombies`

**Description:** Lists processes in the zombie (`Z`) state with their parent.

**Arguments:** none.

**Expected output:**

```text
PID      PPID     COMM               PARENT
1400     902      thumbnailer        queue-worker
```

With none: `no zombie processes`. A parent that cannot be found is shown as `unknown`, and a parent of `0` as `no parent`.

**Related:** [Zombie Processes](/user-guide/zombie-processes), `kill`.

## orphans

**Syntax:** `snitchd orphans`

**Description:** Lists processes that have a **controlling terminal** and whose parent is **PID 1 or `systemd`**. PID 1 itself is skipped.

**Arguments:** none.

**Expected output:**

```text
PID      PPID     COMM
3120     1        long-build
```

With none: `no orphan processes`.

**Related:** [Orphan Processes](/user-guide/orphan-processes).

## tree

**Syntax:** `snitchd tree [PID]`

**Description:** Prints an indented process tree, each line as `PID name [state]`.

**Arguments:**

| Argument | Meaning |
| --- | --- |
| *(none)* | Every process, starting from the roots. |
| `PID` | Only that process and everything below it. |

**Examples:**

```bash
snitchd tree
snitchd tree 902
```

```text
902 queue-worker [R]
  1400 thumbnailer [Z]
```

**Behavior:** A non-numeric argument prints `usage: snitchd tree [PID]`. An unknown PID prints `snitchd: no such process: PID` and exits with status 1. Each process is printed once.

**Related:** [Process Tree](/user-guide/process-tree).
