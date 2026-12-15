import type { App, Directive } from 'vue'

// v-reveal: fade/slide an element in once, when it scrolls into view.
//   <li v-reveal>            <li v-reveal="120">   (optional delay in ms, for staggering)
// Elements already on screen when mounted are left alone, so there is no flash on load.
// Skipped completely when the visitor prefers reduced motion or the browser has no IntersectionObserver.
let observer: IntersectionObserver | undefined

function getObserver() {
  observer ??= new IntersectionObserver(
    (entries) => {
      for (const e of entries) {
        if (!e.isIntersecting) continue
        e.target.classList.add('is-in')
        observer?.unobserve(e.target)
      }
    },
    { rootMargin: '0px 0px -8% 0px', threshold: 0.08 },
  )
  return observer
}

const reveal: Directive<HTMLElement, number | undefined> = {
  mounted(el, { value }) {
    if (typeof IntersectionObserver === 'undefined') return
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return
    if (el.getBoundingClientRect().top < window.innerHeight * 0.92) return
    if (value) el.style.setProperty('--reveal-delay', `${value}ms`)
    el.classList.add('reveal')
    getObserver().observe(el)
  },
  unmounted(el) {
    observer?.unobserve(el)
  },
}

// v-spot: a soft light that follows the pointer inside a card (sets --mx / --my in pixels).
// Pointer devices only; touch screens get no effect.
const spot: Directive<HTMLElement> = {
  mounted(el) {
    if (window.matchMedia('(prefers-reduced-motion: reduce), (hover: none)').matches) return
    el.classList.add('spot')
    el.addEventListener('pointermove', (e) => {
      const r = el.getBoundingClientRect()
      el.style.setProperty('--mx', `${e.clientX - r.left}px`)
      el.style.setProperty('--my', `${e.clientY - r.top}px`)
    })
  },
}

export function registerDirectives(app: App) {
  app.directive('reveal', reveal)
  app.directive('spot', spot)
}
