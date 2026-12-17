<script setup lang="ts">
import { ref } from 'vue'
import { useData, withBase } from 'vitepress'
import HeroSection from './HeroSection.vue'
import DashboardShowcase from './DashboardShowcase.vue'
import TerminalDemo from './TerminalDemo.vue'
import FaqList from './FaqList.vue'
import LogoMark from './LogoMark.vue'
import CopyCommand from './CopyCommand.vue'

const { theme } = useData()
const version = (theme.value.appVersion as string | undefined) || '2.2.0'
const repo = 'https://github.com/rakibulx33/Snitchd'

// What SnitchD reads from and talks to, on Linux and on Windows. All of it is in the repository.
const sources = [
  { n: '/proc', icon: 'M4 5h16v14H4zM8 9h8M8 13h5' },
  { n: 'cron', icon: 'M12 7v5l3 2M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0Z' },
  { n: 'systemd timer', icon: 'M6 3h12M6 21h12M7 3c0 5 10 5 10 9s-10 4-10 9' },
  { n: 'Windows CIM/WMI', icon: 'M4 5l7-1v7H4zM13 3.7 20 3v8h-7zM4 13h7v7l-7-1zM13 13h7v8l-7-1z' },
  { n: 'Task Scheduler', icon: 'M4 6h16v14H4zM4 10h16M8 3v4M16 3v4M8 14h3' },
  { n: 'Telegram', icon: 'm21 4-18 7 6 2 2 6 3-4 5 4Z' },
  { n: 'Email (msmtp)', icon: 'M3 6h18v12H3zM3 7l9 6 9-6' },
  { n: 'CSV history', icon: 'M5 3h10l4 4v14H5zM9 12h6M9 16h6' },
  { n: 'Heartbeat URL', icon: 'M3 12h4l2-5 4 10 2-5h6' },
]

// The real sampling cycle (bin/snitchd cmd_sample and lib/rules.sh), in four steps.
const how = [
  { t: 'It samples', d: 'Cron on Linux, or Task Scheduler on Windows, runs a short sample every 5 minutes. Nothing stays in memory between samples.' },
  { t: 'It compares', d: 'Each reading meets your limits. CPU, zombie (Linux) and leftover rules wait for two samples in a row, so a spike is not an alert.' },
  { t: 'It snitches', d: 'A Telegram or email message names the process, its PID and what it uses.' },
  { t: 'You decide', d: 'Pause, Kill or Keep, from the message or the dashboard. Kill asks first. Nothing happens on its own.' },
]

// Three situations, with the real message formats from lib/disk.sh and lib/rules.sh. Values are invented.
const moods = [
  {
    id: 'calm',
    state: 'calm',
    t: 'All quiet',
    d: 'Samples run, nothing crossed a limit. SnitchD stays silent.',
    cmd: 'snitchd health',
    out: ['ok: last sample 42 seconds ago'],
  },
  {
    id: 'alert',
    state: 'alert',
    t: 'Something is off',
    d: 'A limit was crossed. You get one message, then a cool-down so it does not repeat.',
    cmd: 'telegram',
    out: ['HIGH CPU', 'CPU has been above 90% for two samples in a row (now 96%).', 'Busiest process: ffmpeg (pid 3311) at 88%.'],
  },
  {
    id: 'sleep',
    state: 'sleep',
    t: 'Samples stopped',
    d: 'No sample for three intervals. The health check, the dashboard and Telegram all warn you.',
    cmd: 'snitchd health',
    out: ['stale: last sample 18 minutes ago'],
  },
] as const
const mood = ref(0)

// Every item is implemented in the repository and links to its guide.
const groups = [
  {
    g: 'Watch',
    items: [
      { t: 'Memory, swap and CPU', l: '/user-guide/memory-monitoring' },
      { t: 'Disk almost full', l: '/notifications/alert-types' },
      { t: 'Programs left behind by a closed terminal', l: '/notifications/alert-types' },
      { t: 'Zombies (Linux) and orphans', l: '/user-guide/zombie-processes' },
      { t: 'Its own health, when samples stop', l: '/cli-reference/sampling' },
    ],
  },
  {
    g: 'Tell',
    items: [
      { t: 'Telegram, with Pause, Kill and Keep buttons', l: '/notifications/telegram-bot-setup' },
      { t: 'Email through msmtp', l: '/notifications/email-setup' },
      { t: 'A daily report at the hour you pick', l: '/user-guide/daily-reports' },
      { t: 'A heartbeat ping to an outside service', l: '/configuration/heartbeat' },
    ],
  },
  {
    g: 'Look around',
    items: [
      { t: 'Terminal dashboard, keyboard (and mouse on Linux)', l: '/user-guide/dashboard-overview' },
      { t: 'Processes grouped by state', l: '/user-guide/process-explorer' },
      { t: 'Process tree and details', l: '/user-guide/process-tree' },
      { t: 'Plain CSV history you can open anywhere', l: '/user-guide/history' },
      { t: 'All 17 settings, editable in place', l: '/user-guide/settings' },
      { t: 'The same on Windows, in native PowerShell', l: '/windows/' },
    ],
  },
]

