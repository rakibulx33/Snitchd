<script setup lang="ts">
import { withBase } from 'vitepress'
import HeroSection from './HeroSection.vue'
import ArchitectureFlow from './ArchitectureFlow.vue'
import DashboardShowcase from './DashboardShowcase.vue'
import InstallTabs from './InstallTabs.vue'
import TerminalDemo from './TerminalDemo.vue'
import FaqList from './FaqList.vue'
import CountUp from './CountUp.vue'

// Numbers are facts from the code and docs: 16 settings, five screens, ten tutorials, no root.
const stats = [
  { n: 16, label: 'settings, all editable in the dashboard' },
  { n: 5, label: 'dashboard screens, keyboard and mouse' },
  { n: 10, label: 'step-by-step tutorials' },
  { n: 0, label: 'root access or sudo needed' },
]

// Every card maps to something implemented in the repository and links to its guide.
const paths = [
  { t: 'Install SnitchD', d: 'Four commands and a cron job.', l: '/installation/overview', icon: 'M12 3v12m0 0-4-4m4 4 4-4M4 19h16' },
  { t: 'Learn the dashboard', d: 'Screens, keys and the mouse.', l: '/user-guide/dashboard-overview', icon: 'M3 5h18v12H3zM8 21h8M12 17v4' },
  { t: 'Set up alerts', d: 'Telegram or email.', l: '/notifications/overview', icon: 'M6 8a6 6 0 1 1 12 0c0 7 3 8 3 8H3s3-1 3-8M10 20a2 2 0 0 0 4 0' },
  { t: 'Look up a command', d: 'Every command, with examples.', l: '/cli-reference/', icon: 'm4 7 5 5-5 5M12 18h8' },
  { t: 'Follow a tutorial', d: 'Ten step-by-step walkthroughs.', l: '/examples/', icon: 'M4 4h12a4 4 0 0 1 4 4v12H8a4 4 0 0 1-4-4V4Zm4 5h8M8 13h8' },
  { t: 'Fix a problem', d: 'Installation, alerts, permissions.', l: '/troubleshooting/', icon: 'M14.7 6.3a4 4 0 0 0-5.4 5.4L3 18l3 3 6.3-6.3a4 4 0 0 0 5.4-5.4l-2.6 2.6-2.4-.6-.6-2.4 2.6-2.6Z' },
]

const features = [
  { g: 'Monitor', t: 'Memory, swap and CPU', d: 'Real available memory, swap use, two-sample CPU utilization, load averages and the top consumers. Alerts fire when a limit is crossed.', l: '/user-guide/memory-monitoring' },
  { g: 'Monitor', t: 'Disk and leftover alerts', d: 'Warns when a local disk is almost full, or when a program left behind by a closed terminal still uses CPU or memory.', l: '/notifications/alert-types' },
  { g: 'Monitor', t: 'Self-health monitoring', d: 'snitchd health, a dashboard warning and a Telegram warning when samples stop.', l: '/cli-reference/sampling' },
  { g: 'Explore', t: 'Terminal dashboard', d: 'Five screens plus Report and Help, with keyboard and mouse. Every setting can be changed in place.', l: '/user-guide/dashboard-overview' },
  { g: 'Explore', t: 'Process explorer', d: 'Processes grouped by state, listed safely even when a name contains spaces. Zombies and orphans stand out.', l: '/user-guide/process-explorer' },
  { g: 'Explore', t: 'Process tree and details', d: 'Open any process to see its command line and where it sits in the process tree.', l: '/user-guide/process-tree' },
  { g: 'Alert', t: 'Telegram notifications', d: 'Alerts to your private chat, with Pause, Kill and Keep buttons for leftover and zombie alerts.', l: '/notifications/telegram-bot-setup' },
  { g: 'Alert', t: 'Email notifications', d: 'Optional alerts by email through msmtp, with the first line of the message as the subject.', l: '/notifications/email-setup' },
  { g: 'Alert', t: 'Optional heartbeat', d: 'Ping an outside service such as a healthchecks URL after each sample, so it warns you if this machine goes quiet.', l: '/configuration/heartbeat' },
  { g: 'Control', t: 'Pause instead of kill', d: 'snitchd pause stops a process using the CPU but keeps its memory. Nothing is ever paused or killed automatically.', l: '/user-guide/process-control' },
  { g: 'Records', t: 'Historical CSV records', d: 'Memory, CPU, process counts and every event are appended to plain CSV files you can open anywhere.', l: '/user-guide/history' },
  { g: 'Records', t: 'Daily reports', d: 'A short summary after the hour you choose: averages, peaks, zombies seen and alerts sent.', l: '/user-guide/daily-reports' },
]

