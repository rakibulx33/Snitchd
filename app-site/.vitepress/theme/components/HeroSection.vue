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
  { ms: 2600, mood: 'calm', cpu: 2, tag: 'started in a terminal', log: 'Read memory, CPU and processes from /proc' },
  { ms: 2600, mood: 'calm', cpu: 38, tag: 'its terminal was closed', log: 'node 4127 keeps running with no terminal' },
  { ms: 2800, mood: 'alert', cpu: 38, tag: 'seen once', log: 'Seen once. One sample proves nothing' },
  { ms: 4600, mood: 'alert', cpu: 38, tag: 'reported to you', log: 'Still busy next sample. Alert sent' },
  { ms: 3600, mood: 'calm', cpu: 0, tag: 'paused by you', log: 'You pressed Pause. Memory is kept' },
] as const
const ALERT = 3
const PAUSED = 4
const times = ['14:00', '14:00', '14:00', '14:05', '14:06']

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
  io = new IntersectionObserver(([e]) => (onScreen.value = e.isIntersecting), { threshold: 0.2 })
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
    <div class="sky">
      <div class="copy">
        <div class="watcher" aria-hidden="true"><LogoMark :state="now.mood" /></div>
        <h1 id="hero-title">It watches.<br />You decide.</h1>
        <p class="lead">
          SnitchD is a small watchdog for Linux and Windows. It checks memory, CPU, disk and processes every few minutes
          and messages you when something is off. It never pauses or kills anything on its own.
        </p>
        <div class="actions">
          <a class="cta solid" href="#install">
            <svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m4 7 5 5-5 5M12 18h8" /></svg>
            Install SnitchD
          </a>
          <a class="cta ghost" :href="withBase('/getting-started/introduction')">Read the docs</a>
        </div>
        <p class="facts">Free and open source for Linux and Windows. No root or admin needed.<template v-if="version"> Version {{ version }}.</template></p>
      </div>

      <figure
        ref="story"
        class="story"
        aria-label="Illustration with invented data. A program left behind by a closed terminal uses 38 percent CPU. After two samples in a row SnitchD sends a Telegram message with the buttons Pause, Kill and Keep. You press Pause and the CPU use stops."
      >
        <div class="desk" aria-hidden="true">
          <div class="bar">
            <span class="dots"><i /><i /><i /></span>
            <span class="title">snitchd dashboard on devbox</span>
            <span class="live" :class="{ hot: scanning }">{{ scanning ? 'Alert' : 'Live' }}</span>
          </div>

          <div class="body">
            <div class="procs">
              <p class="head"><span>Process</span><span>CPU</span></p>
              <div v-if="scanning" :key="step" class="beam" />
              <ul>
                <li v-for="p in above" :key="p.pid"><span>{{ p.name }} <i>{{ p.pid }}</i></span><b>{{ p.cpu }}%</b></li>
                <li class="it" :class="`s${step}`">
                  <span>node <i>4127</i><em>{{ now.tag }}</em></span><b>{{ now.cpu }}%</b>
                </li>
                <li v-for="p in below" :key="p.pid"><span>{{ p.name }} <i>{{ p.pid }}</i></span><b>{{ p.cpu }}%</b></li>
              </ul>
            </div>

            <ol class="log">
              <li v-for="(s, i) in steps" :key="i" :class="{ done: i < step, on: i === step }">
                <span class="tick" />
                <span class="t">{{ times[i] }}</span>
                <span class="w">{{ s.log }}</span>
              </li>
            </ol>
          </div>

          <div class="msg" :class="{ in: step >= ALERT, pressed: step === PAUSED }">
            <p class="from">snitchd bot, devbox, 14:05</p>
            <p>LEFTOVER PROCESS<br />node (pid 4127) was left behind by a closed terminal and still uses 38% CPU and 412 MiB.</p>
            <div class="keys"><span class="pause">Pause</span><span>Kill</span><span>Keep</span></div>
            <svg class="hand" viewBox="0 0 24 24" width="26" height="26"><path d="M5 2.5 19.5 13l-6.6 1-3.4 6.2Z" fill="#fff" stroke="#17131f" stroke-width="1.6" stroke-linejoin="round" /></svg>
          </div>
        </div>

        <figcaption>
          <button type="button" :aria-label="playing ? 'Pause the illustration' : 'Play the illustration'" @click="playing = !playing">
            <svg viewBox="0 0 24 24" width="14" height="14" fill="currentColor" aria-hidden="true">
              <path v-if="playing" d="M6 4h4v16H6zM14 4h4v16h-4z" /><path v-else d="M7 4v16l13-8z" />
            </svg>
          </button>
          <span>Example with invented data: a program left behind by a closed terminal, reported after two samples.</span>
        </figcaption>
      </figure>
    </div>
  </section>
</template>

<style scoped>
.hero { padding: 12px 12px 0; }
@media (min-width: 960px) {
  /* the navigation bar is fixed and 64px high from here up */
  .hero { padding: 76px 24px 0; }
}

