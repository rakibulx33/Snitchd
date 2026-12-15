// Checks the BUILT site (.vitepress/dist): every internal link, #anchor, image, script and stylesheet
// must point to a file that exists under the GitHub Pages base path. Run after `npm run build`.
import { existsSync, readFileSync, readdirSync, statSync } from 'node:fs'
import { dirname, join, posix, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const here = dirname(fileURLToPath(import.meta.url))
const dist = resolve(here, '../.vitepress/dist')
const base = (process.env.SITE_BASE ?? '/Snitchd/').replace(/\/?$/, '/')

if (!existsSync(dist)) {
  console.error('check-links: no build found. Run `npm run build` first.')
  process.exit(1)
}

function walk(dir) {
  return readdirSync(dir).flatMap((name) => {
    const p = join(dir, name)
    return statSync(p).isDirectory() ? walk(p) : [p]
  })
}

const files = walk(dist)
const htmlFiles = files.filter((f) => f.endsWith('.html'))

/** url path (without base) -> file in dist, following GitHub Pages clean-URL rules */
function resolveTarget(path) {
  const rel = decodeURIComponent(path).replace(/^\//, '')
  const candidates = rel === '' ? ['index.html'] : [rel, `${rel}.html`, posix.join(rel, 'index.html')]
  return candidates.map((c) => join(dist, c)).find((c) => existsSync(c) && statSync(c).isFile())
}

const idCache = new Map()
function idsOf(file) {
  if (!idCache.has(file)) {
    const html = readFileSync(file, 'utf8')
    idCache.set(file, new Set([...html.matchAll(/\sid="([^"]+)"/g)].map((m) => m[1])))
  }
  return idCache.get(file)
}

const problems = []
let checked = 0

for (const file of htmlFiles) {
  const html = readFileSync(file, 'utf8')
  const pagePath = '/' + file.slice(dist.length + 1).replace(/(^|\/)index\.html$/, '$1').replace(/\.html$/, '')
  const refs = [...html.matchAll(/\s(?:href|src)="([^"]+)"/g)].map((m) => m[1])
  for (const raw of refs) {
    if (/^(https?:|mailto:|tel:|data:|javascript:|#?$)/.test(raw)) continue
    const [pathAndQuery, hash] = raw.split('#')
    const path = pathAndQuery.split('?')[0]
    let target
    if (path === '') {
      target = file // same-page anchor
    } else if (path.startsWith('/')) {
      if (!path.startsWith(base)) {
        problems.push(`${pagePath}: "${raw}" is missing the base path ${base}`)
        continue
      }
      target = resolveTarget(path.slice(base.length - 1))
    } else {
      // relative link: resolve against the page's own URL
      const resolved = posix.normalize(posix.join(posix.dirname(pagePath + (pagePath.endsWith('/') ? 'x' : '')), path))
      target = resolveTarget(resolved.replace(base.slice(0, -1), ''))
    }
    checked++
    if (!target) {
      problems.push(`${pagePath}: broken link "${raw}"`)
      continue
    }
    if (hash && target.endsWith('.html') && !idsOf(target).has(decodeURIComponent(hash))) {
      problems.push(`${pagePath}: anchor "#${hash}" not found in ${raw.split('#')[0] || 'this page'}`)
    }
  }
}

// every page should have a title, a description and a canonical link
for (const file of htmlFiles) {
  const html = readFileSync(file, 'utf8')
  const name = file.slice(dist.length + 1)
  if (name === '404.html') continue
  if (!/<title>[^<]+<\/title>/.test(html)) problems.push(`${name}: no <title>`)
  if (!/<meta name="description" content="[^"]+"/.test(html)) problems.push(`${name}: no meta description`)
  if (!/<link rel="canonical"/.test(html)) problems.push(`${name}: no canonical link`)
}

for (const needed of ['404.html', 'robots.txt', 'sitemap.xml', 'favicon.svg', 'logo.svg']) {
  if (!existsSync(join(dist, needed))) problems.push(`missing ${needed} in the build`)
}

console.log(`check-links: ${htmlFiles.length} pages, ${checked} internal references checked`)
if (problems.length) {
  console.error(`\ncheck-links: ${problems.length} problem(s):`)
  for (const p of [...new Set(problems)]) console.error('  - ' + p)
  process.exit(1)
}
console.log('check-links: OK')
