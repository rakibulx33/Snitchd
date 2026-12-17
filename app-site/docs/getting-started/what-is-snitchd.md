---
description: What SnitchD monitors, what it does when something looks wrong, and what it deliberately does not do.
---

# What is SnitchD?

SnitchD (written `snitchd` on the command line) is a **watchdog**: a small program that keeps an eye on your system so you do not have to. It is written in Bash and reads the kernel's own data from `/proc`, without calling `ps`, `top` or `free`.

There is also a native Windows version, written in PowerShell, that reads the same kinds of data through Windows CIM/WMI and runs on Task Scheduler. This page describes the Linux version; the [Windows guide](/windows/) lists what is the same and what differs.

## What it watches

| Area | What SnitchD measures |
| --- | --- |
| **Memory** | Available RAM (`MemAvailable`, with a `MemFree + Buffers + Cached` fallback for older kernels) and the largest processes by resident memory (`VmRSS`). |
| **Swap** | How much swap is in use. |
| **CPU** | Two-sample CPU utilization, load averages, context switches per second, and per-process CPU use. |
| **Disk** | The fullest local disk, from `df`. |
| **Processes** | Counts by state, zombies, orphans, a process tree, and programs left behind by a closed terminal. |
| **Itself** | Whether samples are still being taken (`snitchd health`). |

## What it does with what it sees

1. **Records** one row per sample in plain CSV files (memory, CPU, process counts, events).
2. **Decides** whether anything crosses a limit you set, using rules with a cool-down so you are not spammed.
3. **Tells you** on Telegram or by email, with the process name and a suggested fix.
4. **Summarizes** the day in a daily report.
5. **Lets you act** from the terminal dashboard or, if you enable it, from Telegram.

## What it deliberately does not do

- It **never kills or pauses a process by itself.** Every action is yours.
- It **never needs `sudo`.** It runs as your own user and can only signal processes you own.
- It is **not a metrics server.** There is no web interface (the web dashboard was removed in version 2.0.0) and no remote agent. Everything stays on the machine, except the messages you configure.
- It is **not a replacement for full observability stacks.** It is a small tool for one machine, sized for people who want to know when something goes wrong.

## Core ideas

::: details Zombie, orphan, leftover: three different things
- A **zombie** is a process that has already finished but whose parent never collected its exit status. It uses no CPU or memory; it only occupies a slot in the process table. See [Zombie Processes](/user-guide/zombie-processes).
- An **orphan** (in SnitchD's definition) is a process that has a controlling terminal but whose parent is now PID 1 or `systemd`. See [Orphan Processes](/user-guide/orphan-processes).
- A **leftover** is an orphan-like program of yours that a closed terminal left running and that still uses noticeable CPU or memory. SnitchD alerts on these. See [Alert Types](/notifications/alert-types).
:::

## Next steps

- [Key Features](/getting-started/key-features) for the full feature list.
- [How SnitchD Works](/getting-started/how-it-works) for the sampling cycle.
- [Requirements](/getting-started/requirements) before you install.
