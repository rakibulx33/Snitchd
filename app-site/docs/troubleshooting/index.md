---
description: "A searchable troubleshooting guide: find your symptom, run the diagnostic command and apply the fix."
---

# Troubleshooting

Use the search box (**Ctrl K**) with an error message, or scan the table. Each page lists, for every issue: **symptoms, possible cause, a diagnostic command, the solution and how to prevent it**.

## Find your problem

| What you see | Page |
| --- | --- |
| `missing tools`, `Permission denied` on `install.sh`, cron job not added | [Installation Problems](/troubleshooting/installation) |
| `snitchd: command not found` | [Command Not Found and Permissions](/troubleshooting/permissions#snitchd-command-not-found) |
| `config file ... can be read by other users` | [Command Not Found and Permissions](/troubleshooting/permissions#config-file-can-be-read-by-other-users) |
| No alerts arrive, `test alert failed`, Telegram or email silent, no buttons | [Missing Notifications](/troubleshooting/notifications) |
| `window too small`, garbled symbols, keys or mouse not working | [Dashboard Problems](/troubleshooting/dashboard) |
| `stale: ...`, no new samples, `sampling is off` | [Scheduling Failures](/troubleshooting/scheduling) |

## The 60-second health check

Run these four commands. They find most problems:

```bash
snitchd --version          # does the command and config load?
snitchd health             # is sampling on and recent?
snitchd test-alert         # can it reach you?
tail -n 20 ~/.local/state/snitchd/cron.log    # did scheduled runs print errors?
```

| Result | Meaning |
| --- | --- |
| `snitchd 2.2.0`, `ok: ...`, `test alert sent`, empty `cron.log` | All good. |
| `command not found` | [PATH](/troubleshooting/permissions#snitchd-command-not-found) |
| `stale: ...` | [Scheduling](/troubleshooting/scheduling) |
| `test alert failed` | [Notifications](/troubleshooting/notifications) |

## Useful diagnostics

| Command | Tells you |
| --- | --- |
| `snitchd config get` | All settings (secrets shown as set / not set). |
| `crontab -l \| grep snitchd-sample` | Whether the schedule exists. |
| `ls -l ~/.config/snitchd/snitchd.conf` | The config's permissions (should be `-rw-------`). |
| `ls -l ~/.local/state/snitchd/cooldown/` | When each rule last alerted. |
| `systemctl --user status snitchd-bot` | The bot service state. |
| `journalctl --user -u snitchd-bot` | The bot's messages. |
| `tail -f ~/.local/state/snitchd/cron.log` | Live errors from scheduled runs. |

## Step-by-step

For a guided diagnosis, follow the tutorial [Troubleshoot a Failed Monitoring Setup](/examples/troubleshoot-setup).

## Still stuck?

Gather the outputs above and [report a bug](/development/reporting-bugs). Remove any token first.
