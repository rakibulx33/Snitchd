import { readFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { defineConfig, type DefaultTheme, type HeadConfig } from 'vitepress'

// The program's own version string is the single source of truth (bin/snitchd: VERSION="x.y.z").
const appVersion =
  readFileSync(fileURLToPath(new URL('../../bin/snitchd', import.meta.url)), 'utf8').match(/^VERSION="([^"]+)"/m)?.[1] ?? ''

// The site is served from the root of its own domain (GitHub Pages custom domain, see docs/public/CNAME).
// Override with SITE_BASE=/Snitchd/ to build for the project path at rakibulx33.github.io/Snitchd/.
const base = process.env.SITE_BASE ?? '/'
const origin = 'https://snitchd.gikpik.tech'
const siteUrl = `${origin}${base}`
const repo = 'https://github.com/rakibulx33/Snitchd'

const tagline = 'A lightweight process and resource watchdog for Linux and Windows.'

const sidebar: DefaultTheme.SidebarItem[] = [
  {
    text: 'Getting Started',
    collapsed: true,
    items: [
      { text: 'Introduction', link: '/getting-started/introduction' },
      { text: 'What is SnitchD?', link: '/getting-started/what-is-snitchd' },
      { text: 'Key Features', link: '/getting-started/key-features' },
      { text: 'How SnitchD Works', link: '/getting-started/how-it-works' },
      { text: 'Requirements', link: '/getting-started/requirements' },
      { text: 'Supported Platforms', link: '/getting-started/supported-environment' },
    ],
  },
  {
    text: 'Installation',
    collapsed: true,
    items: [
      { text: 'Installation Overview', link: '/installation/overview' },
      { text: 'Prerequisites', link: '/installation/prerequisites' },
      { text: 'Clone the Repository', link: '/installation/clone-repository' },
      { text: 'Run the Installer', link: '/installation/run-installer' },
      { text: 'Verify the Installation', link: '/installation/verify-installation' },
      { text: 'First Run', link: '/installation/first-run' },
      { text: 'Uninstallation', link: '/installation/uninstallation' },
    ],
  },
  {
    text: 'Windows',
    collapsed: true,
    items: [
      { text: 'SnitchD on Windows', link: '/windows/' },
      { text: 'Installation on Windows', link: '/windows/installation' },
      { text: 'Configuration and Alerts', link: '/windows/configuration' },
      { text: 'Commands and Dashboard', link: '/windows/commands' },
      { text: 'How It Works on Windows', link: '/windows/how-it-works' },
      { text: 'Troubleshooting on Windows', link: '/windows/troubleshooting' },
    ],
  },
  {
    text: 'User Guide',
    collapsed: true,
    items: [
      { text: 'Launching SnitchD', link: '/user-guide/launching' },
      { text: 'Dashboard Overview', link: '/user-guide/dashboard-overview' },
      { text: 'Live Monitoring', link: '/user-guide/live-monitoring' },
      { text: 'Memory Monitoring', link: '/user-guide/memory-monitoring' },
      { text: 'CPU Monitoring', link: '/user-guide/cpu-monitoring' },
      { text: 'Process Explorer', link: '/user-guide/process-explorer' },
      { text: 'Process Tree', link: '/user-guide/process-tree' },
      { text: 'Zombie Processes', link: '/user-guide/zombie-processes' },
      { text: 'Orphan Processes', link: '/user-guide/orphan-processes' },
      { text: 'History', link: '/user-guide/history' },
      { text: 'Daily Reports', link: '/user-guide/daily-reports' },
      { text: 'Settings', link: '/user-guide/settings' },
      { text: 'Process Control', link: '/user-guide/process-control' },
    ],
  },
  {
    text: 'Configuration',
    collapsed: true,
    items: [
      { text: 'Configuration Overview', link: '/configuration/overview' },
      { text: 'Configuration File', link: '/configuration/config-file' },
      { text: 'Monitoring Thresholds', link: '/configuration/thresholds' },
      { text: 'Notification Settings', link: '/configuration/notification-settings' },
      { text: 'Cooldown Settings', link: '/configuration/cooldown-settings' },
      { text: 'Logging Configuration', link: '/configuration/logging' },
      { text: 'Heartbeat Configuration', link: '/configuration/heartbeat' },
    ],
  },
  {
    text: 'Notifications',
    collapsed: true,
    items: [
      { text: 'Notification Overview', link: '/notifications/overview' },
      { text: 'Telegram Bot Setup', link: '/notifications/telegram-bot-setup' },
      { text: 'Telegram Chat Configuration', link: '/notifications/telegram-chat' },
      { text: 'Email Setup', link: '/notifications/email-setup' },
      { text: 'Alert Types', link: '/notifications/alert-types' },
      { text: 'Cooldowns', link: '/notifications/cooldowns' },
      { text: 'Heartbeat Notifications', link: '/notifications/heartbeat-notifications' },
    ],
  },
  {
    text: 'CLI Reference',
    collapsed: true,
    items: [
      { text: 'Command Overview', link: '/cli-reference/' },
      { text: 'Monitoring Commands', link: '/cli-reference/monitoring' },
      { text: 'dashboard', link: '/cli-reference/dashboard' },
      { text: 'Process Control Commands', link: '/cli-reference/process-control' },
      { text: 'Sampling Commands', link: '/cli-reference/sampling' },
      { text: 'Report and Alert Commands', link: '/cli-reference/reports' },
      { text: 'config', link: '/cli-reference/config' },
      { text: 'bot', link: '/cli-reference/bot' },
    ],
  },
  {
    text: 'Practical Examples',
    collapsed: true,
    items: [
      { text: 'Examples Overview', link: '/examples/' },
      { text: 'Start Monitoring a Machine', link: '/examples/start-monitoring' },
      { text: 'Check Memory Usage', link: '/examples/check-memory' },
      { text: 'Inspect CPU Behavior', link: '/examples/inspect-cpu' },
      { text: 'Find Zombie Processes', link: '/examples/find-zombies' },
      { text: 'Inspect a Process Tree', link: '/examples/inspect-process-tree' },
      { text: 'Configure Telegram Alerts', link: '/examples/telegram-alerts' },
      { text: 'Review Historical Data', link: '/examples/review-history' },
      { text: 'Daily Reports', link: '/examples/daily-reports' },
      { text: 'Pause and Resume a Process', link: '/examples/pause-resume-process' },
      { text: 'Troubleshoot a Failed Setup', link: '/examples/troubleshoot-setup' },
    ],
  },
  {
    text: 'Security',
    collapsed: true,
    items: [
      { text: 'Security Overview', link: '/security/overview' },
      { text: 'Configuration and Credentials', link: '/security/config-and-credentials' },
      { text: 'Telegram Access', link: '/security/telegram-access' },
      { text: 'Process Control Safeguards', link: '/security/process-safeguards' },
    ],
  },
  {
    text: 'Troubleshooting',
    collapsed: true,
    items: [
      { text: 'Troubleshooting Index', link: '/troubleshooting/' },
      { text: 'Installation Problems', link: '/troubleshooting/installation' },
      { text: 'Command Not Found and Permissions', link: '/troubleshooting/permissions' },
      { text: 'Missing Notifications', link: '/troubleshooting/notifications' },
      { text: 'Dashboard Problems', link: '/troubleshooting/dashboard' },
      { text: 'Scheduling Failures', link: '/troubleshooting/scheduling' },
    ],
  },
  {
    text: 'Development',
    collapsed: true,
    items: [
      { text: 'Project Structure', link: '/development/project-structure' },
      { text: 'Architecture', link: '/development/architecture' },
      { text: 'Development Setup', link: '/development/dev-setup' },
      { text: 'Testing', link: '/development/testing' },
      { text: 'Contributing', link: '/development/contributing' },
      { text: 'Reporting Bugs', link: '/development/reporting-bugs' },
      { text: 'Project Status', link: '/development/project-status' },
    ],
  },
]

