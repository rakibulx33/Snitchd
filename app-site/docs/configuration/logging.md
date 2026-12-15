---
description: Where SnitchD writes data, how logs are trimmed, and the advanced environment variables for logging and testing.
---

# Logging Configuration

SnitchD does not have a verbose "log level". Its records are structured files in one state folder.

## The state folder

```text
~/.local/state/snitchd/        (mode 700, private to your user)
```

| File or folder | Purpose |
| --- | --- |
| `memory.csv`, `cpu.csv`, `procs.csv` | One row per sample. See [History](/user-guide/history). |
| `events.csv` | Every rule that fired and every action you took. |
| `cron.log` | Output and errors of the scheduled `snitchd sample` runs. **First place to look when sampling fails.** |
| `cooldown/<rule>` | Marker files for [cool-downs](/configuration/cooldown-settings). |
| `held` | Processes SnitchD paused. |
| `seen_zombies`, `seen_leftover` | Last sample's candidates, for the two-samples-in-a-row rules. |
| `ignored` | Processes you pressed **Keep** or **Ignore** for. |
| `last_report` | Date of the last daily report. |
| `lock` | The sampling lock. |
| `actions/`, `bot_pending`, `bot_offset`, `bot.lock`, `bad_config` | Telegram bot state. |

## Trimming: `SNITCHD_LOG_MAX_ROWS`

| | |
| --- | --- |
| **Purpose** | Maximum rows kept in each CSV file and in `cron.log`. |
| **Default** | `100000` |
| **Accepted** | A whole number from 1 to 999,999,999; anything else falls back to the default. |

A file is trimmed only when it grows **10% past** the limit, back to its newest rows (CSV files keep their header). This avoids rewriting a full log on every sample. It is an optional line you add to the config file yourself (it is not one of the 16 settings and not in `config get`):

```bash
echo 'SNITCHD_LOG_MAX_ROWS=50000' >> ~/.config/snitchd/snitchd.conf
```

## Following the scheduled runs

```bash
tail -f ~/.local/state/snitchd/cron.log
```

Empty output is normal: a healthy sample prints nothing.

## Advanced environment variables

These exist mainly for testing and unusual installs. Normal use does not need them.

| Variable | Default | Effect |
| --- | --- | --- |
| `SNITCHD_STATE` | `~/.local/state/snitchd` | State folder. |
| `SNITCHD_CONFIG` | `~/.config/snitchd/snitchd.conf` | Config file. |
| `SNITCHD_PROC` | `/proc` | Where kernel files are read (tests use fake trees). |
| `SNITCHD_SAMPLE_SECS` | `2` for `sample`, `1` for `status` and `top --cpu` | Length of the CPU measuring window. |
| `SNITCHD_DRY_RUN` | unset | With `1`, messages are printed as `[dry-run] ...` instead of sent. |
| `SNITCHD_DF`, `SNITCHD_CLK_TCK` | `df`, system value | Test hooks. |
| `SNITCHD_DASH_REFRESH` | `2` | Dashboard refresh interval, seconds. |
| `SNITCHD_DASH_COLS`, `SNITCHD_DASH_LINES` | terminal size | Force the dashboard size (useful for plain snapshots). |
| `SNITCHD_DASH_COLOR` | `1` | `0` disables colors. `NO_COLOR` does too. |

::: warning Cron does not see your shell
Variables you export in a terminal are **not** visible to the cron job. Put anything it needs (like `SNITCHD_LOG_MAX_ROWS`) in the config file instead.
:::

Next: [Heartbeat Configuration](/configuration/heartbeat)
