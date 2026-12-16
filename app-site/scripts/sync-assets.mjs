// Copies the real screenshots and diagrams from the repository's docs/ folder into the website's
// public folder, so the website always shows what the repository ships. Never modifies the originals.
import { cpSync, existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const here = dirname(fileURLToPath(import.meta.url))
const repoDocs = resolve(here, '../../docs')
const publicDir = resolve(here, '../docs/public')

const jobs = [
  { from: join(repoDocs, 'images'), to: join(publicDir, 'images'), ext: '.png' },
  { from: join(repoDocs, 'diagrams'), to: join(publicDir, 'diagrams'), ext: '.svg' },
  { from: join(repoDocs, 'media'), to: join(publicDir, 'media'), ext: '.mp4' },
  { from: join(repoDocs, 'media'), to: join(publicDir, 'media'), ext: '.jpg' },
]

for (const job of jobs) {
  if (!existsSync(job.from)) {
    console.error(`sync-assets: missing ${job.from}`)
    process.exit(1)
  }
  mkdirSync(job.to, { recursive: true })
  for (const file of readdirSync(job.from).filter((f) => f.endsWith(job.ext))) {
    cpSync(join(job.from, file), join(job.to, file))
    console.log(`sync-assets: ${file}`)
  }
}

// The changelog page is generated from the repository's CHANGELOG.md, so it can never drift.
const changelog = resolve(here, '../../CHANGELOG.md')
if (!existsSync(changelog)) {
  console.error(`sync-assets: missing ${changelog}`)
  process.exit(1)
}
const body = readFileSync(changelog, 'utf8').replace(/^# Changelog\s*/, '')
writeFileSync(
  resolve(here, '../docs/changelog.md'),
  `---
sidebar: false
aside: true
title: Changelog
description: "What changed in each SnitchD release, newest first. Generated from the repository CHANGELOG.md."
---

# Changelog

<p class="page-lead">Every release, newest first. Generated from <a href="https://github.com/rakibulx33/Snitchd/blob/main/CHANGELOG.md">CHANGELOG.md</a>. Update with <code>git pull &amp;&amp; ./install.sh</code>; your config is kept.</p>

${body}`,
)
console.log('sync-assets: changelog.md')
