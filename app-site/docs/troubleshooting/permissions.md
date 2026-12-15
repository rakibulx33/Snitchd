---
description: "Fix \"snitchd: command not found\", config permission errors, state folder errors and \"belongs to another user\" refusals."
---

# Command Not Found and Permissions

## `snitchd: command not found`

**Symptoms:** `bash: snitchd: command not found` right after installing.
**Possible cause:** The installer links the command into `~/.local/bin`, which is not on your `PATH`. (It printed a note about this.)
**Diagnose:**

```bash
ls -l ~/.local/bin/snitchd
echo "$PATH" | tr ':' '\n' | grep -x "$HOME/.local/bin"
```

If the first command shows a link and the second prints nothing, `PATH` is the problem.
**Solution:**

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc
```

Open a new terminal if it still fails. If the link itself is missing, run `./install.sh` again.
**Prevention:** Check `snitchd --version` right after installing.

## `config file ... can be read by other users`

**Symptoms:** Every command stops with `snitchd: config file /home/you/.config/snitchd/snitchd.conf can be read by other users. Fix it with: chmod 600 ...`
**Possible cause:** The file's permissions allow group or others to read it (for example after copying it or editing with a tool that changed the mode). SnitchD refuses to run because the file holds your token.
**Diagnose:** `ls -l ~/.config/snitchd/snitchd.conf` (should start with `-rw-------`).
**Solution:** `chmod 600 ~/.config/snitchd/snitchd.conf`
**Prevention:** Edit it with `snitchd config set` or the dashboard, which keep the mode private.

## `cannot read config file`

**Possible cause:** The file is owned by another user or is unreadable.
**Diagnose:** `ls -l ~/.config/snitchd/`
**Solution:** `chown "$USER" ~/.config/snitchd/snitchd.conf && chmod 600 ~/.config/snitchd/snitchd.conf`

## `config: X must be a number` or `must be a whole number`

**Possible cause:** A hand-edited value is not valid (for example `CPU_MAX_PCT=high`, or `LEFTOVER_CPU_PCT=2.5`).
**Diagnose:** `grep -n 'CPU_MAX_PCT\|PCT\|MB\|MIN\|HOUR' ~/.config/snitchd/snitchd.conf`
**Solution:** Correct the value; see [validation rules](/configuration/config-file#validation-rules). Or delete the line to use the default.

## `cannot create state folder`

**Symptoms:** `snitchd: cannot create state folder /home/you/.local/state/snitchd`.
**Diagnose:** `ls -ld ~/.local/state ~/.local/state/snitchd`
**Solution:** Make the folder yours: `sudo chown -R "$USER" ~/.local/state/snitchd`. (A folder created by running something with `sudo` is the usual culprit.)

## `belongs to another user`

**Symptoms:** `snitchd kill` or `pause` answers `pid N (name) belongs to another user (uid U). Run as root if you really need this.`
**Cause:** You can only signal your own processes. This is a safeguard, not a fault.
**Solution:** Use `sudo kill` yourself if you are sure, or ask the owner. SnitchD itself should not be run with `sudo`.

## `not pausing N (name): it could freeze your session`

**Cause:** Pause refuses shells, `sshd`, `tmux`, `systemd` and similar. See [Process Control Safeguards](/security/process-safeguards).
**Solution:** Pick a different process, or kill instead if you really mean it.

## `refusing to kill pid 1`

Init cannot be killed by SnitchD. This is intentional.

## `pid N is a zombie`

A zombie is already dead. Kill its **parent**, as the message says. See [Zombie Processes](/user-guide/zombie-processes).
