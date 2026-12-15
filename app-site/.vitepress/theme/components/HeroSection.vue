<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useData, withBase } from 'vitepress'
import LogoMark from './LogoMark.vue'

const { theme } = useData()
const version = theme.value.appVersion as string | undefined

// A five-step story with invented data. It follows the real `leftover` rule in lib/rules.sh: a program
// left behind by a closed terminal is reported only after two samples in a row, and SnitchD itself
// never acts on it. The message text is the one the program sends.
const steps = [
  { ms: 2400, mood: 'calm', cpu: 2, tag: 'started in a terminal', say: 'All quiet. Nothing to report.' },
  { ms: 2600, mood: 'calm', cpu: 38, tag: 'its terminal was closed', say: 'A closed terminal leaves a busy program behind.' },
  { ms: 2800, mood: 'alert', cpu: 38, tag: 'seen once', say: 'First sample: noticed, but once proves nothing.' },
  { ms: 4600, mood: 'alert', cpu: 38, tag: 'reported to you', say: 'Second sample, still busy. Now you hear about it.' },
  { ms: 3400, mood: 'calm', cpu: 0, tag: 'paused by you', say: 'You press Pause. It stops using CPU and keeps its memory.' },
] as const
const ALERT = 3
const PAUSED = 4

// Starts on the alert: the most telling frame, and the one shown without JavaScript or with reduced motion.
const step = ref(ALERT)
const now = computed(() => steps[step.value])
const scanning = computed(() => step.value === 2 || step.value === ALERT)
const above = [
  { name: 'postgres', pid: 610, cpu: 3 },
  { name: 'api-server', pid: 880, cpu: 6 },
]
const below = [
  { name: 'nginx', pid: 541, cpu: 2 },
  { name: 'redis', pid: 702, cpu: 1 },
]

// The story runs only while it is playing, on screen and in the visible tab.
const playing = ref(false)
const onScreen = ref(false)
const tabVisible = ref(true)
const story = ref<HTMLElement | null>(null)
let timer: ReturnType<typeof setTimeout> | undefined
let io: IntersectionObserver | undefined

watch([playing, onScreen, tabVisible, step], () => {
  clearTimeout(timer)
  if (!playing.value || !onScreen.value || !tabVisible.value) return
  timer = setTimeout(() => (step.value = (step.value + 1) % steps.length), now.value.ms)
})
const onVisibility = () => (tabVisible.value = !document.hidden)

onMounted(() => {
  playing.value = !window.matchMedia('(prefers-reduced-motion: reduce)').matches
  io = new IntersectionObserver(([e]) => (onScreen.value = e.isIntersecting), { threshold: 0.25 })
  if (story.value) io.observe(story.value)
  document.addEventListener('visibilitychange', onVisibility)
})
onBeforeUnmount(() => {
  clearTimeout(timer)
  io?.disconnect()
  document.removeEventListener('visibilitychange', onVisibility)
})
</script>

<template>
  <section class="hero" aria-labelledby="hero-title">
    <div class="inner">
      <div class="copy">
        <h1 id="hero-title">The watchdog that snitches on your processes.</h1>
        <p class="lead">
          SnitchD checks memory, CPU, disk and processes every few minutes and messages you when something is off.
          You decide what to pause or end.
        </p>
        <div class="actions">
          <a class="btn primary" :href="withBase('/download')">Download SnitchD</a>
          <a class="btn" :href="withBase('/getting-started/introduction')">Read the docs</a>
        </div>
        <p class="facts">Free and open source for Linux. No root needed.<template v-if="version"> Version {{ version }}.</template></p>
      </div>

      <figure
        ref="story"
        class="story"
        aria-label="Illustration with invented data. A program left behind by a closed terminal uses 38 percent CPU. After two samples in a row SnitchD sends a Telegram message with the buttons Pause, Kill and Keep. You press Pause and the CPU use stops."
      >
        <div class="stage" aria-hidden="true">
          <!-- The scene sits in the middle until the message arrives and pushes it up. -->
          <div class="scene" :class="{ low: step < ALERT }">
            <div class="dog"><LogoMark :state="now.mood" /></div>
            <div v-if="scanning" :key="step" class="beam" />
            <ul class="list">
              <li v-for="p in above" :key="p.pid"><span>{{ p.name }} <i>{{ p.pid }}</i></span><b>{{ p.cpu }}%</b></li>
              <li class="it" :class="`s${step}`">
                <span>node <i>4127</i><em>{{ now.tag }}</em></span><b>{{ now.cpu }}%</b>
              </li>
              <li v-for="p in below" :key="p.pid"><span>{{ p.name }} <i>{{ p.pid }}</i></span><b>{{ p.cpu }}%</b></li>
            </ul>
          </div>

          <div class="msg" :class="{ in: step >= ALERT, pressed: step === PAUSED }">
            <p class="from">snitchd · devbox · 14:05</p>
            <p>LEFTOVER PROCESS<br />node (pid 4127) was left behind by a closed terminal and still uses 38% CPU and 412 MiB.</p>
            <div class="keys"><span class="pause">Pause</span><span>Kill</span><span>Keep</span></div>
            <svg class="hand" viewBox="0 0 24 24" width="26" height="26"><path d="M5 2.5 19.5 13l-6.6 1-3.4 6.2Z" fill="#fff" stroke="#17131f" stroke-width="1.6" stroke-linejoin="round" /></svg>
          </div>
        </div>

        <figcaption>
          <button type="button" :aria-label="playing ? 'Pause the illustration' : 'Play the illustration'" @click="playing = !playing">
            <svg viewBox="0 0 24 24" width="16" height="16" fill="currentColor" aria-hidden="true">
              <path v-if="playing" d="M6 4h4v16H6zM14 4h4v16h-4z" /><path v-else d="M7 4v16l13-8z" />
            </svg>
          </button>
          <span>{{ now.say }}</span>
        </figcaption>
      </figure>
    </div>
  </section>
