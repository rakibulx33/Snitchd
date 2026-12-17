---
description: Start here. What SnitchD is, who it is for, and how this documentation is organized.
---

# Introduction

<p class="page-lead">SnitchD is a lightweight process and resource watchdog for Linux and Windows. The Linux version is written in Bash and the Windows version in PowerShell. It samples your machine every few minutes, warns you when memory, CPU, disk or processes go wrong, and gives you a terminal dashboard to look around and act.</p>

## Who this documentation is for

You do not need to be a Linux monitoring expert. If you can open a terminal and run a command, you can use SnitchD. Technical terms such as *zombie process*, *swap* or *SIGTERM* are explained the first time they appear, and each one has a dedicated page.

## What you will find here

| Section | Read it when you want to... |
| --- | --- |
| [Getting Started](/getting-started/what-is-snitchd) | Understand what SnitchD does and what it needs. |
| [Installation](/installation/overview) | Install it on Linux, check that it works, or remove it. |
| [Windows](/windows/) | Install and use the Windows version. |
| [User Guide](/user-guide/launching) | Learn every dashboard screen and keyboard shortcut. |
| [Configuration](/configuration/overview) | Change alert limits, timing, Telegram, email or the heartbeat. |
| [Notifications](/notifications/overview) | Set up Telegram and email alerts. |
| [CLI Reference](/cli-reference/) | Look up a command and its arguments. |
| [Practical Examples](/examples/) | Follow a step-by-step tutorial for a real task. |
| [Security](/security/overview) | See how the config file, token and process control are protected. |
| [Troubleshooting](/troubleshooting/) | Fix a problem you are seeing right now. |
| [Development](/development/project-structure) | Read the code, run the tests, contribute. |

## The fastest way in

If you only have two minutes, run these four commands and then read [First Run](/installation/first-run):

```bash
git clone https://github.com/rakibulx33/Snitchd.git
cd Snitchd
./install.sh
snitchd dashboard
```

::: tip The documentation follows the code
Every command, option and default on this site was checked against the repository at version **2.2.0**. If you ever find a page that disagrees with the program, [open an issue](/development/reporting-bugs).
:::

## About the screenshots

All dashboard screenshots come from the repository and show **invented demo data** (a host called `demo-server`). They illustrate the layout, not your machine.

<ShotFigure name="live" alt="The SnitchD Live screen with system overview, memory and swap meters, CPU and process states, and top memory and CPU consumers." caption="The Live screen" />
