---
description: "Reference for sample, install, uninstall and health: how scheduled sampling is created, removed and checked."
---

# Sampling Commands

## sample

**Syntax:** `snitchd sample`

**Description:** One full cycle: take the lock, collect, append to the CSV files, check the rules, send the daily report if due, ping the heartbeat, trim logs. This is what cron runs.

**Arguments:** none.

**Example:**

```bash
snitchd sample
```

**Expected behavior:** Prints **nothing** when it works. It takes about 2 seconds. If another sample is still running it exits immediately without doing anything (the lock is held). It needs `flock` (`util-linux`). If an alert fires and no channel is configured, a note appears on standard error: `snitchd: no notification channel is set up ...`.

**Related:** [How SnitchD Works](/getting-started/how-it-works), `health`.

## install

**Syntax:** `snitchd install`

**Description:** Switches regular sampling on by adding one cron line, using your `SAMPLE_INTERVAL_MIN`. Safe to run repeatedly: it first removes its own earlier line.

**Example and output:**

```bash
snitchd install
```

```text
installed: snitchd samples every 5 minutes (cron). Logs: /home/you/.local/state/snitchd
```

The cron line written is:

```text
*/5 * * * * "/home/you/.local/share/snitchd/bin/snitchd" sample >> "/home/you/.local/state/snitchd/cron.log" 2>&1 # snitchd-sample
```

**Behavior:**

- If the **systemd timer** `snitchd.timer` is already enabled for your user, it updates the timer's `OnUnitActiveSec` to your interval, reloads and restarts it, and prints `snitchd samples every 5 minutes (systemd timer). Logs: ...`. It never adds a second (cron) sampler beside it.
- Without `crontab` and without the timer it stops with `crontab not found. Install cron, or use the systemd timer in systemd/.`

### Using a systemd user timer instead of cron

Use **either** cron **or** the timer, not both:

```bash
snitchd uninstall
mkdir -p ~/.config/systemd/user
cp ~/.local/share/snitchd/systemd/snitchd.service ~/.local/share/snitchd/systemd/snitchd.timer ~/.config/systemd/user/
systemctl --user enable --now snitchd.timer
```

The shipped timer runs 1 minute after boot and then 5 minutes after each run, and does not pile up missed runs.

## uninstall

**Syntax:** `snitchd uninstall`

**Description:** Switches sampling **off**, keeping the program, config and logs. It first resumes every process SnitchD paused, because without sampling nobody would remember them.

**Output:**

```text
removed the snitchd cron job (your logs in /home/you/.local/state/snitchd are kept)
```

With the systemd timer it prints `switched off the snitchd systemd timer`. Not to be confused with `./uninstall.sh`, which removes the program; see [Uninstallation](/installation/uninstallation).

## health

**Syntax:** `snitchd health`

**Description:** Checks that sampling is on and recent. Suitable for scripts: the exit status is `0` when healthy and `1` when stale.

**Output:**

| Output | Exit |
| --- | --- |
| `ok: last sample 42 seconds ago` | 0 |
| `stale: last sample 17 minutes ago` | 1 |
| `stale: sampling is off (snitchd install)` | 1 |
| `stale: no sample yet` | 1 |

"Stale" means the newest sample is older than **three** sample intervals. Example for a script:

```bash
snitchd health || echo "snitchd needs attention"
```

**Related:** [Heartbeat Notifications](/notifications/heartbeat-notifications), [Scheduling Failures](/troubleshooting/scheduling).
