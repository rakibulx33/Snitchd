---
sidebar: false
aside: false
title: Download and install
description: "Install SnitchD on Linux or Windows in four commands, check that it works, update it and remove it. Free, open source, no root or admin needed."
---

# Download SnitchD

<p class="page-lead">SnitchD is installed from a cloned repository, so you can read the installer before you run it. It works inside your home folder and never needs <code>sudo</code> or administrator rights. Pick your system below.</p>

## Linux

<InstallTabs />

::: tip No `curl | bash`
There is deliberately no one-line web installer. Clone, read, then run.
:::

## Windows

<InstallTabs platform="windows" />

The Windows version is a native PowerShell port that runs on Windows 10 and 11 with Windows PowerShell 5.1 or PowerShell 7. It installs under `%LOCALAPPDATA%`, keeps your settings in `%USERPROFILE%\.config\snitchd`, and uses Task Scheduler instead of cron. Everything else, from requirements to uninstalling, is in the [Windows guide](/windows/).

::: info Windows is on the main branch
The Windows port was added after the 2.2.0 release, so the `v2.2.0` tag does not contain it. Clone the main branch, as the commands above do.
:::

## Releases

Every version is published as a [GitHub release](https://github.com/rakibulx33/Snitchd/releases) with its notes and a source download. The [latest release](https://github.com/rakibulx33/Snitchd/releases/latest) is the one the Linux steps describe; the Windows port is not in a release yet. To install a specific version, clone and check out its tag:

```bash
git clone --branch v2.2.0 https://github.com/rakibulx33/Snitchd.git
```

## Before you start on Linux

You need a Linux machine (Ubuntu and Debian are tested) with Bash 5 or newer. On Ubuntu or Debian one command installs everything:

```bash
sudo apt install git curl make gcc cron util-linux gawk findutils python3
```

Only that `apt` line uses `sudo`; SnitchD itself never does. Add `msmtp` if you want email alerts. The full list, with what each tool is for, is on [Requirements](/getting-started/requirements).

## What the Linux installer does

| Where | What |
| --- | --- |
| `~/.local/share/snitchd` | The program. |
| `~/.local/bin/snitchd` | A link, so `snitchd` works from anywhere. |
| `~/.config/snitchd/snitchd.conf` | Your settings, mode `600`. Created once, never overwritten. |
| `~/.local/state/snitchd/` | CSV history and runtime data. |
| Your crontab | One line, tagged `# snitchd-sample`. |

## Check that it works

On Linux:

```bash
snitchd --version
snitchd sample
snitchd health
```

`snitchd health` should print `ok: last sample ... seconds ago`. The [verification page](/installation/verify-installation) has four checks. On Windows, see [Check that it works](/windows/installation#check-that-it-works).

## Next steps

- [First run](/installation/first-run): open the dashboard and take a first sample.
- [Set up Telegram alerts](/notifications/telegram-bot-setup) or [email alerts](/notifications/email-setup).
- [Learn the dashboard](/user-guide/dashboard-overview).

## Uninstall

On Linux:

```bash
./uninstall.sh            # keeps your config and history
./uninstall.sh --purge    # also deletes them, including your Telegram token
```

See [Uninstallation](/installation/uninstallation). On Windows, run `.\uninstall.ps1` from the `windows` folder, or add `-Purge` to delete your settings and history too ([Windows uninstall](/windows/installation#uninstall)). Trouble? Start with [Installation problems](/troubleshooting/installation).
