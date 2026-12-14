---
description: What a zombie process is, how SnitchD finds and reports it, and how to get rid of one safely.
---

# Zombie Processes

## What is a zombie?

When a program finishes, the kernel keeps a tiny record of it (its exit status) until its **parent** reads it with `wait()`. Until then the finished process is a **zombie** (state `Z`).

A zombie uses **no CPU and no memory**. It only occupies a slot in the process table. A few that disappear within moments are normal. Zombies that stay mean the parent has a bug and is not cleaning up after its children.

## Why you cannot kill a zombie

It is already dead, so signals do nothing. Only the parent can remove it, by calling `wait()`, or by exiting, after which `init`/`systemd` adopts and clears the zombie. That is why SnitchD tells you to act on the **parent**.

## List zombies

```bash
snitchd zombies
```

```text
PID      PPID     COMM               PARENT
1400     902      thumbnailer        queue-worker
```

(Illustrative values.) With none, it prints `no zombie processes`.

## How SnitchD alerts

| Rule | Severity | Fires when |
| --- | --- | --- |
| `zombie` | low | The same zombie PID is seen in **two samples in a row** and you have not pressed *Ignore/Keep* for it. |

The alert names the zombie and its parent, and suggests `snitchd kill <parent pid>`. If the parent is PID 1, it says the parent "is init, which should clean it up soon". With several zombies, the first is shown and the total is mentioned. If the Telegram bot is running and the parent is not PID 1, the message carries **End parent** and **Ignore** buttons.

## In the dashboard

- The banner shows `zombie pid ... parent ...` while one exists.
- The Processes screen shows zombies in the *Stopped / Zombie / Alert* box with a `[REAP]` label.
- Pressing `k` on a zombie opens `Zombie PID: send SIGTERM to parent PPID (name)?`. If the parent is 1 (or 0), you get a note that init will clean it up.

<ShotFigure name="processes" alt="Processes screen where a zombie appears in the stopped, zombie and alert box." caption="A zombie in the Stopped / Zombie / Alert box" />

## What to do

1. `snitchd zombies` to see parent and child.
2. Wait a minute. Many zombies vanish by themselves.
3. If it stays, look at the parent (`snitchd tree PPID`). Is it a service you can restart cleanly?
4. End the parent with `snitchd kill PPID` (asks first), or restart that service.

::: warning Ending a parent ends its work
Killing a parent stops whatever it was doing. Make sure that is acceptable before you do it.
:::

## Try it safely

If `gcc` was available at install time, the demo program `zombie_maker [seconds]` creates a zombie until its parent exits. See [Find Zombie Processes](/examples/find-zombies).
