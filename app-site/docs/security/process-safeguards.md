---
description: "Every safeguard around killing and pausing processes: no automation, confirmation, start-time checks and refused targets."
---

# Process Control Safeguards

Signals are blunt tools. SnitchD wraps them in checks so that a mistake costs as little as possible.

## Principle 1: nothing happens automatically

SnitchD **notices**, **tells** and **suggests**. It never pauses or kills a process on its own. "Fix: snitchd kill 950" in an alert is text, not an action.

## Principle 2: you confirm

| Where | Confirmation |
| --- | --- |
| `snitchd kill` | `Send SIGTERM to PID (name)? [y/N]`, and again before `SIGKILL`. |
| Dashboard `k` | A Yes/No dialog, and a second one before `SIGKILL`. |
| Dashboard `z` | A Yes/No dialog before pausing. |
| Telegram `/kill` | A one-time code. |
| Telegram buttons | Single-use, expiring, and a Yes/No step before `SIGTERM`. |

`SIGKILL` is only used after `SIGTERM` was **ignored for 5 seconds and you agree**.

## Principle 3: pause before kill

`snitchd pause` is reversible. It stops CPU use but keeps memory, and `snitchd resume` undoes it. SnitchD records what it paused, shows it in the dashboard and the daily report, and **resumes everything** when you uninstall or switch sampling off, so nothing stays frozen forever.

## Principle 4: the right process, verified twice

A PID can be reused by a new program after the old one exits. SnitchD records the process's **start time** when it asks you, and compares it again **just before every signal**. If it changed, nothing is sent.

## Principle 5: never touch what you must not

| Refused target | For `kill` | For `pause` |
| --- | --- | --- |
| PID 1 or lower (init, or a whole process group) | Yes | Yes |
| SnitchD itself and the shell that started it | Yes | Yes |
| Another user's process | Yes (unless root) | Yes (unless root) |
| A zombie (already dead; end its parent instead) | Yes | Yes |
| `systemd*`, `sshd*`, `tmux*`, `screen*`, shells (`bash`, `zsh`, `fish`, `sh`, `dash`), `gnome-shell`, `Xorg`, `Xwayland`, `kwin*`, `sway`, `dbus*` | allowed (you are asked) | **Refused**: could freeze or lock you out |
| Any ancestor of the running `snitchd` | allowed | **Refused** |

Leftover-process alerts never list shells or session programs either.

## Principle 6: everything is logged

Every kill, pause, resume and cancellation is a row in `events.csv` (rule `kill`, severity `info`), so there is a record of what was done and when. See [History](/user-guide/history).

## Principle 7: a paused process can still be killed

If you ask to end a paused process, SnitchD wakes it with `SIGCONT` first. Otherwise it would never receive `SIGTERM`.

## What this does *not* protect against

- **You choosing to kill something important.** Check Details (`Enter`) before you act.
- **A process that restarts itself.** A supervisor may relaunch it; stop the service instead.
- **Processes you own that matter to others.** SnitchD cannot know.

Related: [Process Control](/user-guide/process-control), [Process Control Commands](/cli-reference/process-control).
