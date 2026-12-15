---
description: Tutorial 6. Set up Telegram alerts end to end, trigger a test, and turn on phone control with buttons.
---

# Configure Telegram Alerts

## Objective

Receive SnitchD alerts in Telegram, and (optionally) act on them with buttons.

## Prerequisites

SnitchD installed, `curl` and `python3` on the machine, and the Telegram app.

## Steps

### 1. Create a bot

In Telegram, open **`@BotFather`**, send `/newbot`, choose a name and a username. Copy the token it gives you (`123456:ABC-DEF...`). Treat it like a password.

### 2. Write to your bot

Open your new bot and send `hi`. The setup script finds your chat from this message.

### 3. Run the setup script

```bash
bash ~/.local/share/snitchd/scripts/telegram-setup.sh
```

Paste the token when asked (you will not see it as you type). The script shows your Telegram first name. Answer `y`. It saves the settings and sends a test message.

### 4. Check Telegram

You should see:

```text
snitchd · myhost · 14:35
TEST ALERT
If you can read this, snitchd notifications work.
No button: the bot service is not running (snitchd bot install).
```

### 5. Turn on buttons and commands

```bash
snitchd bot install
```

Then send `/help` to your bot. Try `/status`.

### 6. Test the buttons

```bash
snitchd test-alert
```

The message now carries a **Test button**. Press it: the bot answers `Buttons work.`

### 7. Try a command safely

Send `/settings` to see the ten settings the bot may change, then `/set CPU_MAX_PCT 85`. The bot replies `saved CPU_MAX_PCT`.

## What you should see

- Alerts arrive in your private chat.
- Leftover-process alerts with **Pause / Kill / Keep**, and zombie alerts with **End parent / Ignore**.
- `/kill PID` asks for `/confirm CODE` before doing anything.

## Important behavior

- Only your **private** chat can control the bot. Group chats are ignored for commands.
- Buttons work once and expire after an hour.
- On a server, run `loginctl enable-linger`, or the bot stops when you log out.

## Troubleshooting

| Problem | Fix |
| --- | --- |
| `no message found` | You skipped step 2. |
| `test alert failed` | Check the token, internet, and that `TELEGRAM_ENABLED=1` (`snitchd config get`). |
| Bot does not answer | `systemctl --user status snitchd-bot` and `journalctl --user -u snitchd-bot`. |

Related: [Telegram Bot Setup](/notifications/telegram-bot-setup), [Telegram Access](/security/telegram-access).
