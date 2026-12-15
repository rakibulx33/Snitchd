// The SnitchD mark: a watchdog in profile. Its eye is the shell prompt ">" and its mouth is the cursor "_".
// Single source of the shapes, on a 64-unit grid. Used by LogoMark.vue and scripts/make-brand.mjs.

/** Skull, muzzle and neck. The ear is separate so it can move. */
export const HEAD = 'M8.5 22 L15 16.5 L27 17 L38 19 L60 31 V40 L53 47 L40 48 L36 60 H6 V35 Z'
export const EAR = 'M12 4 L27 17 L17 19.5 L8.1 24.2 Z'
/** The ">" and "_" are holes, so whatever is behind the mark shows through. */
export const PROMPT = 'M17.66 22.2 L31.22 33.5 L17.66 44.8 L14.2 40.66 L22.78 33.5 L14.2 26.34 Z'
export const CURSOR = 'M31.3 38.3 H48.7 V43.7 H31.3 Z'
/** The ear leans from its base line. */
export const EAR_PIVOT = [17, 20]
/** Tight box around the artwork, including its rounded 1.5-unit edge. */
export const VIEWBOX = '2 1 61 62'

export const PURPLE = '#8b35ff'

/** Static SVG markup of the mark in one colour. */
export function markSvg(color, attrs = '') {
  return (
    `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${VIEWBOX}"${attrs && ` ${attrs}`}>` +
    `<path fill="${color}" fill-rule="evenodd" d="${HEAD} ${PROMPT} ${CURSOR}"/>` +
    `<path fill="${color}" stroke="${color}" stroke-width="3" stroke-linejoin="round" d="${EAR}"/>` +
    `<path fill="none" stroke="${color}" stroke-width="3" stroke-linejoin="round" d="${HEAD}"/></svg>`
  )
}
