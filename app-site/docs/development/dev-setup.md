---
description: "Set up a development environment for SnitchD and for this website: clone, tools, running the tests, linting and the local website server."
---

# Development Setup

## The watchdog

```bash
git clone https://github.com/rakibulx33/Snitchd.git
cd Snitchd
```

Tools for development (on Ubuntu/Debian):

```bash
sudo apt install git curl make gcc cron util-linux gawk findutils shellcheck python3
```

Run the program straight from the clone, without installing:

```bash
bash bin/snitchd --version
bash bin/snitchd status
```

To keep experiments away from your real data, point the state and config elsewhere:

```bash
export SNITCHD_STATE=$(mktemp -d)
export SNITCHD_CONFIG=$SNITCHD_STATE/snitchd.conf
bash bin/snitchd sample
```

(An absent config file simply means defaults. If you create one, give it mode `600`.)

To test against a fake kernel instead of your own, set `SNITCHD_PROC` to one of the fixture trees:

```bash
SNITCHD_PROC=tests/fixtures/zombie bash bin/snitchd zombies
```

## Tests and lint

```bash
make test     # runs tests/run.sh
make lint     # shellcheck on bin/snitchd, lib/*.sh, install.sh, uninstall.sh, scripts/*.sh
```

Both must pass before a push, and CI runs the same two commands. See [Testing](/development/testing).

## This website

The site lives in `app-site/` and needs **Node.js** (version 20 or newer recommended; it was built here with Node 22) and npm.

```bash
cd app-site
npm install
npm run dev        # http://localhost:5173/
```

The `dev` and `build` scripts first run `scripts/sync-assets.mjs`, which copies the real screenshots and diagrams from the repository's `docs/images/` and `docs/diagrams/` into the website. The originals are never modified.

| Script | Does |
| --- | --- |
| `npm run dev` | Development server with hot reload. |
| `npm run build` | Production build into `.vitepress/dist`. |
| `npm run preview` | Serves the production build locally. |
| `npm run check-links` | Checks internal links and image references in the built site. |

The site is served at the root of its custom domain, `https://snitchd.gikpik.tech`, so the base path is `/`. The domain is kept in `docs/public/CNAME`. To build for a project path such as `/Snitchd/`, set `SITE_BASE`:

```bash
SITE_BASE=/Snitchd/ npm run build
```

### Where to edit

| To change | Edit |
| --- | --- |
| A page | `app-site/docs/<section>/<page>.md` |
| Sidebar or navigation | `app-site/.vitepress/config.ts` |
| Colors and typography | `app-site/.vitepress/theme/custom.css` |
| Landing page | `app-site/.vitepress/theme/components/` |

::: tip Documentation must match the code
Any page that states a command, option or default should be re-checked against the repository. Prefer changing the code and the docs in the same pull request.
:::

## Deployment

See [Contributing](/development/contributing#deploying-the-website) for the GitHub Pages workflow.
