<script setup lang="ts">
import { computed } from 'vue'
import { useData, withBase } from 'vitepress'
import type { DefaultTheme } from 'vitepress'

type Item = DefaultTheme.SidebarItem

const { page, theme, frontmatter } = useData()

function normalize(link: string | undefined): string {
  return (link ?? '').replace(/(index)?(\.html)?$/, '').replace(/\/$/, '') || '/'
}

// Home > section (sidebar group) > current page, derived from the sidebar so it never drifts.
const crumbs = computed(() => {
  const here = normalize('/' + page.value.relativePath.replace(/\.md$/, ''))
  const groups = (theme.value.sidebar ?? []) as Item[]
  for (const group of groups) {
    const hit = group.items?.find((i) => normalize(i.link) === here)
    if (hit) {
      return [
        { text: 'Home', link: '/' },
        { text: group.text ?? '', link: group.items?.[0]?.link },
        { text: hit.text ?? page.value.title },
      ]
    }
  }
  return null
})
</script>

<template>
  <nav v-if="crumbs && frontmatter.layout !== 'page'" class="breadcrumbs" aria-label="Breadcrumb">
    <ol>
      <li v-for="(c, i) in crumbs" :key="i">
        <a v-if="c.link && i < crumbs.length - 1" :href="withBase(c.link)">{{ c.text }}</a>
        <span v-else aria-current="page">{{ c.text }}</span>
      </li>
    </ol>
  </nav>
</template>

<style scoped>
.breadcrumbs ol {
  display: flex;
  flex-wrap: wrap;
  gap: 0;
  margin: 0 0 18px;
  padding: 0;
  list-style: none;
  font-size: 13px;
  color: var(--vp-c-text-2);
}
.breadcrumbs li + li::before {
  content: '›';
  margin: 0 8px;
  color: var(--vp-c-text-3);
}
.breadcrumbs a {
  color: var(--vp-c-text-2);
  text-decoration: none;
}
.breadcrumbs a:hover {
  color: var(--vp-c-brand-1);
}
.breadcrumbs [aria-current] {
  color: var(--vp-c-text-1);
}
</style>
