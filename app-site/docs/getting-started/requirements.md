---
description: "Everything SnitchD needs on the machine: required tools, optional tools, and what each one is for."
---

# Requirements

SnitchD is a set of Bash scripts, so there is nothing to compile for the program itself. It needs a Linux machine with a handful of standard tools. For Windows, see [Windows requirements](/windows/installation#requirements).

## Required tools

The installer checks for these and stops if any is missing:

| Tool | Used for | Package on Ubuntu/Debian |
| --- | --- | --- |
| `awk` | Parsing `/proc` and CSV files (`gawk` is listed in the project's install line) | `gawk` |
| `sed`, `grep`, `sort`, `head`, `date` | Text handling and timestamps | `coreutils`, `sed`, `grep` |
| `flock` | The lock that stops two samples overlapping | `util-linux` |
| `curl` | Telegram messages and the heartbeat ping | `curl` |
| `find` | Permission check on the config file, file ages | `findutils` |

The disk check also uses `df` and `timeout` (both from `coreutils`).

## Needed for scheduling

| Tool | Notes |
| --- | --- |
| `cron` (`crontab`) | Default way to run `snitchd sample`. The installer only warns if it is missing. |
| *or* `systemd` user session | The alternative: a user timer. Also needed for the Telegram bot service. |

## Optional tools

| Tool | When you need it |
| --- | --- |
| `python3` | **Only** for Telegram control and Telegram setup (short `python3 -I` JSON snippets, standard library only). |
| `msmtp` | Only for email alerts. |
| `gcc` | Only to build the three demo programs in `c/`. |
| `make`, `shellcheck` | Only for development: `make test` and `make lint`. |

## One command for Ubuntu or Debian

```bash
sudo apt install git curl make gcc cron util-linux gawk findutils shellcheck python3
```

Add `msmtp` for email:

```bash
sudo apt install msmtp
```

::: info Bash version
The project does not state a minimum Bash version. The dashboard code uses `EPOCHREALTIME`, which arrived in Bash 5.0, so use Bash 5 or newer. Ubuntu 24.04 ships Bash 5.2. Check yours with `bash --version`.
:::

## Permissions

You do **not** need root. SnitchD installs into your home directory (`~/.local/share/snitchd`, `~/.local/bin`, `~/.config/snitchd`, `~/.local/state/snitchd`) and runs as your user.

## Next

[Supported Environment](/getting-started/supported-environment), then [Prerequisites](/installation/prerequisites) for a step-by-step check.
