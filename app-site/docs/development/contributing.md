---
description: "How to contribute to SnitchD: workflow, commit style, tests, changelog, and how this website is deployed."
---

# Contributing

Anyone with write access may change any file. Others are welcome to open a pull request. This page summarizes the repository's `CONTRIBUTING.md`.

## Workflow

```bash
git clone https://github.com/rakibulx33/Snitchd.git
cd Snitchd
make test
make lint     # needs shellcheck
```

1. Make a branch for your change.
2. Keep **one idea per commit**, with a short `area: what changed` message (for example `dash: fix history charts on gawk`).
3. **Add or update a test** for any behavior change. See [Testing](/development/testing).
4. Run `make test` and `make lint` before you push. CI runs the same two.
5. Read [Architecture](/development/architecture) before changing a function's output or a CSV column.
6. Add user-visible changes to `CHANGELOG.md`.
7. Open a pull request. The template asks what changed and how it was tested (with a checkbox for `make test` and `make lint`).

## Rules for the code

- Bash with `set -uo pipefail` (not `-e`).
- Python only in short `python3 -I` JSON snippets, standard library only.
- Read kernel files only through `$PROC`. Do not use `ps`, `top`, `free` or `pgrep`.
- Skip a process quietly if its `/proc/<pid>` folder disappears.
- Tests stub `crontab` and `systemctl`: they must never touch the real ones.
- **Never commit** tokens, passwords or `config/snitchd.conf`.

## Contributing to the documentation

The site sources are in `app-site/docs/`. Please:

- Verify every command, option and default against the code before you document it.
- Mark sample output as illustrative unless you ran it.
- Keep pages useful: explain terms, show commands, add expected output and troubleshooting.
- Run `npm run build` in `app-site/` (it fails on dead links) and `npm run check-links`.

## Deploying the website

The site is published with **GitHub Pages** by a workflow, `.github/workflows/deploy-docs.yml`:

- It runs on every push to `main` (there is no path filter), and can also be started by hand from the **Actions** tab (**Run workflow**).
- It installs dependencies with `npm ci`, builds the site, runs the link checker and uploads the build as a Pages artifact, then a second job deploys it.
- The site is served at the root of its custom domain (base `/`), so the public URL is `https://snitchd.gikpik.tech/`. The domain is set by `docs/public/CNAME`.

### One-time repository setting

A repository admin must enable Pages once:

1. Open the repository on GitHub, then **Settings → Pages**.
2. Under **Build and deployment → Source**, choose **GitHub Actions**.
3. Push to `main` (or run the workflow from the **Actions** tab).
4. When the run succeeds, the deploy job prints the URL.

If the first deploy fails with a permissions error, check **Settings → Actions → General → Workflow permissions** and the repository's Pages settings; the workflow itself requests `pages: write` and `id-token: write`.

## License

SnitchD is released under the MIT License (see `LICENSE`). Contributions are accepted under the same license.
