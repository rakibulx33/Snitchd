# snitchd: M4 test report (core engine, alerts, integration)

Date: 2026-12-07. Tested commit: `af183e1` (main).
Tested on an Android phone, in a throwaway copy of the repo. Alerts were in dry-run mode, so nothing was sent. `crontab` was a fake one. The repo was not changed during testing. See `docs/m4-handover.md` for what is still open.

## Verdict

The main features of M4 work. I found a few small code bugs and some team/GitHub problems that you should fix as leader.

## 1. Automated tests

| Where | Result |
|---|---|
| GitHub CI (Ubuntu), main | M4 113/113, CPU 11/11, memory 7/7, process 13/13 |
| This phone, unchanged | M4 105/113, other modules all pass |
| This phone, adjusted scratch copy | M4 113/113 |

The 8 failures on the phone come from Android, not from your logic:
- Android has no `/usr/bin/env`, so the test's fake `curl` could not start (6 failures).
- `bin/snitchd` line 4 puts `/bin` first in `PATH`. On Android that selects the system `touch`, which does not understand `2 hours ago` (2 failures).

## 2. Checked by hand

| Feature | Result |
|---|---|
| Real zombie (`zombie_maker`), 3 samples | Pass: no alert first, one alert second, none third (cool-down) |
| CSV files and headers | Pass. CPU and load values are empty or 0 on Android (see bug 5) |
| `report --dry-run`, `test-alert` (dry-run) | Pass |
| `top`, `tree`, `zombies`, `orphans` | Ran without errors (no real orphan was created) |
| `kill` on a process that ignores SIGTERM | Pass: answering n leaves it, answering y sends SIGKILL, both logged |
| `install.sh` twice, then `uninstall` | Pass with a fake crontab and an adjusted first line: one cron line, other lines kept, config kept, permissions 600 |
| Git hooks (commit on main, other member's file, push to main) | Pass: all blocked |

## 3. "Done when" list (build plan M4.8)

| Item | Status |
|---|---|
| Fresh Ubuntu install, samples every 5 minutes | **Not tested** |
| One zombie alert per cool-down window | Logic passes; real Telegram **not tested** |
| Daily report once per day | Pass (automated tests) |
| Overlapping samples never corrupt a CSV | Pass (automated tests) |
| `kill` refuses PID 1 and zombies | Pass (automated tests) |

## 4. Code bugs

Reproduced:
1. **Report counts too many alerts.** 3 zombies gave 1 message, but the report said `Alerts 3 sent (zombie ×3)`. Cause: `lib/rules.sh:135-139` marks every zombie row as notified.
2. **A leading zero in the config stops the sample.** `PROC_RSS_MAX_MB=0900` passes validation, then fails at `lib/rules.sh:96` ("value too great for base"). The shell exits, so the zombie rule and daily report do not run.
3. **Installer and program can use different config files.** `install.sh:9` respects `XDG_CONFIG_HOME`, `lib/common.sh:8` does not. If it is set, your Telegram settings are never read.
4. **Old zombie memory gives a false alert.** A 3-day-old `seen_zombies` file with the same PID alerted on first sight (possible after a reboot reuses the PID).
5. **Missing CPU data looks like 0%.** Android blocks `/proc/stat`; `status` showed `cpu 0.0% (0 cpus)` instead of "unavailable".
6. **A symlinked config is refused** even when the real file is 600 (`lib/common.sh:60`).

From reading the code (not reproduced):
7. `bin/snitchd:69` uses the last CPU row however old it is, so "two samples in a row" can compare with yesterday.
8. If the daily report cannot be sent before midnight, that day's report is never sent (`lib/report.sh:82-91`).
9. The systemd instructions have no `mkdir -p ~/.config/systemd/user`, the timer ignores `SAMPLE_INTERVAL_MIN`, and `snitchd uninstall` does not disable the timer.

**Update, 2026-12-07:** bugs 1, 2 and 3 are fixed and merged into `main` (PR #7, merge commit `9fb2f92`). CI on main passed. The line numbers and results above are from before the fix.

## 5. Team and GitHub problems

**Update, 2026-12-07:** item 1 is done. `main` now needs a pull request, 1 approval and the `test` and `ownership` checks; force push and deletion are blocked; admins can bypass (playbook step D).

1. **`main` is not protected.** GitHub answers "Branch not protected" and there are no rulesets. `AGENTS.md` says it is protected.
2. **PR #5 (M2) was merged with a failed `ownership` check.** The PR was opened from your account but held Sohan's files and commits.
3. **Sohan is not the author of any commit on main.** The squash commit `eab9685` is authored by you, with Sohan only as co-author. `make contributions` counts authors, and `git blame` shows all 180 lines of `lib/proc.sh` as yours. This can matter in the viva or grading.
4. **Shellcheck cannot fail CI** (`|| true` in `.github/workflows/ci.yml`). The latest main run has 8 warnings (SC2034), 7 in `bin/snitchd` and 1 in `lib/common.sh`. Your contract asks for zero.
5. **No `README.md`.** `roster.json` gives it to you; the build plan gives it to M5.
6. **M5 is still `TODO` in `roster.json`**, which makes 3 CODEOWNERS errors. A collaborator named `smtoha` exists; confirm it is Toha before adding it.
7. The Claude guard hook misses `cd ~/.ssh && cat id_ed25519`. It blocks the direct form.

`lib/dash.sh` (dashboard) is not there yet. That is M5's part.

## Suggested order

1. Protect `main` and require the `test` and `ownership` checks.
2. Agree how to credit Sohan, and let members open their own PRs.
3. Fix bugs 1, 2 and 3 (small changes), with one test each.
4. Clean the shellcheck warnings, then remove `|| true`.
5. Do the real tests: Ubuntu install, cron for 15 minutes, one real Telegram alert.

## 6. Real tests on the Ubuntu laptop (2026-12-07, main `8b12623`)

| "Done when" item (M4.8) | Result |
|---|---|
| `./install.sh`, then samples every 5 minutes | Pass: cron samples every 5 minutes from 18:35 to 19:35 |
| One zombie alert per cool-down window | Pass: a real zombie alerted at 18:40; 18:45 was logged but not sent; next send at 21:00. Alerts reached the phone |
| Daily report once per day | Sent at 21:01 (`last_report` has the date). A later sample on the same day was not checked |
| Overlapping samples never corrupt a CSV | Pass (automated tests only) |
| `kill` refuses PID 1 and zombies | Pass on the real system |

Also checked: config created with permissions 600, the three demo programs build, and CPU and load values are real (12 CPUs).

Seen: no samples between 19:35 and 21:00. The cause was not checked (cron does not run while a laptop is asleep).

## 7. Later fixes (2026-12-07, branch `m4-bugs`)

- Bugs 4 to 9 are fixed, each covered by tests in `tests/test_rules.sh`.
- The guard hook now blocks changing into the `.ssh` folder.
- `shellcheck` is clean for `bin/snitchd` and `lib/*.sh`, and CI fails on new warnings.
- Still open: the real phone test of Telegram control, and credit for the M2 work.

## 8. Leader review of the web dashboard (M5), read only

Checked by reading `lib/web.py` and parts of `lib/web.html`. The nine security rules in
`docs/m5-web-dashboard-task.md` are met: local address only, new key each start, `Host` check, POST for changes,
token never read, settings only through `snitchd config set`, no shell strings, kill only through `snitchd kill`
with confirmation, and no `innerHTML`.

Small points for M5 (not blocking):

1. `confirm`, `enable` and `dry_run` are read with `bool()`, so the text `"false"` counts as true. Require a real
   `true` (`body.get("confirm") is True`). The page itself sends real booleans.
2. The key is part of the URL given to the browser, so another user of the same computer could see it in the
   process list. Fine for a personal laptop; mention it in the README.
3. History reads the whole CSV files on every refresh, which gets slower as they grow.