</template>

<style scoped>
.hero { padding: 64px 24px 72px; }
.inner { max-width: 1152px; margin: 0 auto; display: grid; gap: 56px; align-items: center; }
@media (min-width: 960px) {
  /* the navigation bar is fixed and 64px high from here up */
  .hero { padding-top: 128px; }
  .inner { grid-template-columns: minmax(0, 1fr) minmax(0, 1.08fr); }
}
h1 { margin: 0; font-size: var(--size-hero); line-height: 1; color: var(--vp-c-text-1); }
.lead { max-width: 31em; margin: 24px 0 32px; font-size: 18px; line-height: 1.6; color: var(--vp-c-text-2); }
.actions { display: flex; flex-wrap: wrap; gap: 12px; }
.facts { margin: 20px 0 0; font-size: 14px; line-height: 1.6; color: var(--vp-c-text-2); }

/* ---- the story. Always dark: it is a terminal. ---- */
.story { margin: 0; min-width: 0; }
.stage {
  position: relative; padding: 36px 24px 208px 32px; overflow: hidden; border-radius: 20px; background: #120c1f; color: #f5f5f7;
}
.scene {
  position: relative; display: grid; grid-template-columns: 34% 1fr; align-items: center; gap: 28px;
  transition: transform 0.5s cubic-bezier(0.3, 0.9, 0.3, 1);
}
.scene.low { transform: translateY(86px); }
.dog { position: relative; z-index: 2; color: #a866ff; }
.list { position: relative; z-index: 1; margin: 0; padding: 0; list-style: none; font-family: var(--vp-font-family-mono); font-size: 14px; }
.list li { display: flex; justify-content: space-between; align-items: center; gap: 12px; margin: 0; padding: 7px 12px; color: #b9b3c9; }
.list i { font-style: normal; color: #948ca8; }
.list b { font-weight: 500; font-variant-numeric: tabular-nums; }
.list .it { position: relative; border-radius: 10px; transition: color 0.3s; }
.it::before { content: ''; position: absolute; inset: 0; z-index: -1; border-radius: inherit; background: #ffb84d; opacity: 0; transition: opacity 0.35s; }
.it em { display: block; font-style: normal; font-size: 12.5px; }
.list .s1, .list .s2 { color: #ffb84d; }
.s2::before { opacity: 0.16; transition-delay: 0.8s; }
.list .s3, .list .s3 i { color: #17131f; }
.s3::before { opacity: 1; }
.list .s4 { color: #3ddc84; }

/* The beam leaves the ">" eye and sweeps the list once per sample. */
.beam {
  position: absolute; z-index: 0; left: 12%; top: calc(50% - 130px); width: 100%; height: 260px;
  clip-path: polygon(0 50%, 100% 8%, 100% 92%); transform-origin: 0 50%;
  background: linear-gradient(90deg, rgba(168, 102, 255, 0.55), rgba(168, 102, 255, 0.1));
  animation: sweep 1.9s ease-in-out both;
}
@keyframes sweep {
  0% { opacity: 0; transform: rotate(-26deg); }
  18%, 82% { opacity: 1; }
  100% { opacity: 0; transform: rotate(22deg); }
}

/* ---- the Telegram message ---- */
.msg {
  position: absolute; z-index: 3; right: 20px; bottom: 20px; width: min(372px, calc(100% - 40px)); padding: 13px 16px;
  border-radius: 16px 16px 4px 16px; background: #fff; color: #17131f; font-size: 14px; line-height: 1.45;
  opacity: 0; transform: translateY(24px) scale(0.96); transform-origin: 100% 100%;
  transition: opacity 0.3s, transform 0.4s cubic-bezier(0.3, 1.4, 0.5, 1);
}
.msg.in { opacity: 1; transform: none; }
.msg p { margin: 0; }
.msg .from { margin-bottom: 3px; font-size: 12.5px; color: #66607a; }
.keys { display: grid; grid-template-columns: repeat(3, 1fr); gap: 6px; margin-top: 10px; }
.keys span { padding: 7px 0; border-radius: 8px; background: #efe8fb; color: #5b16b8; font-weight: 600; text-align: center; transition: background-color 0.2s, color 0.2s; }
.pressed .pause { background: #17803f; color: #fff; transition-delay: 0.7s; }
.hand { position: absolute; left: 76px; bottom: 2px; opacity: 0; transform: translate(150px, 40px); }
.pressed .hand { opacity: 1; transform: none; transition: transform 0.7s cubic-bezier(0.3, 0.7, 0.2, 1), opacity 0.15s; }

figcaption { display: flex; align-items: center; gap: 12px; min-height: 44px; margin-top: 14px; font-size: 15px; line-height: 1.4; color: var(--vp-c-text-1); }
figcaption button {
  flex: none; display: grid; place-items: center; width: 44px; height: 44px; border: 1px solid var(--vp-c-divider);
  border-radius: 50%; color: var(--vp-c-text-1); cursor: pointer; transition: border-color 0.15s;
}
figcaption button:hover { border-color: var(--vp-c-brand-1); }

@media (max-width: 560px) {
  .hero { padding: 40px 20px 56px; }
  .inner { gap: 40px; }
  .stage { padding: 24px 10px 204px 16px; }
  .scene { grid-template-columns: 26% 1fr; gap: 10px; }
  .list { font-size: 13px; }
  .list li { padding: 6px 8px; }
  .msg { right: 12px; bottom: 12px; width: calc(100% - 24px); }
}
</style>
