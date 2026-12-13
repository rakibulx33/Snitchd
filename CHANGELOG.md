# Changelog

## 2.0.0

Breaking: the web dashboard is removed. `snitchd dashboard` opens the terminal dashboard.

- New terminal dashboard: tabs, arrow-key navigation, process details, every setting editable.
- Much faster: processes are read once per refresh by a single awk.
- New alerts: disk almost full, leftover processes, stopped sampling; optional heartbeat URL.
- Pause and resume processes; Telegram alerts with action buttons.
- New settings: `DISK_USED_MAX_PCT`, `LEFTOVER_CPU_PCT`, `LEFTOVER_RSS_MB`, `HEARTBEAT_URL`.
- Fixed: a quote in a process name broke the CSV history, a reused PID could be killed, the installer
  added a cron job beside the systemd timer, uninstall failed without `crontab`.

## 1.0.0

First release.

- Memory, CPU and process monitoring read directly from `/proc`.
- CSV history, alert rules with cool-down, Telegram and email alerts, daily report.
- Web and terminal dashboards, Telegram control.
- Automatic log trimming (`SNITCHD_LOG_MAX_ROWS`).
- `snitchd --version`, `install.sh`, `uninstall.sh`.
- Control characters in process names are replaced before they are shown or logged.
