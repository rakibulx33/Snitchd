# Changelog

## 1.0.0

First release.

- Memory, CPU and process monitoring read directly from `/proc`.
- CSV history, alert rules with cool-down, Telegram and email alerts, daily report.
- Web and terminal dashboards, Telegram control.
- Automatic log trimming (`SNITCHD_LOG_MAX_ROWS`).
- `snitchd --version`, `install.sh`, `uninstall.sh`.
- Control characters in process names are replaced before they are shown or logged.
