---
description: Pause, resume and kill processes safely from the dashboard and the CLI, and use the Control screen.
---

# Process Control

SnitchD can pause, resume and kill processes, but **only when you ask**. It never does so on its own.

## Pause instead of kill

Pausing sends `SIGSTOP`. The process stops using the CPU but **keeps its memory** and its place, and can continue later with `SIGCONT`. It is the gentle option for something that is eating the CPU but that you may still want.

```bash
snitchd pause 3120      # stop it using the CPU
snitchd held            # list what snitchd has paused
snitchd resume 3120     # let it run again
snitchd resume all      # resume everything snitchd paused
```

In the dashboard select a process and press **z** (or click `[PAUSE]`). It asks `Pause PID (name)? It stops using the CPU until you resume it with z.` Press **z** again on a paused process to resume it at once; the button then reads `[RESUME]`.

Details:

- SnitchD remembers what it paused in `~/.local/state/snitchd/held` (PID, start time, name).
- Pausing **refuses** to touch session-critical programs: `systemd*`, `sshd*`, `tmux*`, `screen*`, `bash`, `zsh`, `fish`, `sh`, `dash`, `gnome-shell`, `Xorg`, `Xwayland`, `kwin*`, `sway` and `dbus*`, and any process that **snitchd itself is running inside** (it would lock you out).
- A paused process that is sent a kill signal is woken first, otherwise it would never receive the signal.
- `snitchd uninstall` and `./uninstall.sh` resume everything first, so nothing stays frozen.
- A process in the `T` (stopped) state that SnitchD did *not* pause is resumed by pressing `z`, without confirmation.

## Kill

```bash
snitchd kill 3120
```

1. SnitchD checks the target and prints `Send SIGTERM to 3120 (name)? [y/N]`.
2. On `y` it sends **`SIGTERM`**, a polite request to exit that lets the program save its data.
3. It waits up to **5 seconds**.
4. If the process is still running it asks `Send SIGKILL? [y/N]`. **`SIGKILL`** cannot be ignored but gives no chance to clean up, so it is only used if you agree.

In the dashboard press **k** and answer the same questions. If a signal was sent and the process is still alive after 5 seconds, a second dialog offers `SIGKILL`.

### What kill refuses

| Target | Why |
| --- | --- |
| PID 1 or lower | It is init, or would hit a whole process group. |
| snitchd itself or the shell that started it | Safety. |
| A zombie | Already dead. SnitchD tells you which parent to end instead. |
| A process owned by another user | Unless you run as root. |
| A process that changed | The PID's start time is checked again before each signal, so a PID reused by a new program is never hit. |

Every action (and every cancelled one) is written to `events.csv` as rule `kill`.

## The Control screen

Press **F5**. Choose with `↑` `↓` and `Enter`, or press the letter.

<ShotFigure name="control" alt="Control screen listing sampling, take a sample, test alert, today's report, Telegram control, resume all paused and check the watchdog." caption="The Control screen" />

| Key | Action | What it does |
| --- | --- | --- |
| `o` | **Sampling** | Switch the regular checks on or off. Switching off asks first and resumes paused processes. Same as `snitchd install` / `uninstall`. |
| `n` | **Take a sample now** | Runs one sample and sends any alert that is due. |
| `t` | **Send a test alert** | Same as `snitchd test-alert`. |
| `r` | **Send today's report** | Asks first. Same as `snitchd report`. |
| `b` | **Telegram control** | Turns the bot service on or off (`snitchd bot install` / `uninstall`). |
| `u` | **Resume all paused** | Same as `snitchd resume all`. |
| `c` | **Check the watchdog** | Same as `snitchd health`. |

The right-hand column shows `now on` / `now off` for Sampling and Telegram control.

## Choosing between the options

| Situation | Best choice |
| --- | --- |
| A job is hogging the CPU but you want to keep it | **Pause**, resume later. |
| A program is stuck or leaking and you do not need it | **Kill** (`SIGTERM`, then maybe `SIGKILL`). |
| A zombie will not go away | End its **parent**. |
| You are not sure what it is | Open **Details** (`Enter`) first. |

Related: [Process Control Commands](/cli-reference/process-control), [Process Control Safeguards](/security/process-safeguards), [Pause and Resume a Process (tutorial)](/examples/pause-resume-process).
