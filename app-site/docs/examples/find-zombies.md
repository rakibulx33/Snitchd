---
description: Tutorial 4. Create a harmless zombie with the demo program, find it, and understand why only its parent can remove it.
---

# Find Zombie Processes

## Objective

See a zombie process, identify its parent, and learn how to clear it.

## Prerequisites

SnitchD installed. For the safe demo, `gcc` must have been available at install time (the installer builds `zombie_maker`).

## Steps

### 1. Create a zombie (demo)

```bash
~/.local/share/snitchd/c/zombie_maker 120 &
```

The program forks a child that exits at once while the parent sleeps for 120 seconds **without** calling `wait()`. It prints a line like `parent 4812 sleeping 120s without wait() (child 4813 is zombie)`. The `&` runs it in the background so you keep your prompt.

### 2. List zombies

```bash
snitchd zombies
```

Illustrative output:

```text
PID      PPID     COMM               PARENT
4813     4812     zombie_maker       zombie_maker
```

`PID` is the zombie, `PPID` its parent. The parent is the one to deal with.

### 3. Draw its place in the tree

```bash
snitchd tree 4812
```

```text
4812 zombie_maker [S]
  4813 zombie_maker [Z]
```

`[Z]` marks the zombie.

### 4. See it in the dashboard

```bash
snitchd dashboard
```

The status box turns orange: `zombie pid 4813 (zombie_maker), parent 4812 (zombie_maker)`. Press `F3` and find the card in the *Stopped / Zombie / Alert* box labeled `[REAP]`.

### 5. Try to kill the zombie

```bash
snitchd kill 4813
```

SnitchD refuses and explains: the zombie is already dead, so end its parent:

```text
snitchd: pid 4813 (zombie_maker) is a zombie. It is already dead, so killing it does nothing. Kill its parent instead: pid 4812 (zombie_maker)  ->  snitchd kill 4812
```

### 6. Clear it

```bash
snitchd kill 4812
```

Answer `y`. The parent ends, and the kernel's init process clears the zombie. Check with `snitchd zombies`: `no zombie processes`.

### 7. The alert

If you leave the demo running through two samples, SnitchD sends a `ZOMBIE SPOTTED` alert (a zombie must be seen **twice in a row**). With the Telegram bot on, it has **End parent** and **Ignore** buttons.

## Troubleshooting

| Problem | Fix |
| --- | --- |
| `zombie_maker: No such file` | The installer found no `gcc`. Install it (`sudo apt install gcc`) and re-run `./install.sh`. |
| `snitchd zombies` says none | The demo already exited, or it was reaped. Start it again with a longer time. |
| Real zombies keep coming back | Their parent has a bug; restart that service. |

Related: [Zombie Processes](/user-guide/zombie-processes).
