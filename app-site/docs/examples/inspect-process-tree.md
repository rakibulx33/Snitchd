---
description: Tutorial 5. Trace a mysterious process back to its parent with snitchd tree and the Details screen.
---

# Inspect a Process Tree

## Objective

Find out **who started** a process, so you act on the right one.

## Prerequisites

SnitchD installed. A process to investigate (pick any from `snitchd top`).

## Steps

### 1. Pick a process

```bash
snitchd top --mem 5
```

Note the PID of one that looks interesting, for example `950`.

### 2. Print its subtree

```bash
snitchd tree 950
```

This prints the process and everything it started, indented by level. Each line is `PID name [state]`.

### 3. Find its parent

The subtree does not show the parent, so open the **Details** screen:

```bash
snitchd dashboard
```

On Live, move to the process with the arrow keys and press `Enter`. The **Parent** line shows the parent PID and name, and **Command line** shows exactly how it was started. Press `←` to go back, then `q` to quit.

<ShotFigure name="details" alt="Details screen showing parent, memory, command line and process tree for one process." caption="Details: parent, command line and tree" />

### 4. Look at the parent's tree

```bash
snitchd tree 1       # use the parent PID you found instead of 1
```

Replace `1` with the parent PID you found. This shows siblings and the whole family.

### 5. Decide

| What you find | What to do |
| --- | --- |
| The parent is a service you recognize | Restart that service rather than killing the child. |
| The parent is `systemd` or PID 1, and it has a terminal | It is an [orphan](/user-guide/orphan-processes): a closed terminal left it behind. Pause or kill it. |
| Children are `[Z]` | A [zombie](/user-guide/zombie-processes) problem in the parent. |

## Tips

- `snitchd tree` with no number prints everything; it is long, so pipe it: `snitchd tree | less`.
- `snitchd tree 99999999` (a PID that does not exist) answers `snitchd: no such process: 99999999`.

Related: [Process Tree](/user-guide/process-tree).
