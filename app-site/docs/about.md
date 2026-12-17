---
description: "About SnitchD: its Linux and Windows implementations, design principles, license and project website."
---

# About SnitchD

<LogoMark label="SnitchD logo: a watchdog in profile whose eye and mouth are a shell prompt" style="width:120px;color:var(--vp-c-brand-1);margin:24px 0" />

SnitchD is an open-source process and resource watchdog. It helps you notice memory, CPU, disk and process problems, review local history, and decide what action to take. The project provides separate native implementations for Linux and Windows.

## Project facts

| | |
| --- | --- |
| **Name** | SnitchD (command: `snitchd`) |
| **License** | MIT |
| **Repository** | [github.com/rakibulx33/Snitchd](https://github.com/rakibulx33/Snitchd) |
| **Runs as** | Your user account; no root or administrator access required for normal operation |
| **Shared design** | Local history, configurable alerts, terminal dashboard, user-controlled process actions |

## Linux and Windows

| Linux | Windows |
| --- | --- |
| **Implementation:** Bash. Collects kernel information directly from `/proc`.<br><br>**Scheduling:** cron or a systemd user timer.<br><br>**Process states:** reports zombies, likely orphans and leftover processes.<br><br>**Process actions:** sends signals to pause, resume or terminate after confirmation.<br><br>**Dashboard:** keyboard and mouse interaction.<br><br>**Setup:** [Linux installation guide](/installation/overview) | **Implementation:** PowerShell. Collects process and system information through Windows CIM/WMI and process APIs.<br><br>**Scheduling:** Windows Task Scheduler.<br><br>**Process states:** reports likely orphans and leftover processes. Windows does not expose Unix zombie states.<br><br>**Process actions:** requests a window close, offers force termination, and supports suspend/resume.<br><br>**Dashboard:** keyboard interaction.<br><br>**Setup:** [Windows guide on GitHub](https://github.com/rakibulx33/Snitchd/blob/main/windows/README.md) |

The implementations share the project’s goals and familiar commands, but use different operating-system interfaces. Consult the guide for your platform for its full command list, configuration, security behavior and limitations.

## Design principles

- **Small and readable.** Uses native scripting and local files without requiring a monitoring server or database.
- **Uses operating-system data directly.** Linux reads `/proc`; Windows uses CIM/WMI and native process APIs.
- **Tells, never acts alone.** Alerts support investigation; process actions require a user decision.
- **Careful with secrets.** Configuration is restricted to the user and credentials are not placed in command-line arguments.
- **Tested on both platforms.** GitHub Actions runs the Linux test and lint checks and the Windows PowerShell test suite.

## Where to go next

- New here? [Introduction](/getting-started/introduction) and [installation](/installation/overview).
- Curious how the Linux implementation works? [How SnitchD Works](/getting-started/how-it-works).
- Need Windows setup details? [Windows README](https://github.com/rakibulx33/Snitchd/blob/main/windows/README.md).
- Want to help? [Contributing](/development/contributing) and [Reporting Bugs](/development/reporting-bugs).

## About this website

This is the project website for SnitchD: a landing page, Linux documentation, a user guide, download information, an FAQ and the changelog. It is built with [VitePress](https://vitepress.dev) from the `app-site/` folder and published with GitHub Pages. The Windows implementation has its own guide in the repository. Screenshots and architecture diagrams live in `docs/`; dashboard screenshots use invented demo data.

Something wrong or missing? Use **Edit this page on GitHub** at the bottom of any page.

## The logo

A watchdog in profile. Its eye is the shell prompt `>` and its mouth is the cursor `_`, because SnitchD lives in the terminal and speaks up when something is wrong. On this site the ear shows its mood: up when something needs attention, leaning back when all is calm.

## License

SnitchD is released under the [MIT License](https://github.com/rakibulx33/Snitchd/blob/main/LICENSE).
