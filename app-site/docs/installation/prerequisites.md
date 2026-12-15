---
description: Check that your machine has the tools SnitchD needs, and install anything missing.
---

# Prerequisites

**Objective:** confirm that the required tools exist before you run the installer.

## 1. Check the required tools

The installer needs `awk sed grep sort head date flock curl find`. This one-liner prints the name of anything missing:

```bash
for t in awk sed grep sort head date flock curl find; do command -v "$t" >/dev/null || echo "missing: $t"; done
```

No output means everything is present. `command -v` asks the shell whether a program is on your `PATH`.

## 2. Check cron and git

```bash
command -v crontab git
```

You should see two paths. If `crontab` is missing the installer still runs, but prints a warning and does not add the schedule. See [Scheduling Failures](/troubleshooting/scheduling) for the systemd timer alternative.

## 3. Install what is missing (Ubuntu / Debian)

```bash
sudo apt install git curl make gcc cron util-linux gawk findutils shellcheck python3
```

You only need `git`, `curl`, `cron`, `util-linux`, `gawk` and `findutils` to run SnitchD. The rest is optional:

| Package | Needed for |
| --- | --- |
| `python3` | Telegram control and the Telegram setup script. |
| `gcc` | Building the demo programs (zombie, orphan, CPU burner). |
| `make`, `shellcheck` | Running the tests and the linter. |
| `msmtp` | Email alerts (install separately). |

::: tip Make sure cron is running
On some minimal systems the cron service is installed but not started. Check with `systemctl status cron` (or `service cron status`). If it is stopped, start it before you rely on scheduled samples.
:::

## 4. Check your PATH

The `snitchd` command is linked into `~/.local/bin`. See whether that folder is on your `PATH`:

```bash
echo "$PATH" | tr ':' '\n' | grep -x "$HOME/.local/bin"
```

If nothing prints, add it later (the installer reminds you). [Command Not Found](/troubleshooting/permissions) explains how.

## Common problems

| Message | Cause | Fix |
| --- | --- | --- |
| `snitchd install: missing tools: flock` | `util-linux` not installed | `sudo apt install util-linux` |
| `snitchd install: missing tools: curl` | `curl` not installed | `sudo apt install curl` |
| `warning: crontab not found` | `cron` not installed | `sudo apt install cron`, or use the systemd timer |
| `warning: python3 not found` | Only matters for Telegram control | `sudo apt install python3` |

Next: [Clone the Repository](/installation/clone-repository).
