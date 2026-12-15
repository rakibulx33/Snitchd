---
description: Where the config file lives, its format, the permission rule, how config get and set work, and how it is validated.
---

# Configuration File

## Location

```text
~/.config/snitchd/snitchd.conf
```

The installer creates it from `config/snitchd.conf.example` **only if it does not exist**, and sets its permissions to `600`. Re-running the installer never overwrites it. The path is fixed because cron starts programs without XDG variables. (For testing, the `SNITCHD_CONFIG` environment variable can point to another file.)

## Format

The file is a list of `KEY=value` lines. It is **read as shell code** (`source`), so comments start with `#` and a value is written like this:

```bash
SAMPLE_INTERVAL_MIN=5
CPU_MAX_PCT=90
TELEGRAM_CHAT_ID="123456789"
```

Every line is optional. The example file ships with all 16 lines and short comments.

## The permission rule

Because the file holds your Telegram token, SnitchD **refuses to start** if group or other users can read it:

```text
snitchd: config file /home/you/.config/snitchd/snitchd.conf can be read by other users. Fix it with: chmod 600 /home/you/.config/snitchd/snitchd.conf
```

Fix it:

```bash
chmod 600 ~/.config/snitchd/snitchd.conf
```

The check is `find -perm /077`: any permission bit for group or others triggers it.

## `snitchd config get`

```bash
snitchd config get
```

Prints every setting as `KEY=value`. The bot token and heartbeat URL are secret, so they show only as `set` or `not set`:

```text
SAMPLE_INTERVAL_MIN=5
MEM_AVAIL_MIN_PCT=10
SWAP_USED_MAX_PCT=50
CPU_MAX_PCT=90
DISK_USED_MAX_PCT=90
PROC_RSS_MAX_MB=2048
LEFTOVER_CPU_PCT=5
LEFTOVER_RSS_MB=200
ALERT_COOLDOWN_MIN=60
DAILY_REPORT_HOUR=21
TELEGRAM_ENABLED=1
TELEGRAM_BOT_TOKEN=not set
TELEGRAM_CHAT_ID=
EMAIL_ENABLED=0
EMAIL_TO=
HEARTBEAT_URL=not set
```

## `snitchd config set KEY`

The **value is read from standard input**, never from the command line. This keeps a token out of your shell history and the process list.

```bash
echo 85 | snitchd config set CPU_MAX_PCT              # saved CPU_MAX_PCT
printf '%s' '123456:ABC-DEF' | snitchd config set TELEGRAM_BOT_TOKEN
```

Better for secrets: type it hidden, then pipe it:

```bash
read -rsp 'Token: ' t; echo; printf '%s' "$t" | snitchd config set TELEGRAM_BOT_TOKEN; unset t
```

An unknown key or a bad value is refused:

```text
snitchd: config: refused. Unknown setting or bad value for 'CPU_MAX_PCT'
```

### What `config set` does

1. Checks the key is one of the 16 and the value is safe (rules below).
2. Takes a lock (`snitchd.conf.lock`) so the dashboard and bot cannot write at once.
3. Writes a **new private file** (mode 600), keeping every other line, dropping the old line for this key, and appending `KEY="value"`.
4. Renames it over the old file in one step. A symlinked config stays a symlink.
5. If the key is `SAMPLE_INTERVAL_MIN` and sampling is on, rewrites the cron line (or timer) for the new interval.

Comments next to a changed key are not preserved, and the key moves to the end of the file.

## Validation rules

`config set` is strict because the file is run as shell code: values may never contain quotes, `$`, spaces or new lines.

| Key | Accepted |
| --- | --- |
| `SAMPLE_INTERVAL_MIN` | Whole number 1 to 59 |
| `DAILY_REPORT_HOUR` | Whole number 0 to 23 |
| `MEM_AVAIL_MIN_PCT`, `SWAP_USED_MAX_PCT`, `CPU_MAX_PCT`, `DISK_USED_MAX_PCT` | Number up to 100, at most two decimals (`12.5`) |
| `PROC_RSS_MAX_MB`, `ALERT_COOLDOWN_MIN`, `LEFTOVER_RSS_MB`, `LEFTOVER_CPU_PCT` | Whole number, up to 7 digits |
| `TELEGRAM_ENABLED`, `EMAIL_ENABLED` | `0` or `1` |
| `TELEGRAM_BOT_TOKEN` | Empty, or `digits:letters-digits-_` |
| `TELEGRAM_CHAT_ID` | Empty, or a whole number (may start with `-`) |
| `EMAIL_TO` | Empty, or a plain address (no leading `-`) |
| `HEARTBEAT_URL` | Empty, or `https://` plus URL-safe characters |

When SnitchD **loads** the file it also checks that the whole-number settings are whole numbers and the percent settings are numbers, with `SAMPLE_INTERVAL_MIN` in 1 to 59 and `DAILY_REPORT_HOUR` in 0 to 23. A failure stops the command with a message such as `config: CPU_MAX_PCT must be a number (got 'high')`. Leading zeros are accepted and read as decimal.

::: warning If you edit by hand
Edits are not checked until SnitchD next runs, and a broken file stops every command. The Telegram bot keeps the last good settings and sends one warning ("the config file is broken") instead. Prefer `snitchd config set` or the dashboard.
:::

## Never commit it

`config/snitchd.conf` is in `.gitignore`. Never put tokens in git.

Next: [Monitoring Thresholds](/configuration/thresholds)