const security = [
  { t: 'Configuration permissions', d: 'The config file holds your token. snitchd refuses to start if group or other users can read it; the installer sets mode 600.' },
  { t: 'Token handling', d: 'The Telegram token and heartbeat URL reach curl through standard input, never as a command-line argument, and config get only says set or not set.' },
  { t: 'Private chat only', d: 'The Telegram bot answers only the configured chat, and only when it is a private chat.' },
  { t: 'Confirmation first', d: 'kill asks before it signals. Telegram /kill needs a one-time confirm code, and alert buttons work once and expire after an hour.' },
  { t: 'Start-time verification', d: "A process's start time is checked again before any signal, so a reused PID is never hit by mistake." },
  { t: 'Nothing automatic', d: 'snitchd never kills or pauses a process on its own, and never needs sudo.' },
]
</script>

<template>
  <div class="landing">
    <HeroSection />

    <section class="stats" aria-label="SnitchD in numbers">
      <ul>
        <li v-for="(st, i) in stats" :key="st.label" v-reveal="i * 80">
          <strong><CountUp :to="st.n" /></strong>
          <span>{{ st.label }}</span>
        </li>
      </ul>
    </section>

    <section class="paths" aria-labelledby="paths-title">
      <div class="wrap">
        <h2 id="paths-title">What do you want to do?</h2>
        <ul>
          <li v-for="(p, i) in paths" :key="p.t" v-reveal="i * 60">
            <a :href="withBase(p.l)">
              <svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path :d="p.icon" /></svg>
              <span><strong>{{ p.t }}</strong><small>{{ p.d }}</small></span>
              <i aria-hidden="true">→</i>
            </a>
          </li>
        </ul>
      </div>
    </section>

    <section class="block intro" aria-labelledby="intro-title">
      <div class="wrap narrow">
        <p class="eyebrow">Introduction</p>
        <h2 id="intro-title">Know what's happening inside your Linux system.</h2>
        <div class="cols">
          <p>
            Servers and laptops rarely fail all at once. A program leaks memory for days, a closed terminal leaves a busy
            process behind, a disk fills up slowly. By the time something breaks, the cause started hours ago.
          </p>
          <p>
            SnitchD samples your machine every few minutes and reads memory, swap, CPU, disk and the process table
            straight from <code>/proc</code>. It compares what it sees with limits you control, keeps a plain CSV history,
            and tells you on Telegram or by email when something is off, naming the process responsible.
          </p>
          <p>
            It is deliberately small: a Bash program with no always-running daemon, unless you opt in to the Telegram bot.
            Cron or a systemd timer runs a short sample, and the terminal dashboard is there when you want to look around.
          </p>
        </div>
      </div>
    </section>

    <section class="block features" aria-labelledby="features-title">
      <div class="wrap">
        <p class="eyebrow">Features</p>
        <h2 id="features-title">Everything a small watchdog should do.</h2>

        <p class="sub">Twelve things SnitchD does, grouped by what they are for. Each card opens its guide.</p>
        <ul class="cards">
          <li v-for="(c, i) in features" :key="c.t" v-reveal="(i % 3) * 90">
            <a v-spot :href="withBase(c.l)">
              <span class="tag">{{ c.g }}</span>
              <h3>{{ c.t }}</h3>
              <p>{{ c.d }}</p>
              <span class="go">Read the guide →</span>
            </a>
          </li>
        </ul>
      </div>
    </section>

    <section class="block demo" aria-labelledby="demo-title">
      <div class="wrap center">
        <p class="eyebrow">Try it</p>
        <h2 id="demo-title">Drive the dashboard from your browser.</h2>
        <p class="sub">
          A safe imitation with invented data. Pause a process, end a zombie's parent, change a limit. Press
          <code>1</code>–<code>4</code>, the arrow keys, <code>z</code> and <code>k</code> like the real thing.
        </p>
        <div v-reveal><TerminalDemo /></div>
        <p class="more center-row"><a :href="withBase('/user-guide/dashboard-overview')">Every screen and shortcut →</a></p>
      </div>
    </section>

    <ArchitectureFlow />
    <DashboardShowcase />

    <section class="block install" aria-labelledby="install-title">
      <div class="wrap narrow">
        <p class="eyebrow">Quick installation</p>
        <h2 id="install-title">Up and running in four commands.</h2>
        <p class="sub">
          Needs a Linux machine with Bash, <code>curl</code>, <code>gawk</code>, <code>flock</code> and <code>cron</code>.
          The installer copies the program to <code>~/.local/share/snitchd</code>, creates a private config and adds the
          cron job.
        </p>
        <InstallTabs />
        <p class="more">
          <a :href="withBase('/download')">Download page →</a>
          <a :href="withBase('/installation/overview')">Complete installation guide</a>
          <a :href="withBase('/installation/prerequisites')">Prerequisites</a>
          <a :href="withBase('/troubleshooting/installation')">Installation problems</a>
        </p>
      </div>
    </section>

    <section class="block secure" aria-labelledby="sec-title">
      <div class="wrap">
        <p class="eyebrow">Security</p>
        <h2 id="sec-title">Careful with your system, and with your secrets.</h2>
        <ul class="sec-grid">
          <li v-for="(s, i) in security" :key="s.t" v-spot v-reveal="(i % 3) * 90">
            <h3>{{ s.t }}</h3>
            <p>{{ s.d }}</p>
          </li>
        </ul>
        <p class="more"><a :href="withBase('/security/overview')">Read the security guide →</a></p>
      </div>
    </section>

    <section class="block faq" aria-labelledby="faq-title">
      <div class="wrap narrow">
        <p class="eyebrow">FAQ</p>
        <h2 id="faq-title">Quick answers.</h2>
        <div class="faq-list"><FaqList :limit="5" /></div>
        <p class="more"><a :href="withBase('/faq')">All questions →</a><a :href="withBase('/community')">Ask the community</a></p>
      </div>
    </section>

    <section class="cta" aria-labelledby="cta-title">
      <div class="wrap narrow center">
        <h2 id="cta-title">Start monitoring your Linux system.</h2>
        <p>Install it in a minute. Remove it just as easily with <code>./uninstall.sh</code>.</p>
        <div class="actions">
          <a class="btn primary" :href="withBase('/download')">Download SnitchD →</a>
          <a class="btn" :href="withBase('/getting-started/introduction')">Read the docs</a>
          <a class="btn" href="https://github.com/rakibulx33/Snitchd" target="_blank" rel="noopener">GitHub Repository</a>
        </div>
      </div>
    </section>
  </div>
