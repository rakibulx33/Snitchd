---
description: Reference for ALERT_COOLDOWN_MIN, SAMPLE_INTERVAL_MIN and DAILY_REPORT_HOUR, and how cool-downs work.
---

# Cooldown Settings

Three settings control *when* things happen. They appear together as **Timing** on the Settings screen.

## `ALERT_COOLDOWN_MIN`

| | |
| --- | --- |
| **Purpose** | The same alert is sent at most once per this many minutes. |
| **Default** | `60` |
| **Accepted** | Whole number, up to 7 digits. `0` turns the cool-down off. |

```bash
echo 120 | snitchd config set ALERT_COOLDOWN_MIN
```

### How the cool-down works

- Each rule has its own marker file in `~/.local/state/snitchd/cooldown/<rule>`. Its modification time is when that rule last alerted.
- If a rule fires while its marker is newer than the cool-down, **no message is sent**, but the event is still written to `events.csv` (with `notified` = `0`).
- The marker is touched **only after a successful send**. If the send fails (no internet), the next sample tries again while the problem lasts.
- With `0`, every sample that breaks a rule sends a message.

To force an alert to be allowed again, delete its marker:

```bash
rm ~/.local/state/snitchd/cooldown/low_memory
```

The rule names are `low_memory`, `swap_pressure`, `cpu_high`, `ram_hog`, `disk_full`, `zombie`, `leftover` and `watchdog`.

**Common mistakes.** Setting `0` on a machine that stays over a limit: you will get a message every sample. Expecting a long cool-down to hide the event in History: it is still logged (shown as `x3; sent 1`).

## `SAMPLE_INTERVAL_MIN`

| | |
| --- | --- |
| **Purpose** | How often cron (or the timer) runs `snitchd sample`. |
| **Default** | `5` |
| **Accepted** | Whole number 1 to 59 |

```bash
echo 2 | snitchd config set SAMPLE_INTERVAL_MIN
```

**Explanation.** Saving it rewrites the cron line (`*/2 * * * *`) or the systemd timer's `OnUnitActiveSec` when sampling is on, then confirms with the new schedule. It also defines "stale": `snitchd health` fails when the newest sample is older than **three intervals**, and "fresh" data for two-sample rules means within two intervals.

**Common mistakes.** Setting `60` or more (the limit is 59); expecting a change without sampling being on (run `snitchd install` first).

## `DAILY_REPORT_HOUR`

| | |
| --- | --- |
| **Purpose** | The daily summary is sent once after this hour. |
| **Default** | `21` (9 PM) |
| **Accepted** | Whole number 0 to 23 |

```bash
echo 8 | snitchd config set DAILY_REPORT_HOUR
```

**Explanation.** Checked at the end of each sample, so the report goes out at the first sample after that hour. See [Daily Reports](/user-guide/daily-reports).

**Common mistakes.** Using `24` or a 12-hour value such as `9pm`.

Related: [Cooldowns (notifications)](/notifications/cooldowns).
