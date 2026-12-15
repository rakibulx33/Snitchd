---
description: What SnitchD calls an orphan process, how to list them, and how they relate to leftover-process alerts.
---

# Orphan Processes

## The idea

An **orphan** is a process whose parent has exited. The kernel hands it to PID 1 (`init` or `systemd`), which adopts it. Orphans are usually harmless; daemons deliberately do this.

## SnitchD's definition

`snitchd orphans` lists a process when **both** are true:

- it has a **controlling terminal** (it was started from a terminal), and
- its parent is **PID 1** or a process named **`systemd`**.

PID 1 itself is skipped. This catches the useful case: a program you started in a terminal that keeps running after the terminal was closed.

```bash
snitchd orphans
```

```text
PID      PPID     COMM
3120     1        long-build
```

(Illustrative values.) With none, it prints `no orphan processes`.

::: info Many systems show none
Modern desktop sessions often adopt such programs under a per-user `systemd`, which SnitchD recognizes by name, so the list depends on how your terminal and session are set up.
:::

## Leftover processes: orphans that cost something

The alert rule `leftover` is related but stricter. It reports a program that:

- belongs to **you**,
- has a controlling terminal and is now adopted by PID 1 or `systemd`,
- is not a zombie or paused, and not a shell or session tool (`bash`, `zsh`, `sshd`, `tmux`, `systemd...`, and similar are never listed),
- is seen in **two samples in a row**, and
- uses more CPU than `LEFTOVER_CPU_PCT` (default 5%) or more memory than `LEFTOVER_RSS_MB` (default 200 MiB).

Only the largest candidate is reported. The Telegram message offers **Pause / Kill / Keep** buttons when the bot is running; otherwise it suggests `snitchd pause PID` or `snitchd kill PID`. Pressing **Keep** stops further alerts for that exact process (matched by PID and start time).

## In the dashboard

Press `f` until the filter reads **orphans** to see only these processes.

## Try it safely

The demo program `orphan_maker` forks a child that is re-parented after its parent exits.

Related: [Alert Types](/notifications/alert-types), [Process Control](/user-guide/process-control).
