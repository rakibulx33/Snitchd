---
description: "About SnitchD: what it is, who maintains it, its design principles, license and how this site relates to the project."
---

# About SnitchD

<LogoMark label="SnitchD logo: a watchdog in profile whose eye and mouth are a shell prompt" style="width:120px;color:var(--vp-c-brand-1);margin:24px 0" />

SnitchD is an open-source **Linux process and resource watchdog** written in Bash. It samples your machine every few minutes, warns you on Telegram or email when memory, CPU, disk or processes go wrong, and gives you a terminal dashboard to look around and act.

## Project facts

| | |
| --- | --- |
| **Name** | SnitchD (command: `snitchd`) |
| **Version** | 2.1.0 |
| **Language** | Bash, with three small C demo programs and short `python3 -I` snippets for Telegram |
| **License** | MIT |
| **Repository** | [github.com/rakibulx33/Snitchd](https://github.com/rakibulx33/Snitchd) |
| **Platform** | Linux (reads `/proc`) |
| **Needs root?** | No |

## Design principles

- **Small and readable.** Bash, plain files, no database, no daemon you did not ask for.
- **Reads the kernel directly.** Data comes from `/proc`, without `ps`, `top` or `free`.
- **Tells, never acts alone.** Nothing is killed or paused automatically; every action is yours.
- **Careful with secrets.** Private config, tokens never on command lines, private Telegram chat only.
- **Tested against fake systems.** The test suite uses fake `/proc` trees and never touches your real crontab or systemd.

## Where to go next

- New here? [Introduction](/getting-started/introduction) and [Installation](/installation/overview).
- Curious how it works? [How SnitchD Works](/getting-started/how-it-works).
- Want to help? [Contributing](/development/contributing) and [Reporting Bugs](/development/reporting-bugs).

## About this website

This site is the official app site for SnitchD: a landing page, the documentation, a user guide, a download page, an FAQ and the changelog. It is built with [VitePress](https://vitepress.dev) from the `app-site/` folder of the repository, kept separate from the watchdog code, and published with GitHub Pages. The screenshots and architecture diagrams are the repository's own (`docs/images/`, `docs/diagrams/`); the screenshots use invented demo data. Every command, option and default was checked against the code at version 2.1.0.

Something wrong or missing? Use **Edit this page on GitHub** at the bottom of any page.

## The logo

A watchdog in profile. Its eye is the shell prompt `>` and its mouth is the cursor `_`, because SnitchD lives in the terminal and speaks up when something is wrong. On this site the ear shows its mood: up when something needs attention, leaning back when all is calm.

## License

SnitchD is released under the [MIT License](https://github.com/rakibulx33/Snitchd/blob/main/LICENSE).
