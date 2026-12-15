---
description: "Reference for snitchd dashboard: forms, behavior with and without a terminal, and size requirements."
---

# dashboard

## Syntax

```text
snitchd dashboard [--terminal | -t | -h | --help]
```

## Description

Opens the full-screen terminal dashboard: Live, History, Processes, Settings, Control, Report and Help. It refreshes every 2 seconds and works with keyboard and mouse.

## Arguments

| Argument | Meaning |
| --- | --- |
| *(none)*, `--terminal`, `-t` | Open the dashboard. |
| `-h`, `--help` | Print `usage: snitchd dashboard`. |
| `--port`, `--no-browser` | Removed in 2.0.0 (the web dashboard is gone). Prints `snitchd: the web dashboard was removed in 2.0.0. Run: snitchd dashboard` and exits with status 1. |
| anything else | `usage: snitchd dashboard`, exit status 1. |

## Example

```bash
snitchd dashboard
```

See [Launching SnitchD](/user-guide/launching) and the [Dashboard Overview](/user-guide/dashboard-overview) for every screen and shortcut.

## Expected behavior

| Situation | Result |
| --- | --- |
| Terminal of 60 x 16 or more | The live dashboard. |
| Smaller terminal | `window too small: make it at least 60x16 (q quits)`. |
| Output is not a terminal | One plain, uncolored picture is printed, then the command exits. |
| `NO_COLOR` set | No colors. |

## Environment

| Variable | Effect |
| --- | --- |
| `NO_COLOR` | Disables colors. |
| `SNITCHD_DASH_COLOR=0` | Disables colors. |
| `SNITCHD_DASH_REFRESH` | Refresh interval in seconds (default 2). |
| `SNITCHD_DASH_COLS`, `SNITCHD_DASH_LINES` | Force the drawing size. |

## Related

[Process Control Commands](/cli-reference/process-control), [Settings](/user-guide/settings).
