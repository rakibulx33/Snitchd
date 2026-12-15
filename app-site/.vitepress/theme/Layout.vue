<script setup lang="ts">
import DefaultTheme from 'vitepress/theme'
import { withBase } from 'vitepress'
import Breadcrumbs from './components/Breadcrumbs.vue'
import LogoMark from './components/LogoMark.vue'

const { Layout } = DefaultTheme
</script>

<template>
  <Layout>
    <template #nav-bar-title-before>
      <LogoMark class="nav-mark" wake />
    </template>
    <template #doc-before>
      <Breadcrumbs />
    </template>
    <template #not-found>
      <div class="not-found">
        <LogoMark class="lost" />
        <p class="code">cd: no such page</p>
        <h1>We looked left. We looked right.</h1>
        <p>This address does not exist, or the page moved. Search with <kbd>/</kbd>, or start from one of these.</p>
        <div class="row">
          <a :href="withBase('/')">Home</a>
          <a :href="withBase('/download')">Download</a>
          <a :href="withBase('/getting-started/introduction')">Documentation</a>
          <a :href="withBase('/faq')">FAQ</a>
        </div>
      </div>
    </template>
  </Layout>
</template>
