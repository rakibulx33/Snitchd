---
description: Tutorial 8. Preview, send and schedule the daily report, and change the hour it is sent.
---

# Generate or View Daily Reports

## Objective

Preview today's report, send it to yourself, and choose when it arrives.

## Prerequisites

SnitchD with at least one sample today. For sending: a working [Telegram](/notifications/telegram-bot-setup) or [email](/notifications/email-setup) setup.

## Steps

### 1. Preview it

```bash
snitchd report --dry-run
```

`--dry-run` prints the report with a `[dry-run]` prefix and sends nothing. Illustrative output:

```text
[dry-run] snitchd daily report · myhost · 15 Dec 2026

Memory       avg 64.2% used · peak 81.5% at 14:20
CPU          avg 12.3% · peak 94.0% at 12:55
Procs        1 zombie seen
Alerts       3 sent (cpu_high ×1, ram_hog ×1, zombie ×1)

Most wanted: search-index — top RAM user in 210 of 288 samples.
Your PC says: "I'm fine. Mostly."
```

### 2. View it in the dashboard

Open `snitchd dashboard` and press `6`.

### 3. Send it now

```bash
snitchd report
```

Check Telegram or your inbox. If it fails you get `the report was built but could not be sent`.

### 4. Choose the hour

The automatic report is sent once a day after `DAILY_REPORT_HOUR` (default 21):

```bash
echo 8 | snitchd config set DAILY_REPORT_HOUR
```

Now it is sent at the first sample after 08:00.

### 5. Check when it last went out

```bash
cat ~/.local/state/snitchd/last_report
```

This holds the date of the last successful automatic report.

## What you should see

One message per day with memory, CPU, zombies and alert counts.

## Good to know

- If the machine was off at report time, the next sample sends the report (and yesterday's, if it was missed and has samples).
- A failed send is retried at the next sample.
- Running `snitchd report` by hand does not stop the automatic one.

## Troubleshooting

| Problem | Fix |
| --- | --- |
| `No samples were recorded on this day` | Run `snitchd sample`, or check [Scheduling Failures](/troubleshooting/scheduling). |
| No report arrives | Run `snitchd test-alert` to test delivery. |

Related: [Daily Reports](/user-guide/daily-reports).
