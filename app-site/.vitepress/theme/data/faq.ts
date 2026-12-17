// Every answer here is taken from pages of this site that were checked against the code.
export interface Faq {
  q: string
  a: string
  link?: { text: string; href: string }
}

export const faqs: Faq[] = [
  {
    q: 'Does SnitchD need root or sudo?',
    a: 'No. On Linux it installs into your home directory and on Windows into your user profile. It runs as your own user and never needs sudo or administrator rights.',
    link: { text: 'Security overview', href: '/security/overview' },
  },
  {
    q: 'Will it kill or pause my processes on its own?',
    a: 'Never. It only tells you. Pause and kill are always started by you, from the dashboard or a Telegram button, and kill asks for confirmation first.',
    link: { text: 'Process control safeguards', href: '/security/process-safeguards' },
  },
  {
    q: 'Which systems are supported?',
    a: 'Linux and Windows. The Linux version is Bash and reads /proc; Ubuntu and Debian are documented and tested. The Windows version is a native PowerShell port for Windows 10 and 11. macOS and BSD are not supported.',
    link: { text: 'Supported platforms', href: '/getting-started/supported-environment' },
  },
  {
    q: 'Does the Windows version do everything the Linux one does?',
    a: 'Almost. The commands, settings, alerts, Telegram control and dashboard are the same. Windows has no Unix zombie processes, so there are no zombie alerts, and the dashboard there uses the keyboard only.',
    link: { text: 'SnitchD on Windows', href: '/windows/' },
  },
  {
    q: 'Is there a daemon running all the time?',
    a: 'No. Cron (or an optional systemd user timer) on Linux, or Task Scheduler on Windows, runs a short sample every few minutes. Only the optional Telegram bot keeps running.',
    link: { text: 'How SnitchD works', href: '/getting-started/how-it-works' },
  },
  {
    q: 'How do I get alerts?',
    a: 'By Telegram (a private chat with your own bot, with Pause, Kill and Keep buttons) or by email through msmtp. An optional heartbeat URL warns you if the machine goes quiet.',
    link: { text: 'Notifications overview', href: '/notifications/overview' },
  },
  {
    q: 'Where is my data stored?',
    a: 'In plain files under your home directory: settings in ~/.config/snitchd (mode 600) and CSV history in ~/.local/state/snitchd (mode 700). Nothing is sent anywhere except the alerts you configure.',
    link: { text: 'Logging configuration', href: '/configuration/logging' },
  },
  {
    q: 'How do I remove it?',
    a: 'On Linux run ./uninstall.sh from the cloned folder; on Windows run uninstall.ps1 from its windows folder. Both keep your config and history; add --purge (Linux) or -Purge (Windows) to delete those too.',
    link: { text: 'Uninstallation', href: '/installation/uninstallation' },
  },
  {
    q: 'Is it free?',
    a: 'Yes. SnitchD is open source under the MIT License. Read the code, change it, and send a pull request.',
    link: { text: 'Contributing', href: '/development/contributing' },
  },
]
