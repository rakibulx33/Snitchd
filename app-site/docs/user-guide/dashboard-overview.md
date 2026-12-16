---
description: The layout of the dashboard, every screen, every keyboard shortcut, and mouse support.
---

# Dashboard Overview

## Layout

From top to bottom the dashboard shows:

1. **Title bar** with the version, host name, clock and the `LIVE` / `FROZEN` badge.
2. **Banner** with host, kernel and uptime. On Live, a tall terminal shows the watchdog logo and SNITCHD in a rounded panel instead; other screens keep one line.
3. **Status box**: `[✓] STATUS` when all is well, `[!] ALERT` when something is over a limit, or `[!] OFF` when sampling is off.
4. **Tabs**: F1 Live, F2 History, F3 Processes, F4 Settings, F5 Control, F6 Freeze, F7 Refresh.
5. **Body**: the current screen.
6. **Context line** (for example `Selected PID 950 (search-index) | parent 1 | 4 threads | show: all`).
7. **Key hints**: the keys that work on this screen.

<ShotFigure name="live" alt="The Live screen showing the title bar, status box, tabs, cards, tables and key hints." caption="Live screen with every layout element" />

## The screens

| Screen | Open with | What it shows |
| --- | --- | --- |
| **Live** | `F1` or `1` | System overview, memory and swap, CPU and process states, top memory and CPU consumers. See [Live Monitoring](/user-guide/live-monitoring). |
| **History** | `F2` or `2` | Every alert, newest first. See [History](/user-guide/history). |
| **Processes** | `F3` or `3` | All processes by state, as boxes or a table. See [Process Explorer](/user-guide/process-explorer). |
| **Settings** | `F4` or `4` | All 17 settings, editable. See [Settings](/user-guide/settings). |
| **Control** | `F5` or `5` | Everyday actions. See [Process Control](/user-guide/process-control#the-control-screen). |
| **Report** | `6` | Today's summary. See [Daily Reports](/user-guide/daily-reports). |
| **Help** | `h` or `?` | The built-in key list. |
| **Details** | `Enter` on a process | One process with command line and tree. See [Process Tree](/user-guide/process-tree). |

## Keyboard shortcuts

These are taken from the dashboard's own help screen and key handler.

### Navigation

| Key | Action |
| --- | --- |
| `F1`-`F5` or `1`-`5` | Switch screen. `6` opens Report. |
| `←` `→` | Previous or next screen. |
| `Tab` / `Shift-Tab` | Next or previous screen (in the state-box grid: next or previous box). |
| `↑` `↓`, `PgUp`, `PgDn` | Choose a line or card, continuing into the next table or box. |
| `Enter` | Inspect the process, change the setting, or run the action. |
| `F6` or `p` | Freeze or unfreeze the screen. |
| `F7` | Refresh now. |
| `T` | Next colour theme (saved). See [Dashboard themes](/user-guide/settings#dashboard-themes). |
| `h` or `?` | Help. |
| `q` or `Esc` | Back to Live. `q` on Live quits. `Esc` on Live clears search and filter. |

### Process actions (Live and Processes)

| Key | Action |
| --- | --- |
| `k` | Kill the selected process. Asks first: `SIGTERM`, then `SIGKILL` only if you agree. |
| `z` | Pause the selected process, or resume it if it is paused. |
| `s` | Sort by CPU, memory, PID or name (not on the side-by-side Live screen). |
| `v` | Processes: switch between state boxes and a table. |
| `f` | Filter: all, mine, zombies, orphans, paused (each press moves to the next). |
| `/` | Search by name or PID. `Esc` cancels. |

### Details screen

| Key | Action |
| --- | --- |
| `k`, `z` | Kill or pause this process. |
| `↑` `↓` | Scroll. |
| `←` | Back. |

### Settings screen

| Key | Action |
| --- | --- |
| `Enter` | Open a number (arrows change it, or type; `Enter` saves, `Esc` cancels), or type a text value. |
| `Space` | Switch on or off. |
| `+` / `-` | Adjust. |
| `r` | Restore the default. |

### Control screen

Press the letter shown next to an action, or choose with the arrows and press `Enter`. See [Process Control](/user-guide/process-control#the-control-screen).

## Mouse

The mouse works on tabs, rows, cards, `[KILL]`, `[PAUSE]` / `[RESUME]` and Yes / No buttons. The wheel scrolls.

## Confirmation dialogs

Any action that changes a process asks first. Press `y` for Yes, anything else (or `n`) for No. You can also use the arrow keys to pick and `Enter` to confirm, or click Yes / No.

Next: [Live Monitoring](/user-guide/live-monitoring)
