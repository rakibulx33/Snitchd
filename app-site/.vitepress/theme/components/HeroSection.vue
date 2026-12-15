<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import { useData, withBase } from 'vitepress'

const { theme } = useData()
const version = theme.value.appVersion as string | undefined

// Everything in the monitor card is ILLUSTRATIVE. It never reads the visitor's machine.
const cpu = ref<number[]>([14, 18, 12, 22, 17, 25, 19, 13, 21, 28, 16, 12, 18, 24, 15, 11, 19, 23, 14, 12])
const mem = ref(68)
const swap = ref(22)
let timer: ReturnType<typeof setInterval> | undefined

const procs = [
  { pid: 880, name: 'api-server', cpu: 6.2, mem: '742M' },
  { pid: 902, name: 'queue-worker', cpu: 5.1, mem: '268M' },
  { pid: 950, name: 'search-index', cpu: 3.8, mem: '1.6G' },
  { pid: 610, name: 'postgres', cpu: 2.9, mem: '412M' },
  { pid: 541, name: 'nginx', cpu: 2.4, mem: '61M' },
]

const cpuNow = computed(() => cpu.value[cpu.value.length - 1])
const points = computed(() => {
  const w = 240
  const h = 52
  const step = w / (cpu.value.length - 1)
  return cpu.value.map((v, i) => `${(i * step).toFixed(1)},${(h - (v / 40) * h).toFixed(1)}`).join(' ')
})

function walk(v: number, lo: number, hi: number, amp: number) {
  const next = v + (Math.random() - 0.5) * amp
  return Math.min(hi, Math.max(lo, next))
}

onMounted(() => {
  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return
  timer = setInterval(() => {
    cpu.value = [...cpu.value.slice(1), Math.round(walk(cpuNow.value, 6, 34, 12))]
    mem.value = walk(mem.value, 64, 72, 0.8)
    swap.value = walk(swap.value, 20, 25, 0.5)
  }, 1800)
})
onBeforeUnmount(() => clearInterval(timer))
</script>

