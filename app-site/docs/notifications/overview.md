---
description: "How SnitchD notifies you: channels, what gets sent, how delivery and retries work, and where to start."
---

# Notification Overview

SnitchD can reach you in two ways: **Telegram** and **email**. You can use either, both, or neither (it then still records everything and shows alerts in the dashboard).

## Choosing a channel

| | Telegram | Email |
| --- | --- | --- |
| Setup effort | About five minutes, one script | Needs a working `msmtp` setup |
| Needs | `curl`, a bot token, your chat id (and `python3` for setup and control) | `msmtp`, an address |
| Action buttons | Yes (Pause / Kill / Keep, End parent / Ignore) with the bot running | No |
| Control from your phone | Yes, with the bot | No |
| Settings | `TELEGRAM_ENABLED`, `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID` | `EMAIL_ENABLED`, `EMAIL_TO` |

Telegram is the better fit if you want to act on an alert. Email is fine for a quiet record.

## What gets sent

| Message | When |
| --- | --- |
| **Alerts** | A rule broke its limit and is not in its cool-down. See [Alert Types](/notifications/alert-types). |
| **Daily report** | Once a day after `DAILY_REPORT_HOUR`. See [Daily Reports](/user-guide/daily-reports). |
| **Test alert** | When you run `snitchd test-alert`. |
| **Watchdog warning** | The Telegram bot notices sampling stopped. See [Heartbeat Notifications](/notifications/heartbeat-notifications). |
| **Config warning** | The bot finds the config file broken (one message, last good settings keep working). |
| **Bot replies** | Answers to your commands and button presses. |

Every alert starts with a header line:

```text
snitchd · myhost · 14:35
```

## How delivery works

1. SnitchD builds the message text (Telegram messages are cut at 4000 characters).
2. It sends to every channel that is ready. Telegram counts as delivered only on an **HTTP 200** answer from Telegram; email only if `msmtp` exits successfully.
3. The message counts as delivered if **at least one** channel succeeded.
4. If nothing was delivered, the alert is retried at the next sample while the problem lasts, and the cool-down is **not** started. See [Cooldowns](/notifications/cooldowns).

## Verify your setup

```bash
snitchd test-alert
```

- On success: `test alert sent`
- On failure: `test alert failed. Check TELEGRAM_BOT_TOKEN, TELEGRAM_CHAT_ID and your internet (or msmtp for email).`

While the bot service is running, the test message also carries a **Test button**; pressing it replies `Buttons work.`

## Start here

1. [Telegram Bot Setup](/notifications/telegram-bot-setup)
2. [Telegram Chat Configuration](/notifications/telegram-chat)
3. [Email Setup](/notifications/email-setup)

Missing messages? See [Missing Notifications](/troubleshooting/notifications).
