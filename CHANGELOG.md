# Changelog

## Unreleased

## 2.2.1

- Fixed: the dashboard closed with an error when the kernel reported less busy CPU time than a moment before, which happens on virtual machines.
- Website: a new Windows section (overview, installation, configuration and alerts, commands and dashboard, how it works, troubleshooting), Linux and Windows install tabs on the landing and download pages, and Linux and Windows wording across the site and FAQ.
- README: links to the Windows guide on the website and a small gallery of dashboard screenshots.
- Windows PowerShell port: map CIM process states correctly; Windows suspended processes are no longer reported as zombies, and the zombie command now explains the platform limitation.
- Windows PowerShell port: reject invalid values from existing config files, including percentages above 100%.
- Windows PowerShell port: protect core services such as `svchost.exe` and `WmiPrvSE.exe` from terminate and suspend actions.
- Windows PowerShell port: let the scheduled Telegram bot run without Task Scheduler's default three-day execution limit.
- CI: run the PowerShell port test suite on Windows.
- Dashboard logo redrawn from the official mark, in square pixels: the watchdog with the `>` prompt as its eye, beside a bold SNITCHD, the tagline and host, kernel and uptime, all centred in a rounded panel.
- The logo fits the terminal: full size at 36 rows or more, a smaller one from 30 rows, and one line on short or narrow screens, on other screens and on plain-ASCII terminals.
- The logo takes the theme's colours; the LIVE badge no longer shifts the header while it pulses.
- Tidier overview cards: aligned labels, plain names ("CPU use", "Available", "Cache"), shorter uptime.
- New landing page for the website: a night-sky hero with a live alert, how it works in four steps, a terminal demo, the dashboard screens, safety notes, an FAQ and three ways to install. Light and dark looks follow your system.
- New screenshots of every main dashboard screen, taken from the current dashboard with invented demo data.
- The website moved to its own address, https://snitchd.gikpik.tech, served from the root of the domain.
- A 30-second video of SnitchD catching a memory leak is now on the website's landing page and in the README (`docs/media/`).

## 2.2.0

- New dashboard look: the SnitchD watchdog logo and a smaller wordmark replace the block letters.
- Six colour themes: `snitchd`, `dracula`, `nord`, `gruvbox`, `catppuccin` and `tokyonight`. Press `T`, or use Settings. New setting `DASH_THEME`.
- 24-bit colour where the terminal supports it, the nearest of 256 colours elsewhere. `NO_COLOR` still works.
- Calmer screen: only the selected row shows a bright `[KILL]` and `[PAUSE]`, and tabs are bracketed only when open.
- Site: new logo, animated landing page, interactive demo, download, FAQ and changelog pages.

## 2.1.0

- Fixed: in the Processes boxes the highlighted card could differ from the process that `k`, `z` and Enter acted on.
- Fixed: the details screen jumped to another process when its own one exited.
- Fixed: the status banner ignored large processes and full disks, and said "healthy" with sampling off.
- Fixed: a frozen screen never offered `SIGKILL`; arrows moved a hidden cursor on short, wide terminals.
- Fixed: cut-off numbers, buttons, tabs and key hints on narrower terminals; "Dead" is now "Disk wait".
- Dashboard says Pause / Resume (was Sleep / Wake) and Freeze for the screen.
- Fixed: the cursor could vanish below the live tables; up/down walk every card and `←` `→` always change screen; a held key no longer lags.
- History groups repeated alerts; table rows are clickable; Esc cancels a search.
- Programs whose name only starts like a shell (for example `shotwell`) are reported as leftovers again.
- Fixed: an email address starting with `-` could be read by `msmtp` as an option.
- Fixed: the state folder was readable by other users if `kill` or `pause` ran before the first sample.
- Fixed: keys typed before the `SIGKILL` question appeared could answer it.
- Fixed: the history charts never appeared with `gawk`, which printed an error on each refresh instead.
- Fixed: the used RAM figure lost its unit, a CPU chart sat beside "Disk wait", and History cut process names short.
- Docs: screenshots of every main screen and three architecture diagrams.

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