<template>
  <section class="hero" aria-labelledby="hero-title">
    <div class="hero-glow" aria-hidden="true" />
    <div class="blob b1" aria-hidden="true" />
    <div class="blob b2" aria-hidden="true" />
    <div class="hero-inner">
      <div class="hero-copy">
        <p class="kicker"><span class="dot" aria-hidden="true" />Free and open source<template v-if="version"> · v{{ version }}</template></p>
        <h1 id="hero-title">
          Your system never stops working.<br />
          <span class="accent">Neither does SnitchD.</span>
        </h1>
        <p class="lead">
          An intelligent Linux process and resource watchdog that monitors system health, tracks abnormal behavior,
          and keeps you informed.
        </p>
        <div class="actions">
          <a class="btn primary" :href="withBase('/download')">Download <span aria-hidden="true">→</span></a>
          <a class="btn" :href="withBase('/getting-started/introduction')">Read the docs</a>
          <a class="btn ghost" href="https://github.com/rakibulx33/Snitchd" target="_blank" rel="noopener">
            <svg viewBox="0 0 24 24" width="18" height="18" fill="currentColor" aria-hidden="true"><path d="M12 .5a11.5 11.5 0 0 0-3.64 22.41c.58.1.79-.25.79-.56v-2c-3.2.7-3.88-1.37-3.88-1.37-.52-1.33-1.28-1.68-1.28-1.68-1.05-.72.08-.7.08-.7 1.16.08 1.77 1.19 1.77 1.19 1.03 1.76 2.7 1.25 3.36.96.1-.75.4-1.25.73-1.54-2.55-.29-5.24-1.28-5.24-5.69 0-1.26.45-2.28 1.19-3.09-.12-.29-.52-1.46.11-3.05 0 0 .97-.31 3.17 1.18a11 11 0 0 1 5.77 0c2.2-1.49 3.17-1.18 3.17-1.18.63 1.59.23 2.76.11 3.05.74.81 1.18 1.83 1.18 3.09 0 4.42-2.69 5.39-5.25 5.68.41.36.78 1.06.78 2.14v3.17c0 .31.21.67.8.56A11.5 11.5 0 0 0 12 .5Z"/></svg>
            View on GitHub
          </a>
        </div>
        <ul class="badges" aria-label="Project facts">
          <li><svg viewBox="0 0 24 24" width="15" height="15" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><path d="M4 17l6-6-6-6M12 19h8"/></svg>Linux</li>
          <li><svg viewBox="0 0 24 24" width="15" height="15" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><rect x="3" y="4" width="18" height="16" rx="2"/><path d="m7 9 3 3-3 3M12 15h5"/></svg>Bash</li>
          <li><span class="dot ok" aria-hidden="true" />Open Source</li>
        </ul>
      </div>

      <figure class="monitor float" aria-label="Illustrative SnitchD monitor. Demonstration data, not your machine.">
        <div class="chrome">
          <span class="lights" aria-hidden="true"><i /><i /><i /></span>
          <span class="title">snitchd — system monitor</span>
          <span class="demo-tag">demo data</span>
        </div>
        <div class="grid">
          <div class="panel">
            <div class="label">CPU</div>
            <div class="value">{{ cpuNow }}<small>%</small></div>
            <svg class="spark" viewBox="0 0 240 52" preserveAspectRatio="none" aria-hidden="true">
              <polyline :points="points" fill="none" stroke="#b45cff" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" />
            </svg>
          </div>
          <div class="panel">
            <div class="label">Memory</div>
            <div class="value">{{ mem.toFixed(1) }}<small>%</small></div>
            <div class="bar" role="img" :aria-label="`Memory ${mem.toFixed(0)} percent (demo)`"><i :style="{ width: mem + '%' }" /></div>
            <div class="label sub">Swap</div>
            <div class="value small">{{ swap.toFixed(1) }}<small>%</small></div>
            <div class="bar cyan" role="img" :aria-label="`Swap ${swap.toFixed(0)} percent (demo)`"><i :style="{ width: swap + '%' }" /></div>
          </div>
          <div class="panel wide">
            <div class="label">Top processes</div>
            <table>
              <thead><tr><th>PID</th><th>Name</th><th>CPU</th><th>RAM</th></tr></thead>
              <tbody>
                <tr v-for="p in procs" :key="p.pid">
                  <td>{{ p.pid }}</td><td class="name">{{ p.name }}</td><td>{{ p.cpu.toFixed(1) }}%</td><td>{{ p.mem }}</td>
                </tr>
              </tbody>
            </table>
          </div>
          <div class="panel wide health">
            <div class="label">System health</div>
            <ul>
              <li><span class="ok">●</span> No threshold exceeded</li>
              <li><span class="ok">●</span> Sampling every 5 minutes (default)</li>
              <li><span class="ok">●</span> 0 zombie processes</li>
            </ul>
          </div>
        </div>
        <figcaption>Illustrative demo data. This card does not monitor your machine.</figcaption>
      </figure>
    </div>
  </section>
</template>

