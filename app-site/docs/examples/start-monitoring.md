---
description: Tutorial 1. Install SnitchD, confirm that it is sampling, and look at your machine for the first time.
---

# Start Monitoring a Linux Machine

## Objective

Go from nothing to a machine that SnitchD samples every five minutes, and confirm it works.

## Prerequisites

A Linux machine with `git`, `curl`, `cron` and `gawk` (see [Prerequisites](/installation/prerequisites)).

## Steps

### 1. Download and install

```bash
git clone https://github.com/rakibulx33/Snitchd.git
cd Snitchd
./install.sh
```

- `git clone` copies the project; `cd Snitchd` enters it.
- `./install.sh` copies the program under `~/.local/share/snitchd`, creates `~/.config/snitchd/snitchd.conf` (mode `600`) and adds a cron job.

### 2. Make sure the command is found

```bash
snitchd --version
```

You should see `snitchd 2.2.0`. If the shell says `command not found`, run `export PATH="$HOME/.local/bin:$PATH"` and try again (the installer printed a note about this).

### 3. Take a sample now

```bash
snitchd sample
snitchd health
```

`sample` prints nothing when it works. `health` should answer `ok: last sample N seconds ago`.

### 4. See the summary

```bash
snitchd status
```

This prints one screen: memory, swap, CPU, process counts, disk, top processes and recent alerts.

### 5. Open the dashboard

```bash
snitchd dashboard
```

Look at the status box: `[✓] STATUS: system healthy -- no active alerts (sampling on, bot off)`. Press `F3`, then `F4`, then `F1`. Press `q` to quit.

## What you should see

- A cron line: `crontab -l | grep snitchd-sample`.
- Three growing files after a few minutes: `ls ~/.local/state/snitchd/` lists `memory.csv`, `cpu.csv`, `procs.csv`.
- A healthy dashboard.

## Troubleshooting

| Problem | Fix |
| --- | --- |
| `missing tools: ...` during install | Install them: `sudo apt install util-linux curl gawk findutils`. |
| `health` says `sampling is off` | `snitchd install` to add the schedule. |
| `health` says `stale` | See [Scheduling Failures](/troubleshooting/scheduling). |

## Next

[Configure Telegram alerts](/examples/telegram-alerts) so that problems reach you.
