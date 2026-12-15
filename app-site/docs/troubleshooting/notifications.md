---
description: "Fix missing alerts: Telegram and email not arriving, test alert failing, bot not answering, no buttons, cool-down confusion."
---

# Missing Notifications

Start here:

```bash
snitchd test-alert
snitchd config get | grep -E 'TELEGRAM|EMAIL'
```

## `test alert failed`

**Symptoms:** `test alert failed. Check TELEGRAM_BOT_TOKEN, TELEGRAM_CHAT_ID and your internet (or msmtp for email).`
**Possible causes:** No channel is ready, wrong token or chat id, no internet, or `msmtp` not working.
**Diagnose:** `snitchd config get`. A channel is used only if it is switched on **and** complete.
**Solution:** See the sections below.
**Prevention:** Run `snitchd test-alert` after any change.

## `no notification channel is set up`

**Symptoms:** `snitchd: no notification channel is set up (see TELEGRAM_* / EMAIL_* in the config file)` on standard error.
**Cause:** `TELEGRAM_BOT_TOKEN`/`TELEGRAM_CHAT_ID` are empty and email is off.
**Solution:** [Telegram Bot Setup](/notifications/telegram-bot-setup) or [Email Setup](/notifications/email-setup).

## Telegram: nothing arrives

| Check | Command | Fix |
| --- | --- | --- |
| Channel on | `snitchd config get \| grep TELEGRAM` | `echo 1 \| snitchd config set TELEGRAM_ENABLED` |
| Token and chat id set | same | Run the setup script. The token shows `set`; the chat id must be a number. |
| You messaged your bot first | - | Send it any message, then re-run the setup. |
| Internet / Telegram reachable | `curl -sI https://api.telegram.org \| head -1` | Fix connectivity or proxy. |
| Token still valid | - | Regenerate it at `@BotFather` and save the new one. |

## Telegram: `Telegram rejected the request`

**Symptoms:** `journalctl --user -u snitchd-bot` shows `snitchd bot: Telegram rejected the request (check TELEGRAM_BOT_TOKEN): ...`
**Cause:** The token is wrong or was revoked.
**Solution:** Save the correct token and `systemctl --user restart snitchd-bot`.

## Alerts arrive but have no buttons

**Cause:** Buttons need the **bot service** running. Only leftover and zombie alerts have buttons, and the zombie ones only when the parent is not PID 1.
**Diagnose:** `systemctl --user is-active snitchd-bot`
**Solution:** `snitchd bot install`. On a server also `loginctl enable-linger`.

## The bot does not answer

| Check | Command |
| --- | --- |
| Service running? | `systemctl --user status snitchd-bot` |
| Messages and errors | `journalctl --user -u snitchd-bot` |
| Writing from the **private** chat? | Group chats are ignored for control. |
| Message older than 60 s? | Send it again. |
| Stops when you log out (server) | `loginctl enable-linger` |
| `python3` missing | `sudo apt install python3` |

## Button says it expired

Buttons work once and expire after **one hour**: `That button has expired or was already used.` Use the command instead (`snitchd kill PID`) or wait for the next alert.

## Email not arriving

1. Test `msmtp` alone: `printf 'To: you@example.com\nSubject: t\n\nhi\n' | msmtp -- you@example.com`
2. Check `EMAIL_ENABLED=1` and `EMAIL_TO` with `snitchd config get`.
3. Look in spam.
4. Make sure `msmtp` can find its config when run by cron (use `~/.msmtprc`).

## I expected an alert but did not get one

| Reason | How to tell |
| --- | --- |
| **Cool-down**: the same rule alerted recently | History shows `(xN; sent M)`. `ls -l ~/.local/state/snitchd/cooldown/` shows the time. |
| **Two-sample rule**: `cpu_high`, `zombie` and `leftover` need two samples in a row | Wait one more sample. |
| **Below the limit** | `snitchd status` and compare with `snitchd config get`. |
| **You pressed Keep/Ignore** | That process is excluded (stored in `ignored`). |
| **No swap** | The swap rule is skipped without swap. |
| **Sampling not running** | `snitchd health`. See [Scheduling](/troubleshooting/scheduling). |

## No daily report

- The report is sent after `DAILY_REPORT_HOUR` at the next sample. Check `snitchd config get | grep HOUR` and `cat ~/.local/state/snitchd/last_report`.
- Test with `snitchd report --dry-run`, then `snitchd report`.
- No samples that day means the text `No samples were recorded on this day`.

## Prevention

Run `snitchd test-alert` after changes, and enable a [heartbeat](/configuration/heartbeat) so you hear about silence.
