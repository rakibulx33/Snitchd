# Contributing

Anyone with write access may change any file. Others are welcome to open a pull request.

```bash
git clone https://github.com/rakibulx33/Snitchd.git
cd Snitchd
make test
make lint     # needs shellcheck
```

- Keep one idea per commit, with a short `area: what changed` message.
- Add or update a test for a behaviour change. Tests use fake `/proc` trees and their own `sleep`
  processes, and stub `crontab` and `systemctl`, so they are safe to run. Stub them with exported shell
  functions, as `tests/test_install.sh` does: `bin/snitchd` puts `/usr/bin` first in `PATH`, so a stub
  script would reach your real crontab.
- Run `make test` and `make lint` before you push. CI runs the same two commands.
- Read `docs/ARCHITECTURE.md` before changing a function's output or a CSV column.
- Add user-visible changes to `CHANGELOG.md`.
