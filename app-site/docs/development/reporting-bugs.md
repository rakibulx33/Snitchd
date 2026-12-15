---
description: How to report a SnitchD bug or documentation error with the right information, without leaking secrets.
---

# Reporting Bugs

A good report lets someone reproduce the problem. Please open an issue on the repository: <https://github.com/rakibulx33/Snitchd/issues>.

::: warning Remove secrets first
Never paste your bot token, chat id, email address or heartbeat URL. `snitchd config get` is safe because it shows secrets only as `set` / `not set`, but check anything else you paste. Do not post exploit details for a security problem in a public issue; see [Security Overview](/security/overview#reporting-a-security-problem).
:::

## What to include

Run these and paste the output:

```bash
snitchd --version
snitchd health
snitchd config get
uname -sr
bash --version | head -1
tail -n 20 ~/.local/state/snitchd/cron.log
```

Then add:

1. **What you expected** and **what happened instead**.
2. **Steps to reproduce**, as exact commands.
3. **Your environment**: distribution and version, how you installed (cron or systemd timer), whether the Telegram bot is running (`systemctl --user is-active snitchd-bot`).
4. **Terminal size** and `echo $TERM`, for dashboard problems (`stty size`).
5. A **screenshot** for display glitches (it may show process names; hide anything private).

## Where to look first

[Troubleshooting](/troubleshooting/) solves most problems, and [Troubleshoot a Failed Monitoring Setup](/examples/troubleshoot-setup) walks through a diagnosis.

## Reporting a documentation error

Every page has **Edit this page on GitHub** at the bottom. If a page disagrees with the program, say which page, what it states, and what the program does (with the command and output).

## Feature requests

Describe the problem you want to solve rather than only the solution, and say how you would use it.
