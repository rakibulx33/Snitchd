---
description: Which systems SnitchD runs on, how it reads the kernel, and which environments are untested.
---

# Supported Platforms

## Operating system

SnitchD has separate native implementations for Linux and Windows. Choose the guide for the implementation you are installing; their system data sources and schedulers differ.

| Linux | Windows |
| --- | --- |
| **Runtime:** Bash and Linux `/proc`.<br><br>**Documented systems:** Ubuntu and Debian.<br><br>**Scheduling:** cron or a systemd user timer.<br><br>**Validation:** Linux tests and ShellCheck run in GitHub Actions on Ubuntu.<br><br>**Guide:** [Linux requirements](/getting-started/requirements) and [installation](/installation/overview). | **Runtime:** Windows PowerShell 5.1 or PowerShell 7+, using Windows CIM/WMI and process APIs.<br><br>**Documented systems:** Windows 10 and 11.<br><br>**Scheduling:** Windows Task Scheduler.<br><br>**Validation:** the PowerShell suite runs in GitHub Actions on a Windows runner.<br><br>**Guide:** [Windows README on GitHub](https://github.com/rakibulx33/Snitchd/blob/main/windows/README.md). |

Other Linux distributions may work when the [required tools](/getting-started/requirements) are available, but the project does not separately verify them. macOS and BSD do not have a native SnitchD implementation. Containers and WSL are not separately verified; behavior depends on which `/proc` data the environment exposes.

## Linux implementation details

### Kernels

- Uses `MemAvailable` when the kernel provides it, and falls back to `MemFree + Buffers + Cached` on older kernels. The test suite includes an `old_kernel` fixture for this case.
- Machines **without swap** are handled; the swap rule is skipped when swap total is zero.

### Scheduling

| Scheduler | How |
| --- | --- |
| cron (default) | `snitchd install` adds one line tagged `# snitchd-sample`. |
| systemd user timer | Copy `systemd/snitchd.service` and `systemd/snitchd.timer`, then `systemctl --user enable --now snitchd.timer`. Use **either** cron **or** the timer, not both. |

Both are covered in [Installation Overview](/installation/overview) and [Scheduling Failures](/troubleshooting/scheduling).

### Terminals

The dashboard needs a terminal of at least **60 columns by 16 rows**. Side-by-side tables need **112 by 24**, and the logo needs a height of 30 rows (full size at 36). For plain output set `NO_COLOR=1`; use a UTF-8 locale for the box and bar symbols. When the output is not a terminal (for example piped to a file), `snitchd dashboard` prints one plain picture and exits.

### Time and locale

Timestamps are ISO format (`YYYY-MM-DDTHH:MM:SS`) in the machine's local time, so the CSV files sort and plot correctly.

## Next

[Installation Overview](/installation/overview)