</template>

<style scoped>
.landing {
  color: var(--vp-c-text-1);
}
.wrap {
  max-width: 1152px;
  margin: 0 auto;
}
.wrap.narrow {
  max-width: 880px;
}
.wrap.center {
  text-align: center;
}
.block {
  padding: 72px 24px;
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
  line-height: 1.15;
  letter-spacing: -0.02em;
}
h3 {
  margin: 0;
  letter-spacing: 0;
}
.sub {
  margin: 12px 0 24px;
  color: var(--vp-c-text-2);
  line-height: 1.7;
}
code {
  font-family: var(--vp-font-family-mono);
  font-size: 0.9em;
  padding: 1px 6px;
  border-radius: 5px;
  background: var(--vp-code-bg);
  color: var(--vp-code-color);
}

/* stats */
.stats {
  padding: 0 24px;
}
.stats ul {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  max-width: 1152px;
  margin: 0 auto;
  padding: 8px;
  list-style: none;
  border: 1px solid var(--vp-c-divider);
  border-radius: 16px;
  background: var(--vp-c-bg-alt);
}
.stats li {
  display: flex;
  flex-direction: column;
  gap: 4px;
  padding: 18px 22px;
}
.stats li + li {
  border-left: 1px solid var(--vp-c-divider);
}
.stats strong {
  font-size: clamp(30px, 4vw, 40px);
  line-height: 1;
  font-weight: 750;
  letter-spacing: -0.03em;
  font-variant-numeric: tabular-nums;
  background: linear-gradient(90deg, var(--snitchd-primary), var(--snitchd-cyan));
  -webkit-background-clip: text;
  background-clip: text;
  color: transparent;
}
.stats span {
  font-size: 13.5px;
  color: var(--vp-c-text-2);
}
@media (max-width: 760px) {
  .stats { padding: 0 20px; }
  .stats ul { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  .stats li:nth-child(odd) { border-left: 0; }
  .stats li:nth-child(n + 3) { border-top: 1px solid var(--vp-c-divider); }
}

/* demo + faq */
.demo {
  background: radial-gradient(700px 320px at 50% 0%, rgba(139, 53, 255, 0.12), transparent 70%);
}
.demo .sub {
  max-width: 640px;
  margin-left: auto;
  margin-right: auto;
}
.center-row {
  justify-content: center;
}
.faq-list {
  margin-top: 28px;
}

/* intro */
.cols p {
  margin: 18px 0 0;
  line-height: 1.8;
  color: var(--vp-c-text-2);
  font-size: 16.5px;
}

/* features */
.more a {
  font-weight: 600;
  text-decoration: none;
}
.tag {
  margin: 0 0 10px;
  font-family: var(--vp-font-family-mono);
  font-size: 11.5px;
  color: var(--vp-c-brand-1);
  text-transform: uppercase;
  letter-spacing: 0.07em;
}
.cards {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 16px;
  margin: 32px 0 0;
  padding: 0;
  list-style: none;
}
.cards li {
  display: flex;
}
.cards a {
  display: flex;
  flex-direction: column;
  width: 100%;
  padding: 22px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 12px;
  background: var(--vp-c-bg-elv);
  color: inherit;
  text-decoration: none;
  transition: border-color 0.15s, transform 0.15s;
}
.cards a:hover {
  border-color: var(--snitchd-accent);
  transform: translateY(-2px);
}
.cards h3 {
  margin: 0;
  font-size: 17px;
}
.cards p {
  margin: 8px 0 14px;
  font-size: 14px;
  line-height: 1.6;
  color: var(--vp-c-text-2);
}
.go {
  margin-top: auto;
  font-size: 13px;
  font-weight: 600;
  color: var(--vp-c-brand-1);
}
.demo-note {
  margin: 20px 0 0;
  font-size: 12.5px;
  color: var(--vp-c-text-3);
}
@media (max-width: 1024px) {
  .cards {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}
@media (max-width: 560px) {
  .cards {
    grid-template-columns: minmax(0, 1fr);
  }
}

/* install */
.more {
  display: flex;
  flex-wrap: wrap;
  gap: 8px 24px;
  margin: 20px 0 0;
}

/* security */
.secure {
  background: var(--vp-c-bg-alt);
  border-top: 1px solid var(--vp-c-divider);
}
.sec-grid {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 16px;
  margin: 28px 0 0;
  padding: 0;
  list-style: none;
}
.sec-grid li {
  padding: 22px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 12px;
  background: var(--vp-c-bg-elv);
}
.sec-grid h3 {
  font-size: 15.5px;
}
.sec-grid p {
  margin: 8px 0 0;
  font-size: 13.5px;
  line-height: 1.65;
  color: var(--vp-c-text-2);
}
@media (max-width: 900px) {
  .sec-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}
@media (max-width: 560px) {
  .sec-grid {
    grid-template-columns: minmax(0, 1fr);
  }
}

/* final CTA */
.cta {
  padding: 88px 24px;
  background: radial-gradient(600px 260px at 50% 0%, rgba(139, 53, 255, 0.2), transparent 70%);
  border-top: 1px solid var(--vp-c-divider);
}
.cta p {
  margin: 14px 0 28px;
  color: var(--vp-c-text-2);
}
.actions {
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: 12px;
}
.btn {
  display: inline-flex;
  align-items: center;
  min-height: 46px;
  padding: 0 22px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 10px;
  background: var(--vp-c-bg-alt);
  color: var(--vp-c-text-1) !important;
  font-weight: 600;
  text-decoration: none !important;
  transition: border-color 0.15s, transform 0.15s;
}
.btn:hover {
  border-color: var(--snitchd-accent);
  transform: translateY(-1px);
}
.btn.primary {
  background: linear-gradient(180deg, #9a4dff, #7a2bff);
  border-color: transparent;
  color: #fff !important;
}
@media (max-width: 640px) {
  .block,
  .cta {
    padding-left: 20px;
    padding-right: 20px;
  }
}

/* ---- what do you want to do? ---- */
.paths {
  padding: 56px 24px 8px;
}
.paths h2 {
  margin: 0 0 20px;
  border: 0;
  padding: 0;
  font-size: 22px;
  letter-spacing: -0.01em;
}
.paths ul {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 12px;
  margin: 0;
  padding: 0;
  list-style: none;
}
.paths li {
  display: flex;
  margin: 0;
}
.paths a {
  display: flex;
  align-items: center;
  gap: 14px;
  width: 100%;
  min-height: 72px;
  padding: 14px 16px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 12px;
  background: var(--vp-c-bg-elv);
  color: inherit;
  text-decoration: none;
  transition: border-color 0.15s, transform 0.15s;
}
.paths a:hover {
  border-color: var(--snitchd-accent);
  transform: translateY(-1px);
}
.paths svg {
  flex: none;
  color: var(--vp-c-brand-1);
}
.paths span {
  display: flex;
  flex-direction: column;
  min-width: 0;
  flex: 1;
}
.paths strong {
  font-size: 15.5px;
}
.paths small {
  margin-top: 2px;
  font-size: 13px;
  color: var(--vp-c-text-2);
}
.paths i {
  font-style: normal;
  color: var(--vp-c-text-3);
}
.paths a:hover i {
  color: var(--vp-c-brand-1);
}
@media (max-width: 900px) {
  .paths ul {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}
@media (max-width: 560px) {
  .paths {
    padding: 40px 20px 0;
  }
  .paths ul {
    grid-template-columns: minmax(0, 1fr);
    gap: 10px;
  }
  .paths a {
    min-height: 64px;
  }
}

/* ---- easier tapping: links in running text and link rows ---- */
.more {
  display: flex;
  flex-wrap: wrap;
  gap: 0 24px;
}
.more a {
  display: inline-flex;
  align-items: center;
  min-height: 44px;
}

/* ---- compact feature cards on phones ---- */
@media (max-width: 560px) {
  .cards {
    gap: 10px;
  }
  .cards a {
    padding: 16px 18px;
  }
  .cards .tag {
    margin-bottom: 6px;
  }
  .cards p {
    margin: 6px 0 0;
  }
  .cards .go {
    display: none;
  }
}
</style>
