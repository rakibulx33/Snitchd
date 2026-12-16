---
description: "Fix dashboard problems: window too small, garbled symbols, function keys, mouse, plain output, wrong status banner."
---

# Dashboard Problems

## `window too small`

**Symptoms:** `window too small: make it at least 60x16 (q quits)`.
**Cause:** The terminal is smaller than 60 columns by 16 rows.
**Diagnose:** `stty size` prints rows then columns.
**Solution:** Enlarge or maximize the window. Side-by-side tables need 112 x 24; the logo needs height 30 (full size at 36).

## Live shows one table, not two

**Cause:** The terminal is smaller than **112 x 24**, so SnitchD uses compact meters and a single table. Enlarge the window. The same applies to the state boxes on the Processes screen (use `v` to switch to the table).

## Colors or symbols look wrong

**Symptoms:** Boxes show as `?` or odd characters; colors are unreadable.
**Cause:** The locale is not UTF-8, or the terminal has limited colors.
**Diagnose:** `locale | grep -i utf`
**Solution:** Use a UTF-8 locale (for example `export LANG=en_US.UTF-8`). For plain text: `NO_COLOR=1 snitchd dashboard`.

## Function keys (F1 to F7) do nothing

**Cause:** Your terminal or multiplexer captures them (some terminals use F1 for help).
**Solution:** Use the number keys instead: `1` to `5` switch screens, `6` is Report, and `p` freezes (instead of F6). **Tab** and the arrow keys change screens too. `h` shows help.

## The mouse does not work

**Cause:** The terminal does not forward mouse clicks, or an SSH client has mouse reporting off.
**Solution:** Use the keyboard. Everything is reachable without the mouse.

## Keys feel laggy or skip

Hold-down repeat is handled, but a very slow SSH link can lag. Press `p` to freeze while you read.

## It prints one picture and exits

**Cause:** The output is not a terminal (redirected, or run from a script). That is intentional: it prints one plain snapshot.
**Solution:** Run it directly in a terminal.

## `the dashboard (lib/dash.sh) is not available`

**Cause:** The installed copy is incomplete.
**Solution:** Run `./install.sh` again from an up-to-date clone.

## The banner says `[!] OFF` or `sampling is stale`

**Cause:** Regular sampling is off, or no sample for more than three intervals.
**Solution:** `F5` then `o` to switch sampling on, or `snitchd install`. For stale: [Scheduling Failures](/troubleshooting/scheduling).

## Temperature shows `n/a`

SnitchD looks for a hardware temperature sensor and shows `n/a` when none is found. That is normal on many virtual machines.

## A settings change is refused

The message names the reason (for example a bad format). See the [validation rules](/configuration/config-file#validation-rules).

## A process I selected vanished

`pid N is gone` or `This process is gone.` means it exited. Nothing was done.

## Reset the dashboard

There is no dashboard state to reset: quit with `q` and start again.
