<script setup lang="ts">
import { computed, nextTick, ref } from 'vue'

// An interactive imitation of the SnitchD terminal dashboard. Everything is invented demo data held in
// this component: it never reads the visitor's machine and never sends anything anywhere.
// Keys mirror the real dashboard: 1-4 screens, up/down select, k kill (asks first), z pause or resume.

type Screen = 'live' | 'history' | 'processes' | 'settings'
type State = 'R' | 'S' | 'T' | 'Z'
interface Proc { pid: number; ppid: number; name: string; state: State; cpu: number; mem: string }

const screens: { id: Screen; label: string; key: string }[] = [
  { id: 'live', label: 'Live', key: '1' },
  { id: 'history', label: 'History', key: '2' },
  { id: 'processes', label: 'Processes', key: '3' },
  { id: 'settings', label: 'Settings', key: '4' },
]

const initial = (): Proc[] => [
  { pid: 880, ppid: 1, name: 'api-server', state: 'S', cpu: 6.2, mem: '742M' },
  { pid: 902, ppid: 1, name: 'queue-worker', state: 'R', cpu: 5.1, mem: '268M' },
  { pid: 950, ppid: 1, name: 'search-index', state: 'S', cpu: 3.8, mem: '1.6G' },
  { pid: 1400, ppid: 902, name: 'thumbnailer', state: 'Z', cpu: 0, mem: '0' },
  { pid: 610, ppid: 1, name: 'postgres', state: 'S', cpu: 2.9, mem: '412M' },
]

const screen = ref<Screen>('live')
const procs = ref<Proc[]>(initial())
const sel = ref(0)
const ask = ref<{ pid: number; target: number; text: string } | null>(null)
const note = ref('Try it: press 3, pick a process, then z to pause or k to end it.')
const history = ref([
  { t: '09:41', rule: 'zombie', text: 'thumbnailer (1400), parent queue-worker (902)', sev: 'low' },
  { t: '09:12', rule: 'memory', text: 'search-index (950) uses 1.6G', sev: 'mid' },
  { t: '08:47', rule: 'disk', text: '/ is 91% full', sev: 'mid' },
  { t: '08:05', rule: 'cpu', text: 'api-server (880) 94% for 2 samples', sev: 'high' },
])
const settings = ref({ mem: 85, cpu: 90, disk: 90, telegram: true })

const root = ref<HTMLElement | null>(null)
const selected = computed(() => procs.value[sel.value])
const stateName: Record<State, string> = { R: 'running', S: 'sleeping', T: 'paused', Z: 'zombie' }
const counts = computed(() => ({
  total: procs.value.length + 214,
  zombie: procs.value.filter((p) => p.state === 'Z').length,
  paused: procs.value.filter((p) => p.state === 'T').length,
}))
const banner = computed(() =>
  counts.value.zombie
    ? { cls: 'warn', text: '[!] ALERT  zombie pid 1400 parent 902' }
    : { cls: 'ok', text: '[✓] STATUS  all clear' },
)

