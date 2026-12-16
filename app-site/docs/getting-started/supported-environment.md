---
description: Which systems SnitchD runs on, how it reads the kernel, and which environments are untested.
---

# Supported Environment

## Operating system

SnitchD reads the Linux `/proc` filesystem directly, so it needs **Linux**. The project documents and tests Ubuntu and Debian (the install command in the README uses `apt`, and the project's continuous integration runs on `ubuntu-latest`).

| Environment | Status |
| --- | --- |
| Ubuntu, Debian | Documented and tested by the project. |
| Other Linux distributions | Should work if the [required tools](/getting-started/requirements) exist. Only the package names differ. Not separately verified by the project. |
| macOS, BSD, Windows | Not supported: there is no Linux `/proc`. |
| Containers, WSL, other virtual environments | Not verified by the project. Results depend on what `/proc` exposes. |

## Kernels

- Uses `MemAvailable` when the kernel provides it, and falls back to `MemFree + Buffers + Cached` on older kernels. The test suite includes an `old_kernel` fixture for this case.
- Machines **without swap** are handled; the swap rule is skipped when swap total is zero.

## Scheduling

| Scheduler | How |
| --- | --- |
| cron (default) | `snitchd install` adds one line tagged `# snitchd-sample`. |
| systemd user timer | Copy `systemd/snitchd.service` and `systemd/snitchd.timer`, then `systemctl --user enable --now snitchd.timer`. Use **either** cron **or** the timer, not both. |

Both are covered in [Installation Overview](/installation/overview) and [Scheduling Failures](/troubleshooting/scheduling).

## Terminals

The dashboard needs a terminal of at least **60 columns by 16 rows**. Side-by-side tables need **112 by 24**, and the logo needs a height of 30 rows (full size at 36). For plain output set `NO_COLOR=1`; use a UTF-8 locale for the box and bar symbols. When the output is not a terminal (for example piped to a file), `snitchd dashboard` prints one plain picture and exits.

## Time and locale

Timestamps are ISO format (`YYYY-MM-DDTHH:MM:SS`) in the machine's local time, so the CSV files sort and plot correctly.

## Next

[Installation Overview](/installation/overview)
