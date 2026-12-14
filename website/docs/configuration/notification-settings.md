---
description: "Reference for the five notification settings: Telegram on/off, token, chat id, email on/off and address."
---

# Notification Settings

A channel is used only when it is **switched on and has the details it needs**:

| Channel | Used when |
| --- | --- |
| Telegram | `TELEGRAM_ENABLED=1` **and** a token **and** a chat id are set. |
| Email | `EMAIL_ENABLED=1` **and** `EMAIL_TO` is set (and `msmtp` is installed and configured). |

If both are ready, every message goes to both, and counts as delivered if **at least one** succeeds. With neither, `snitchd` prints `no notification channel is set up (see TELEGRAM_* / EMAIL_* in the config file)` on standard error and the event is logged as not notified.

Full setup walkthroughs: [Telegram Bot Setup](/notifications/telegram-bot-setup), [Email Setup](/notifications/email-setup).

## `TELEGRAM_ENABLED`

| | |
| --- | --- |
| **Purpose** | Master switch for Telegram alerts. |
| **Default** | `1` |
| **Accepted** | `0` or `1` |

```bash
echo 0 | snitchd config set TELEGRAM_ENABLED
```

**Explanation.** On by default, but without a token and chat id nothing is sent. Set `0` to mute Telegram while keeping your credentials.

**Common mistakes.** Leaving it at `1` and wondering why nothing arrives: the token and chat id are still empty.

## `TELEGRAM_BOT_TOKEN`

| | |
| --- | --- |
| **Purpose** | Identifies your bot to Telegram. |
| **Default** | empty |
| **Accepted** | Empty, or `digits:letters/digits/-/_`, e.g. `123456:ABC-DEF_ghi` |

```bash
read -rsp 'Token: ' t; echo; printf '%s' "$t" | snitchd config set TELEGRAM_BOT_TOKEN; unset t
```

**Explanation.** Get it from `@BotFather` with `/newbot`. It is a **secret**: `config get` shows only `set` / `not set`, the dashboard hides it, and it is sent to `curl` on standard input.

**Common mistakes.** Pasting it with spaces or quotes; putting it on a command line (it would show in history and `ps`).

## `TELEGRAM_CHAT_ID`

| | |
| --- | --- |
| **Purpose** | Which chat receives alerts, and the **only** chat the bot answers. |
| **Default** | empty |
| **Accepted** | Empty, or a whole number (can start with `-`) |

```bash
echo 123456789 | snitchd config set TELEGRAM_CHAT_ID
```

**Explanation.** Easiest is `scripts/telegram-setup.sh`, which finds it for you. The bot only answers this chat and only if it is a **private** chat.

**Common mistakes.** Using your phone number or `@username` instead of the numeric id; not sending your bot a first message, which leaves nothing to find.

## `EMAIL_ENABLED`

| | |
| --- | --- |
| **Purpose** | Also send alerts by email. |
| **Default** | `0` |
| **Accepted** | `0` or `1` |

```bash
echo 1 | snitchd config set EMAIL_ENABLED
```

**Explanation.** Needs `msmtp` installed and configured on its own (SnitchD does not set up the mail server). If `msmtp` is missing, delivery fails quietly and the event shows as not notified.

**Common mistakes.** Enabling email without installing and testing `msmtp` first.

## `EMAIL_TO`

| | |
| --- | --- |
| **Purpose** | Address the email is sent to. |
| **Default** | empty |
| **Accepted** | Empty, or a plain address such as `you@example.com`. It may not start with `-`. |

```bash
echo you@example.com | snitchd config set EMAIL_TO
```

**Explanation.** The subject is `[snitchd]` plus the first line of the message (cut to 100 characters). The address is passed after `--` so it can never be read as an option.

**Common mistakes.** Using a display form like `Name <you@example.com>`, which is refused.

## Test it

```bash
snitchd test-alert
```

Prints `test alert sent` if at least one channel delivered it, otherwise `test alert failed. Check TELEGRAM_BOT_TOKEN, TELEGRAM_CHAT_ID and your internet (or msmtp for email).`

Next: [Cooldown and Timing](/configuration/cooldown-settings)
