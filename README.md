<img src="app-site/docs/public/logo.svg" alt="" width="96">

# SnitchD

[![CI](https://github.com/rakibulx33/Snitchd/actions/workflows/ci.yml/badge.svg)](https://github.com/rakibulx33/Snitchd/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/rakibulx33/Snitchd)](https://github.com/rakibulx33/Snitchd/releases/latest)

A lightweight process and resource watchdog with **native Linux and Windows implementations**. SnitchD tracks memory, CPU, disks and processes, keeps local history, sends alerts, and provides a terminal dashboard. It runs as your user; it never pauses or kills a process without your action.

## Choose your platform

| Linux | Windows |
| --- | --- |
| **Implementation:** Bash, reading kernel data from `/proc`.<br>**Scheduling:** cron or a systemd user timer.<br>**Process controls:** signals for terminate, pause and resume.<br>**Process states:** detects Linux zombies, orphans and leftover processes.<br>**Dashboard:** keyboard and mouse controls.<br>**Requirements:** Linux, Bash and standard utilities. | **Implementation:** PowerShell, using Windows CIM/WMI and process APIs.<br>**Scheduling:** Windows Task Scheduler.<br>**Process controls:** close-window request, optional force termination, and suspend/resume.<br>**Process states:** detects likely orphan and leftover processes; Windows does not expose Unix zombie states.<br>**Dashboard:** keyboard controls.<br>**Requirements:** Windows 10/11 and Windows PowerShell 5.1 or PowerShell 7+. |

## Quick start

<table>
  <thead>
    <tr><th align="left">Linux (Ubuntu/Debian)</th><th align="left">Windows 10/11</th></tr>
  </thead>
  <tbody>
    <tr>
      <td valign="top"><pre><code>git clone https://github.com/rakibulx33/Snitchd.git
cd Snitchd
./install.sh
snitchd dashboard</code></pre></td>
      <td valign="top"><pre><code>git clone https://github.com/rakibulx33/Snitchd.git
cd Snitchd\windows
powershell -ExecutionPolicy Bypass -File .\install.ps1
snitchd dashboard</code></pre></td>
    </tr>
  </tbody>
</table>

The installers keep your existing configuration when you update. The Linux installer works in your home directory; the Windows installer registers a per-user scheduled task. See the platform guides for requirements and setup details:

- Linux: [installation guide](https://snitchd.gikpik.tech/installation/overview) and [full documentation](https://snitchd.gikpik.tech)
- Windows: [Windows guide on the website](https://snitchd.gikpik.tech/windows/) or [windows/README.md](windows/README.md)

The Windows port is on the `main` branch and is not in a tagged release yet, so clone `main` to get it.

## Shared features

- Periodic memory, swap/page-file, CPU, disk and process monitoring.
- Configurable thresholds, alert cooldowns, CSV history and daily reports.
- Terminal dashboard for live status, process lists, settings, history and actions.
- Optional Telegram alerts and control, email alerts, and a heartbeat URL.
- User-confirmed process actions; no automatic termination or suspension.
- Private configuration and local state files.

The two implementations use the native interfaces and scheduling tools of each operating system. Some process states and dashboard controls differ; see the comparison above and the platform-specific guide.

## Dashboard

Run `snitchd dashboard` after installation. Both versions provide live status, process details, settings and control screens. Linux also supports mouse interaction; the Windows port is keyboard-driven.

![SnitchD live dashboard: system overview, memory and CPU meters, top memory and CPU processes](docs/images/live.png)

<table>
  <tr>
    <td><img src="docs/images/processes.png" alt="Processes screen: running, sleeping, idle and stopped or zombie processes" width="400"><br><sub>Processes</sub></td>
    <td><img src="docs/images/details.png" alt="Process details screen: name, state, user, parent, memory, command line and process tree" width="400"><br><sub>Process details</sub></td>
  </tr>
  <tr>
    <td><img src="docs/images/history.png" alt="History screen: alerts with time, rule, process and detail" width="400"><br><sub>History</sub></td>
    <td><img src="docs/images/settings.png" alt="Settings screen: alert limits, timing, Telegram, email and heartbeat options" width="400"><br><sub>Settings</sub></td>
  </tr>
</table>

*These screenshots show the Linux dashboard with invented demo data. The Windows dashboard has the same screens and keys, without mouse support.*

[Watch the 30-second demo](https://snitchd.gikpik.tech/media/snitchd-promo.mp4) · [Architecture](docs/ARCHITECTURE.md) · [Changelog](CHANGELOG.md)

## Testing

| Linux | Windows |
| --- | --- |
| `make test`<br>`make lint` | `powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\tests\run-tests.ps1` |

GitHub Actions runs both platform suites on pull requests and pushes to `main`, `feature/**` and `fix/**` branches.

## Project links

[About SnitchD](https://snitchd.gikpik.tech/about) · [Contributing](CONTRIBUTING.md) · [MIT License](LICENSE) · [Issue tracker](https://github.com/rakibulx33/Snitchd/issues)
