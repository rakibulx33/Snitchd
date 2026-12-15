---
description: "How the Telegram bot decides who may control SnitchD: private chat only, one-time codes, single-use expiring buttons."
---

# Telegram Access

Telegram control is powerful (you can kill a process from your phone), so it is locked down in layers.

## Layer 1: only your private chat

For **every** incoming message or button press the bot checks:

1. the chat id equals `TELEGRAM_CHAT_ID`, and
2. the chat type is `private`.

Anything else is ignored silently: no reply, no hint that the bot exists. Messages in groups or channels cannot control SnitchD, even if the configured id belongs to a group.

## Layer 2: fresh messages only

Commands older than **60 seconds** are ignored, so an old message cannot be replayed when the bot restarts. The update offset is saved **before** the command runs, so a command never runs twice.

## Layer 3: text is data, not code

Message text is only compared with a fixed list of commands. It is **never** passed to a shell. Values for `/set` go through the same validation as `snitchd config set`. Button data is reduced to letters, digits, `-` and `_`.

## Layer 4: limited settings

`/set` can change only ten numeric settings (limits, interval, cool-down, report hour). Tokens, chat id, email and heartbeat settings **cannot** be changed from Telegram.

## Layer 5: confirmation for kills

`/kill PID` does nothing by itself:

1. The bot runs the same checks as `snitchd kill` (not PID 1, not a zombie, not another user's, not itself).
2. It replies with a **random six-digit code** valid for 60 seconds.
3. You must send `/confirm CODE`.

The code works **once**, and **one wrong guess cancels it**. If the process ignores `SIGTERM`, `SIGKILL` needs a **new** code.

## Layer 6: single-use buttons

Alert buttons carry only a random one-time token (16 hex characters from `/dev/urandom`). What the button does is stored on your machine, not in the button, so it cannot be altered from Telegram's side.

| Property | Value |
| --- | --- |
| Use | **Once.** The token file is deleted on first press. |
| Expiry | **One hour.** Older ones answer `That button has expired or was already used.` |
| Two-step kill | **Kill** first asks `Really kill PID (name)?` with **Yes** / **No**. |
| Escalation | If `SIGTERM` fails, a separate **Force kill** button is offered. |

<Diagram name="telegram-kill-button" alt="Sequence diagram: a leftover alert, the first press, the confirmation and SIGTERM." caption="The Telegram Kill button: alert, press, confirmation, SIGTERM" />

## Layer 7: the process is re-checked

Before any signal, the process's **start time** is compared with the one recorded when the alert or code was created. If the PID now belongs to a different program, nothing is done: `pid N is gone or changed. Nothing was done.`

## What the bot cannot do

- Run arbitrary commands.
- Change secrets or notification settings.
- Act on another user's processes.
- Kill PID 1, zombies, or itself.
- Act without a code or a fresh button.

## Residual risks

- Anyone with **your Telegram account** (an unlocked phone) is "you". Use a Telegram passcode.
- Anyone with the **bot token** can read what the bot sends. See [Configuration and Credentials](/security/config-and-credentials).

Related: [Telegram Chat Configuration](/notifications/telegram-chat), [bot command](/cli-reference/bot).
