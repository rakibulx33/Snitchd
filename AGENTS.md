# snitchd

A Linux process and resource watchdog written in Bash. See `docs/ARCHITECTURE.md` and `CONTRIBUTING.md`.

## Rules

- Bash with `set -uo pipefail` (not `-e`: processes vanish while we read them).
- Python only in short `python3 -I` JSON snippets (bot and Telegram setup), standard library only.
- Read kernel files only through `$PROC`. Do not use `ps`, `top`, `free` or `pgrep`.
- Skip a process quietly if its `/proc/<pid>` folder disappears.
- `make test` and `make lint` must pass before a push. New behaviour needs a test.
- Tests stub `crontab` and `systemctl`: they must never touch the real ones.
- Never commit tokens, passwords or `config/snitchd.conf`.
