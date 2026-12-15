import type { Theme } from 'vitepress'
import DefaultTheme from 'vitepress/theme'
import '@fontsource-variable/inter'
import '@fontsource-variable/jetbrains-mono'
import './custom.css'

import Layout from './Layout.vue'
import Landing from './components/Landing.vue'
import CopyCommand from './components/CopyCommand.vue'
import ShotFigure from './components/ShotFigure.vue'
import Diagram from './components/Diagram.vue'

export default {
  extends: DefaultTheme,
  Layout,
  enhanceApp({ app }) {
    app.component('Landing', Landing)
    app.component('CopyCommand', CopyCommand)
    app.component('ShotFigure', ShotFigure)
    app.component('Diagram', Diagram)
  },
} satisfies Theme
