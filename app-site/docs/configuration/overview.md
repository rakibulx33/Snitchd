---
description: All 17 SnitchD settings at a glance, the three ways to change them, and how to read the rest of the configuration section.
---

# Configuration Overview

SnitchD has **17 settings**. Every one is optional: a missing line simply uses its default. The settings live in one file, `~/.config/snitchd/snitchd.conf`.

## All settings

| Key | Default | Page |
| --- | --- | --- |
| `SAMPLE_INTERVAL_MIN` | `5` | [Cooldown and Timing](/configuration/cooldown-settings) |
| `ALERT_COOLDOWN_MIN` | `60` | [Cooldown and Timing](/configuration/cooldown-settings) |
| `DAILY_REPORT_HOUR` | `21` | [Cooldown and Timing](/configuration/cooldown-settings) |
| `MEM_AVAIL_MIN_PCT` | `10` | [Monitoring Thresholds](/configuration/thresholds) |
| `SWAP_USED_MAX_PCT` | `50` | [Monitoring Thresholds](/configuration/thresholds) |
| `CPU_MAX_PCT` | `90` | [Monitoring Thresholds](/configuration/thresholds) |
| `DISK_USED_MAX_PCT` | `90` | [Monitoring Thresholds](/configuration/thresholds) |
| `PROC_RSS_MAX_MB` | `2048` | [Monitoring Thresholds](/configuration/thresholds) |
| `LEFTOVER_CPU_PCT` | `5` | [Monitoring Thresholds](/configuration/thresholds) |
| `LEFTOVER_RSS_MB` | `200` | [Monitoring Thresholds](/configuration/thresholds) |
| `TELEGRAM_ENABLED` | `1` | [Notification Settings](/configuration/notification-settings) |
| `TELEGRAM_BOT_TOKEN` | empty | [Notification Settings](/configuration/notification-settings) |
| `TELEGRAM_CHAT_ID` | empty | [Notification Settings](/configuration/notification-settings) |
| `EMAIL_ENABLED` | `0` | [Notification Settings](/configuration/notification-settings) |
| `EMAIL_TO` | empty | [Notification Settings](/configuration/notification-settings) |
| `HEARTBEAT_URL` | empty | [Heartbeat Configuration](/configuration/heartbeat) |
| `DASH_THEME` | `snitchd` | [Dashboard themes](/user-guide/settings#dashboard-themes) |

A few extra environment variables exist for logging, testing and the installer. They are not settings; see [Logging Configuration](/configuration/logging).

## Three ways to change a setting

| Way | Best for |
| --- | --- |
| **Dashboard**: `snitchd dashboard`, then `F4` | Most people. Values are checked as you save. See [Settings](/user-guide/settings). |
| **Command line**: `snitchd config set KEY` | Scripts, and secrets (the value comes from standard input). |
| **Telegram**: `/set KEY VALUE` | Ten of the numeric settings, from your phone. See [bot](/cli-reference/bot). |
| **Edit the file** by hand | Possible, but unchecked until the next run. See [Configuration File](/configuration/config-file). |

### A first example

```bash
# see the current settings
snitchd config get

# alert when less than 15% of RAM is available
echo 15 | snitchd config set MEM_AVAIL_MIN_PCT
```

Expected output of the second command:

```text
saved MEM_AVAIL_MIN_PCT
```

The change applies from the next sample; no restart is needed. (The Telegram bot reloads the file on its own loop.)

## How each option is documented

On the following pages every option has: **Purpose**, **Default**, **Accepted values**, **Example**, **Explanation** and **Common mistakes**.

::: tip Defaults come from the code
Defaults on these pages are read from `config_defaults` in `lib/common.sh`, the same place the program reads them.
:::