const security = [
  { t: 'Never needs sudo or admin', d: 'It installs in your home folder or user profile, runs as you, and only acts on processes you own.' },
  { t: 'Nothing automatic', d: 'SnitchD never pauses or kills a process on its own.' },
  { t: 'Kill asks first', d: 'Telegram /kill needs a one-time code. Alert buttons work once and expire after an hour.' },
  { t: 'No PID mix-ups', d: "A process's start time is checked again before any action, so a reused PID is never hit." },
  { t: 'Private config', d: 'On Linux it refuses to start if others can read the config (mode 600). On Windows the file is limited to your account.' },
  { t: 'Tokens stay out of sight', d: 'The Telegram token never appears on a command line: curl reads it from standard input, PowerShell sends it itself.' },
]

const tree = [
  { n: 'bin/snitchd', d: 'The program and every command' },
  { n: 'lib/', d: 'Readers for /proc, rules, alerts, dashboard' },
  { n: 'windows/', d: 'The native PowerShell port for Windows' },
  { n: 'tests/', d: 'Run offline with stubbed cron and systemctl' },
  { n: 'app-site/', d: 'This website' },
]

const platforms = [
  { id: 'linux', label: 'Linux' },
  { id: 'windows', label: 'Windows' },
] as const
const platform = ref(0)

const installs = [
  {
    t: 'Install',
    d: 'Clone, read install.sh if you like, then run it. It adds one cron line.',
    lines: ['git clone https://github.com/rakibulx33/Snitchd.git', 'cd Snitchd', './install.sh', 'snitchd dashboard'],
  },
  {
    t: 'A specific version',
    d: 'Every release has a tag. Check one out to stay on it.',
    lines: [`git clone --branch v${version} https://github.com/rakibulx33/Snitchd.git`, 'cd Snitchd', './install.sh'],
  },
  {
    t: 'Update or remove',
    d: 'Pull and run the installer again. Uninstall keeps your settings unless you add --purge.',
    lines: ['cd Snitchd && git pull && ./install.sh', './uninstall.sh'],
  },
]

const psRun = 'powershell -ExecutionPolicy Bypass -File'
const winInstalls = [
  {
    t: 'Install',
    d: 'In PowerShell. No admin rights. It adds one Task Scheduler task and the snitchd command.',
    lines: ['git clone https://github.com/rakibulx33/Snitchd.git', 'cd Snitchd\\windows', `${psRun} .\\install.ps1`, 'snitchd dashboard'],
  },
  {
    t: 'Telegram alerts',
    d: 'Get a token from @BotFather and message your bot once. Then, in the windows folder, run the helper and send a test.',
    lines: [`${psRun} .\\scripts\\telegram-setup.ps1`, 'snitchd test-alert'],
  },
  {
    t: 'Update or remove',
    d: 'Pull and run the installer again. Uninstall keeps your settings unless you add -Purge.',
    lines: ['git pull', `${psRun} .\\install.ps1`, `${psRun} .\\uninstall.ps1`],
  },
]

const foot = [
  {
    h: 'Product',
    links: [
      { t: 'How it works', l: '#how' },
      { t: 'Try the dashboard', l: '#demo' },
      { t: 'Install', l: '#install' },
      { t: 'FAQ', l: '/faq' },
    ],
  },
  {
    h: 'Guides',
    links: [
      { t: 'Installation', l: '/installation/overview' },
      { t: 'The dashboard', l: '/user-guide/dashboard-overview' },
      { t: 'Telegram alerts', l: '/notifications/telegram-bot-setup' },
      { t: 'Examples', l: '/examples/' },
    ],
  },
  {
    h: 'Project',
    links: [
      { t: 'Changelog', l: '/changelog' },
      { t: 'Roadmap', l: '/roadmap' },
      { t: 'Security', l: '/security/overview' },
      { t: 'About', l: '/about' },
    ],
  },
  {
    h: 'Community',
    links: [
      { t: 'Contributing', l: '/development/contributing' },
      { t: 'Report a bug', l: '/development/reporting-bugs' },
      { t: 'Community', l: '/community' },
      { t: 'GitHub', l: repo, ext: true },
    ],
  },
]

const href = (l: string) => (l.startsWith('#') || l.startsWith('http') ? l : withBase(l))
</script>

