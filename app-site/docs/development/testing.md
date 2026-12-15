---
description: "How the SnitchD test suite works: fake /proc trees, stubs, the 15 suites, and how to add a test for a new behavior."
---

# Testing

The test suite is plain Bash. It is designed to be **safe to run on any machine**: it reads fake kernel data, uses its own throwaway processes, and never touches your real crontab or systemd.

## Run it

```bash
make test
```

which is the same as `bash tests/run.sh`. The runner executes each `tests/test_*.sh` in its own Bash and prints `PASS` or `FAIL` per suite, ending with `ran N test suite(s), M failed`. It exits with the number of failed suites.

For SnitchD 2.2.0 the whole suite was run while writing this page: **15 suites, 0 failed**. (Lines such as `Killed` in the output come from the tests' own helper processes, not failures.)

## Fake `/proc` trees

Every collector reads kernel data through `$PROC` (`SNITCHD_PROC`, default `/proc`). `tests/fixtures/` holds fake trees:

| Fixture | Models |
| --- | --- |
| `basic` | A normal machine with a few processes. |
| `low_memory` | Little available RAM. |
| `no_swap` | A machine without swap. |
| `zombie` | A zombie process. |
| `old_kernel` | No `MemAvailable` line. |
| `weird_names` | Process names with spaces, `)` and other hazards. |

## The suites

| Suite | Covers |
| --- | --- |
| `test_mem.sh`, `test_cpu.sh`, `test_proc.sh`, `test_scan.sh`, `test_fixtures.sh` | The collectors, against fixtures. |
| `test_hostile.sh` | Hostile process names and wrong install paths. |
| `test_rules.sh` | Every alert rule, cool-down, two-sample logic, daily report. |
| `test_config.sh` | Config loading and validation. |
| `test_install.sh` | The installer and uninstaller. |
| `test_hold.sh` | Pause and resume. |
| `test_buttons.sh`, `test_bot.sh` | Telegram buttons and bot commands. |
| `test_health.sh` | Health check, heartbeat. |
| `test_dash.sh` | Dashboard keys and drawing (the largest suite). |
| `test_fixes.sh` | Regression tests for fixed bugs. |

## Stubs: never touch the real crontab or systemd

`tests/run.sh` defines `crontab` and `systemctl` as functions that just fail, and exports them, as a safety net. Individual tests stub them properly with **exported shell functions**, as `tests/test_install.sh` does. A stub *script* would not work: `bin/snitchd` puts `/usr/bin` first in `PATH`, so it would reach the real programs.

## Writing a test

1. Add a suite or extend an existing `tests/test_*.sh`. Follow the pattern of a nearby suite: a temporary directory, `export SNITCHD_PROC=...`, source the `lib/` files, then `check "name" expected actual` calls and a pass/fail summary.
2. Use a fixture, or build a small fake `/proc` in the temp directory.
3. For process-control behavior, start your own `sleep` processes and clean them up. Do not touch real processes.
4. Run `make test` and `make lint`.
5. Add the change to `CHANGELOG.md`.

A new behavior needs a test. That is a project rule.

## Linting

```bash
make lint
```

runs `shellcheck -x` on `bin/snitchd`, `lib/*.sh`, `install.sh`, `uninstall.sh` and `scripts/*.sh`.

## Continuous integration

`.github/workflows/ci.yml` runs `make lint` and `make test` on every pull request and on pushes to `main`, `feature/**` and `fix/**`.

## Testing this website

From `app-site/`: `npm run build` must succeed (it fails on any dead internal link), then `npm run check-links` verifies links and images in the built output.
