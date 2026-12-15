<script setup lang="ts">
import { ref } from 'vue'
import { withBase } from 'vitepress'

// Real screenshots from the repository's docs/images folder. They use invented demo data.
const tabs = [
  {
    id: 'live',
    label: 'Live',
    key: 'F1',
    img: 'live',
    alt: 'Live screen: system overview, memory and swap meters, CPU and process states, top memory and CPU consumers.',
    text: 'System overview, side-by-side memory and CPU tables, and the top memory and CPU consumers with [KILL] and [PAUSE] buttons.',
    link: '/user-guide/live-monitoring',
  },
  {
    id: 'history',
    label: 'History',
    key: 'F2',
    img: 'history',
    alt: 'History screen: a list of alerts with time, rule, process and detail, newest first.',
    text: 'Every alert snitchd noticed, newest first, with repeats grouped into one line and colored by severity.',
    link: '/user-guide/history',
  },
  {
    id: 'processes',
    label: 'Processes',
    key: 'F3',
    img: 'processes',
    alt: 'Processes screen: boxes for running, sleeping, idle and stopped or zombie processes.',
    text: 'Every process grouped by state in boxes, or as a table. Zombies, paused and disk-wait processes stand out.',
    link: '/user-guide/process-explorer',
  },
  {
    id: 'details',
    label: 'Details',
    key: 'Enter',
    img: 'details',
    alt: 'Process details screen: name, state, user, parent, memory, threads, nice value, start time, command line and process tree.',
    text: 'Press Enter on any process for its command line, parent, memory, threads and its place in the process tree.',
    link: '/user-guide/process-tree',
  },
  {
    id: 'settings',
    label: 'Settings',
    key: 'F4',
    img: 'settings',
    alt: 'Settings screen: alert limits, timing, Telegram, email and heartbeat options.',
    text: 'Change every option in place: alert limits, timing, Telegram, email and the heartbeat URL. Secrets are typed hidden.',
    link: '/user-guide/settings',
  },
  {
    id: 'control',
    label: 'Control',
    key: 'F5',
    img: 'control',
    alt: 'Control screen: sampling, test alert, report, Telegram control, resume and watchdog check.',
    text: 'The everyday actions: switch sampling on or off, take a sample, send a test alert or the report, and check the watchdog.',
    link: '/user-guide/process-control',
  },
]

const active = ref(0)

function onKey(e: KeyboardEvent) {
  const last = tabs.length - 1
  let next = active.value
  if (e.key === 'ArrowRight') next = active.value === last ? 0 : active.value + 1
  else if (e.key === 'ArrowLeft') next = active.value === 0 ? last : active.value - 1
  else if (e.key === 'Home') next = 0
  else if (e.key === 'End') next = last
  else return
  e.preventDefault()
  active.value = next
  document.getElementById(`tab-${tabs[next].id}`)?.focus()
}
</script>

<template>
  <section class="show" aria-labelledby="show-title">
    <div class="wrap">
      <p class="eyebrow">Terminal dashboard</p>
      <h2 id="show-title">See everything. Act when you choose to.</h2>
      <p class="sub">
        <code>snitchd dashboard</code> is driven by the arrow keys and the mouse. These are real screenshots from the
        repository; they show invented demo data.
      </p>

      <div class="tabs" role="tablist" aria-label="Dashboard screens" @keydown="onKey">
        <button
          v-for="(t, i) in tabs"
          :id="`tab-${t.id}`"
          :key="t.id"
          role="tab"
          type="button"
          :aria-selected="active === i"
          :aria-controls="`panel-${t.id}`"
          :tabindex="active === i ? 0 : -1"
          :class="{ on: active === i }"
          @click="active = i"
        >
          {{ t.label }}
        </button>
      </div>

      <div
        v-for="(t, i) in tabs"
        v-show="active === i"
        :id="`panel-${t.id}`"
        :key="t.id"
        class="panel"
        role="tabpanel"
        :aria-labelledby="`tab-${t.id}`"
      >
        <img :src="withBase(`/images/${t.img}.png`)" :alt="t.alt" width="1719" height="1068" loading="lazy" decoding="async" />
        <div class="caption">
          <p><kbd>{{ t.key }}</kbd> {{ t.text }}</p>
          <a :href="withBase(t.link)">Learn more →</a>
        </div>
      </div>
    </div>
  </section>
</template>

<style scoped>
.show {
  padding: 72px 24px;
}
.wrap {
  max-width: 1152px;
  margin: 0 auto;
}
.eyebrow {
  margin: 0 0 8px;
  font-family: var(--vp-font-family-mono);
  font-size: 13px;
  color: var(--snitchd-cyan);
}
h2 {
  margin: 0;
  border: 0 !important;
  padding: 0 !important;
  font-size: clamp(26px, 3.4vw, 36px);
  letter-spacing: -0.02em;
}
.sub {
  max-width: 680px;
  margin: 12px 0 28px;
  color: var(--vp-c-text-2);
  line-height: 1.7;
}
.tabs {
  display: flex;
  gap: 6px;
  margin-bottom: 16px;
  overflow-x: auto;
  padding-bottom: 4px;
  scrollbar-width: thin;
}
.tabs button {
  flex: 0 0 auto;
  min-height: 44px;
  padding: 0 18px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 10px;
  background: transparent;
  color: var(--vp-c-text-2);
  font-size: 14px;
  font-weight: 600;
  cursor: pointer;
  transition: color 0.15s, border-color 0.15s, background 0.15s;
}
.tabs button:hover {
  color: var(--vp-c-text-1);
  border-color: var(--snitchd-accent);
}
.tabs button.on {
  color: #fff;
  background: var(--snitchd-primary);
  border-color: var(--snitchd-primary);
}
.panel img {
  display: block;
  width: 100%;
  height: auto;
  border: 1px solid var(--snitchd-border);
  border-radius: 12px;
  background: #0c0f18;
  box-shadow: 0 30px 70px -40px rgba(139, 53, 255, 0.5);
}
.caption {
  display: flex;
  flex-wrap: wrap;
  align-items: baseline;
  justify-content: space-between;
  gap: 8px 24px;
  margin-top: 14px;
}
.caption p {
  margin: 0;
  max-width: 760px;
  color: var(--vp-c-text-2);
  line-height: 1.65;
}
.caption a {
  display: inline-flex;
  align-items: center;
  min-height: 44px;
  font-weight: 600;
  text-decoration: none;
  white-space: nowrap;
}
kbd {
  margin-right: 6px;
  padding: 2px 7px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 6px;
  font-family: var(--vp-font-family-mono);
  font-size: 12px;
  color: var(--snitchd-cyan);
}
code {
  font-size: 0.9em;
}
</style>
