---
description: "Fix common problems with SnitchD on Windows: command not found, no samples, no alerts, the bot, the config file and the dashboard."
---

# Troubleshooting on Windows

| Problem | What to check |
| --- | --- |
| `snitchd` is not recognised | Add `%LOCALAPPDATA%\Microsoft\WindowsApps` (or your `SNITCHD_BIN_DIR`) to `PATH`, then open a new terminal. The installer prints the `setx` line for this. |
| No new samples, or "sampling is off" | Run `snitchd health`, then open Task Scheduler and check `snitchd-sample`. Errors are in `%USERPROFILE%\.local\state\snitchd\cron.log`. `snitchd install` creates the task again. |
| Task Scheduler cannot create a task | Check that tasks are not blocked by policy and that `powershell.exe` exists. Run PowerShell normally; your own task needs no administrator rights. |
| No alerts arrive | Run `snitchd test-alert`. Check the token and chat id in the config, and that you sent your bot a message first. |
| The bot does not answer | Run `Get-ScheduledTask snitchd-bot` and check its last run result, or run `snitchd bot` in a terminal to see errors. It only answers your own private chat. |
| `snitchd` refuses to start | The config file is not readable or writable by your account, or holds an invalid value (`config: invalid value for ...`). Fix the value, or the permissions with `icacls`, or run the installer again. |
| `snitchd zombies` shows no list | Expected: Windows has no Unix zombie state. |
| "window too small" | The dashboard needs 60x16. Side-by-side cards need 112x24, the logo 30 rows (full size at 36). |
| Colours or symbols look wrong | Use Windows Terminal or another console with VT support. Set `NO_COLOR=1` for plain text. |
| Email alerts fail | Install `msmtp` for Windows, configure `%USERPROFILE%\.msmtprc`, and set `EMAIL_ENABLED=1` and `EMAIL_TO`. |

Still stuck? [Report a bug](/development/reporting-bugs) and say that you use Windows, with your Windows and PowerShell versions (`$PSVersionTable`).
