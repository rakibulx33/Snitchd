<script setup lang="ts">
import { withBase } from 'vitepress'
import HeroSection from './HeroSection.vue'
import ArchitectureFlow from './ArchitectureFlow.vue'
import DashboardShowcase from './DashboardShowcase.vue'
import CopyCommand from './CopyCommand.vue'

const strip = [
  { title: 'Live dashboard', text: 'Refreshes every 2 seconds', icon: 'M13 2 4 14h7l-1 8 9-12h-7l1-8Z' },
  { title: 'Alerts that reach you', text: 'Telegram or email', icon: 'M6 8a6 6 0 1 1 12 0c0 7 3 8 3 8H3s3-1 3-8M10 20a2 2 0 0 0 4 0' },
  { title: 'Process explorer', text: 'Grouped by state', icon: 'M5 20V10M12 20V4M19 20v-7' },
  { title: 'Safe by design', text: 'Nothing is killed for you', icon: 'M12 3 4 6v6c0 5 3.5 8 8 9 4.5-1 8-4 8-9V6l-8-3Zm-3 9 2.5 2.5L16 10' },
  { title: 'Open source', text: 'MIT licensed on GitHub', icon: 'm8 8-5 4 5 4M16 8l5 4-5 4' },
]

// Every card maps to something implemented in the repository and links to its guide.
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

    <section class="strip" aria-label="Highlights">
      <ul>
        <li v-for="s in strip" :key="s.title">
          <svg viewBox="0 0 24 24" width="26" height="26" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path :d="s.icon" /></svg>
          <div><strong>{{ s.title }}</strong><span>{{ s.text }}</span></div>
        </li>
      </ul>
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
          <li v-for="c in features" :key="c.t">
            <a :href="withBase(c.l)">
              <span class="tag">{{ c.g }}</span>
              <h3>{{ c.t }}</h3>
              <p>{{ c.d }}</p>
              <span class="go">Read the guide →</span>
            </a>
          </li>
        </ul>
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
        <CopyCommand
          label="Installation commands"
          :lines="['git clone https://github.com/rakibulx33/Snitchd.git', 'cd Snitchd', './install.sh', 'snitchd dashboard']"
        />
        <p class="more">
          <a :href="withBase('/installation/overview')">Complete installation guide →</a>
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
          <li v-for="s in security" :key="s.t">
            <h3>{{ s.t }}</h3>
            <p>{{ s.d }}</p>
          </li>
        </ul>
        <p class="more"><a :href="withBase('/security/overview')">Read the security guide →</a></p>
      </div>
    </section>

    <section class="cta" aria-labelledby="cta-title">
      <div class="wrap narrow center">
        <h2 id="cta-title">Start monitoring your Linux system.</h2>
        <p>Install it in a minute. Remove it just as easily with <code>./uninstall.sh</code>.</p>
        <div class="actions">
          <a class="btn primary" :href="withBase('/installation/overview')">Get Started →</a>
          <a class="btn" :href="withBase('/getting-started/introduction')">Documentation</a>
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

/* strip */
.strip {
  padding: 0 24px;
}
.strip ul {
  display: grid;
  grid-template-columns: repeat(5, minmax(0, 1fr));
  max-width: 1152px;
  margin: 0 auto;
  padding: 18px 8px;
  list-style: none;
  border: 1px solid var(--vp-c-divider);
  border-radius: 14px;
  background: var(--vp-c-bg-alt);
}
.strip li {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 6px 18px;
  color: var(--vp-c-brand-1);
}
.strip li + li {
  border-left: 1px solid var(--vp-c-divider);
}
.strip strong {
  display: block;
  font-size: 14px;
  color: var(--vp-c-text-1);
}
.strip span {
  display: block;
  font-size: 12.5px;
  color: var(--vp-c-text-2);
}
@media (max-width: 1024px) {
  .strip ul {
    grid-template-columns: repeat(2, minmax(0, 1fr));
    gap: 10px 0;
  }
  .strip li:nth-child(odd) {
    border-left: 0;
  }
  .strip li + li {
    border-left: 0;
  }
}
@media (max-width: 520px) {
  .strip ul {
    grid-template-columns: minmax(0, 1fr);
  }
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
</style>
