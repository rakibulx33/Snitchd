---
description: Tutorial 9. Pause a busy process, confirm it is frozen, resume it, and see how kill differs. Outputs verified.
---

# Pause and Resume a Process Safely

## Objective

Stop a process using the CPU **without** losing its work, then let it continue.

## Prerequisites

SnitchD installed. We will use a harmless `sleep` as the target so nothing important is touched.

## Steps

### 1. Start something to practice on

```bash
sleep 300 &
```

The shell prints a job number and a PID, for example `[1] 17078`. The `&` keeps it in the background. Note the PID.

### 2. Pause it

```bash
snitchd pause 17078
```

```text
paused 17078 (sleep). Undo: snitchd resume 17078
```

SnitchD sent `SIGSTOP`. The process keeps its memory but no longer runs.

### 3. Confirm it is paused

```bash
snitchd held
```

```text
PID      COMMAND
17078    sleep
```

`snitchd status` also shows `paused    17078 (sleep)`, and in the dashboard the process row shows `[RESUME]`.

### 4. Resume it

```bash
snitchd resume 17078
```

```text
resumed 17078 (sleep)
```

`snitchd held` now says `nothing is paused`.

### 5. Try the dashboard way

Open `snitchd dashboard`, select the process, press `z`, answer `y` to `Pause 17078 (sleep)? ...`. Press `z` again to resume at once.

### 6. See how kill differs

```bash
snitchd kill 17078
```

```text
Send SIGTERM to 17078 (sleep)? [y/N] y
pid 17078 (sleep) is gone
```

`kill` asks first, sends `SIGTERM`, waits up to 5 seconds, and asks again before `SIGKILL`.

### 7. Look at the record

```bash
cat ~/.local/state/snitchd/events.csv
```

```text
timestamp,rule,severity,pid,comm,detail,notified
2026-12-15T00:57:46,kill,info,17078,sleep,paused,0
2026-12-15T00:57:47,kill,info,17078,sleep,resumed,0
2026-12-15T00:57:48,kill,info,17078,sleep,SIGTERM,0
```

(Real output from SnitchD 2.2.0; times will differ.)

## Safety notes

- Nothing is paused unless **you** ask.
- SnitchD refuses to pause your shell, `sshd`, `tmux`, `systemd` and similar. Trying yields `not pausing PID (name): it could freeze your session or lock you out` (or the kill refusal, for your own shell).
- `snitchd resume all` resumes everything SnitchD paused, and uninstalling does it for you.
- You can only pause processes you own.

## Troubleshooting

| Message | Meaning |
| --- | --- |
| `pid N was not paused by snitchd (see: snitchd held)` | It is not on the list. Check `snitchd held`. |
| `pid N (name) is gone or changed` | It exited, or the PID was reused. |
| `belongs to another user` | You cannot signal it without root. |

Related: [Process Control](/user-guide/process-control).
