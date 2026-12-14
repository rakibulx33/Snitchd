---
description: "Reference for snitchd bot: running the Telegram control service, installing it, and its chat commands."
---

# bot

## Syntax

```text
snitchd bot [install | uninstall]
```

## Description

Telegram control: a small long-running process that answers commands from your private chat and handles the buttons in alerts. It needs a working Telegram setup (see [Telegram Bot Setup](/notifications/telegram-bot-setup)) and `python3`.

## Arguments

| Argument | What it does |
| --- | --- |
| *(none)* | Run the bot in the **foreground**. Useful for debugging. Stop it with `Ctrl-C`. Only one can run at a time: otherwise `the bot is already running`. |
| `install` | Copy `snitchd-bot.service` to `~/.config/systemd/user/`, then enable and (re)start it. |
| `uninstall` | Disable and stop the service, delete the unit file and reload systemd. Prints `Telegram control is off`. |
| anything else | `usage: snitchd bot [install\|uninstall]` |

`install` prints:

```text
Telegram control is on. Send /help to your bot.
On a server, also run: loginctl enable-linger   (otherwise the bot stops when you log out)
```

Both `install` and `uninstall` need `systemctl` and stop with `systemctl not found` if it is missing.

## Behavior of the running bot

- Every loop it reloads the config. If the file becomes broken it keeps the last good settings and sends one warning.
- It checks sampling health and sends the [watchdog warning](/notifications/heartbeat-notifications).
- It waits up to 30 seconds for Telegram updates, then answers.
- If Telegram is not set up, it sleeps and retries.
- A rejected token prints `snitchd bot: Telegram rejected the request (check TELEGRAM_BOT_TOKEN): ...` to standard error and retries after 5 seconds.

Logs: `journalctl --user -u snitchd-bot`. Status: `systemctl --user status snitchd-bot`.

## Chat commands

| Command | Description |
| --- | --- |
| `/help`, `/start` | List the commands. |
| `/status` | Same as `snitchd status`. |
| `/top` | Top 5 by memory, then top 5 by CPU. |
| `/zombies` | Same as `snitchd zombies`. |
| `/report` | Today's report. |
| `/settings` | Show the ten settings the bot may change. |
| `/set KEY VALUE` | Change one of them. |
| `/sampling on` / `off` | Same as `snitchd install` / `uninstall`. |
| `/kill PID` | Ask to end a process, then `/confirm CODE`. |
| `/confirm CODE` | Confirm the pending `/kill` (60 seconds, one try). |

`/set` and `/settings` cover `SAMPLE_INTERVAL_MIN`, `MEM_AVAIL_MIN_PCT`, `SWAP_USED_MAX_PCT`, `CPU_MAX_PCT`, `DISK_USED_MAX_PCT`, `LEFTOVER_CPU_PCT`, `LEFTOVER_RSS_MB`, `PROC_RSS_MAX_MB`, `ALERT_COOLDOWN_MIN` and `DAILY_REPORT_HOUR`. **Secrets, Telegram and email settings cannot be changed from Telegram**: the bot replies `that setting cannot be changed from Telegram. See /settings`.

Commands are only matched and checked, never executed as shell commands. Unknown commands get `unknown command. Send /help`.

## Alert buttons

| Alert | Buttons | Press effect |
| --- | --- | --- |
| Leftover process | **Pause**, **Kill**, **Keep** | Pause (then a **Resume** button), a Yes/No confirmation before `SIGTERM`, or stop alerting for that process. |
| Zombie | **End parent**, **Ignore** | A Yes/No confirmation before `SIGTERM` on the parent, or stop alerting for that zombie. |
| After `SIGTERM` fails | **Force kill**, **No** | `SIGKILL` or nothing. |

Buttons are single-use and expire after **one hour**. See [Telegram Access](/security/telegram-access).

## Related

[Telegram Bot Setup](/notifications/telegram-bot-setup), [Telegram Chat Configuration](/notifications/telegram-chat).
