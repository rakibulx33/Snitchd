<script setup lang="ts">
import DefaultTheme from 'vitepress/theme'
import { withBase } from 'vitepress'
import Breadcrumbs from './components/Breadcrumbs.vue'

const { Layout } = DefaultTheme
</script>

<template>
  <Layout>
    <template #doc-before>
      <Breadcrumbs />
    </template>
    <template #not-found>
      <div class="not-found">
        <p class="code">404</p>
        <h1>This page wandered off.</h1>
        <p>The page you asked for does not exist, or it moved. Try search (press <kbd>/</kbd>) or one of these.</p>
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
