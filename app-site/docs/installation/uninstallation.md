---
description: Remove SnitchD cleanly, keep or purge your config and logs, and undo the systemd timer or bot.
---

# Uninstallation

**Objective:** remove SnitchD from your machine.

## Remove the program

From the cloned folder:

```bash
./uninstall.sh
```

This keeps your config and your history. Everything else is removed.

## What `uninstall.sh` does

In this order, so nothing keeps running a removed program:

1. Stops the Telegram bot service, if you installed it.
2. Resumes every process SnitchD paused, so nothing stays frozen.
3. Removes the cron job (or, if you have no `crontab`, disables the systemd timer).
4. Deletes the timer and service unit files it copied.
5. Removes the `~/.local/bin/snitchd` link, only if it points at the installed copy.
6. Deletes `bin`, `lib`, `c`, `config`, `systemd` and `scripts` from `~/.local/share/snitchd`, and the folder itself if it is then empty.

Expected closing message:

```text
snitchd uninstall: program removed
snitchd uninstall: kept your config (/home/you/.config/snitchd) and logs (/home/you/.local/state/snitchd). Remove them with: ./uninstall.sh --purge
```

## Remove config and history too

```bash
./uninstall.sh --purge
```

::: danger This deletes your data
`--purge` removes `~/.config/snitchd` (including your Telegram token) and `~/.local/state/snitchd` (all CSV history). Export anything you want to keep first. The state folder path is fixed on purpose so a stray variable can never point `--purge` at another folder.
:::

Any other argument is rejected with `usage: ./uninstall.sh [--purge]`.

## Only switch off sampling

If you just want to pause monitoring, do not uninstall:

```bash
snitchd uninstall
```

This resumes paused processes and removes the cron job (or disables the systemd timer), but keeps the program, config and logs. Turn it back on with `snitchd install`.

## Remove the Telegram bot only

```bash
snitchd bot uninstall
```

## Check that it is gone

```bash
command -v snitchd        # should print nothing
crontab -l | grep snitchd # should print nothing
```

The `Snitchd` folder you cloned is not touched; delete it yourself if you no longer need it.
