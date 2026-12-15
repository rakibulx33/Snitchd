---
description: How SnitchD protects the config file, the Telegram token, the email address and the heartbeat URL, and what to do if one leaks.
---

# Configuration and Credentials

## What is secret

| Value | Setting | Why |
| --- | --- | --- |
| Telegram bot token | `TELEGRAM_BOT_TOKEN` | Lets whoever has it control your bot. |
| Heartbeat URL | `HEARTBEAT_URL` | Lets whoever has it fake "alive" pings. |
| Chat id, email address | `TELEGRAM_CHAT_ID`, `EMAIL_TO` | Private, but not credentials. |

## Protection 1: the permission rule

The installer creates `~/.config/snitchd/snitchd.conf` with mode `600` (owner read/write only). On every start SnitchD checks it, and **refuses to run** if group or others have any permission on it:

```text
snitchd: config file ... can be read by other users. Fix it with: chmod 600 ...
```

The setup script and `config set` also write with a private `umask`, so a new file is never world-readable.

## Protection 2: secrets never on a command line

Anything on a command line is visible to every user through `ps` and `/proc/PID/cmdline`, and it is saved in your shell history. SnitchD avoids that:

| Where the secret goes | How |
| --- | --- |
| Telegram API calls | The URL (with the token) is given to `curl` through its **config input on standard input** (`curl -K -`). |
| Heartbeat ping | Same technique. |
| `snitchd config set KEY` | The value is read from **standard input**, not from arguments. |
| Setup script | The token is typed with **hidden input**. |
| Dashboard | Secret fields are typed hidden and never shown afterwards. |
| `snitchd config get` | Shows `set` or `not set` only. |

## Protection 3: safe writes

`config set` only accepts the 17 known keys, with values restricted to safe characters (no quotes, `$`, spaces or newlines), because the file is *run* as shell code. It writes a private temporary file and renames it over the old one in a single step, under a lock.

## Good habits

- **Never commit** `config/snitchd.conf` or any token. It is already listed in `.gitignore`.
- **Never paste a token** into a chat, ticket or screenshot. The dashboard screenshots on this site show `not set`.
- Prefer typing the token with `read -rs` as shown in [Notification Settings](/configuration/notification-settings), not on one command line.
- Keep your home directory private to your user.

## If a token leaks

1. In Telegram, open `@BotFather`, choose your bot and revoke or regenerate its token.
2. Save the new token: `read -rsp 'Token: ' t; echo; printf '%s' "$t" | snitchd config set TELEGRAM_BOT_TOKEN; unset t`
3. Restart the bot: `systemctl --user restart snitchd-bot`
4. Run `snitchd test-alert`.

If a heartbeat URL leaks, create a new check at your heartbeat service and save its new URL.

## What is in the logs

CSV files hold process names, PIDs and measurements. They contain **no tokens**. `cron.log` holds only what `snitchd sample` prints on errors. The state folder has mode `700`.

Related: [Security Overview](/security/overview), [Configuration File](/configuration/config-file).