<template>
  <div class="landing">
    <HeroSection />

    <div class="frame">
      <!-- What it reads and talks to -->
      <section class="band sources" aria-labelledby="src-title">
        <p id="src-title" class="band-title">Reads the system directly. Talks to the tools you already have.</p>
        <ul>
          <li v-for="s in sources" :key="s.n">
            <svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path :d="s.icon" /></svg>
            {{ s.n }}
          </li>
        </ul>
      </section>

      <!-- How it works -->
      <section id="how" class="band how" aria-labelledby="how-title">
        <header class="head center">
          <h2 id="how-title">From a busy process<br />to your phone, in four steps</h2>
          <p>SnitchD looks, checks what it saw against your limits, and tells you. You stay the one who acts.</p>
        </header>
        <ol class="steps">
          <li v-for="(s, i) in how" :key="s.t" :class="`k${i}`">
            <span class="num">{{ i + 1 }}</span>
            <h3>{{ s.t }}</h3>
            <p>{{ s.d }}</p>
            <div class="art" aria-hidden="true">
              <template v-if="i === 0">
                <div class="ticks"><i v-for="n in 12" :key="n" :class="{ on: n === 9 }" /></div>
                <span class="art-note">every 5 min</span>
              </template>
              <template v-else-if="i === 1">
                <div class="meter"><b style="width: 64%" /><em style="left: 80%" /></div>
                <div class="meter"><b class="over" style="width: 92%" /><em style="left: 80%" /></div>
                <span class="art-note">twice above the limit</span>
              </template>
              <template v-else-if="i === 2">
                <div class="bubble"><strong>LEFTOVER PROCESS</strong><span>node (pid 4127) still uses 38% CPU</span></div>
              </template>
              <template v-else>
                <div class="choices"><span class="pick">Pause</span><span>Kill</span><span>Keep</span></div>
              </template>
            </div>
          </li>
        </ol>
      </section>

      <!-- The mark's moods: three real situations -->
      <section class="band moods" aria-labelledby="mood-title">
        <header class="head center">
          <h2 id="mood-title">Quiet when all is well</h2>
          <p>Most of the time you will not hear from SnitchD. These are the three situations it can be in.</p>
        </header>
        <div class="mood-grid">
          <div class="stage" :class="moods[mood].id" aria-live="polite">
            <div class="mark"><LogoMark :state="moods[mood].state" /></div>
            <div class="out">
              <p class="cmd"><template v-if="moods[mood].cmd === 'telegram'">Telegram message</template><template v-else>$ {{ moods[mood].cmd }}</template></p>
              <p v-for="(o, i) in moods[mood].out" :key="i">{{ o }}</p>
            </div>
            <p class="note">Example output with invented values.</p>
          </div>
          <div class="mood-list" role="radiogroup" aria-label="Situation">
            <button
              v-for="(m, i) in moods"
              :key="m.id"
              type="button"
              role="radio"
              :aria-checked="mood === i"
              :class="{ on: mood === i }"
              @click="mood = i"
            >
              <span class="dot" :class="m.id" />
              <span><strong>{{ m.t }}</strong><small>{{ m.d }}</small></span>
            </button>
          </div>
        </div>
      </section>

      <!-- Short video -->
      <section id="video" class="band video" aria-labelledby="video-title">
        <header class="head center">
          <h2 id="video-title">See it catch a leak, in 30 seconds</h2>
          <p>A process eats memory, the dashboard turns red and the alert reaches the phone. You decide what happens next.</p>
        </header>
        <div class="video-box">
          <video
            controls
            playsinline
            preload="none"
            :poster="withBase('/media/snitchd-promo-poster.jpg')"
            aria-label="SnitchD in 30 seconds: a memory leak, the dashboard alert and the phone notification"
          >
            <source :src="withBase('/media/snitchd-promo.mp4')" type="video/mp4" />
          </video>
        </div>
        <p class="note center">The dashboard and alert text come from a real test run with stand-in processes. The phone is a drawing.</p>
      </section>

      <!-- Interactive demo -->
      <section id="demo" class="band demo" aria-labelledby="demo-title">
        <header class="head center">
          <h2 id="demo-title">Take the dashboard for a walk</h2>
          <p>
            A safe copy with invented data. Pause a process, end a zombie's parent, change a limit. Press
            <kbd>1</kbd> to <kbd>4</kbd>, the arrow keys, <kbd>z</kbd> and <kbd>k</kbd> like the real thing.
          </p>
        </header>
        <div class="demo-box"><TerminalDemo /></div>
        <p class="more center"><a :href="withBase('/user-guide/dashboard-overview')">See every screen and shortcut</a></p>
      </section>

      <!-- What it does -->
      <section class="band does" aria-labelledby="does-title">
        <header class="head">
          <h2 id="does-title">Everything a small watchdog should do</h2>
          <p>One Bash program and a cron line. Each item opens its guide.</p>
        </header>
        <div class="groups">
          <div v-for="g in groups" :key="g.g" class="group">
            <h3>{{ g.g }}</h3>
            <ul>
              <li v-for="it in g.items" :key="it.t"><a :href="withBase(it.l)">{{ it.t }}</a></li>
            </ul>
          </div>
        </div>
      </section>

      <!-- Real screenshots -->
      <section class="band screens">
        <DashboardShowcase />
      </section>

      <!-- Safety -->
      <section class="band safe" aria-labelledby="safe-title">
        <header class="head">
          <h2 id="safe-title">Careful with your machine, and with your secrets</h2>
          <p><a :href="withBase('/security/overview')">Read the security guide</a></p>
        </header>
        <ul class="safe-list">
          <li v-for="s in security" :key="s.t">
            <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 3 4.5 6v5.5c0 4.6 3.2 8.4 7.5 9.5 4.3-1.1 7.5-4.9 7.5-9.5V6Z" /><path d="m8.8 12 2.2 2.2 4.2-4.4" /></svg>
            <div><h3>{{ s.t }}</h3><p>{{ s.d }}</p></div>
          </li>
        </ul>
      </section>

      <!-- Open source -->
      <section class="band open" aria-labelledby="open-title">
        <div class="open-grid">
          <div>
            <h2 id="open-title">Built in the open</h2>
            <p class="lede">
              SnitchD is MIT licensed. Every check, every message and every safeguard on this page is plain Bash, or
              plain PowerShell on Windows, that you can read in a few minutes.
            </p>
            <div class="row">
              <a class="gh-btn dark" :href="repo" target="_blank" rel="noopener">
                <svg viewBox="0 0 24 24" width="18" height="18" fill="currentColor" aria-hidden="true"><path d="M12 2a10 10 0 0 0-3.16 19.49c.5.09.68-.22.68-.48v-1.7c-2.78.6-3.37-1.34-3.37-1.34-.45-1.16-1.11-1.47-1.11-1.47-.91-.62.07-.6.07-.6 1 .07 1.53 1.03 1.53 1.03.9 1.52 2.34 1.08 2.91.83.09-.65.35-1.09.63-1.34-2.22-.25-4.55-1.11-4.55-4.94 0-1.09.39-1.98 1.03-2.68-.1-.25-.45-1.27.1-2.65 0 0 .84-.27 2.75 1.02a9.6 9.6 0 0 1 5 0c1.91-1.29 2.75-1.02 2.75-1.02.55 1.38.2 2.4.1 2.65.64.7 1.03 1.59 1.03 2.68 0 3.84-2.34 4.68-4.57 4.93.36.31.68.92.68 1.85v2.74c0 .27.18.58.69.48A10 10 0 0 0 12 2Z" /></svg>
                View on GitHub
              </a>
              <a class="gh-btn" :href="withBase('/development/contributing')">Contribute</a>
            </div>
          </div>
          <a class="repo" :href="repo" target="_blank" rel="noopener" aria-label="SnitchD repository on GitHub">
            <p class="repo-head"><span>rakibulx33 / <strong>Snitchd</strong></span><em>Public</em></p>
            <p class="repo-desc">A process and resource watchdog for Linux (Bash) and Windows (PowerShell), with Telegram and email alerts and a terminal dashboard.</p>
            <ul class="repo-tree">
              <li v-for="f in tree" :key="f.n"><code>{{ f.n }}</code><span>{{ f.d }}</span></li>
            </ul>
            <p class="repo-foot"><span class="lang"><i />Shell</span><span>MIT license</span><span>v{{ version }}</span></p>
          </a>
        </div>
      </section>

      <!-- FAQ -->
      <section class="band faq" aria-labelledby="faq-title">
        <div class="faq-grid">
          <header>
            <h2 id="faq-title">Questions, answered</h2>
            <p>Something else? <a :href="withBase('/faq')">See all questions</a> or <a :href="withBase('/community')">ask the community</a>.</p>
          </header>
          <FaqList :limit="6" />
        </div>
      </section>

      <!-- Install -->
      <section id="install" class="band install" aria-labelledby="install-title">
        <header class="head center">
          <div class="install-mark" aria-hidden="true"><LogoMark state="alert" /></div>
          <h2 id="install-title">Put a watchdog on your machine</h2>
          <p v-if="platform === 0">
            You need Linux with Bash 5 or newer. Ubuntu and Debian are tested.
            <a :href="withBase('/installation/prerequisites')">See what to install first</a>
          </p>
          <p v-else>
            You need Windows 10 or 11 and the PowerShell that comes with it. Nothing else to install.
            <a :href="withBase('/windows/installation')">Read the Windows guide</a>
          </p>
        </header>
        <div class="plat" role="radiogroup" aria-label="Your system">
          <button
            v-for="(p, i) in platforms"
            :key="p.id"
            type="button"
            role="radio"
            :aria-checked="platform === i"
            :class="{ on: platform === i }"
            @click="platform = i"
          >{{ p.label }}</button>
        </div>
        <div class="ways">
          <article v-for="w in platform === 0 ? installs : winInstalls" :key="`${platform}-${w.t}`" class="way">
            <h3>{{ w.t }}</h3>
            <p>{{ w.d }}</p>
            <CopyCommand :lines="w.lines" :prompt="platform === 0 ? '$' : 'PS>'" :label="`${platforms[platform].label} ${w.t} commands`" />
          </article>
        </div>
        <p class="no-pipe">
          There is no <code>curl | bash</code> installer on purpose. Clone it, read it, then run it.
          <a :href="withBase('/download')">Full download page</a>
        </p>
      </section>
    </div>

    <!-- Footer -->
    <footer class="foot" aria-label="Site">
      <div class="foot-in">
        <div class="foot-top">
          <div class="foot-brand">
            <p class="foot-line">It watches. You decide.<br />Free and open source.</p>
            <p class="foot-logo"><LogoMark class="foot-mark" /> SnitchD</p>
          </div>
          <nav class="foot-cols" aria-label="Footer">
            <div v-for="c in foot" :key="c.h">
              <h3>{{ c.h }}</h3>
              <ul>
                <li v-for="l in c.links" :key="l.t">
                  <a :href="href(l.l)" v-bind="'ext' in l ? { target: '_blank', rel: 'noopener' } : {}">{{ l.t }}</a>
                </li>
              </ul>
            </div>
          </nav>
        </div>
        <div class="foot-bottom">
          <span>For Linux and Windows. Runs as your own user and never needs sudo or admin rights.</span>
          <span>Released under the MIT License.</span>
        </div>
      </div>
    </footer>
  </div>
