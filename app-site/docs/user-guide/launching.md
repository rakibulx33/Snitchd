---
description: How to start the SnitchD terminal dashboard, quit it, and what to do when the window is too small.
---

# Launching SnitchD

## Start the dashboard

```bash
snitchd dashboard
```

The dashboard takes over your terminal and refreshes every 2 seconds. It reads `/proc` and the state folder live, so it works even if sampling is switched off.

Accepted forms: `snitchd dashboard`, `snitchd dashboard --terminal` and `snitchd dashboard -t` all do the same. `snitchd dashboard -h` prints `usage: snitchd dashboard`. The old `--port` and `--no-browser` options were removed in 2.0.0 together with the web dashboard, and now print a message saying so.

## Quit

Press **q** on the Live screen. On any other screen, **q** or **Esc** goes back to Live first.

## Terminal size

| Size | What you get |
| --- | --- |
| Smaller than **60 x 16** | `window too small: make it at least 60x16 (q quits)` |
| **60 x 16** or larger | One table at a time, with compact meters. |
| **112 x 24** or larger | Live shows memory and CPU tables side by side; Processes can show state boxes. |
| Height of **30** rows or more | Live also shows the SnitchD logo: a smaller one from 30 rows, full size from 36. |

Resize the window while the dashboard is open and it redraws.

## Colors and symbols

| Need | Do this |
| --- | --- |
| Plain text, no colors | Run with `NO_COLOR=1 snitchd dashboard`. |
| Boxes and bars look wrong | Use a UTF-8 locale. Without one, ASCII stand-ins are used. |

## Without a terminal

If the output is not a terminal (for example when you redirect it to a file), `snitchd dashboard` prints **one plain picture** without colors and exits. This is handy for a quick text snapshot:

```bash
snitchd dashboard > snapshot.txt
```

## Frozen or live?

The badge at the top right shows `LIVE` (with a small pulse) or `FROZEN`. Press **p** or **F6** to freeze the picture so you can read it, and again to unfreeze. **F7** refreshes immediately.

## Next

[Dashboard Overview](/user-guide/dashboard-overview)
