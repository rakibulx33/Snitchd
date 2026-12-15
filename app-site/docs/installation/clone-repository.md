---
description: Download the SnitchD source with Git and look around before installing.
---

# Clone the Repository

**Objective:** get a local copy of the SnitchD source code.

## Steps

```bash
git clone https://github.com/rakibulx33/Snitchd.git
cd Snitchd
```

| Command | What it does |
| --- | --- |
| `git clone <url>` | Downloads the whole repository into a new folder named `Snitchd`. |
| `cd Snitchd` | Moves into that folder, where `install.sh` lives. |

## Look before you run

It is good practice to read an installer before running it. The script is short:

```bash
less install.sh
```

Press `q` to leave `less`. The top of the file explains what it does, and the [next page](/installation/run-installer) walks through it step by step.

## What you cloned

```text
bin/snitchd        the command
lib/               the modules (collectors, rules, dashboard, bot)
c/                 three small demo programs
config/            the example configuration
systemd/           optional service and timer files
scripts/           the Telegram setup helper
install.sh         the installer
uninstall.sh       the uninstaller
tests/             test suites and fake /proc trees
docs/              screenshots and architecture diagrams
```

## Troubleshooting

| Symptom | Fix |
| --- | --- |
| `git: command not found` | `sudo apt install git` |
| `Could not resolve host: github.com` | Check your internet connection or proxy. |
| `destination path 'Snitchd' already exists` | The folder exists. Use `cd Snitchd && git pull` to update it instead. |

Next: [Run the Installer](/installation/run-installer).
