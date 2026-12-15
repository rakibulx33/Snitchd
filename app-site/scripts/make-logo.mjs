// Draws the dashboard's block-letter logo (lib/dash_view.sh, dash_build_logo) as an SVG, so it looks
// the same on every device and does not depend on a font having box-drawing glyphs.
// Usage: node scripts/make-logo.mjs   -> docs/public/logo-terminal.svg
import { writeFileSync } from 'node:fs'

const raw = [
  '███████╗ ███╗   ██╗ ██╗ ████████╗  ██████╗ ██╗  ██╗ ██████╗ ',
  '██╔════╝ ████╗  ██║ ██║ ╚══██╔══╝ ██╔════╝ ██║  ██║ ██╔══██╗',
  '███████╗ ██╔██╗ ██║ ██║    ██║    ██║      ███████║ ██║  ██║',
  '╚════██║ ██║╚██╗██║ ██║    ██║    ██║      ██╔══██║ ██║  ██║',
  '███████║ ██║ ╚████║ ██║    ██║    ╚██████╗ ██║  ██║ ██████╔╝',
  '╚══════╝ ╚═╝  ╚═══╝ ╚═╝    ╚═╝     ╚═════╝ ╚═╝  ╚═╝ ╚═════╝ ',
]
// xterm-256 colours used by the dashboard: main letters (D_LOGO_FG_PAL) and their shadow (D_LOGO_SH_PAL).
const fg = ['#00ffff', '#00d7ff', '#5fd7ff', '#af87ff', '#d75fff', '#ff00ff']
const sh = ['#5fffff', '#5fd7ff', '#afafff', '#d787ff', '#ff87ff', '#ff5fff']

const H = 2 // a terminal cell is about twice as tall as it is wide
const cx = 0.5, cy = H / 2
const dx = 0.15, tx = 0.11 // double-line offset and thickness, horizontal axis
const dy = 0.26, ty = 0.2 // same, vertical axis
const f = (n) => +n.toFixed(3)

// Each line char is a list of [x0, y0, x1, y1] rectangles inside one cell.
const V = (x, a, b) => [x - tx / 2, a, x + tx / 2, b]
const Hh = (y, a, b) => [a, y - ty / 2, b, y + ty / 2]
const shapes = {
  '═': [Hh(cy - dy, 0, 1), Hh(cy + dy, 0, 1)],
  '║': [V(cx - dx, 0, H), V(cx + dx, 0, H)],
  '╔': [V(cx - dx, cy - dy - ty / 2, H), Hh(cy - dy, cx - dx - tx / 2, 1), V(cx + dx, cy + dy - ty / 2, H), Hh(cy + dy, cx + dx - tx / 2, 1)],
  '╗': [V(cx + dx, cy - dy - ty / 2, H), Hh(cy - dy, 0, cx + dx + tx / 2), V(cx - dx, cy + dy - ty / 2, H), Hh(cy + dy, 0, cx - dx + tx / 2)],
  '╚': [V(cx - dx, 0, cy + dy + ty / 2), Hh(cy + dy, cx - dx - tx / 2, 1), V(cx + dx, 0, cy - dy + ty / 2), Hh(cy - dy, cx + dx - tx / 2, 1)],
  '╝': [V(cx + dx, 0, cy + dy + ty / 2), Hh(cy + dy, 0, cx + dx + tx / 2), V(cx - dx, 0, cy - dy + ty / 2), Hh(cy - dy, 0, cx - dx + tx / 2)],
}

const out = []
raw.forEach((line, row) => {
  ;[...line].forEach((ch, col) => {
    if (ch === ' ') return
    const color = ch === '█' ? fg[row] : sh[row]
    const rects = ch === '█' ? [[0, 0, 1, H]] : shapes[ch]
    if (!rects) throw new Error(`unhandled character ${ch}`)
    for (const [x0, y0, x1, y1] of rects) {
      out.push(`<rect x="${f(col + x0)}" y="${f(row * H + y0)}" width="${f(x1 - x0)}" height="${f(y1 - y0)}" fill="${color}"/>`)
    }
  })
})
const w = raw[0].length, h = raw.length * H
const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" role="img" aria-label="SnitchD" shape-rendering="crispEdges">\n${out.join('\n')}\n</svg>\n`
writeFileSync(new URL('../docs/public/logo-terminal.svg', import.meta.url), svg)
console.log(`logo-terminal.svg: ${out.length} shapes, viewBox ${w}x${h}`)
