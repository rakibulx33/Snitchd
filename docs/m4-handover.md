# M4 handover (written 2026-12-07)

Continue here on the Ubuntu laptop. Details of every bug are in `docs/m4-test-report.md`.

## Done

- Three bugs fixed and merged (PR #7): zombie alert count, leading zero in config, config install path.
- `main` is protected: pull request, 1 approval, `test` and `ownership` checks, no force push or deletion.
  The admin can bypass; do that only when both checks are green.
- A Telegram test alert was accepted from the phone.

## Do first: Toha (M5) is blocked until these are merged

- [x] `tests/test_rules.sh`: the test "dashboard without M5's file fails with a message" fails as soon as
      `lib/dash.sh` exists. Change it so it passes with and without that file, and never starts the real
      dashboard (it waits for a key, so CI could hang).
- [x] `roster.json`, member m5: `github_user` = `smtoha`,
      `email` = `60951657+smtoha@users.noreply.github.com`. Then run `python3 scripts/gen-codeowners.py`.
- [x] `roster.json`: move `README.md` from m4 to m5 (the build plan gives it to M5), then regenerate CODEOWNERS.

Then send Toha this:

> Your files are `lib/dash.sh`, `tests/run.sh`, `tests/fixtures/` and `README.md`. In `lib/dash.sh`, define
> `dash_main`; `snitchd dashboard` calls it, and nothing should run just from loading the file. In
> `tests/run.sh`, keep running each test file separately with `bash`: the build plan's example uses `source`,
> which would mix up the test counts. Use `60951657+smtoha@users.noreply.github.com` as your commit email.

## Set up the laptop

1. `git clone https://github.com/rakibulx33/Snitchd.git && cd Snitchd`
2. `sudo apt install git curl make gcc cron util-linux shellcheck python3`
3. Add an SSH key to GitHub (`workflows/ssh-setup.md`), then run `scripts/setup-identity.sh m4`.
4. `make test` and `make lint`
5. `./install.sh`
6. `bash scripts/telegram-setup.sh` (paste the bot token in the terminal only, never in a chat or in git).
   If the old token was ever shared, revoke it in @BotFather first and use the new one.

## Real tests still open (build plan M4.8)

- [x] Fresh install: `crontab -l` shows the job, and a new row appears in
      `~/.local/state/snitchd/memory.csv` every 5 minutes.
- [x] Zombie demo: `~/.local/share/snitchd/c/zombie_maker 900 &`, wait for two samples: exactly one
      Telegram alert in the cool-down window.
- [ ] Daily report arrives once per day (set `DAILY_REPORT_HOUR` in the config to test sooner).
- [x] Check CPU usage and load values on the laptop (the phone could not read them).
- [x] `snitchd kill 1` and `snitchd kill <zombie pid>` are refused.

## Later

- [ ] Bugs 4 to 9 in the test report.
- [ ] 8 shellcheck warnings, then remove `|| true` from `.github/workflows/ci.yml`.
- [ ] Credit for the M2 work (test report, section 5).
- [ ] Guard hook misses `cd ~/.ssh && cat <key>` (test report, section 5).
