---
description: "A tour of the SnitchD repository: every folder and file, what it does and where to look first."
---

# Project Structure

```text
Snitchd/
├── bin/snitchd              entry point: commands, sampling cycle, kill, cron install
├── lib/
│   ├── common.sh            config, paths, CSV logging and trimming, helpers
│   ├── mem.sh               memory collector
│   ├── proc.sh              process collector, zombies, orphans, tree
│   ├── cpu.sh               CPU, load and context-switch collector
│   ├── disk.sh              disk space, health check, heartbeat
│   ├── rules.sh             alert rules and cool-down
│   ├── notify.sh            Telegram and email delivery
│   ├── report.sh            daily report
│   ├── hold.sh              pause and resume
│   ├── buttons.sh           Telegram buttons, leftover-process list
│   ├── tgbot.sh             Telegram control (the bot)
│   ├── dash.sh              dashboard: data and keys
│   └── dash_view.sh         dashboard: drawing
├── c/                       three demo programs (zombie, orphan, CPU burner)
├── config/snitchd.conf.example
├── systemd/                 snitchd.service, snitchd.timer, snitchd-bot.service
├── scripts/telegram-setup.sh
├── tests/                   test suites and fake /proc trees (tests/fixtures/)
├── docs/                    ARCHITECTURE.md, images/ and diagrams/
├── install.sh, uninstall.sh, Makefile
├── CHANGELOG.md, CONTRIBUTING.md, LICENSE, README.md
└── website/                 this website (VitePress), separate from the program
```

## `bin/snitchd`

Loads `lib/common.sh`, then every other module, and dispatches commands. It is also where `sample`, `status`, `top`, `zombies`, `orphans`, `tree`, `kill`, `report`, `test-alert`, `install`, `uninstall` and `config` live. The file only runs `main` when executed, so tests can `source` it to reach single functions.

## `lib/`: one job per file

| File | Responsibility |
| --- | --- |
| `common.sh` | Defaults and validation of the 16 settings, `config get/set`, the permission check, CSV logging (`log_row`), trimming (`log_trim`), small helpers (`kv_get`, `num_lt`, `num_gt`). |
| `mem.sh` | `mem_summary`, `mem_top`. |
| `proc.sh` | `proc_scan` (one awk reads all processes), `proc_list`, `proc_state_counts`, `proc_zombies`, `proc_orphans`, `proc_tree`, `proc_info`, `proc_start_time`. |
| `cpu.sh` | `cpu_usage`, `cpu_load`, `cpu_ctxt`, `cpu_top`. |
| `disk.sh` | `disk_list`, `health_age`, `health_stale`, `health_watch`, `cmd_health`, `heartbeat_ping`. |
| `rules.sh` | `rules_check` and the zombie and leftover rules, cool-down (`rule_cooldown_ok`, `rule_notify`, `rule_fire`). |
| `notify.sh` | `notify`, `notify_telegram`, `notify_email`. |
| `report.sh` | `report_build`, `maybe_daily_report`. |
| `hold.sh` | `cmd_pause`, `cmd_resume`, `cmd_held`, the `held` file. |
| `buttons.sh` | One-time button tokens, `bot_callback`, `leftover_list`. |
| `tgbot.sh` | `bot_run`, `bot_handle`, `/kill` confirmation, `bot_install`. |
| `dash.sh`, `dash_view.sh` | Dashboard state, key handling, drawing. |

## Runtime locations

| Path | Contents |
| --- | --- |
| `~/.local/share/snitchd/` | The installed copy of `bin`, `lib`, `c`, `config`, `systemd`, `scripts`. |
| `~/.config/snitchd/snitchd.conf` | Your settings. |
| `~/.local/state/snitchd/` | CSV history and other state. |

## The `website/` folder

The website is self-contained and does not touch the watchdog:

```text
website/
├── package.json
├── .vitepress/config.ts          site, navigation, search, SEO
├── .vitepress/theme/             custom theme: CSS, landing page, components
├── docs/                         all pages (Markdown) and docs/public assets
└── scripts/sync-assets.mjs       copies ../docs/images and ../docs/diagrams
```

See [Development Setup](/development/dev-setup) to run it locally.