</template>

<style scoped>
.landing { color: var(--vp-c-text-1); }

/* ---- the frame: one column with rails, sections divided by hairlines with a mark at each corner ---- */
.frame {
  position: relative;
  max-width: 1104px;
  margin: 0 auto;
  border-left: 1px solid var(--snitchd-line);
  border-right: 1px solid var(--snitchd-line);
}
.band {
  position: relative;
  padding: 88px 56px;
  border-top: 1px solid var(--snitchd-line);
}
.band:first-child { border-top: 0; }
.band::before,
.band::after {
  content: '';
  position: absolute;
  top: -3.5px;
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: var(--snitchd-ink-3);
}
.band::before { left: -3.5px; }
.band::after { right: -3.5px; }
.band:first-child::before,
.band:first-child::after { display: none; }

h2 {
  margin: 0;
  border: 0 !important;
  padding: 0 !important;
  font-size: clamp(32px, 4.2vw, 50px);
  font-weight: 600;
  line-height: 1.04;
  letter-spacing: -0.04em;
}
h3 { margin: 0; letter-spacing: -0.01em; }
.head p {
  max-width: 34em;
  margin: 16px 0 0;
  font-size: 17px;
  line-height: 1.6;
  color: var(--vp-c-text-2);
}
.head.center { text-align: center; }
.head.center p { margin-left: auto; margin-right: auto; }
.head a, .faq-grid header a, .more a, .no-pipe a { color: var(--vp-c-brand-1); font-weight: 600; text-decoration: none; }
.head a:hover, .faq-grid header a:hover, .more a:hover, .no-pipe a:hover { text-decoration: underline; text-underline-offset: 4px; }
code, kbd {
  font-family: var(--vp-font-family-mono);
  font-size: 0.86em;
  padding: 1px 6px;
  border-radius: 6px;
  background: var(--vp-code-bg);
  color: var(--vp-code-color);
}
kbd { border: 1px solid var(--snitchd-line); background: var(--vp-c-bg-elv); color: var(--vp-c-text-1); }