<style scoped>
.hero {
  position: relative;
  padding: 72px 24px 56px;
  overflow: hidden;
}
.hero-glow {
  position: absolute;
  inset: -20% -10% auto -10%;
  height: 560px;
  background:
    radial-gradient(520px 320px at 78% 30%, rgba(139, 53, 255, 0.22), transparent 70%),
    radial-gradient(380px 260px at 12% 0%, rgba(40, 217, 232, 0.07), transparent 70%);
  pointer-events: none;
}
.hero-inner {
  position: relative;
  max-width: 1152px;
  margin: 0 auto;
  display: grid;
  gap: 48px;
  align-items: center;
  grid-template-columns: minmax(0, 1fr);
}
@media (min-width: 960px) {
  .hero-inner {
    grid-template-columns: minmax(0, 1.05fr) minmax(0, 1fr);
  }
  .hero {
    padding-top: 96px;
  }
}
.kicker {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  margin: 0 0 20px;
  padding: 5px 12px;
  font-size: 13px;
  font-weight: 500;
  color: var(--vp-c-text-1);
  border: 1px solid var(--vp-c-divider);
  border-radius: 999px;
  background: var(--vp-c-bg-alt);
}
.dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background: var(--snitchd-ok);
  box-shadow: 0 0 0 3px rgba(61, 220, 132, 0.18);
}
h1 {
  margin: 0;
  font-size: clamp(34px, 5vw, 52px);
  line-height: 1.08;
  font-weight: 750;
  letter-spacing: -0.03em;
  color: var(--vp-c-text-1);
}
.accent {
  background: linear-gradient(90deg, var(--snitchd-primary), var(--snitchd-accent));
  -webkit-background-clip: text;
  background-clip: text;
  color: transparent;
}
.lead {
  max-width: 520px;
  margin: 22px 0 28px;
  font-size: 17px;
  line-height: 1.7;
  color: var(--vp-c-text-2);
}
.actions {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
}
.btn {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  min-height: 46px;
  padding: 0 20px;
  border-radius: 10px;
  border: 1px solid var(--vp-c-divider);
  background: var(--vp-c-bg-alt);
  color: var(--vp-c-text-1) !important;
  font-size: 15px;
  font-weight: 600;
  text-decoration: none !important;
  transition: transform 0.15s, border-color 0.15s, background 0.15s;
}
.btn:hover {
  border-color: var(--snitchd-accent);
  transform: translateY(-1px);
}
.btn.primary {
  background: linear-gradient(180deg, #9a4dff, #7a2bff);
  border-color: transparent;
  color: #fff !important;
  box-shadow: 0 8px 24px -8px rgba(139, 53, 255, 0.6);
}
.btn.ghost {
  background: transparent;
}
.badges {
  display: flex;
  flex-wrap: wrap;
  gap: 10px;
  margin: 26px 0 0;
  padding: 0;
  list-style: none;
}
.badges li {
  display: inline-flex;
  align-items: center;
  gap: 7px;
  padding: 6px 12px;
  font-size: 13px;
  font-family: var(--vp-font-family-mono);
  color: var(--vp-c-text-2);
  border: 1px solid var(--vp-c-divider);
  border-radius: 8px;
}

/* ---- ambient motion ---- */
.blob {
  position: absolute;
  border-radius: 50%;
  filter: blur(70px);
  opacity: 0.5;
  pointer-events: none;
  will-change: transform;
}
.blob.b1 {
  top: 6%;
  right: 8%;
  width: 360px;
  height: 360px;
  background: rgba(139, 53, 255, 0.35);
  animation: drift 16s ease-in-out infinite alternate;
}
.blob.b2 {
  top: 40%;
  left: 2%;
  width: 280px;
  height: 280px;
  background: rgba(40, 217, 232, 0.16);
  animation: drift 20s ease-in-out infinite alternate-reverse;
}
.hero-copy > * {
  animation: rise 0.7s cubic-bezier(0.2, 0.7, 0.2, 1) both;
}
.hero-copy > :nth-child(2) { animation-delay: 0.08s; }
.hero-copy > :nth-child(3) { animation-delay: 0.16s; }
.hero-copy > :nth-child(4) { animation-delay: 0.24s; }
.hero-copy > :nth-child(5) { animation-delay: 0.32s; }
.monitor.float {
  animation: rise 0.9s 0.2s cubic-bezier(0.2, 0.7, 0.2, 1) both, bob 7s 1.2s ease-in-out infinite;
}
.btn.primary {
  background-size: 200% 100%;
}
.btn.primary:hover {
  box-shadow: 0 10px 30px -6px rgba(139, 53, 255, 0.8);
}
@keyframes drift {
  to { transform: translate(-40px, 30px) scale(1.15); }
}
@keyframes rise {
  from { opacity: 0; transform: translateY(16px); }
  to { opacity: 1; transform: none; }
}
@keyframes bob {
  50% { transform: translateY(-8px); }
}
@media (prefers-reduced-motion: reduce) {
  .blob, .monitor.float { animation: none; }
}

/* ---- demo monitor ---- */
.monitor {
  margin: 0;
  border: 1px solid var(--snitchd-border);
  border-radius: 14px;
  background: linear-gradient(180deg, #11111a, #0a0a10);
  box-shadow: 0 30px 80px -30px rgba(139, 53, 255, 0.45);
  color: #f5f5f7;
}
.chrome {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 14px;
  border-bottom: 1px solid var(--snitchd-border);
  font-size: 12px;
  font-family: var(--vp-font-family-mono);
  color: #9696a5;
}
.lights {
  display: inline-flex;
  gap: 6px;
}
.lights i {
  width: 10px;
  height: 10px;
  border-radius: 50%;
  background: #ff5f57;
}
.lights i:nth-child(2) {
  background: #febc2e;
}
.lights i:nth-child(3) {
  background: #28c840;
}
.title {
  flex: 1;
  text-align: center;
}
.demo-tag {
  padding: 2px 8px;
  border: 1px solid #3a2f52;
  border-radius: 6px;
  color: #c9a6ff;
  font-size: 11px;
  text-transform: uppercase;
  letter-spacing: 0.06em;
}
.grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 12px;
  padding: 14px;
}
.panel {
  padding: 12px 14px;
  border: 1px solid var(--snitchd-border);
  border-radius: 10px;
  background: rgba(255, 255, 255, 0.015);
  min-width: 0;
}
.panel.wide {
  grid-column: 1 / -1;
}
.label {
  font-size: 12px;
  color: #9696a5;
}
.label.sub {
  margin-top: 10px;
}
.value {
  font-size: 26px;
  font-weight: 650;
  font-variant-numeric: tabular-nums;
  letter-spacing: -0.02em;
}
.value.small {
  font-size: 18px;
}
.value small {
  margin-left: 2px;
  font-size: 0.6em;
  color: #9696a5;
}
.spark {
  display: block;
  width: 100%;
  height: 52px;
  margin-top: 6px;
}
.bar {
  height: 8px;
  margin-top: 6px;
  border-radius: 99px;
  background: #1d1a28;
  overflow: hidden;
}
.bar i {
  display: block;
  height: 100%;
  border-radius: inherit;
  background: linear-gradient(90deg, #8b35ff, #b45cff);
  transition: width 1.2s ease;
}
.bar.cyan i {
  background: linear-gradient(90deg, #1fb4c2, #28d9e8);
}
table {
  width: 100%;
  margin-top: 6px;
  border-collapse: collapse;
  font-family: var(--vp-font-family-mono);
  font-size: 12px;
  display: table;
}
th {
  text-align: left;
  font-weight: 500;
  color: #6e6e7d;
  padding: 3px 0;
  background: transparent !important;
  border: 0 !important;
}
td {
  padding: 3px 0;
  color: #d8d8e2;
  border: 0 !important;
  background: transparent !important;
}
td.name {
  color: var(--snitchd-cyan);
}
.health ul {
  margin: 6px 0 0;
  padding: 0;
  list-style: none;
  font-size: 13px;
  color: #d8d8e2;
}
.health li {
  padding: 2px 0;
}
.ok {
  color: var(--snitchd-ok);
}
figcaption {
  padding: 0 16px 14px;
  font-size: 12px;
  color: #6e6e7d;
}
@media (max-width: 480px) {
  .grid {
    grid-template-columns: minmax(0, 1fr);
  }
  .hero {
    padding-top: 48px;
  }
}

@media (max-width: 640px) {
  .monitor .panel.wide {
    display: none;
  }
}
</style>
