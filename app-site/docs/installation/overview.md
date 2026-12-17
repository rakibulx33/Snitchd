---
description: "The whole installation in one page: what the installer does, the quick path, and links to each step."
---

# Installation Overview

Installing SnitchD takes four commands and about a minute. The installer works entirely inside your home directory and never needs `sudo`.

::: tip Installing on Windows?
This section covers Linux. The Windows version has its own [installation page](/windows/installation).
:::

## The quick path

```bash
git clone https://github.com/rakibulx33/Snitchd.git
cd Snitchd
./install.sh
snitchd dashboard
```

## What each step does

| Step | Page | What happens |
| --- | --- | --- |
| 1 | [Prerequisites](/installation/prerequisites) | Make sure the needed tools exist. |
| 2 | [Clone the Repository](/installation/clone-repository) | Download the source with Git. |
| 3 | [Run the Installer](/installation/run-installer) | Copy files, link the command, create the config, add the cron job. |
| 4 | [Verify the Installation](/installation/verify-installation) | Confirm the command, config and schedule are in place. |
| 5 | [First Run](/installation/first-run) | Open the dashboard, take a first sample, set up alerts. |
| - | [Uninstallation](/installation/uninstallation) | Remove everything, or only the program. |

## Where things end up

| Path | Contents |
| --- | --- |
| `~/.local/share/snitchd` | The installed program (`bin/`, `lib/`, `c/`, `config/`, `systemd/`, `scripts/`). |
| `~/.local/bin/snitchd` | A link to `bin/snitchd`, so the command works from anywhere. |
| `~/.config/snitchd/snitchd.conf` | Your settings, mode `600`. Created once, never overwritten. |
| `~/.local/state/snitchd/` | CSV history, cool-down markers and other runtime data. |
| Your crontab | One line tagged `# snitchd-sample`. |

## Updating

Pull the new code and run the installer again. Your config is kept.

```bash
cd Snitchd
git pull
./install.sh
```

## Cron or systemd?

The installer uses **cron** by default. If you prefer a **systemd user timer**, see [Sampling Commands](/cli-reference/sampling) and [Scheduling Failures](/troubleshooting/scheduling). Use one or the other, never both.

::: warning Installing from the web
SnitchD is installed from a cloned repository, so you can read `install.sh` before running it. There is no `curl | bash` installer, and you should be wary of any page that suggests one.
:::
