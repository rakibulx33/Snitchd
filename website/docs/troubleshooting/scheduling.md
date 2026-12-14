---
description: "Fix sampling that is off, stale or erratic: cron, systemd timer, locks, intervals and sleeping machines."
---

# Scheduling Failures

Sampling is what makes SnitchD useful, so check it first:

```bash
snitchd health
```

## `stale: sampling is off`

**Symptoms:** `stale: sampling is off (snitchd install)`; dashboard banner `[!] OFF`.
**Cause:** No cron line tagged `# snitchd-sample`, and no enabled systemd timer.
**Diagnose:** `crontab -l | grep snitchd-sample`
**Solution:** `snitchd install`
**Prevention:** Do not run `snitchd uninstall` unless you mean to; that switches sampling off.

## `stale: no sample yet`

**Cause:** Sampling was just switched on and nothing has run yet.
**Solution:** Wait one interval, or run `snitchd sample` now.

## `stale: last sample N minutes ago`

**Cause:** The scheduler stopped, the machine was off, or runs are failing.
**Diagnose:**

```bash
tail -n 20 ~/.local/state/snitchd/cron.log
systemctl status cron
snitchd sample; snitchd health
```

| Finding | Fix |
| --- | --- |
| `cron.log` shows an error | Fix what it names (a missing tool, broken config). |
| `cron` service stopped | Start it, for example `sudo systemctl start cron`. |
| Manual sample works, scheduled ones do not | The crontab line was removed or changed: `snitchd install`. |
| Manual sample fails | Read its message; see [Permissions](/troubleshooting/permissions). |

"Stale" means the newest sample is older than **three sample intervals**.

## The cron line exists but nothing runs

- Check the cron service is running (`systemctl status cron`, or `service cron status`).
- Check the path in the line still exists: `crontab -l | grep snitchd-sample`. The line points at `~/.local/share/snitchd/bin/snitchd`. If you moved or removed the installation, run `./install.sh` again.
- Check `cron.log` for output.

## `flock not found`

**Symptoms:** `flock not found (install the util-linux package)`.
**Solution:** `sudo apt install util-linux`.

## Samples seem to be skipped

**Cause:** A sample takes the lock `~/.local/state/snitchd/lock`. If a previous run is still going, the new one exits silently (by design).
**Diagnose:** Long runs are unusual (a sample takes about 2 seconds). A very slow machine or a hung `df` on a dead network mount could stretch it; only local disks are checked, with a 5-second limit.

## Both cron and a systemd timer are active

**Cause:** Both were set up. Use one.
**Solution:** `snitchd install` never adds cron if the timer is enabled. To switch to the timer: `snitchd uninstall` first, then enable the timer. See [sampling commands](/cli-reference/sampling#using-a-systemd-user-timer-instead-of-cron). To go back to cron: `systemctl --user disable --now snitchd.timer`, then `snitchd install`.

## The systemd timer does not fire

**Diagnose:**

```bash
systemctl --user list-timers | grep snitchd
systemctl --user status snitchd.service
journalctl --user -u snitchd.service -n 20
```

**Cause:** The timer is not enabled, or the unit files are missing from `~/.config/systemd/user/`.
**Solution:** Copy `snitchd.service` and `snitchd.timer` there and run `systemctl --user enable --now snitchd.timer`. On a server also `loginctl enable-linger`.

## I changed `SAMPLE_INTERVAL_MIN` but the schedule did not

**Cause:** The change only updates the schedule when sampling is **on** at that moment.
**Solution:** Run `snitchd install` to rewrite the cron line or timer.

## Gaps in the data

A laptop that sleeps takes no samples. SnitchD treats data older than two intervals as "not the previous sample", so a wake-up never triggers a false two-in-a-row alert.

## Wrong times in the CSV files

Timestamps use the machine's local time. Check `date` and the time zone.

## Get told when sampling stops

Enable [heartbeat notifications](/notifications/heartbeat-notifications) so silence does not go unnoticed.
