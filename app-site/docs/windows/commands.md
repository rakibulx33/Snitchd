---
description: "Every SnitchD command on Windows, and the terminal dashboard's screens, keys and themes."
---

# Commands and Dashboard on Windows

<p class="page-lead">The commands match the Linux version. Where Windows works differently, the table says so.</p>

## Commands

| Command | What it does |
| --- | --- |
| `snitchd status` | One-screen summary of memory, swap, CPU, processes, disks and recent alerts. |
| `snitchd dashboard` | The terminal dashboard (below). |
| `snitchd sample` | One locked collection: CSV logging, rule check, daily report check and heartbeat. Task Scheduler runs this. |
| `snitchd top [--mem\|--cpu] [N]` | The top `N` (default 5) processes by RAM or CPU. |
| `snitchd zombies` | Explains that Windows has no Unix zombie state. |
| `snitchd orphans` | Processes whose parent process no longer exists. |
| `snitchd tree [PID]` | Indented process tree, for all processes or below `PID`. |
| `snitchd kill PID` | Asks first, asks the window to close, then ends the process; offers a forced end if it is still running. |
| `snitchd pause PID` | Suspends a process. It keeps its memory. |
| `snitchd resume PID\|all` | Lets a paused process run again. |
| `snitchd held` | Lists the processes SnitchD paused. |
| `snitchd health` | Fails when sampling is off or the last sample is older than three intervals. |
| `snitchd report [--dry-run]` | Builds and sends today's report, or prints it with `--dry-run`. |
| `snitchd test-alert` | Sends a test message to check Telegram and email. |
| `snitchd install` | Adds the `snitchd-sample` task. |
| `snitchd uninstall` | Removes the `snitchd-sample` task and resumes paused processes. History is kept. |
| `snitchd config get` | Shows the settings, with secrets hidden. |
| `snitchd config set KEY` | Changes one setting; the value is read from standard input. |
| `snitchd bot [install\|uninstall]` | Runs Telegram control, or adds or removes its logon task. |
| `snitchd --help` / `--version` | The command list / the version. |

Core Windows processes such as `System`, `csrss`, `lsass`, `svchost` and `WmiPrvSE` are never ended or suspended.

## The dashboard

```powershell
snitchd dashboard
```

It has the same screens as on Linux: **F1 Live**, **F2 History**, **F3 Processes**, **F4 Settings**, **F5 Control**, plus **Report** (`6`) and **Help** (`h`), and the process details screen. The [Dashboard Overview](/user-guide/dashboard-overview) shows each one; the screenshots there come from the Linux version.

| Key | What it does |
| --- | --- |
| `F1`-`F5` or `1`-`5`, `←` `→`, Tab | change screen |
| `↑` `↓`, PgUp, PgDn | choose a line or card |
| Enter | process details / change a setting / run an action |
| `k` | end the selected process (asks first) |
| `z` | pause or resume the selected process |
| `s` | sort |
| `f` / `/` | filter / search by name |
| `v` | Processes: state boxes or table |
| `p` or `F6` | freeze the screen |
| `F7` | refresh now |
| `T` | next colour theme |
| `q`, Esc | back; `q` on Live quits |

The mouse is not used on Windows; everything works from the keyboard.

Use Windows Terminal or another console with VT support. The dashboard needs a window of at least 60 by 16; side-by-side cards need 112 by 24, and the logo 30 rows (full size at 36). When the output is redirected, `snitchd dashboard` prints one plain picture and exits.

**Themes:** `snitchd`, `dracula`, `nord`, `gruvbox`, `catppuccin` and `tokyonight`, set with `DASH_THEME` or the `T` key. Set `NO_COLOR=1` or `SNITCHD_DASH_COLOR=0` for plain text.
