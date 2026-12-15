---
sidebar: false
aside: false
title: Roadmap and status
description: "Where SnitchD stands today, what it will not become, and how to propose or follow future work."
---

# Roadmap and status

<p class="page-lead">The project does not publish a dated roadmap, so none is promised here. This page says where things stand and how to influence what comes next.</p>

## Today

- Current release: see the [changelog](/changelog). This site was checked against that version.
- The program is stable and small: Bash, plain files, no database, no daemon you did not ask for.
- CI runs lint and the full test suite on every pull request.

## What SnitchD will keep being

These are design principles, so proposals that break them are unlikely to be accepted:

- **Tells, never acts alone.** Nothing is killed or paused automatically.
- **Reads the kernel directly** through `/proc`, without `ps`, `top` or `free`.
- **Runs as you.** No root, no `sudo`, no listening network port.
- **Careful with secrets.** Private config, tokens never on a command line.

Details: [About SnitchD](/about#design-principles).

## Follow or shape future work

- Planned and requested work lives in the [issue tracker](https://github.com/rakibulx33/Snitchd/issues) and in pull requests.
- Have an idea? Open an issue first and describe the problem you want solved. See [Community](/community).
- Want to build it yourself? Read [Contributing](/development/contributing).

## Release history

Every release, newest first, is on the [changelog](/changelog). The long form is on [Project Status](/development/project-status).
