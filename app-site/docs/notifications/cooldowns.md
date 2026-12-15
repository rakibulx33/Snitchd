---
description: How alert cool-downs keep your notifications calm, with a worked timeline and how to reset one.
---

# Cooldowns

A **cool-down** stops SnitchD from sending the same alert again and again while a problem lasts. Without it, a machine low on memory would message you every five minutes.

## The rule

> The same alert is sent at most once per `ALERT_COOLDOWN_MIN` minutes (default **60**).

"The same alert" means the same **rule** (for example `low_memory`). Different rules have independent cool-downs: a `zombie` alert does not silence `cpu_high`.

## A worked timeline

Settings: sampling every 5 minutes, cool-down 60 minutes. Memory stays low for 2 hours.

| Time | What happens | Message sent? | `events.csv` row |
| --- | --- | --- | --- |
| 10:00 | Memory drops below the limit. | **Yes** | `notified=1` |
| 10:05 to 11:00 | Still low. | No (cool-down) | `notified=0` each |
| 11:05 | Still low, cool-down over. | **Yes** | `notified=1` |
| 12:05 | Still low. | **Yes** | `notified=1` |

In History this shows up as a grouped line such as `... (x25; sent 3)`.

## What a failed send does

The cool-down starts **only after a successful send**. If your internet is down at 10:00, no marker is written, so SnitchD tries again at 10:05, 10:10 and so on, until a message gets through.

## Under the hood

Each rule has an empty marker file `~/.local/state/snitchd/cooldown/<rule>`. Its modification time is when the rule last alerted.

## Resetting one

```bash
rm ~/.local/state/snitchd/cooldown/zombie
```

The next sample may alert again at once if the problem still exists.

## Turning cool-downs off

```bash
echo 0 | snitchd config set ALERT_COOLDOWN_MIN
```

Every sample that breaks a rule will then send a message. This is useful for testing, rarely for real use.

## Not affected by cool-down

- The **daily report** is limited by its own once-per-day record.
- Telegram **replies** to your commands are always sent.
- The **watchdog** warning has its own marker (`cooldown/watchdog`) and the same cool-down length.

Settings reference: [Cooldown Settings](/configuration/cooldown-settings).
