---
description: What ./install.sh does, step by step, with the messages it prints and how to fix common errors.
---

# Run the Installer

**Objective:** install SnitchD for your user and switch on regular sampling.

## Run it

From inside the cloned `Snitchd` folder:

```bash
./install.sh
```

If you see `Permission denied`, the file lost its executable bit. Run `bash install.sh` instead.

## What the installer does

`install.sh` works in five stages. Each prints a line starting with `snitchd install:`.

1. **Checks the tools** `awk sed grep sort head date flock curl find`. If any is missing it stops and names them. A missing `crontab` or `python3` only produces a warning.
2. **Copies the program** (`bin`, `lib`, `c`, `config`, `systemd`, `scripts`) to `~/.local/share/snitchd`, replacing any older copy, and links `~/.local/bin/snitchd` to it. It never copies `.git` or `tests`.
3. **Builds the demo programs** `zombie_maker`, `orphan_maker` and `cpu_burner` if `gcc` is installed. Otherwise it says so and continues.
4. **Creates the config** `~/.config/snitchd/snitchd.conf` from the example, only if it does not exist yet, and sets its permissions to `600`.
5. **Switches on sampling** by running `snitchd install`, which writes the cron job. If a systemd timer is already set up, it keeps the timer instead and adds no cron job.

It also restarts the Telegram bot service if you had installed it, because a running bot still has the old code loaded.

## Expected output

The wording below is taken from the script. Your home path and the exact lines will differ (for example, the demo lines appear only if `gcc` exists).

```text
snitchd install: program copied to /home/you/.local/share/snitchd, command linked at /home/you/.local/bin/snitchd
snitchd install: built demo zombie_maker
snitchd install: built demo orphan_maker
snitchd install: built demo cpu_burner
snitchd install: config created: /home/you/.config/snitchd/snitchd.conf
installed: snitchd samples every 5 minutes (cron). Logs: /home/you/.local/state/snitchd
snitchd install: done. Next: put your Telegram token and chat id in /home/you/.config/snitchd/snitchd.conf, then run: snitchd test-alert
```

If `~/.local/bin` is not on your `PATH`, you also see:

```text
snitchd install: note: /home/you/.local/bin is not in your PATH. Add this line to ~/.bashrc:  export PATH="/home/you/.local/bin:$PATH"
```

## Fix the PATH (if needed)

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc
```

## Installer options

The installer reads two optional environment variables. Most people never need them.

| Variable | Default | Meaning |
| --- | --- | --- |
| `SNITCHD_PREFIX` | `~/.local/share/snitchd` | Where the program is copied. It must not be the source folder itself. |
| `SNITCHD_BIN_DIR` | `~/.local/bin` | Where the `snitchd` link is created. |

## Running it again

It is safe to run `./install.sh` again at any time. It refreshes the program, keeps your config, and rewrites the single cron line without duplicating it.

## Errors and fixes

| Message | Meaning and fix |
| --- | --- |
| `missing tools: ...` | Install the named tools. On Ubuntu: `sudo apt install util-linux curl gawk findutils`. |
| `cannot create ... ` | You cannot write to your home directory. Check ownership and free space. |
| `could not switch sampling on` | `crontab` failed. Check `crontab -l` works, or use the systemd timer. |
| `SNITCHD_PREFIX is the source folder itself` | Choose a different folder for `SNITCHD_PREFIX`. |

More in [Installation Problems](/troubleshooting/installation). Next: [Verify the Installation](/installation/verify-installation).
