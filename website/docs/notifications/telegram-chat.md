---
description: How SnitchD picks the Telegram chat, why only private chats work for control, and how to change or move the chat.
---

# Telegram Chat Configuration

## The chat id

`TELEGRAM_CHAT_ID` is the number that identifies where alerts go. For a private chat with you it is your user id (a positive number). The setup script finds and saves it; see [Telegram Bot Setup](/notifications/telegram-bot-setup).

```bash
echo 123456789 | snitchd config set TELEGRAM_CHAT_ID
```

Accepted: empty, or a whole number that may start with `-`.

## Private chats only for control

Alerts are *sent* to whatever chat id is configured. But the bot *listens* under strict rules. It ignores a message unless **both** are true:

- the chat id equals `TELEGRAM_CHAT_ID`, **and**
- the chat type is **`private`**.

So a group chat can receive alerts if you configure its (negative) id, but it **cannot control** SnitchD: commands and button presses from groups, channels or other people are ignored silently. This is deliberate, so nobody else who joins a group can pause or kill your processes.

## Message age

Commands older than **60 seconds** are ignored, and so are confirm codes (see below). This stops an old message from being replayed after the bot comes back online.

## The confirm flow for `/kill`

```text
You:  /kill 3120
Bot:  Send SIGTERM to 3120 (long-build)? Reply within 60s: /confirm 482913
You:  /confirm 482913
Bot:  pid 3120 (long-build) is gone
```

- The code is random, single use, and valid for 60 seconds.
- **One wrong guess cancels it.**
- If `SIGTERM` is ignored, the bot offers `SIGKILL` with a **new** code.
- The process's start time is re-checked before each signal.

## Changing the chat

Re-run the setup script after messaging the bot from the new chat, or set the id by hand as above. Restart the bot so it picks it up at once, or wait: it reloads the config on its own loop.

## Using a different person's phone

Create a bot for them (or have them create their own), run the setup script on the machine with *their* token, and confirm the chat name it shows. Never share a token over chat.

## Troubleshooting

| Symptom | Fix |
| --- | --- |
| Alerts arrive, but the bot does not answer | Check `systemctl --user status snitchd-bot`. Make sure you write from the **private** chat, not a group. |
| Replies seem ignored | The message was older than 60 seconds. Send it again. |
| `unknown command. Send /help` | The command is not one of the supported ones. |

Related: [Telegram Access (security)](/security/telegram-access).
