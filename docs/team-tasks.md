# Team tasks (2026-12-07)

Everyone can work at the same time. Each person changes only their own files, so there are no conflicts.

| Member | Files you may change |
|---|---|
| M1 Alif | `lib/mem.sh`, `tests/test_mem.sh` |
| M2 Sohan | `lib/proc.sh`, `c/zombie_maker.c`, `c/orphan_maker.c`, `tests/test_proc.sh` |
| M3 Mahin | `lib/cpu.sh`, `c/cpu_burner.c`, `tests/test_cpu.sh` |
| M4 Rakibul | engine, alerts, Telegram control, docs, scripts (see `roster.json`) |
| M5 Toha | `lib/dash.sh`, `lib/web.py`, `lib/web.html`, `tests/test_web.sh`, `tests/run.sh`, `tests/fixtures/`, `README.md` |

Function names and output formats in `docs/contracts.md` do not change. The web app and the bot use them.

## Rules for everyone

- Start from the latest `main`. If your old branch cannot be pushed without force, make a new branch with your
  prefix (for example `m1-checks`). Never force push.
- Open the pull request from your own GitHub account, so your work is credited to you.
- Send Toha your module explanation and screenshots for the final report.

## M1 Alif

- [ ] `mem_summary` is within 1% of the "available" column of `free -k` (use `free` only to check)
- [ ] `mem_top 5` matches the top 5 of `ps aux --sort=-rss` (only to check)
- [ ] `shellcheck lib/mem.sh tests/test_mem.sh` shows no warnings

## M2 Sohan

- [ ] State counts match `ps -eo stat` (only to check)
- [ ] The zombie from `zombie_maker` is detected every time
- [ ] The orphan from `orphan_maker` is detected, and normal apps are not flagged
- [ ] Both C programs compile with `-Wall` and no warnings; `shellcheck` is clean on your files
- [ ] Make your next commits from your own account: the earlier M2 commit on `main` is not under your name

## M3 Mahin

- [ ] `cpu_usage 1` is within 5% of `top`, on an idle and on a busy system
- [ ] `cpu_top` shows `cpu_burner` first at about 100%
- [ ] The `nice -n 19` demo shows a clear difference
- [ ] `shellcheck lib/cpu.sh tests/test_cpu.sh` shows no warnings

## M4 Rakibul

- [x] `snitchd config get` / `config set`
- [x] Telegram control (`snitchd bot`)
- [ ] Real test of the bot from the phone
- [ ] Bugs 4 to 9 in `docs/m4-test-report.md`, shellcheck warnings, then remove `|| true` from CI
- [ ] Guard hook gap and the M2 credit (test report, section 5)

## M5 Toha

- [ ] Everything in `docs/m5-web-dashboard-task.md` (`snitchd config` is ready to use)
- [ ] README: also describe `snitchd config` and `snitchd bot`, add screenshots
- [ ] Final report: collect each member's part

## Message to paste into your AI tool

Change the name and number.

> I am Alif (M1). Follow workflows/member.md. Read AGENTS.md, docs/team-tasks.md and my section of
> docs/build-plan.md. Do my unchecked tasks from docs/team-tasks.md. Edit only my own files. Show me the plan
> and wait for my yes. Explain everything in easy English so I can answer in the viva. Open the pull request
> from my own GitHub account.
