<script setup lang="ts">
import { ref } from 'vue'
import CopyCommand from './CopyCommand.vue'

// Real commands from the installation guide. Tabs follow the WAI-ARIA tabs pattern (arrow keys move).
const tabs = [
  { id: 'install', label: 'Install', lines: ['git clone https://github.com/rakibulx33/Snitchd.git', 'cd Snitchd', './install.sh', 'snitchd dashboard'] },
  { id: 'update', label: 'Update', lines: ['cd Snitchd', 'git pull', './install.sh'] },
  { id: 'remove', label: 'Remove', lines: ['cd Snitchd', './uninstall.sh'] },
]
const active = ref(0)
const refs = ref<HTMLButtonElement[]>([])

function onKey(e: KeyboardEvent) {
  const step = e.key === 'ArrowRight' ? 1 : e.key === 'ArrowLeft' ? -1 : 0
  if (!step) return
  e.preventDefault()
  active.value = (active.value + step + tabs.length) % tabs.length
  refs.value[active.value]?.focus()
}
</script>

<template>
  <div class="itabs">
    <div class="list" role="tablist" aria-label="Install, update or remove" @keydown="onKey">
      <button
        v-for="(t, i) in tabs"
        :key="t.id"
        :ref="(el) => (refs[i] = el as HTMLButtonElement)"
        :id="`itab-${t.id}`"
        role="tab"
        type="button"
        :aria-selected="active === i"
        :aria-controls="`ipanel-${t.id}`"
        :tabindex="active === i ? 0 : -1"
        :class="{ on: active === i }"
        @click="active = i"
      >{{ t.label }}</button>
    </div>
    <div v-for="(t, i) in tabs" :id="`ipanel-${t.id}`" :key="t.id" role="tabpanel" :aria-labelledby="`itab-${t.id}`" :hidden="active !== i">
      <CopyCommand :lines="t.lines" :label="`${t.label} commands`" />
    </div>
  </div>
</template>

<style scoped>
.list { display: inline-flex; gap: 4px; padding: 4px; margin-bottom: 12px; border: 1px solid var(--vp-c-divider); border-radius: 12px; background: var(--vp-c-bg-alt); }
.list button {
  min-height: 40px; padding: 0 18px; border: 0; border-radius: 8px; background: transparent;
  color: var(--vp-c-text-2); font: inherit; font-weight: 600; cursor: pointer; transition: background 0.15s, color 0.15s;
}
.list button:hover { color: var(--vp-c-text-1); }
.list button.on { background: var(--snitchd-primary); color: #fff; }
</style>
