# SnitchD app site

The landing page, documentation, user guide, download page, FAQ and changelog for SnitchD.
Built with [VitePress](https://vitepress.dev) (Vue 3). Live at <https://snitchd.gikpik.tech>.

## Develop

Needs Node.js 20+ (built with 22).

```bash
cd app-site
npm ci
npm run dev          # http://localhost:5173/
```

## Build and check

```bash
npm run build        # fails on any dead internal link
npm run check-links  # checks links, #anchors and images in the built output
npm run preview      # serve the build locally
```

`npm run dev` and `npm run build` first run `scripts/sync-assets.mjs`, which copies the real screenshots and
diagrams from `../docs/` and generates `docs/changelog.md` from `../CHANGELOG.md`. Those copies are git-ignored;
the repository files are the source of truth. The version shown on the site is read from `VERSION=` in `../bin/snitchd`.

## Layout

| Path | What |
| --- | --- |
| `docs/` | All pages (Markdown). `docs/index.md` is the landing page. |
| `.vitepress/config.ts` | Navigation, sidebar, SEO, structured data |
| `.vitepress/theme/components/` | Landing page (`Landing.vue`, `HeroSection.vue`), terminal demo, dashboard showcase, FAQ, copy buttons |
| `.vitepress/theme/directives.ts` | `v-reveal` (scroll reveal) and `v-spot` (pointer light) |
| `.vitepress/theme/custom.css` | Design tokens, light and dark themes (the site follows the system setting), motion |

## Motion and accessibility

Motion is CSS plus small timers, with no animation library, and each piece explains something: the hero tells the
`leftover` rule as a five-step story under a night sky, and the logo's ear shows the mood in "Quiet when all is
well". The hero has a pause button and stops off screen. Nothing moves by itself under
`prefers-reduced-motion`. The interactive demo is keyboard operable and uses only invented data.

## Brand

`brand/mark.mjs` holds the logo shapes. `components/LogoMark.vue` draws the living version. After changing the
shapes run `npm run brand` (needs Chrome or Chromium) to regenerate `logo.svg`, `favicon.svg`, the app icons and
`og.png`, and commit the results. Headings use Space Grotesk, text uses the Inter that VitePress ships, and code
uses JetBrains Mono. All are self-hosted.

## Deploy

`.github/workflows/deploy-docs.yml` builds on every pull request and publishes to GitHub Pages from `main`.
The site is served at the root of the custom domain `snitchd.gikpik.tech`, set by `docs/public/CNAME`. To build for a project path instead, use `SITE_BASE=/Snitchd/ npm run build` (the default base is `/`).
