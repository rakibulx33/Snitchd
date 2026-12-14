---
description: "Reference for kill, pause, resume and held: syntax, safeguards, messages and exit behavior."
---

# Process Control Commands

These commands change processes. SnitchD never runs them for you; see [Process Control Safeguards](/security/process-safeguards).

## kill

**Syntax:** `snitchd kill PID`

**Description:** Ends a process politely, escalating only with your consent.

**Arguments:** `PID`, a whole number.

**Example:**

```bash
snitchd kill 3120
```

**Expected behavior:**

```text
Send SIGTERM to 3120 (long-build)? [y/N] y
pid 3120 (long-build) is gone
```

If the process ignores `SIGTERM` for 5 seconds:

```text
pid 3120 is still running after 5 s. Send SIGKILL? [y/N] y
pid 3120 (long-build) was killed
```

Answers other than `y`, `Y`, `yes`, `YES` mean no: `cancelled` or `left running`, exit status 1.

**Refusals:**

| Message | Why |
| --- | --- |
| `usage: snitchd kill PID` | Not a number. |
| `refusing to kill pid N (init, or a whole process group)` | PID 1 or lower. |
| `refusing to kill snitchd itself or the shell that started it` | Safety. |
| `no such process: N` | Not running. |
| `pid N (name) is a zombie. It is already dead, ... Kill its parent instead: pid P (name) -> snitchd kill P` | Zombies cannot be killed. |
| `pid N (name) belongs to another user (uid U). Run as root if you really need this.` | Not yours. |
| `pid N changed (another process now). Nothing was done.` | The PID was reused since you were asked. |

Every outcome, including cancellations, is logged to `events.csv` as rule `kill`. A paused target is woken with `SIGCONT` after `SIGTERM` so it can receive it.

**Related:** `pause`, [Process Control](/user-guide/process-control).

## pause

**Syntax:** `snitchd pause PID`

**Description:** Stops a process from using the CPU (`SIGSTOP`). It keeps its memory and can be resumed.

**Arguments:** `PID`.

**Example and output:**

```bash
snitchd pause 3120
```

```text
paused 3120 (long-build). Undo: snitchd resume 3120
```

**Behavior:** `pause` applies every `kill` safeguard, **and** refuses `systemd*`, `sshd*`, `tmux*`, `screen*`, `bash`, `zsh`, `fish`, `sh`, `dash`, `gnome-shell`, `Xorg`, `Xwayland`, `kwin*`, `sway`, `dbus*`, and any process that SnitchD is running inside: `not pausing N (name): it could freeze your session or lock you out`. It does not ask for confirmation on the command line (the dashboard does). The pause is recorded in `~/.local/state/snitchd/held`.

**Related:** `resume`, `held`.

## resume

**Syntax:** `snitchd resume PID|all`

**Description:** Lets paused processes run again (`SIGCONT`).

**Arguments:**

| Argument | Meaning |
| --- | --- |
| `PID` | Resume that process. It must be on the list from `held`. |
| `all` | Resume everything SnitchD paused. |

**Example and output:**

```bash
snitchd resume all
```

```text
resumed 3120 (long-build)
```

**Messages:** `nothing is paused`; `pid N (name) is gone or changed` (exit status 1); `pid N was not paused by snitchd (see: snitchd held)`; `usage: snitchd resume PID|all`.

**Behavior:** Start times are checked, so a reused PID is never resumed by mistake. Each resume is logged.

## held

**Syntax:** `snitchd held`

**Description:** Lists the processes SnitchD paused. Entries whose process is gone are forgotten first.

```text
PID      COMMAND
3120     long-build
```

With none: `nothing is paused`.
