---
description: "Reference for snitchd config get and config set: syntax, validation, output and examples."
---

# config

## config get

**Syntax:** `snitchd config get`

**Description:** Prints all 17 settings as `KEY=value`. The Telegram bot token and the heartbeat URL are secrets and appear only as `set` or `not set`.

**Arguments:** none.

**Example:**

```bash
snitchd config get
```

The full expected output is on the [Configuration File](/configuration/config-file#snitchd-config-get) page.

## config set

**Syntax:** `snitchd config set KEY` (the value is read from **standard input**)

**Description:** Validates and saves one setting.

**Arguments:**

| Argument | Meaning |
| --- | --- |
| `KEY` | One of the 17 setting names, for example `CPU_MAX_PCT`. |
| *(stdin)* | The new value. Trailing newlines are removed. |

**Examples:**

```bash
echo 85 | snitchd config set CPU_MAX_PCT
printf '' | snitchd config set EMAIL_TO          # clear a value
read -rsp 'Token: ' t; echo; printf '%s' "$t" | snitchd config set TELEGRAM_BOT_TOKEN; unset t
```

**Expected output:**

```text
saved CPU_MAX_PCT
```

**Errors:**

| Message | Cause |
| --- | --- |
| `usage: snitchd config set KEY   (the value is read from standard input)` | No key given. |
| `config: refused. Unknown setting or bad value for 'KEY'` | The key does not exist or the value fails validation. |
| `usage: snitchd config get \| config set KEY` | Any other sub-command. |

**Behavior:** The value is written to a new private file and renamed over the old one under a lock. Changing `SAMPLE_INTERVAL_MIN` while sampling is on also updates cron (or the timer). The per-key rules are in [Configuration File](/configuration/config-file#validation-rules).

**Why standard input?** A value on the command line is visible to every user through `ps` and stays in your shell history. Standard input keeps tokens out of both.

**Related:** [Configuration Overview](/configuration/overview), [Settings](/user-guide/settings).
