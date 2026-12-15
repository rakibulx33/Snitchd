// Writes every static brand file from brand/mark.mjs. Run by hand after changing the mark:
//   npm run brand
// Needs Chrome or Chromium for the PNG files (set CHROME=/path/to/chrome if it is not found).
// The results are committed, so a normal build and CI never need a browser.
import { execFileSync } from 'node:child_process'
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { PURPLE, markSvg } from '../brand/mark.mjs'

const at = (p) => fileURLToPath(new URL(p, import.meta.url))
const out = (name) => at(`../docs/public/${name}`)
const font = (pkg, file) =>
  `data:font/woff2;base64,${readFileSync(at(`../node_modules/@fontsource-variable/${pkg}/files/${file}`)).toString('base64')}`

writeFileSync(out('logo.svg'), markSvg(PURPLE, 'role="img" aria-label="SnitchD"') + '\n')
writeFileSync(out('favicon.svg'), markSvg(PURPLE) + '\n')

function findChrome() {
  for (const c of [process.env.CHROME, 'google-chrome', 'chromium', 'chromium-browser'].filter(Boolean)) {
    try {
      execFileSync(c, ['--version'], { stdio: 'ignore' })
      return c
    } catch {
      // try the next name
    }
  }
  console.error('make-brand: no Chrome or Chromium found. Set CHROME=/path/to/chrome')
  process.exit(1)
}
const chrome = findChrome()
const tmp = mkdtempSync(join(tmpdir(), 'snitchd-brand-'))

function png(name, width, height, body, css = '') {
  const page = join(tmp, 'page.html')
  writeFileSync(page, `<!doctype html><meta charset="utf-8"><style>*{margin:0;box-sizing:border-box}html,body{width:${width}px;height:${height}px;overflow:hidden}${css}</style>${body}`)
  // Chrome refuses very small windows, so draw in a larger one and clip with the page's own size.
  execFileSync(chrome, ['--headless=new', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1', '--virtual-time-budget=2000',
    `--user-data-dir=${join(tmp, 'profile')}`, `--window-size=${width},${height}`, `--screenshot=${out(name)}`, `file://${page}`], { stdio: 'ignore' })
  console.log(`make-brand: ${name}`)
}

// App icons: white mark on a solid purple tile. The platform rounds the corners itself.
for (const [name, size] of [['apple-touch-icon.png', 180], ['icon-192.png', 192], ['icon-512.png', 512]]) {
  png(name, size, size, `<div class="t">${markSvg('#fff')}</div>`,
    `.t{width:${size}px;height:${size}px;display:grid;place-items:center;background:${PURPLE}}svg{width:60%}`)
}

png('og.png', 1200, 630,
  `<main><div class="m">${markSvg('#fff')}</div><div><h1>SnitchD</h1><p>The Linux watchdog that snitches on misbehaving processes.</p></div></main>`,
  `@font-face{font-family:SG;src:url(${font('space-grotesk', 'space-grotesk-latin-wght-normal.woff2')});font-weight:300 700}
   body{background:${PURPLE};color:#fff;font-family:SG}
   main{height:630px;padding:0 84px;display:grid;grid-template-columns:330px 1fr;gap:72px;align-items:center}
   h1{font-size:124px;line-height:1;letter-spacing:-.045em;font-weight:700}
   p{margin-top:26px;font-size:42px;line-height:1.22;letter-spacing:-.015em;font-weight:500}`)

writeFileSync(out('site.webmanifest'), JSON.stringify({
  name: 'SnitchD', short_name: 'SnitchD', start_url: '.', display: 'browser', background_color: '#08080c', theme_color: '#08080c',
  icons: [192, 512].map((s) => ({ src: `icon-${s}.png`, sizes: `${s}x${s}`, type: 'image/png' })),
}, null, 2) + '\n')
rmSync(tmp, { recursive: true, force: true })