export default defineConfig({
  title: 'SnitchD',
  titleTemplate: ':title | SnitchD',
  description: `${tagline} Monitors memory, CPU, disk and processes, alerts you on Telegram or email, and ships a terminal dashboard.`,
  lang: 'en-US',
  base,
  srcDir: 'docs',
  cleanUrls: true,
  appearance: true,
  lastUpdated: false,
  // Pages that mention "localhost" style example URLs must not break the build.
  ignoreDeadLinks: false,

  sitemap: { hostname: siteUrl },

  head: [
    ['link', { rel: 'icon', type: 'image/svg+xml', href: `${base}favicon.svg` }],
    ['link', { rel: 'icon', type: 'image/png', sizes: '192x192', href: `${base}icon-192.png` }],
    ['link', { rel: 'apple-touch-icon', href: `${base}apple-touch-icon.png` }],
    ['link', { rel: 'manifest', href: `${base}site.webmanifest` }],
    ['meta', { name: 'theme-color', content: '#08080C' }],
    ['meta', { name: 'color-scheme', content: 'dark light' }],
    ['meta', { property: 'og:type', content: 'website' }],
    ['meta', { property: 'og:site_name', content: 'SnitchD' }],
    ['meta', { property: 'og:image', content: `${siteUrl}og.png` }],
    ['meta', { property: 'og:image:width', content: '1200' }],
    ['meta', { property: 'og:image:height', content: '630' }],
    ['meta', { property: 'og:image:alt', content: 'SnitchD, the Linux and Windows watchdog that snitches on misbehaving processes.' }],
    ['meta', { name: 'twitter:card', content: 'summary_large_image' }],
  ],

  transformHead({ pageData, assets }) {
    const head: HeadConfig[] = []
    // Fetch the heading font early (Latin only). VitePress already does this for Inter, the text font.
    for (const href of assets.filter((a) => /space-grotesk-latin-wght-normal\.[\w-]+\.woff2$/.test(a))) {
      head.push(['link', { rel: 'preload', as: 'font', type: 'font/woff2', crossorigin: '', href }])
    }
    const rel = pageData.relativePath.replace(/(^|\/)index\.md$/, '$1').replace(/\.md$/, '')
    const url = `${siteUrl}${rel}`
    const title = pageData.frontmatter.title ?? pageData.title
    const description = pageData.frontmatter.description ?? pageData.description
    head.push(['link', { rel: 'canonical', href: url }])
    head.push(['meta', { property: 'og:url', content: url }])
    if (title) head.push(['meta', { property: 'og:title', content: `${title} | SnitchD` }])
    if (description) head.push(['meta', { property: 'og:description', content: description }])
    if (rel === '') {
      head.push([
        'script',
        { type: 'application/ld+json' },
        JSON.stringify({
          '@context': 'https://schema.org',
          '@type': 'SoftwareApplication',
          name: 'SnitchD',
          applicationCategory: 'DeveloperApplication',
          operatingSystem: 'Linux, Windows',
          softwareVersion: appVersion,
          description: tagline,
          license: 'https://opensource.org/licenses/MIT',
          codeRepository: repo,
          url: siteUrl,
          offers: { '@type': 'Offer', price: '0', priceCurrency: 'USD' },
        }),
      ])
    }
    return head
  },

  themeConfig: {
    appVersion,
    // The mark itself is drawn by Layout.vue (nav-bar-title-before), so it can move.
    siteTitle: 'SnitchD',

    nav: [
      { text: 'Home', link: '/', activeMatch: '^/$' },
      { text: 'Download', link: '/download', activeMatch: '^/(download|installation)/?' },
      {
        text: 'Docs',
        activeMatch: '^/(getting-started|windows|configuration|notifications|cli-reference|security|troubleshooting|development)/',
        items: [
          { text: 'Getting Started', link: '/getting-started/introduction' },
          { text: 'SnitchD on Windows', link: '/windows/' },
          { text: 'Configuration', link: '/configuration/overview' },
          { text: 'Notifications', link: '/notifications/overview' },
          { text: 'CLI Reference', link: '/cli-reference/' },
          { text: 'Security', link: '/security/overview' },
          { text: 'Troubleshooting', link: '/troubleshooting/' },
          { text: 'Development', link: '/development/project-structure' },
        ],
      },
      {
        text: 'Guide',
        activeMatch: '^/(user-guide|examples)/',
        items: [
          { text: 'Using the dashboard', link: '/user-guide/launching' },
          { text: 'Practical examples', link: '/examples/' },
        ],
      },
      { text: 'FAQ', link: '/faq' },
      {
        text: appVersion ? `v${appVersion}` : 'Project',
        items: [
          { text: 'Changelog', link: '/changelog' },
          { text: 'GitHub releases', link: `${repo}/releases` },
          { text: 'Roadmap and status', link: '/roadmap' },
          { text: 'Community', link: '/community' },
          { text: 'About', link: '/about' },
        ],
      },
    ],

    sidebar,
    outline: { level: [2, 3], label: 'On this page' },
    docFooter: { prev: 'Previous page', next: 'Next page' },

    socialLinks: [{ icon: 'github', link: repo, ariaLabel: 'SnitchD on GitHub' }],

    editLink: {
      pattern: `${repo}/edit/main/app-site/docs/:path`,
      text: 'Edit this page on GitHub',
    },

    search: {
      provider: 'local',
      options: {
        detailedView: true,
        miniSearch: {
          searchOptions: { fuzzy: 0.15, prefix: true, boost: { title: 4, text: 2, titles: 1 } },
        },
      },
    },

    footer: {
      message: 'Released under the MIT License. SnitchD runs as your own user and never needs sudo or administrator rights.',
      copyright: 'Monitor. Detect. Stay in control.',
    },
  },
})
