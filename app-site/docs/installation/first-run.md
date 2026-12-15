---
description: Open the dashboard for the first time, take a sample, and set up alerts.
---

# First Run

**Objective:** look around the dashboard and decide whether to set up alerts.

## 1. Open the dashboard

```bash
snitchd dashboard
```

The dashboard fills your terminal. Use **F1 to F5** (or **1 to 5**) to switch between Live, History, Processes, Settings and Control. Press **h** for help and **q** to quit from the Live screen.

<ShotFigure name="live" alt="The Live screen of the dashboard on first launch." caption="The Live screen" />

If you see `window too small`, enlarge the terminal to at least 60 by 16.

## 2. Read the banner

The box under the title is your status line:

| Banner | Meaning |
| --- | --- |
| `[✓] STATUS: system healthy -- no active alerts (sampling on, bot off)` | Nothing is over a limit. (`[ok]` on terminals without UTF-8.) |
| `[!] ALERT: ...` | Something is over a limit right now (zombie, low memory, swap, CPU, disk, or a large process). |
| `[!] OFF: sampling is off, no alerts` | No cron job or timer. Press **F5**, then **o**, or run `snitchd install`. |
| `[!] ALERT: sampling is stale ...` | Samples stopped. Run `snitchd health`. |

## 3. Try a few things

- Press **F3** to see all processes grouped by state.
- Press **Enter** on a process to see its command line and tree, then **left arrow** to return.
- Press **F4** to see every setting.

None of these change anything. Only `k` (kill), `z` (pause) and the **F5 Control** actions do, and each asks first.

## 4. Take a first sample

Open **F5 Control** and press **n** ("Take a sample now"), or run `snitchd sample` in another terminal. Then open **F2 History**: it stays empty ("no alerts yet") until a rule fires.

## 5. Set up alerts (optional but recommended)

Without Telegram or email, SnitchD still records everything and shows alerts in the dashboard, but it cannot reach you when you are not looking. Set it up now:

1. [Telegram Bot Setup](/notifications/telegram-bot-setup) (about five minutes), or
2. [Email Setup](/notifications/email-setup).

Then verify with:

```bash
snitchd test-alert
```

## 6. Try the demo programs (optional)

If `gcc` was installed, the installer built three safe demo programs in `~/.local/share/snitchd/c/`. They help you see SnitchD react: `zombie_maker`, `orphan_maker` and `cpu_burner`. See [Find Zombie Processes](/examples/find-zombies).

Next: [User Guide](/user-guide/launching).