/* ---- the night sky: the hero is always night, a watchdog keeps watch while you are away ---- */
.sky {
  position: relative;
  max-width: 1240px;
  margin: 0 auto;
  padding: 72px 24px 0;
  overflow: hidden;
  border-radius: 28px;
  color: #f4f1ff;
  background:
    radial-gradient(1px 1px at 12% 18%, rgba(255, 255, 255, 0.7), transparent 60%),
    radial-gradient(1px 1px at 27% 9%, rgba(255, 255, 255, 0.5), transparent 60%),
    radial-gradient(1.5px 1.5px at 71% 14%, rgba(255, 255, 255, 0.6), transparent 60%),
    radial-gradient(1px 1px at 86% 30%, rgba(255, 255, 255, 0.5), transparent 60%),
    radial-gradient(1px 1px at 58% 6%, rgba(255, 255, 255, 0.45), transparent 60%),
    radial-gradient(1px 1px at 6% 40%, rgba(255, 255, 255, 0.4), transparent 60%),
    radial-gradient(1px 1px at 93% 8%, rgba(255, 255, 255, 0.5), transparent 60%),
    radial-gradient(120% 58% at 50% 100%, #f0a76e 0%, rgba(226, 132, 150, 0.55) 30%, transparent 62%),
    linear-gradient(180deg, #0f0b24 0%, #1f1650 38%, #3d2a8c 70%, #6a45b8 100%);
}
.copy { position: relative; max-width: 760px; margin: 0 auto; text-align: center; }
.watcher {
  width: 60px; margin: 0 auto 26px; color: #c8a8ff;
  filter: drop-shadow(0 0 22px rgba(168, 102, 255, 0.55));
}
h1 {
  margin: 0;
  font-family: var(--snitchd-font-display);
  font-size: clamp(46px, 7.4vw, 92px);
  font-weight: 600;
  line-height: 0.96;
  letter-spacing: -0.05em;
  color: #fff;
}
.lead { max-width: 35em; margin: 26px auto 0; font-size: 18px; line-height: 1.6; color: #d6cfee; text-wrap: pretty; }
.actions { display: flex; flex-wrap: wrap; justify-content: center; gap: 12px; margin-top: 32px; }
.cta {
  display: inline-flex; align-items: center; gap: 10px; min-height: 48px; padding: 0 22px;
  border-radius: 999px; font-weight: 600; font-size: 15.5px; text-decoration: none;
  transition: background-color 0.15s, border-color 0.15s;
}
.cta.solid { background: #fff; color: #1b1240; }
.cta.solid:hover { background: #ece4ff; }
.cta.ghost { border: 1px solid rgba(255, 255, 255, 0.32); color: #fff; }
.cta.ghost:hover { border-color: #fff; background: rgba(255, 255, 255, 0.08); }
.facts { margin: 18px 0 0; font-size: 13.5px; color: #b6abd8; }

/* ---- the desk: one window, the dashboard on the left and this sample's log on the right ---- */
.story { position: relative; max-width: 980px; margin: 60px auto 0; }
.desk {
  position: relative;
  border: 1px solid rgba(255, 255, 255, 0.16);
  border-bottom: 0;
  border-radius: 16px 16px 0 0;
  background: rgba(14, 10, 32, 0.88);
  box-shadow: 0 -20px 60px rgba(10, 6, 30, 0.45);
  overflow: hidden;
}
.bar {
  display: flex; align-items: center; gap: 14px; padding: 12px 16px;
  border-bottom: 1px solid rgba(255, 255, 255, 0.08);
  font-family: var(--vp-font-family-mono); font-size: 12.5px; color: #9f96bf;
}
.dots { display: flex; gap: 6px; }
.dots i { width: 10px; height: 10px; border-radius: 50%; background: #3a3258; }
.title { flex: 1; overflow: hidden; white-space: nowrap; text-overflow: ellipsis; }
.live {
  padding: 2px 10px; border-radius: 999px; background: rgba(61, 220, 132, 0.14); color: #63e6a0;
  transition: background-color 0.3s, color 0.3s;
}
.live.hot { background: rgba(255, 184, 77, 0.16); color: #ffc46b; }

.body { display: grid; grid-template-columns: minmax(0, 1.25fr) minmax(0, 1fr); }
.procs { position: relative; padding: 18px 18px 132px; font-family: var(--vp-font-family-mono); font-size: 13.5px; overflow: hidden; }
.procs .head { display: flex; justify-content: space-between; margin: 0 0 8px; padding: 0 12px; font-size: 11.5px; color: #7d7499; }
.procs ul { position: relative; z-index: 1; margin: 0; padding: 0; list-style: none; }
.procs li { display: flex; justify-content: space-between; align-items: center; gap: 12px; margin: 0; padding: 8px 12px; color: #c3bcd8; }
.procs i { font-style: normal; color: #8a82a6; }
.procs b { font-weight: 500; font-variant-numeric: tabular-nums; }
.it { position: relative; border-radius: 10px; transition: color 0.3s; }
.it::before { content: ''; position: absolute; inset: 0; z-index: -1; border-radius: inherit; background: #ffb84d; opacity: 0; transition: opacity 0.35s; }
.it em { display: block; font-style: normal; font-size: 12px; }
.procs .s1, .procs .s2 { color: #ffc46b; }
.s2::before { opacity: 0.16; transition-delay: 0.8s; }
.procs .s3, .procs .s3 i { color: #1a1430; }
.s3::before { opacity: 1; }
.procs .s4 { color: #63e6a0; }

/* The beam sweeps the list once per sample. */
.beam {
  position: absolute; z-index: 0; left: -8%; top: 10px; width: 120%; height: 240px;
  clip-path: polygon(0 50%, 100% 0, 100% 100%); transform-origin: 0 50%;
  background: linear-gradient(90deg, rgba(168, 102, 255, 0.5), rgba(168, 102, 255, 0.04));
  animation: sweep 1.9s ease-in-out both;
}
@keyframes sweep {
  0% { opacity: 0; transform: rotate(-18deg); }
  18%, 82% { opacity: 1; }
  100% { opacity: 0; transform: rotate(16deg); }
}

.log {
  margin: 0; padding: 18px 20px 132px; list-style: none;
  border-left: 1px solid rgba(255, 255, 255, 0.08);
  font-size: 13.5px; line-height: 1.4;
}
.log li { display: grid; grid-template-columns: 14px 40px 1fr; align-items: start; gap: 10px; margin: 0; padding: 8px 0; color: #6f678c; transition: color 0.3s; }
.log .t { font-family: var(--vp-font-family-mono); font-size: 12px; padding-top: 1px; }
.log .tick { width: 14px; height: 14px; margin-top: 2px; border-radius: 50%; border: 1.5px solid #4a4268; transition: background-color 0.3s, border-color 0.3s; }
.log .done { color: #b3abcc; }
.log .done .tick { border-color: #8f6bff; background: #8f6bff; box-shadow: inset 0 0 0 3px #120d28; }
.log .on { color: #fff; }
.log .on .tick { border-color: #ffb84d; box-shadow: 0 0 0 4px rgba(255, 184, 77, 0.18); }

/* ---- the Telegram message ---- */
.msg {
  position: absolute; z-index: 3; right: 20px; bottom: 20px; width: min(360px, calc(100% - 40px)); padding: 13px 16px;
  border-radius: 16px 16px 4px 16px; background: #fff; color: #17131f; font-size: 14px; line-height: 1.45;
  box-shadow: 0 18px 40px rgba(8, 4, 24, 0.45);
  opacity: 0; transform: translateY(24px) scale(0.96); transform-origin: 100% 100%;
  transition: opacity 0.3s, transform 0.4s cubic-bezier(0.3, 1.4, 0.5, 1);
}
.msg.in { opacity: 1; transform: none; }
.msg p { margin: 0; }
.msg .from { margin-bottom: 3px; font-size: 12.5px; color: #66607a; }
.keys { display: grid; grid-template-columns: repeat(3, 1fr); gap: 6px; margin-top: 10px; }
.keys span { padding: 7px 0; border-radius: 8px; background: #efe8fb; color: #5b16b8; font-weight: 600; text-align: center; transition: background-color 0.2s, color 0.2s; }
.pressed .pause { background: #17803f; color: #fff; transition-delay: 0.7s; }
.hand { position: absolute; left: 66px; bottom: 2px; opacity: 0; transform: translate(150px, 40px); }
.pressed .hand { opacity: 1; transform: none; transition: transform 0.7s cubic-bezier(0.3, 0.7, 0.2, 1), opacity 0.15s; }

figcaption {
  position: absolute; left: 0; right: 0; bottom: 0; z-index: 4;
  display: flex; align-items: center; gap: 10px; padding: 0 0 14px 16px;
  font-size: 12.5px; line-height: 1.4; color: #b3abcc; pointer-events: none;
}
figcaption span { max-width: 46%; }
figcaption button {
  flex: none; display: grid; place-items: center; width: 36px; height: 36px; border: 1px solid rgba(255, 255, 255, 0.24);
  border-radius: 50%; color: #fff; cursor: pointer; transition: border-color 0.15s; pointer-events: auto;
}
figcaption button:hover { border-color: #fff; }

@media (max-width: 760px) {
  .sky { padding: 48px 14px 0; border-radius: 22px; }
  .lead { font-size: 16.5px; }
  .story { margin-top: 40px; }
  .body { grid-template-columns: minmax(0, 1fr); }
  .log { display: none; }
  .procs { padding: 14px 6px 250px; font-size: 12.5px; }
  .procs li { padding: 7px 8px; }
  .msg { right: 12px; bottom: 64px; width: calc(100% - 24px); }
  figcaption span { max-width: none; }
}
</style>
