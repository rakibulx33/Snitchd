---
description: Tutorial 3. Find what is using the CPU, read load averages, and use the cpu_burner demo to watch SnitchD react.
---

# Inspect CPU Behavior

## Objective

Find which process is using the CPU, understand the load average, and see a CPU alert.

## Prerequisites

SnitchD installed. Optional: `gcc` was present at install time, so the demo `cpu_burner` exists.

## Steps

### 1. Overall CPU and load

```bash
snitchd status
```

```text
cpu       26.1%    load 1.45 1.01 0.89   (8 cpus)
```

(Illustrative.) CPU % is the busy share over a 1-second window. The three load numbers are 1, 5 and 15 minute averages: compare them to the CPU count (here 8). Load near 8 means every core is busy.

### 2. Who is using it?

```bash
snitchd top --cpu 5
```

`--cpu` samples for one second and lists the busiest processes. `100` means one full core.

### 3. Watch it live

```bash
snitchd dashboard
```

The **CPU & process states** card and **Top CPU consumers** table update every 2 seconds. Press `p` to freeze the screen while you read.

### 4. Create some load (optional, safe)

In a second terminal, start the demo that spins one core for 60 seconds:

```bash
~/.local/share/snitchd/c/cpu_burner 60
```

Back in the dashboard (or in `snitchd top --cpu 3`), `cpu_burner` should appear near the top at about 100%. Without the argument it runs until you stop it with `Ctrl-C`.

### 5. Understand the alert

`cpu_high` needs the CPU above `CPU_MAX_PCT` (90 by default) in **two samples in a row**. A single `cpu_burner` only fills one core, so on a multi-core machine total CPU stays low. To see an alert on a small machine, lower the limit temporarily:

```bash
echo 5 | snitchd config set CPU_MAX_PCT
snitchd sample; sleep 30; snitchd sample    # two samples while the burner runs
echo 90 | snitchd config set CPU_MAX_PCT
```

Check History (`F2`) for `cpu_high`.

::: warning Restore your limit
Remember the last command: it puts `CPU_MAX_PCT` back to 90. Leaving it at 5 would alert constantly.
:::

### 6. Calm a runaway without killing it

```bash
snitchd pause PID       # use the PID from snitchd top
snitchd resume PID
```

See [Pause and Resume a Process](/examples/pause-resume-process).

## Troubleshooting

| Problem | Fix |
| --- | --- |
| `cpu_burner: No such file` | `gcc` was missing at install. Install it and re-run `./install.sh`. |
| No `cpu_high` alert | You need two samples in a row above the limit, and `ALERT_COOLDOWN_MIN` must not still be holding it back. |
| `top --cpu` shows `0.0` for everything | Very idle machine; try again while something is running. |

Related: [CPU Monitoring](/user-guide/cpu-monitoring).
