---
description: "The Settings screen: all 17 options, how to change each kind of value, and how changes are saved."
---

# Settings

Every SnitchD option can be changed without leaving the dashboard. Press **F4**.

<ShotFigure name="settings" alt="Settings screen: alert limits, timing, Telegram, email and heartbeat options." caption="Settings screen" />

## Changing a value

The kind of value decides the keys:

| Kind | Keys |
| --- | --- |
| **Number** (e.g. *Free RAM below*) | `Enter` opens it. `←` `→` (or `↑` `↓`) change it by one step, or type digits. `Enter` saves, `Esc` cancels. Outside the editor, `+` and `-` change it at once. |
| **On/off toggle** (*Send to Telegram*, *Send email*) | `Space` or `Enter` switches it. |
| **Text** (*Chat id*, *Email address*) | `Enter` opens a prompt at the bottom. An empty answer changes nothing; `-` clears the value. |
| **Secret** (*Bot token*, *Heartbeat URL*) | Same as text, but what you type is **hidden**, and the value is never displayed afterwards (only `set` / `not set`). |
| **Choice** (*Colour theme*) | `Space`, `Enter` or `+` picks the next one, `-` the previous one. |
| Any (except secrets) | `r` restores the default. For secrets, press `Enter` and type `-` to remove. |

A message such as `saved CPU_MAX_PCT` confirms the change. A bad value is refused with the reason shown, and nothing is written.

## All settings

| Group | Label on screen | Key | Step | Default |
| --- | --- | --- | --- | --- |
| Alert limits | Free RAM below | `MEM_AVAIL_MIN_PCT` | 1 % | 10 |
| | Swap above | `SWAP_USED_MAX_PCT` | 5 % | 50 |
| | CPU above | `CPU_MAX_PCT` | 5 % | 90 |
| | Disk above | `DISK_USED_MAX_PCT` | 1 % | 90 |
| | One process above | `PROC_RSS_MAX_MB` | 256 MiB | 2048 |
| | Leftover CPU above | `LEFTOVER_CPU_PCT` | 1 % | 5 |
| | Leftover RAM above | `LEFTOVER_RSS_MB` | 50 MiB | 200 |
| Timing | Check every | `SAMPLE_INTERVAL_MIN` | 1 min | 5 |
| | Repeat an alert after | `ALERT_COOLDOWN_MIN` | 15 min | 60 |
| | Daily report after | `DAILY_REPORT_HOUR` | 1 h | 21 |
| Telegram | Send to Telegram | `TELEGRAM_ENABLED` | toggle | on (1) |
| | Bot token | `TELEGRAM_BOT_TOKEN` | secret | empty |
| | Chat id | `TELEGRAM_CHAT_ID` | text | empty |
| Email | Send email | `EMAIL_ENABLED` | toggle | off (0) |
| | Email address | `EMAIL_TO` | text | empty |
| Watchdog | Heartbeat URL | `HEARTBEAT_URL` | secret | empty |
| Look | Colour theme | `DASH_THEME` | choice | snitchd |

The line at the bottom of the screen explains the selected setting in one sentence. Full details, accepted values and examples for each key are in the [Configuration](/configuration/overview) section.

## Dashboard themes

`DASH_THEME` sets the colours of the terminal dashboard. Press **T** on any screen to try the next theme, or pick one here; the choice is saved.

| Theme | Look |
| --- | --- |
| `snitchd` (default) | Deep violet with a cyan accent |
| `dracula` | The Dracula palette |
| `nord` | Cool blue-grey |
| `gruvbox` | Warm retro browns |
| `catppuccin` | Catppuccin Mocha |
| `tokyonight` | Tokyo Night |

Terminals that support 24-bit colour (`COLORTERM=truecolor`) show the exact colours; others get the nearest of 256. `NO_COLOR=1` or `SNITCHD_DASH_COLOR=0` still turns colour off. An unknown name in the config file falls back to `snitchd`.

## How changes are saved

The dashboard saves through the same code as `snitchd config set`: the value is checked, written to a new private file, then renamed over the old one in one step, under a lock so the dashboard and the Telegram bot never write at the same time. Secrets are passed on standard input, never as command-line arguments.

Changing **Check every** also rewrites the cron line (or the systemd timer) if sampling is on, so the new interval takes effect immediately.

## Mistakes to avoid

- A Telegram chat id that is not a number is refused.
- A token must look like `123456:ABC-DEF...`.
- Percent limits cannot exceed 100.
- A heartbeat address must start with `https://`.

See [Configuration File](/configuration/config-file) for the exact rules.
