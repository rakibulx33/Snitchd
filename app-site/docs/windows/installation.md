---
description: "Install SnitchD on Windows 10 or 11 with PowerShell: what the installer does, how to check it works, and how to update or remove it."
---

# Installation on Windows

<p class="page-lead">Four commands in PowerShell install SnitchD for your own account. No administrator rights, no extra tools.</p>

## Requirements

- Windows 10 or Windows 11.
- Windows PowerShell 5.1, which comes with Windows, or PowerShell 7 and newer.
- Git, to clone the repository (or download the repository as a ZIP from GitHub and unpack it).
- Optional: `msmtp` in your `PATH`, only for email alerts.

Bash, `/proc`, cron and Python are not needed.

## Install

```powershell
git clone https://github.com/rakibulx33/Snitchd.git
cd Snitchd\windows
powershell -ExecutionPolicy Bypass -File .\install.ps1
snitchd dashboard
```

`-ExecutionPolicy Bypass` applies to that one run of the installer only; it does not change your system's policy.

## What the installer does

| Step | Where | What |
| --- | --- | --- |
| 1 | `%LOCALAPPDATA%\Programs\snitchd` | Copies `bin\`, `lib\`, `config\` and `scripts\`. Set `SNITCHD_PREFIX` to use another folder. |
| 2 | `%LOCALAPPDATA%\Microsoft\WindowsApps\snitchd.cmd` | A small command file, so `snitchd` works from any terminal. Set `SNITCHD_BIN_DIR` to use another folder. |
| 3 | `%USERPROFILE%\.config\snitchd\snitchd.conf` | Your settings, copied from `config\snitchd.conf.example` and limited to your account. An existing config is never overwritten. |
| 4 | Task Scheduler | The task `snitchd-sample`, which runs `snitchd sample` every `SAMPLE_INTERVAL_MIN` minutes (5 by default). |

If the command folder is not in your `PATH`, the installer says so and prints the `setx` line that adds it. Open a new terminal afterwards.

## Check that it works

```powershell
snitchd --version
snitchd sample
snitchd health
```

`snitchd health` prints `ok: last sample ... seconds ago` when sampling works. You can also open Task Scheduler and look for `snitchd-sample`.

## Next steps

- [Set up Telegram or email alerts](/windows/configuration#telegram-alerts).
- [Learn the commands and the dashboard keys](/windows/commands).

## Update

Pull the new code and run the installer again. Your config and history are kept.

```powershell
cd Snitchd
git pull
cd windows
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

## Uninstall

From the `windows` folder of the clone:

```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1          # removes the program, the tasks and the command; keeps config and history
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1 -Purge   # removes config and history too, including your Telegram token
```

The uninstaller stops and removes the `snitchd-bot` task, removes `snitchd-sample` and resumes any process SnitchD had paused.

`snitchd install` and `snitchd uninstall` only add or remove the `snitchd-sample` task; they leave the program in place.
