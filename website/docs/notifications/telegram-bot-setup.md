---
description: Create a Telegram bot, connect it to SnitchD with the setup script, and turn on Telegram control.
---

# Telegram Bot Setup

**Objective:** receive SnitchD alerts in Telegram, and optionally control SnitchD from your phone.

**Prerequisites:** Telegram on your phone, `curl` and `python3` on the machine, SnitchD installed.

## 1. Create a bot

1. In Telegram, open a chat with **`@BotFather`**.
2. Send `/newbot` and answer the questions (a name and a username ending in `bot`).
3. BotFather replies with a **token** that looks like `123456:ABC-DEF...`. Keep it private: anyone with it controls your bot.

## 2. Say hello to your bot

Open your new bot in Telegram and send it any message, for example `hi`. This matters: Telegram only shows a chat to the setup script after you have written to the bot.

## 3. Run the setup script

```bash
bash ~/.local/share/snitchd/scripts/telegram-setup.sh
```

(From a cloned repository you can also run `bash scripts/telegram-setup.sh`.)

The script, in order:

1. Asks for the token with the input **hidden**, and checks that it looks like a token.
2. Stops the bot service while it works (and starts it again afterwards), because both read Telegram's updates.
3. Calls Telegram's `getUpdates`, sending the token to `curl` on standard input.
4. Takes the **newest private chat** and asks `Send alerts to the chat with 'YourName'? [y/N]`.
5. On `y`, writes `TELEGRAM_ENABLED=1`, `TELEGRAM_BOT_TOKEN` and `TELEGRAM_CHAT_ID` into `~/.config/snitchd/snitchd.conf`, leaving every other setting alone, with permissions `600`.
6. Runs `snitchd test-alert`.

Expected end of the run:

```text
saved: /home/you/.config/snitchd/snitchd.conf
test alert sent
Now check Telegram for the TEST ALERT message.
```

## 4. Check Telegram

You should have a message like:

```text
snitchd · myhost · 14:35
TEST ALERT
If you can read this, snitchd notifications work.
No button: the bot service is not running (snitchd bot install).
```

## 5. Turn on Telegram control (optional)

```bash
snitchd bot install
```

This copies a systemd **user** service, enables it and starts it. Output:

```text
Telegram control is on. Send /help to your bot.
On a server, also run: loginctl enable-linger   (otherwise the bot stops when you log out)
```

On a server, run `loginctl enable-linger` too. Now send `/help` to your bot. Commands:

| Command | What it does |
| --- | --- |
| `/status` | The same summary as `snitchd status`. |
| `/top` | Top five by memory and by CPU. |
| `/zombies` | Zombie processes. |
| `/report` | Today's report. |
| `/settings` | Ten numeric settings. |
| `/set KEY VALUE` | Change one of those settings. |
| `/sampling on\|off` | Switch regular sampling on or off. |
| `/kill PID` | Ask to end a process; then reply `/confirm CODE` within 60 seconds. |

With the bot running, `snitchd test-alert` shows a **Test button**, and leftover and zombie alerts carry action buttons. See [Telegram Access](/security/telegram-access) for how these are protected.

Turn it off with `snitchd bot uninstall`.

## Doing it by hand

If you prefer not to use the script:

```bash
read -rsp 'Token: ' t; echo; printf '%s' "$t" | snitchd config set TELEGRAM_BOT_TOKEN; unset t
echo YOUR_CHAT_ID | snitchd config set TELEGRAM_CHAT_ID
echo 1 | snitchd config set TELEGRAM_ENABLED
snitchd test-alert
```

To find the chat id yourself, open Telegram's `getUpdates` address for your bot and read the number after `"chat":{"id":`. Be aware that this puts the token in your browser history; the script avoids that.

## Troubleshooting

| Symptom | Cause and fix |
| --- | --- |
| `that does not look like a bot token` | Copy the token again from BotFather, without spaces. |
| `Telegram did not accept the token` | The token is wrong or revoked. |
| `no message found. Send any message to your bot...` | You skipped step 2. Message the bot, then re-run. |
| `cannot reach Telegram` | No internet or a blocked connection. |
| No buttons in alerts | The bot service is not running: `snitchd bot install`. |

More: [Missing Notifications](/troubleshooting/notifications). Tutorial: [Configure Telegram Alerts](/examples/telegram-alerts).
