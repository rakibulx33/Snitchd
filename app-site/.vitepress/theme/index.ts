import type { Theme } from 'vitepress'
import DefaultTheme from 'vitepress/theme'
import '@fontsource-variable/space-grotesk'
import '@fontsource-variable/jetbrains-mono'
import './custom.css'

import Layout from './Layout.vue'
import Landing from './components/Landing.vue'
import CopyCommand from './components/CopyCommand.vue'
import ShotFigure from './components/ShotFigure.vue'
import Diagram from './components/Diagram.vue'
import LogoMark from './components/LogoMark.vue'
import TerminalDemo from './components/TerminalDemo.vue'
import FaqList from './components/FaqList.vue'
import InstallTabs from './components/InstallTabs.vue'
import { registerDirectives } from './directives'

export default {
  extends: DefaultTheme,
  Layout,
  enhanceApp({ app }) {
    app.component('Landing', Landing)
    app.component('CopyCommand', CopyCommand)
    app.component('ShotFigure', ShotFigure)
    app.component('Diagram', Diagram)
    app.component('LogoMark', LogoMark)
    app.component('TerminalDemo', TerminalDemo)
    app.component('FaqList', FaqList)
    app.component('InstallTabs', InstallTabs)
    registerDirectives(app)
  },
} satisfies Theme
