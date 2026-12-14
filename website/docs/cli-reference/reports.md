---
description: "Reference for report and test-alert: building, previewing and sending reports and test notifications."
---

# Report and Alert Commands

## report

**Syntax:** `snitchd report [--dry-run]`

**Description:** Builds today's summary from the CSV files and sends it to every enabled channel.

**Arguments:**

| Argument | Meaning |
| --- | --- |
| *(none)* | Build and send. |
| `--dry-run` | Print the report on screen, prefixed with `[dry-run]`, and send nothing. |

Any other argument prints `usage: snitchd report [--dry-run]`.

**Examples:**

```bash
snitchd report --dry-run
snitchd report
```

**Expected behavior:** With samples today, prints (dry run) or sends a report like the one on [Daily Reports](/user-guide/daily-reports). With none, the report says `No samples were recorded on this day. Is snitchd installed? (snitchd install)`. If delivery fails: `the report was built but could not be sent`. Running it manually does **not** mark the day as reported, so the automatic report still comes.

**Related:** [Daily Reports](/user-guide/daily-reports).

## test-alert

**Syntax:** `snitchd test-alert`

**Description:** Sends a test message to check that Telegram and/or email work.

**Arguments:** none.

**Example:**

```bash
snitchd test-alert
```

**Expected output:** `test alert sent` on success, otherwise `test alert failed. Check TELEGRAM_BOT_TOKEN, TELEGRAM_CHAT_ID and your internet (or msmtp for email).` and exit status 1.

The message reads:

```text
snitchd · myhost · 14:35
TEST ALERT
If you can read this, snitchd notifications work.
```

followed by one more line: with the bot running, a **Test button** (pressing it answers `Buttons work.`) and the sentence `Press the button to check that Telegram control works.`; with Telegram ready but the bot not running, `No button: the bot service is not running (snitchd bot install).`

**Related:** [Notification Overview](/notifications/overview), [Missing Notifications](/troubleshooting/notifications).
