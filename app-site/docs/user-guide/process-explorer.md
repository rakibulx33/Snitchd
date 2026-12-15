---
description: "The Processes screen: state boxes and table, sorting, filtering, searching, and what each process state means."
---

# Process Explorer

The **Processes** screen (`F3`) lists every process on the machine, grouped by state.

<ShotFigure name="processes" alt="Processes screen with boxes for running, sleeping, idle and stopped or zombie processes." caption="State boxes: running, sleeping, idle and stopped/zombie" />

## Process states

| State | Letter | Meaning |
| --- | --- | --- |
| Running | `R` | Using a CPU or ready to. |
| Sleeping | `S` | Waiting for something (input, a timer). Most processes. |
| Disk wait | `D` | Waiting for disk or other uninterruptible I/O. Cannot be interrupted by signals. |
| Stopped / paused | `T` | Stopped by a signal, for example by `snitchd pause`. |
| Idle | `I` | Idle kernel threads. |
| Zombie | `Z` | Finished, but the parent has not collected its exit status. |

## Two views

Press `v` to switch.

- **State boxes** (needs a terminal of at least 112 x 24): one box each for *Running / Active*, *Sleeping*, *Idle / Kernel* and *Stopped / Zombie / Alert*. Each box shows its process count, CPU and RAM and holds one card per process (`PID name`, CPU %, memory, state). Cards in the last box have action labels such as `[KILL]`, `[RESUME]` and `[REAP]`.
- **Table**: a single list, used automatically on smaller terminals.

## Selecting and acting

| Key | Action |
| --- | --- |
| `↑` `↓`, `PgUp`, `PgDn` | Move through cards or rows. |
| `Tab` / `Shift-Tab` | In the box view, jump to the next or previous box. |
| `Enter` | Open [process details](/user-guide/process-tree). |
| `k` | [Kill](/user-guide/process-control) (asks first). On a zombie, offers to send `SIGTERM` to its **parent**. |
| `z` | [Pause or resume](/user-guide/process-control). |

## Sort, filter, search

| Key | Choices |
| --- | --- |
| `s` | Sort order cycles **CPU → memory → PID → name**. |
| `f` | Filter cycles **all → mine → zombies → orphans → paused**. |
| `/` | Type part of a name, or a PID. `Enter` applies, `Esc` cancels. |

`Esc` on the Live screen clears the search and filter. The context line shows the current `show:` filter and `sort:` order.

## From the command line

The same data is available without the dashboard:

```bash
snitchd top --mem 10     # the ten biggest by memory
snitchd top --cpu 10     # the ten busiest by CPU
snitchd zombies          # zombies with their parents
snitchd orphans          # likely orphans
snitchd tree             # the process tree
```

## Odd process names

A process chooses its own name, so it may contain spaces, brackets, or control characters. SnitchD reads names safely (including names with `)` in them) and replaces control characters with spaces before showing or logging them, so a hostile name cannot corrupt the screen or the CSV files.

Next: [Process Tree](/user-guide/process-tree)
