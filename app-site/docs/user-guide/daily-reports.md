---
description: What the daily report contains, when it is sent, and how to preview, send or view it on demand.
---

# Daily Reports

Once a day SnitchD sends a short summary built from that day's CSV rows. It is a quick way to see how the machine did without opening the dashboard.

## What it looks like

```text
snitchd daily report · myhost · 15 Dec 2026

Memory       avg 64.2% used · peak 81.5% at 14:20
CPU          avg 12.3% · peak 94.0% at 12:55
Procs        1 zombie seen
Alerts       3 sent (cpu_high ×1, ram_hog ×1, zombie ×1)

Most wanted: search-index — top RAM user in 210 of 288 samples.
Your PC says: "I'm fine. Mostly."
```

(Illustrative values; the layout comes from the report code.)

| Line | Meaning |
| --- | --- |
| **Memory** | Average used % over the day, and the peak with the time it happened (used % = `100 - available %`). |
| **CPU** | Average CPU %, and the peak with its time. |
| **Procs** | Distinct zombie PIDs seen in events. |
| **Alerts** | Alerts actually **sent** (`notified = 1`), with a count per rule. |
| **Paused** | Only appears if something is paused right now. |
| **Most wanted** | The process that was the top RAM user in the most samples. |
| last line | A light closing line, one of four, chosen by day of the year. |

If no samples exist for the day, the report says `No samples were recorded on this day. Is snitchd installed? (snitchd install)`.

## When it is sent

At the end of every sample, SnitchD checks the hour. After `DAILY_REPORT_HOUR` (default **21**, meaning 9 PM) it sends the report **once per day**. The date of the last successful send is stored in `~/.local/state/snitchd/last_report`.

- The date is saved **only after a successful send**, so a failed send (no internet) is retried at the next sample.
- If yesterday's report was never sent (the machine was off before midnight), it is sent first, provided yesterday has samples.

Change the hour in [Settings](/user-guide/settings) or with `snitchd config set DAILY_REPORT_HOUR`.

## Preview without sending

```bash
snitchd report --dry-run
```

Prints today's report on screen, prefixed with `[dry-run]`, and sends nothing.

## Send it now

```bash
snitchd report
```

Sends today's report to every enabled channel. If delivery fails it prints `the report was built but could not be sent`. Note that this does not change `last_report`, so the automatic report will still be sent later.

## In the dashboard

Press **6** for the **Report** screen, which shows today's report. Press **r** there (or choose "Send today's report" on the Control screen) and confirm to send it.

## Requirements

Sending needs a working Telegram or email setup: see [Notification Overview](/notifications/overview). Building the report needs at least one sample today and uses GNU `date`.

Related: [Daily Reports (tutorial)](/examples/daily-reports), [`report` command](/cli-reference/reports).
