---
description: "How SnitchD warns you when it stops sampling: the dashboard warning, the Telegram watchdog message and the outside heartbeat."
---

# Heartbeat Notifications

A monitor that quietly stops is worse than none. SnitchD has three layers that tell you when sampling has stopped, from closest to furthest from the machine.

## Layer 1: `snitchd health` and the dashboard

```bash
snitchd health
```

| Output | Meaning |
| --- | --- |
| `ok: last sample 42 seconds ago` | Healthy. |
| `stale: last sample 17 minutes ago` | The newest sample is older than **three intervals**. Exit status is non-zero. |
| `stale: sampling is off (snitchd install)` | No cron job or timer. |
| `stale: no sample yet` | Nothing has been recorded. |

The dashboard shows the same condition in its status box as `sampling is stale: no recent sample (F5 Control -> Check the watchdog)`, and `snitchd status` prints `WARNING   sampling is stale (snitchd health)`.

## Layer 2: the Telegram watchdog message

If the Telegram bot is running it checks on every loop. When it sees stale sampling it does **not** alarm immediately: it first records the moment, and warns only if sampling is **still stale one full interval later** (so a laptop waking from sleep is not an emergency). The warning is sent once per cool-down:

```text
snitchd · myhost · 14:35
snitchd stopped sampling: the last sample is 23 minutes old.
Check: snitchd status
```

This needs `snitchd bot install` and a working Telegram setup. Without the bot and without a heartbeat URL, you only notice that sampling stopped when you look.

## Layer 3: an outside heartbeat

The bot cannot warn you if the whole machine is off. For that, set `HEARTBEAT_URL`: after each sample SnitchD pings an outside service, and the **service** alerts you when pings stop. See [Heartbeat Configuration](/configuration/heartbeat).

## Setting it all up

1. `snitchd bot install` (Layer 2).
2. Create a check at a heartbeat service and save its URL with `snitchd config set HEARTBEAT_URL` (Layer 3).
3. Test Layer 1 any time with `snitchd health`.

## When you get the warning

Go to [Scheduling Failures](/troubleshooting/scheduling). The usual causes are a stopped `cron` service, a removed crontab line, or a broken config file.
