---
description: The current SnitchD version, what changed across releases, and where future plans would be recorded.
---

# Project Status

## Current version

**SnitchD 2.2.1** (`snitchd --version` prints `snitchd 2.2.1`).

## Release history

From the repository's `CHANGELOG.md`:

### 2.2.1

- Fixed: the dashboard could close with an error on virtual machines, when the kernel reported less busy CPU time than a moment before.
- The native Windows version, written in PowerShell, is included.
- The dashboard logo is redrawn from the official mark and fits the terminal: full size from 36 rows, smaller from 30, one line below that. The overview cards have tidier labels.
- This website has a new landing page, with a light and a dark look.
- New screenshots of every main screen, taken from the current dashboard with invented demo data.

### 2.2.0

A new look for the terminal dashboard: the watchdog logo, six colour themes (`DASH_THEME`, the `T` key), 24-bit colour with a 256-colour fallback, and calmer action buttons. See the [changelog](/changelog).

### 2.1.0

Mostly fixes and polish on the terminal dashboard:

- The highlighted card in the Processes boxes now matches the process that `k`, `z` and `Enter` act on.
- The status banner accounts for large processes and full disks, and no longer says "healthy" with sampling off.
- A frozen screen offers `SIGKILL`; cursor, narrow-terminal and key-hint fixes; "Dead" is now "Disk wait".
- The dashboard says Pause / Resume and Freeze.
- History groups repeated alerts; table rows are clickable; Esc cancels a search.
- Fixes: an email address starting with `-` could be read by `msmtp` as an option; the state folder could be readable by other users if `kill` or `pause` ran before the first sample; keys typed before the `SIGKILL` question could answer it.
- Docs: screenshots of every main screen and three architecture diagrams.

### 2.0.0

**Breaking:** the web dashboard was removed; `snitchd dashboard` opens the terminal dashboard.

- New terminal dashboard with tabs, arrow-key navigation, process details and editable settings; much faster process reading.
- New alerts: disk almost full, leftover processes, stopped sampling; optional heartbeat URL.
- Pause and resume; Telegram alerts with action buttons.
- New settings: `DISK_USED_MAX_PCT`, `LEFTOVER_CPU_PCT`, `LEFTOVER_RSS_MB`, `HEARTBEAT_URL`.
- Fixes: a quote in a process name broke the CSV history; a reused PID could be killed; the installer added a cron job beside the systemd timer; uninstall failed without `crontab`.

### 1.0.0

First release: memory, CPU and process monitoring from `/proc`; CSV history; alert rules with cool-down; Telegram and email alerts; daily report; Telegram control; automatic log trimming; `install.sh` and `uninstall.sh`.

## Future development

The repository does **not** publish a roadmap, so none is claimed here. Planned or requested work, if any, is tracked in the repository's issues and pull requests: <https://github.com/rakibulx33/Snitchd/issues>.

## Quality status

| Check | Status |
| --- | --- |
| Test suite (`make test`) | 15 suites, all passing when run for this documentation. |
| Lint (`make lint`) | Run by CI on every pull request. |
| Continuous integration | `.github/workflows/ci.yml` runs lint and tests. |

## Keeping up to date

```bash
cd Snitchd && git pull && ./install.sh
```

Your config is kept. Read `CHANGELOG.md` for what changed.
