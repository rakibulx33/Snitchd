---
description: Read a process tree with snitchd tree and the dashboard Details screen, including a process's command line.
---

# Process Tree

Every process except the first (PID 1) was started by another process, its **parent**. Drawn as a tree, this shows who started what, which is how you find out where a mystery process came from.

## From the command line

```bash
snitchd tree          # every process, starting from the roots
snitchd tree 880      # only the subtree under PID 880
```

Each line is `PID name [state]`, indented by two spaces per level (illustrative output):

```text
1 systemd [S]
  541 nginx [S]
    542 nginx [S]
  902 queue-worker [R]
    1400 thumbnailer [Z]
```

- A non-numeric argument prints `usage: snitchd tree [PID]`.
- An unknown PID prints `snitchd: no such process: PID` and exits with an error.
- Processes whose parent is not visible (or is `0`) are shown as roots.

## In the dashboard: Details

Select a process (Live or Processes) and press **Enter**.

<ShotFigure name="details" alt="Process details screen: name, state, user, parent, memory, threads, nice, start time, command line and process tree." caption="Details screen for one process" />

| Field | Meaning |
| --- | --- |
| **Name** | The process's own name (`comm`, up to 15 characters). |
| **State** | Running, sleeping, disk wait, paused, idle or zombie. |
| **User** | The account that owns it. |
| **Parent** | Parent PID and name. |
| **Memory** | Resident memory. |
| **Threads** | Number of threads. |
| **Nice** | Scheduling priority: higher means friendlier (lower priority). `0` is normal. |
| **Started** | How long ago it started. |
| **Command line** | The full command, with control characters replaced. |
| **Process tree** | The subtree under this process. |

On this screen `k` kills, `z` pauses, `↑` `↓` scroll and `←` goes back. If the process exits while you look, the screen says `This process is gone.`

## Reading a tree: three questions

1. **Who is the parent?** A parent of `1` or `systemd` for a program that used to run in a terminal suggests an [orphan](/user-guide/orphan-processes).
2. **Is anything under it a zombie (`[Z]`)?** Then the parent is not cleaning up its children. See [Zombie Processes](/user-guide/zombie-processes).
3. **What started the heavy process?** Kill or pause the *right* one: sometimes ending the parent is what you want, and sometimes it takes useful children with it.

Related: [Inspect a Process Tree (tutorial)](/examples/inspect-process-tree).
