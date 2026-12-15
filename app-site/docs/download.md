---
sidebar: false
aside: false
title: Download and install
description: "Install SnitchD in four commands, check that it works, update it and remove it. Free, open source, no root needed."
---

# Download SnitchD

<p class="page-lead">SnitchD is installed from a cloned repository, so you can read <code>install.sh</code> before you run it. It works inside your home directory and never needs <code>sudo</code>.</p>

<InstallTabs />

::: tip No `curl | bash`
There is deliberately no one-line web installer. Clone, read, then run.
:::

## Releases

Every version is published as a [GitHub release](https://github.com/rakibulx33/Snitchd/releases) with its notes and a source download. The [latest release](https://github.com/rakibulx33/Snitchd/releases/latest) is the one this page describes. To install a specific version, clone and check out its tag:

```bash
git clone --branch v2.2.0 https://github.com/rakibulx33/Snitchd.git
```

## Before you start

You need a Linux machine (Ubuntu and Debian are tested) with Bash 5 or newer. On Ubuntu or Debian one command installs everything:

```bash
sudo apt install git curl make gcc cron util-linux gawk findutils python3
```

Only that `apt` line uses `sudo`; SnitchD itself never does. Add `msmtp` if you want email alerts. The full list, with what each tool is for, is on [Requirements](/getting-started/requirements).

## What the installer does

| Where | What |
| --- | --- |
| `~/.local/share/snitchd` | The program. |
| `~/.local/bin/snitchd` | A link, so `snitchd` works from anywhere. |
| `~/.config/snitchd/snitchd.conf` | Your settings, mode `600`. Created once, never overwritten. |
| `~/.local/state/snitchd/` | CSV history and runtime data. |
| Your crontab | One line, tagged `# snitchd-sample`. |

## Check that it works

```bash
snitchd --version
snitchd sample
snitchd health
```

`snitchd health` should print `ok: last sample ... seconds ago`. The [verification page](/installation/verify-installation) has four checks.

## Next steps

- [First run](/installation/first-run): open the dashboard and take a first sample.
- [Set up Telegram alerts](/notifications/telegram-bot-setup) or [email alerts](/notifications/email-setup).
- [Learn the dashboard](/user-guide/dashboard-overview).

## Uninstall

```bash
./uninstall.sh            # keeps your config and history
./uninstall.sh --purge    # also deletes them, including your Telegram token
```

See [Uninstallation](/installation/uninstallation). Trouble? Start with [Installation problems](/troubleshooting/installation).