/* ---- sources ---- */
.sources { padding-top: 40px; padding-bottom: 44px; text-align: center; }
.band-title { margin: 0 0 22px; font-size: 15px; color: var(--vp-c-text-2); }
.sources ul { display: flex; flex-wrap: wrap; justify-content: center; gap: 10px 34px; margin: 0; padding: 0; list-style: none; }
.sources li { display: inline-flex; align-items: center; gap: 9px; font-family: var(--snitchd-font-display); font-size: 17px; font-weight: 550; color: var(--snitchd-ink-2); }
.sources svg { color: var(--vp-c-brand-1); }

/* ---- how it works ---- */
.steps {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 14px;
  margin: 52px 0 0;
  padding: 0;
  list-style: none;
  counter-reset: none;
}
.steps li {
  position: relative;
  display: flex;
  flex-direction: column;
  min-height: 360px;
  margin: 0;
  padding: 24px 22px 0;
  overflow: hidden;
  border: 1px solid var(--snitchd-line);
  border-radius: 22px;
  background: var(--snitchd-surface);
}
.num {
  display: grid; place-items: center; width: 28px; height: 28px; margin-bottom: 18px;
  border-radius: 50%; background: var(--snitchd-wash); color: var(--vp-c-brand-1);
  font-family: var(--snitchd-font-display); font-size: 14px; font-weight: 650;
}
.steps h3 { font-family: var(--snitchd-font-display); font-size: 22px; font-weight: 600; letter-spacing: -0.03em; }
.steps p { margin: 10px 0 0; font-size: 14.5px; line-height: 1.55; color: var(--vp-c-text-2); }
.art {
  position: relative;
  display: flex;
  flex-direction: column;
  justify-content: center;
  gap: 10px;
  min-height: 132px;
  margin: auto -22px 0;
  padding: 22px;
  background: linear-gradient(180deg, transparent, var(--snitchd-wash));
}
.art-note { font-family: var(--vp-font-family-mono); font-size: 12px; color: var(--vp-c-text-3); }
.ticks { display: flex; gap: 5px; align-items: flex-end; height: 44px; }
.ticks i { flex: 1; height: 40%; border-radius: 3px; background: var(--snitchd-line-strong); }
.ticks i:nth-child(3n) { height: 60%; }
.ticks i.on { height: 100%; background: var(--vp-c-brand-1); }
.meter { position: relative; height: 10px; border-radius: 99px; background: var(--snitchd-line); }
.meter b { position: absolute; inset: 0 auto 0 0; border-radius: inherit; background: var(--snitchd-calm); }
.meter b.over { background: var(--snitchd-alarm); }
.meter em { position: absolute; top: -5px; bottom: -5px; width: 2px; background: var(--vp-c-text-1); }
.bubble {
  display: flex; flex-direction: column; gap: 3px; padding: 12px 14px;
  border-radius: 14px 14px 4px 14px; background: var(--vp-c-bg-elv); border: 1px solid var(--snitchd-line);
  box-shadow: 0 10px 24px -14px rgba(40, 20, 90, 0.4); font-size: 12.5px; line-height: 1.35; color: var(--vp-c-text-2);
}
.bubble strong { font-size: 12px; color: var(--vp-c-text-1); }
.choices { display: grid; grid-template-columns: repeat(3, 1fr); gap: 6px; }
.choices span {
  padding: 9px 0; border-radius: 9px; background: var(--vp-c-bg-elv); border: 1px solid var(--snitchd-line);
  font-size: 13px; font-weight: 600; text-align: center; color: var(--vp-c-text-2);
}
.choices .pick { background: #17803f; border-color: #17803f; color: #fff; }

/* ---- moods ---- */
.mood-grid { display: grid; grid-template-columns: minmax(0, 1.1fr) minmax(0, 1fr); gap: 28px; align-items: center; margin-top: 52px; }
.stage {
  --glow: rgba(139, 53, 255, 0.28);
  position: relative;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 26px;
  padding: 48px 28px 22px;
  border-radius: 26px;
  overflow: hidden;
  background:
    radial-gradient(60% 55% at 50% 32%, var(--glow), transparent 70%),
    linear-gradient(180deg, #17113a, #2b1f66);
  color: #f4f1ff;
  transition: background 0.4s;
}
.stage.alert { --glow: rgba(255, 184, 77, 0.32); }
.stage.sleep { --glow: rgba(140, 140, 170, 0.18); }
.stage .mark { width: 128px; color: #c8a8ff; transition: color 0.3s; }
.stage.alert .mark { color: #ffc46b; }
.stage.sleep .mark { color: #8d86a8; }
.out {
  width: 100%; max-width: 420px; min-height: 96px; padding: 14px 16px; border-radius: 12px;
  background: rgba(8, 5, 22, 0.6); border: 1px solid rgba(255, 255, 255, 0.1);
  font-family: var(--vp-font-family-mono); font-size: 13px; line-height: 1.55;
}
.out p { margin: 0; color: #e6e0f5; }
.out .cmd { margin-bottom: 4px; color: #8f86b0; }
.stage .note { margin: 0; font-size: 12px; color: #8f86b0; }
.mood-list { display: flex; flex-direction: column; gap: 8px; }
.mood-list button {
  display: flex; align-items: flex-start; gap: 14px; width: 100%; padding: 16px 18px; text-align: left;
  border: 1px solid transparent; border-radius: 16px; background: transparent; color: inherit; font: inherit; cursor: pointer;
  transition: background-color 0.15s, border-color 0.15s;
}
.mood-list button:hover { background: var(--snitchd-wash); }
.mood-list button.on { border-color: var(--snitchd-line); background: var(--snitchd-surface); box-shadow: 0 12px 30px -22px rgba(40, 20, 90, 0.5); }
.mood-list strong { display: block; font-family: var(--snitchd-font-display); font-size: 18px; font-weight: 600; letter-spacing: -0.02em; }
.mood-list small { display: block; margin-top: 3px; font-size: 14px; line-height: 1.5; color: var(--vp-c-text-2); }
.dot { flex: none; width: 10px; height: 10px; margin-top: 8px; border-radius: 50%; }
.dot.calm { background: var(--snitchd-calm); }
.dot.alert { background: var(--snitchd-alarm); }
.dot.sleep { background: var(--vp-c-text-3); }

/* ---- demo ---- */
.demo-box { margin-top: 44px; }
.video-box { max-width: 960px; margin: 44px auto 0; border: 1px solid var(--snitchd-line); border-radius: 14px; overflow: hidden; background: #0b0a11; }
.video-box video { display: block; width: 100%; height: auto; aspect-ratio: 16 / 9; }
.video .note.center { text-align: center; margin: 14px 0 0; font-size: 13px; color: var(--vp-c-text-3); }
.more { display: flex; flex-wrap: wrap; gap: 0 24px; margin: 18px 0 0; }
.more.center { justify-content: center; }
.more a { display: inline-flex; align-items: center; min-height: 44px; }

/* ---- what it does ---- */
.groups { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 0; margin-top: 44px; border-top: 1px solid var(--snitchd-line); }
.group { padding: 24px 24px 8px 0; }
.group + .group { padding-left: 24px; border-left: 1px solid var(--snitchd-line); }
.group h3 { font-family: var(--snitchd-font-display); font-size: 15px; font-weight: 600; color: var(--vp-c-brand-1); letter-spacing: 0; }
.group ul { margin: 14px 0 0; padding: 0; list-style: none; }
.group li { margin: 0; }
.group a {
  display: flex; align-items: center; min-height: 44px; padding: 6px 0; border-bottom: 1px dashed var(--snitchd-line);
  color: var(--vp-c-text-1); font-size: 15.5px; line-height: 1.4; text-decoration: none; transition: color 0.15s;
}
.group a:hover { color: var(--vp-c-brand-1); }
.group li:last-child a { border-bottom: 0; }

/* ---- screens: the showcase brings its own heading ---- */
.screens { padding-left: 32px; padding-right: 32px; }
.screens :deep(.show) { padding: 0; background: none; border: 0; }
.screens :deep(.wrap) { max-width: none; }
.screens :deep(h2) { text-align: center; }
.screens :deep(.sub) { max-width: 34em; margin-left: auto; margin-right: auto; text-align: center; font-size: 17px; }
.screens :deep(.tabs) { justify-content: center; }

/* ---- safety ---- */
.safe-list {
  display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 34px 40px;
  margin: 44px 0 0; padding: 0; list-style: none;
}
.safe-list li { display: flex; gap: 14px; margin: 0; }
.safe-list svg { flex: none; margin-top: 2px; color: var(--vp-c-brand-1); }
.safe-list h3 { font-size: 16px; font-weight: 650; }
.safe-list p { margin: 6px 0 0; font-size: 14.5px; line-height: 1.6; color: var(--vp-c-text-2); }

/* ---- open source ---- */
.open-grid { display: grid; grid-template-columns: minmax(0, 1fr) minmax(0, 1.05fr); gap: 48px; align-items: center; }
.lede { max-width: 30em; margin: 18px 0 0; font-size: 17px; line-height: 1.6; color: var(--vp-c-text-2); }
.row { display: flex; flex-wrap: wrap; gap: 12px; margin-top: 28px; }
.gh-btn {
  display: inline-flex; align-items: center; gap: 9px; min-height: 46px; padding: 0 20px;
  border: 1px solid var(--snitchd-line-strong); border-radius: 999px; color: var(--vp-c-text-1);
  font-weight: 600; font-size: 15px; text-decoration: none; transition: border-color 0.15s, background-color 0.15s;
}
.gh-btn:hover { border-color: var(--vp-c-text-1); }
.gh-btn.dark { border-color: transparent; background: var(--snitchd-ink); color: var(--snitchd-on-ink); }
.gh-btn.dark:hover { background: var(--vp-c-brand-1); color: #fff; }
.repo {
  display: block; padding: 22px 22px 18px; border: 1px solid var(--snitchd-line); border-radius: 18px;
  background: var(--snitchd-surface); color: inherit; text-decoration: none;
  box-shadow: 0 24px 50px -36px rgba(40, 20, 90, 0.55); transition: border-color 0.15s;
}
.repo:hover { border-color: var(--vp-c-brand-1); }
.repo-head { display: flex; justify-content: space-between; align-items: center; gap: 12px; margin: 0; font-size: 16px; color: var(--vp-c-brand-1); }
.repo-head em { padding: 1px 9px; border: 1px solid var(--snitchd-line-strong); border-radius: 99px; font-style: normal; font-size: 12px; color: var(--vp-c-text-2); }
.repo-desc { margin: 10px 0 16px; font-size: 14px; line-height: 1.55; color: var(--vp-c-text-2); }
.repo-tree { margin: 0; padding: 0; list-style: none; border: 1px solid var(--snitchd-line); border-radius: 12px; overflow: hidden; }
.repo-tree li { display: flex; gap: 14px; align-items: baseline; margin: 0; padding: 10px 14px; font-size: 13.5px; }
.repo-tree li + li { border-top: 1px solid var(--snitchd-line); }
.repo-tree code { flex: none; width: 104px; padding: 0; background: none; color: var(--vp-c-text-1); }
.repo-tree span { color: var(--vp-c-text-2); }
.repo-foot { display: flex; flex-wrap: wrap; gap: 6px 20px; margin: 14px 0 0; font-size: 13px; color: var(--vp-c-text-2); }
.lang { display: inline-flex; align-items: center; gap: 6px; }
.lang i { width: 10px; height: 10px; border-radius: 50%; background: #89e051; }

/* ---- faq ---- */
.faq-grid { display: grid; grid-template-columns: minmax(0, 0.8fr) minmax(0, 1.2fr); gap: 48px; align-items: start; }
.faq-grid header p { margin: 16px 0 0; font-size: 16px; line-height: 1.6; color: var(--vp-c-text-2); }
@media (min-width: 900px) { .faq-grid header { position: sticky; top: 96px; } }

/* ---- install ---- */
.install { background: linear-gradient(180deg, var(--snitchd-wash), transparent 70%); }
.install-mark { width: 56px; margin: 0 auto 22px; color: var(--vp-c-brand-1); }
.plat { display: flex; justify-content: center; gap: 4px; width: max-content; margin: 32px auto 0; padding: 4px; border: 1px solid var(--snitchd-line); border-radius: 12px; background: var(--snitchd-surface); }
.plat button { min-height: 44px; padding: 0 22px; border: 0; border-radius: 8px; background: transparent; color: var(--vp-c-text-2); font: inherit; font-weight: 600; cursor: pointer; transition: background 0.15s, color 0.15s; }
.plat button:hover { color: var(--vp-c-text-1); }
.plat button.on { background: var(--snitchd-primary); color: #fff; }
.plat button:focus-visible { outline: 2px solid var(--vp-c-brand-1); outline-offset: 2px; }
.ways { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 16px; margin-top: 28px; }
.way { display: flex; flex-direction: column; min-width: 0; padding: 22px; border: 1px solid var(--snitchd-line); border-radius: 20px; background: var(--snitchd-surface); }
.way h3 { font-family: var(--snitchd-font-display); font-size: 20px; font-weight: 600; letter-spacing: -0.02em; }
.way p { margin: 8px 0 18px; font-size: 14.5px; line-height: 1.55; color: var(--vp-c-text-2); }
.way :deep(.cmd) { margin-top: auto; }
.way :deep(.cmd-body) { padding-right: 18px; padding-top: 52px; font-size: 13px; }
.no-pipe { margin: 28px 0 0; text-align: center; font-size: 14.5px; color: var(--vp-c-text-2); }
.no-pipe a { margin-left: 8px; }

/* ---- footer: always dark ---- */
.foot { padding: 40px 12px 16px; }
.foot-in {
  max-width: 1240px; margin: 0 auto; padding: 64px 56px 28px; border-radius: 28px;
  background: #120d29; color: #ddd6f3;
}
.foot-top { display: grid; grid-template-columns: minmax(0, 1fr) minmax(0, 1.2fr); gap: 48px; }
.foot-line { margin: 0; font-family: var(--snitchd-font-display); font-size: clamp(28px, 3.4vw, 40px); font-weight: 600; line-height: 1.1; letter-spacing: -0.035em; color: #fff; }
.foot-logo { display: flex; align-items: center; gap: 10px; margin: 32px 0 0; font-family: var(--snitchd-font-display); font-size: 22px; font-weight: 700; letter-spacing: -0.035em; color: #fff; }
.foot-mark { width: 30px; color: #b98bff; }
.foot-cols { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 24px; }
.foot-cols h3 { font-size: 14.5px; font-weight: 600; color: #fff; }
.foot-cols ul { margin: 12px 0 0; padding: 0; list-style: none; }
.foot-cols li { margin: 0; }
.foot-cols a { display: inline-flex; align-items: center; min-height: 32px; font-size: 14px; color: #a99fcb; text-decoration: none; }
.foot-cols a:hover { color: #fff; }
.foot-bottom {
  display: flex; flex-wrap: wrap; justify-content: space-between; gap: 8px 24px; margin-top: 48px; padding-top: 20px;
  border-top: 1px solid rgba(255, 255, 255, 0.1); font-size: 13px; color: #8a80ad;
}

/* ---- tablets ---- */
@media (max-width: 1024px) {
  .band { padding: 72px 32px; }
  .steps { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  .steps li { min-height: 320px; }
  .safe-list { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  .ways { grid-template-columns: minmax(0, 1fr); max-width: 620px; margin-left: auto; margin-right: auto; }
  .foot-top { grid-template-columns: minmax(0, 1fr); }
}
@media (max-width: 860px) {
  .mood-grid, .open-grid, .faq-grid { grid-template-columns: minmax(0, 1fr); }
  .groups { grid-template-columns: minmax(0, 1fr); }
  .group, .group + .group { padding: 20px 0 4px; border-left: 0; }
  .group + .group { border-top: 1px solid var(--snitchd-line); }
}

/* ---- phones ---- */
@media (max-width: 640px) {
  .frame { border-left: 0; border-right: 0; }
  .band::before, .band::after { display: none; }
  .band { padding: 56px 20px; }
  .sources { padding: 32px 20px 36px; }
  .sources ul { gap: 10px 22px; }
  .sources li { font-size: 15px; }
  .steps { grid-template-columns: minmax(0, 1fr); margin-top: 36px; }
  .steps li { min-height: 0; }
  .art { min-height: 110px; }
  .mood-grid { margin-top: 36px; }
  .stage { padding: 36px 16px 18px; }
  .stage .mark { width: 96px; }
  .safe-list { grid-template-columns: minmax(0, 1fr); gap: 24px; }
  .screens { padding-left: 20px; padding-right: 20px; }
  .repo-tree code { width: 88px; }
  .foot { padding: 24px 8px 8px; }
  .foot-in { padding: 44px 24px 24px; border-radius: 22px; }
  .foot-cols { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}
</style>
