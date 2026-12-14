// Copies the real screenshots and diagrams from the repository's docs/ folder into the website's
// public folder, so the website always shows what the repository ships. Never modifies the originals.
import { cpSync, existsSync, mkdirSync, readdirSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const here = dirname(fileURLToPath(import.meta.url))
const repoDocs = resolve(here, '../../docs')
const publicDir = resolve(here, '../docs/public')

const jobs = [
  { from: join(repoDocs, 'images'), to: join(publicDir, 'images'), ext: '.png' },
  { from: join(repoDocs, 'diagrams'), to: join(publicDir, 'diagrams'), ext: '.svg' },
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