function go(id: Screen) {
  screen.value = id
  ask.value = null
}
function move(d: number) {
  sel.value = (sel.value + d + procs.value.length) % procs.value.length
}
function pause() {
  const p = selected.value
  if (!p || p.state === 'Z') return (note.value = 'A zombie is already dead. Press k to ask its parent to clean up.')
  p.state = p.state === 'T' ? 'S' : 'T'
  note.value = p.state === 'T' ? `Paused ${p.name} (${p.pid}). CPU use stops, memory is kept.` : `Resumed ${p.name} (${p.pid}).`
}
function kill() {
  const p = selected.value
  if (!p) return
  if (p.state === 'Z') {
    const parent = procs.value.find((x) => x.pid === p.ppid)
    ask.value = { pid: p.pid, target: p.ppid, text: `Zombie ${p.pid}: send SIGTERM to parent ${p.ppid} (${parent?.name ?? '?'})?` }
  } else {
    ask.value = { pid: p.pid, target: p.pid, text: `Send SIGTERM to ${p.name} (${p.pid})?` }
  }
}
function answer(yes: boolean) {
  const a = ask.value
  ask.value = null
  if (!a) return
  if (!yes) return (note.value = 'Cancelled. Nothing was sent.')
  // Ending a parent also clears its zombie children (the kernel hands them to init).
  const gone = new Set([a.target, ...procs.value.filter((p) => p.ppid === a.target && p.state === 'Z').map((p) => p.pid)])
  procs.value = procs.value.filter((p) => !gone.has(p.pid))
  sel.value = Math.min(sel.value, procs.value.length - 1)
  history.value.unshift({ t: 'now', rule: 'action', text: `you ended pid ${a.target}`, sev: 'low' })
  note.value = `SIGTERM sent to ${a.target}.`
}
function reset() {
  procs.value = initial()
  sel.value = 0
  ask.value = null
  history.value = history.value.filter((h) => h.rule !== 'action')
  note.value = 'Demo reset.'
}
function onKey(e: KeyboardEvent) {
  if (e.ctrlKey || e.metaKey || e.altKey) return
  const k = e.key
  if (ask.value) {
    if (k === 'y') answer(true)
    else if (k === 'n' || k === 'Escape') answer(false)
    else return
    return e.preventDefault()
  }
  const idx = ['1', '2', '3', '4'].indexOf(k)
  if (idx >= 0) go(screens[idx].id)
  else if (k === 'ArrowDown' && screen.value === 'processes') move(1)
  else if (k === 'ArrowUp' && screen.value === 'processes') move(-1)
  else if (k === 'ArrowRight') go(screens[(screens.findIndex((s) => s.id === screen.value) + 1) % 4].id)
  else if (k === 'ArrowLeft') go(screens[(screens.findIndex((s) => s.id === screen.value) + 3) % 4].id)
  else if (k === 'z' && screen.value === 'processes') pause()
  else if (k === 'k' && screen.value === 'processes') kill()
  else return
  e.preventDefault()
}
async function focusTerm() {
  await nextTick()
  root.value?.focus({ preventScroll: true })
}
</script>

<template>
  <div class="demo">
    <div
      ref="root"
      class="term"
      tabindex="0"
      role="group"
      aria-label="Interactive demo of the SnitchD terminal dashboard, with invented data. Press 1 to 4 to change screen, arrow keys to choose a process, z to pause, k to end."
      @keydown="onKey"
    >
      <div class="bar">
        <span class="lights" aria-hidden="true"><i /><i /><i /></span>
        <span class="ttl">snitchd dashboard</span>
        <span class="tag">demo data</span>
      </div>

      <div class="status" :class="banner.cls" aria-live="polite">{{ banner.text }}</div>

      <div class="tabs" role="tablist" aria-label="Dashboard screens">
        <button
          v-for="s in screens"
          :key="s.id"
          role="tab"
          type="button"
          :aria-selected="screen === s.id"
          :class="{ on: screen === s.id }"
          @click="go(s.id); focusTerm()"
        >
          <kbd>{{ s.key }}</kbd>{{ s.label }}
        </button>
      </div>

      <div class="body">
        <!-- LIVE -->
        <div v-if="screen === 'live'" class="live">
          <div class="meter"><span>Memory</span><div class="track"><i style="width: 68%" /></div><b>68%</b></div>
          <div class="meter"><span>Swap</span><div class="track c"><i style="width: 22%" /></div><b>22%</b></div>
          <div class="meter"><span>CPU</span><div class="track"><i style="width: 19%" /></div><b>19%</b></div>
          <div class="meter"><span>Disk /</span><div class="track w"><i style="width: 91%" /></div><b>91%</b></div>
          <p class="facts">
            {{ counts.total }} processes · {{ counts.zombie }} zombie · {{ counts.paused }} paused · load 0.42 0.38 0.31
          </p>
        </div>

        <!-- PROCESSES -->
        <table v-else-if="screen === 'processes'" class="grid">
          <thead><tr><th>PID</th><th>NAME</th><th>STATE</th><th>CPU</th><th>RAM</th></tr></thead>
          <tbody>
            <tr
              v-for="(p, i) in procs"
              :key="p.pid"
              :class="{ sel: i === sel, z: p.state === 'Z', t: p.state === 'T' }"
              @click="sel = i; focusTerm()"
            >
              <td>{{ p.pid }}</td>
              <td class="n">{{ p.name }}</td>
              <td>{{ stateName[p.state] }}</td>
              <td>{{ p.cpu.toFixed(1) }}%</td>
              <td>{{ p.mem }}</td>
            </tr>
          </tbody>
        </table>

        <!-- HISTORY -->
        <ul v-else-if="screen === 'history'" class="hist">
          <li v-for="(h, i) in history" :key="i" :class="h.sev">
            <time>{{ h.t }}</time><b>{{ h.rule }}</b><span>{{ h.text }}</span>
          </li>
        </ul>

        <!-- SETTINGS -->
        <ul v-else class="set">
          <li>
            <label for="d-mem">Memory limit</label>
            <input id="d-mem" v-model.number="settings.mem" type="range" min="50" max="99" />
            <output>{{ settings.mem }}%</output>
          </li>
          <li>
            <label for="d-cpu">CPU limit</label>
            <input id="d-cpu" v-model.number="settings.cpu" type="range" min="50" max="99" />
            <output>{{ settings.cpu }}%</output>
          </li>
          <li>
            <label for="d-disk">Disk limit</label>
            <input id="d-disk" v-model.number="settings.disk" type="range" min="50" max="99" />
            <output>{{ settings.disk }}%</output>
          </li>
          <li>
            <label for="d-tg">Telegram alerts</label>
            <input id="d-tg" v-model="settings.telegram" type="checkbox" />
            <output>{{ settings.telegram ? 'on' : 'off' }}</output>
          </li>
        </ul>

        <div v-if="ask" class="ask" role="alertdialog" aria-label="Confirmation">
          <span>{{ ask.text }}</span>
          <button type="button" class="y" @click="answer(true); focusTerm()">Yes (y)</button>
          <button type="button" @click="answer(false); focusTerm()">No (n)</button>
        </div>
      </div>

      <div v-if="screen === 'processes'" class="actions">
        <button type="button" @click="move(-1); focusTerm()" aria-label="Select previous process">↑</button>
        <button type="button" @click="move(1); focusTerm()" aria-label="Select next process">↓</button>
        <button type="button" @click="pause(); focusTerm()"><kbd>z</kbd>{{ selected?.state === 'T' ? 'Resume' : 'Pause' }}</button>
        <button type="button" class="danger" @click="kill(); focusTerm()"><kbd>k</kbd>Kill</button>
      </div>

      <p class="hint" aria-live="polite">{{ note }}</p>
    </div>
    <p class="meta">
      Demo data only. It does not read your machine.
      <button type="button" class="link" @click="reset">Reset demo</button>
    </p>
  </div>
