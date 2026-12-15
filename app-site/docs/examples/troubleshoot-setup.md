---
description: Tutorial 10. A step-by-step diagnosis for a SnitchD setup that is not sampling or not alerting.
---

# Troubleshoot a Failed Monitoring Setup

## Objective

Find out *why* SnitchD is not sampling or not alerting, using a fixed order of checks.

## Prerequisites

A terminal on the affected machine. No sudo is needed for the checks.

## Steps

Work down the list. Stop at the first thing that is wrong.

### 1. Does the command run?

```bash
snitchd --version
```

- `command not found`: add `~/.local/bin` to `PATH` ([how](/troubleshooting/permissions)).
- `config file ... can be read by other users`: `chmod 600 ~/.config/snitchd/snitchd.conf`.
- `config: X must be a number`: fix that line in the config file.

### 2. Is sampling on and recent?

```bash
snitchd health
```

| Answer | Go to |
| --- | --- |
| `ok: ...` | Sampling works. Skip to step 5. |
| `stale: sampling is off` | Step 3. |
| `stale: no sample yet` or `stale: last sample N minutes ago` | Step 4. |

### 3. Switch sampling on

```bash
snitchd install
crontab -l | grep snitchd-sample
```

You should see one line. If `crontab` is missing, install `cron` or use the [systemd timer](/cli-reference/sampling#using-a-systemd-user-timer-instead-of-cron).

### 4. Why are no samples arriving?

```bash
tail -n 20 ~/.local/state/snitchd/cron.log      # errors from scheduled runs
systemctl status cron                            # is the cron service running?
snitchd sample; snitchd health                   # does a manual sample work?
```

- A message in `cron.log` usually names the problem (a missing tool, a broken config).
- If a manual sample works but scheduled ones do not, cron is stopped or your crontab was changed.
- If `flock` is missing: `sudo apt install util-linux`.

### 5. Do alerts arrive?

```bash
snitchd test-alert
snitchd config get | grep -E 'TELEGRAM|EMAIL'
```

- `TELEGRAM_BOT_TOKEN=not set`: run the [Telegram setup](/notifications/telegram-bot-setup).
- `TELEGRAM_ENABLED=0` or `EMAIL_ENABLED=0`: switch the channel on.
- Telegram still silent: you must have messaged your bot first, and the chat id must be yours.
- Email: test `msmtp` by itself.

### 6. Is an alert being held back?

Open History (`F2`). Events with `x3; sent 1` mean the cool-down is suppressing repeats. Check the markers:

```bash
ls -l ~/.local/state/snitchd/cooldown/
```

### 7. Does the bot answer?

```bash
systemctl --user status snitchd-bot
journalctl --user -u snitchd-bot -n 30
```

## What you should see

After the fixes: `snitchd health` prints `ok`, and `snitchd test-alert` prints `test alert sent`.

## Still stuck?

Read the matching page: [Installation](/troubleshooting/installation), [Permissions](/troubleshooting/permissions), [Notifications](/troubleshooting/notifications), [Dashboard](/troubleshooting/dashboard), [Scheduling](/troubleshooting/scheduling). Then [report a bug](/development/reporting-bugs) with the outputs above.
