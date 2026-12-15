---
description: "Fix problems with ./install.sh: missing tools, permission denied, directories, cron job, demo programs and the bot after an update."
---

# Installation Problems

## `missing tools: ...`

**Symptoms:** `snitchd install: missing tools: flock` (or `curl`, `awk`, ...). The installer stops.
**Possible cause:** A required program is not installed.
**Diagnose:** `for t in awk sed grep sort head date flock curl find; do command -v $t >/dev/null || echo missing: $t; done`
**Solution:** `sudo apt install util-linux curl gawk findutils` (adjust for your distribution).
**Prevention:** Check [Prerequisites](/installation/prerequisites) first.

## `Permission denied` when running `./install.sh`

**Symptoms:** `bash: ./install.sh: Permission denied`.
**Possible cause:** The file is not marked executable (for example after copying from a ZIP).
**Diagnose:** `ls -l install.sh`
**Solution:** `bash install.sh`, or `chmod +x install.sh && ./install.sh`.
**Prevention:** Use `git clone` rather than a ZIP download.

## `cannot create ...` or `could not copy ...`

**Symptoms:** `snitchd install: cannot create /home/you/.local/share/snitchd or /home/you/.local/bin`.
**Possible cause:** No write access to your home directory, a full disk, or a file in the way.
**Diagnose:** `df -h ~` and `ls -ld ~ ~/.local ~/.config`
**Solution:** Free space, or fix ownership of the folders (`ls -ld` should show your user).
**Prevention:** Never run the installer with `sudo`; that creates root-owned files in your home.

## `SNITCHD_PREFIX is the source folder itself`

**Symptoms:** The installer stops at once with that message.
**Possible cause:** `SNITCHD_PREFIX` points to the cloned folder.
**Diagnose:** `echo $SNITCHD_PREFIX`
**Solution:** `unset SNITCHD_PREFIX`, or choose a different folder.

## Warning: `crontab not found`

**Symptoms:** `warning: crontab not found. Install cron ... or use the systemd timer` and no cron job.
**Possible cause:** `cron` is not installed.
**Diagnose:** `command -v crontab`
**Solution:** `sudo apt install cron`, then `snitchd install`. Or use the [systemd timer](/cli-reference/sampling#using-a-systemd-user-timer-instead-of-cron).

## `could not switch sampling on`

**Symptoms:** The installer ends with that error.
**Possible cause:** `crontab` exists but failed to write (a restricted account, or a broken crontab).
**Diagnose:** `crontab -l` and `snitchd install`
**Solution:** Fix whatever `crontab -l` complains about, then re-run `snitchd install`.

## Demo programs were not built

**Symptoms:** `no gcc found: demo programs in c/ were not built`.
**Possible cause:** `gcc` is not installed. The rest of SnitchD is unaffected.
**Solution:** `sudo apt install gcc`, then `./install.sh` again. Only the tutorials that use `zombie_maker`, `orphan_maker` or `cpu_burner` need them.

## `python3 not found` warning

**Meaning:** Only Telegram control and the Telegram setup script need it. `sudo apt install python3`.

## The bot behaves like the old version after an update

**Possible cause:** A running bot keeps the old code loaded. The installer restarts it automatically when the service exists, and warns otherwise.
**Solution:** `systemctl --user restart snitchd-bot`

## Re-installing cleanly

```bash
./uninstall.sh      # keeps config and history
./install.sh
```

Use `./uninstall.sh --purge` only if you also want to delete your config and history. See [Uninstallation](/installation/uninstallation).