</template>

<style scoped>
.demo { max-width: 760px; margin: 0 auto; }
.term {
  border: 1px solid var(--snitchd-border);
  border-radius: 14px;
  background: linear-gradient(180deg, #11111a, #0a0a10);
  box-shadow: 0 30px 80px -34px rgba(139, 53, 255, 0.55);
  color: #e6e6ee;
  font-family: var(--vp-font-family-mono);
  font-size: 13px;
  text-align: left;
  overflow: hidden;
}
.term:focus-visible { outline: 2px solid var(--snitchd-cyan); outline-offset: 3px; }
.bar { display: flex; align-items: center; gap: 12px; padding: 11px 14px; border-bottom: 1px solid var(--snitchd-border); color: #9696a5; font-size: 12px; }
.lights { display: inline-flex; gap: 6px; }
.lights i { width: 10px; height: 10px; border-radius: 50%; background: #ff5f57; }
.lights i:nth-child(2) { background: #febc2e; }
.lights i:nth-child(3) { background: #28c840; }
.ttl { flex: 1; text-align: center; }
.tag { padding: 2px 8px; border: 1px solid #3a2f52; border-radius: 6px; color: #c9a6ff; font-size: 11px; text-transform: uppercase; letter-spacing: 0.06em; }
.status { margin: 12px 14px 0; padding: 8px 12px; border-radius: 8px; border: 1px solid; }
.status.ok { color: var(--snitchd-ok); border-color: rgba(61, 220, 132, 0.35); background: rgba(61, 220, 132, 0.06); }
.status.warn { color: var(--snitchd-warn); border-color: rgba(255, 184, 77, 0.4); background: rgba(255, 184, 77, 0.07); }
.tabs { display: flex; flex-wrap: wrap; gap: 6px; padding: 12px 14px 0; }
.tabs button, .actions button, .ask button {
  display: inline-flex; align-items: center; gap: 7px; min-height: 36px; padding: 0 12px;
  border: 1px solid var(--snitchd-border); border-radius: 8px; background: rgba(255, 255, 255, 0.03);
  color: #d8d8e2; font: inherit; cursor: pointer; transition: border-color 0.15s, background 0.15s;
}
.tabs button:hover, .actions button:hover, .ask button:hover { border-color: var(--snitchd-accent); }
.tabs button.on { background: rgba(139, 53, 255, 0.22); border-color: var(--snitchd-primary); color: #fff; }
kbd { font: inherit; font-size: 11px; padding: 0 5px; border-radius: 4px; background: rgba(255, 255, 255, 0.09); color: #c9a6ff; }
.body { position: relative; min-height: 208px; padding: 14px; }
.meter { display: grid; grid-template-columns: 74px 1fr 44px; align-items: center; gap: 12px; padding: 5px 0; }
.meter span { color: #9696a5; }
.meter b { text-align: right; font-weight: 600; font-variant-numeric: tabular-nums; }
.track { height: 8px; border-radius: 99px; background: #1d1a28; overflow: hidden; }
.track i { display: block; height: 100%; border-radius: inherit; background: linear-gradient(90deg, #8b35ff, #b45cff); }
.track.c i { background: linear-gradient(90deg, #1fb4c2, #28d9e8); }
.track.w i { background: linear-gradient(90deg, #e09a2c, #ffb84d); }
.facts { margin: 12px 0 0; color: #9696a5; }
.grid { width: 100%; display: table; border-collapse: collapse; margin: 0; }
.grid th { text-align: left; padding: 4px 8px; color: #6e6e7d; font-weight: 500; background: transparent !important; border: 0 !important; }
.grid td { padding: 7px 8px; border: 0 !important; background: transparent !important; color: #d8d8e2; font-variant-numeric: tabular-nums; }
.grid tr { cursor: pointer; }
.grid tr.sel td { background: rgba(139, 53, 255, 0.22) !important; color: #fff; }
.grid tr.sel td:first-child { border-radius: 6px 0 0 6px; }
.grid tr.sel td:last-child { border-radius: 0 6px 6px 0; }
.grid td.n { color: var(--snitchd-cyan); }
.grid tr.z td { color: var(--snitchd-bad); }
.grid tr.t td { color: var(--snitchd-warn); }
.hist, .set { margin: 0; padding: 0; list-style: none; }
.hist li { display: grid; grid-template-columns: 48px 70px 1fr; gap: 10px; padding: 7px 0; border-bottom: 1px dashed #1f1c2b; }
.hist li:last-child { border: 0; }
.hist time { color: #6e6e7d; }
.hist .high b { color: var(--snitchd-bad); }
.hist .mid b { color: var(--snitchd-warn); }
.hist .low b { color: var(--snitchd-cyan); }
.set li { display: grid; grid-template-columns: 130px 1fr 44px; align-items: center; gap: 14px; padding: 9px 0; }
.set label { color: #9696a5; }
.set output { text-align: right; font-weight: 600; }
.set input[type='range'] { width: 100%; accent-color: var(--snitchd-primary); min-height: 24px; }
.set input[type='checkbox'] { width: 20px; height: 20px; accent-color: var(--snitchd-primary); }
.actions { display: flex; flex-wrap: wrap; gap: 8px; padding: 0 14px 12px; }
.actions .danger:hover { border-color: var(--snitchd-bad); }
.ask { position: absolute; inset: auto 14px 14px 14px; display: flex; flex-wrap: wrap; align-items: center; gap: 10px; padding: 12px; border: 1px solid var(--snitchd-warn); border-radius: 10px; background: #17141f; box-shadow: 0 10px 30px rgba(0, 0, 0, 0.5); animation: pop 0.18s ease-out; }
.ask span { flex: 1 1 220px; color: #ffd596; }
.ask .y { background: rgba(255, 92, 108, 0.16); border-color: var(--snitchd-bad); color: #fff; }
.hint { margin: 0; padding: 10px 14px; border-top: 1px solid var(--snitchd-border); color: #9696a5; font-size: 12px; }
.meta { margin: 12px 0 0; text-align: center; font-size: 12.5px; color: var(--vp-c-text-3); }
.link { min-height: 32px; padding: 0 8px; border: 0; background: none; color: var(--vp-c-brand-1); font: inherit; cursor: pointer; text-decoration: underline; text-underline-offset: 3px; }
@keyframes pop { from { opacity: 0; transform: translateY(6px); } to { opacity: 1; transform: none; } }
@media (max-width: 520px) {
  .set li { grid-template-columns: 1fr 44px; }
  .set li input { grid-column: 1 / -1; grid-row: 2; }
  .hist li { grid-template-columns: 44px 1fr; }
  .hist li span { grid-column: 1 / -1; }
  .grid td:nth-child(4), .grid th:nth-child(4) { display: none; }
}
</style>
