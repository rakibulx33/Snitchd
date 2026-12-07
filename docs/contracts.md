# snitchd contracts (Part B of the full report)

Do not change a contract alone. Layout text extracted from docs/snitchd-full-report.pdf.

```text

Architecture
Five modules, one data flow.

          Linux kernel                                                                                           CSV history
                                              M1 Memory                                                       ~/.local/state/snitchd
        read through /proc
                                                lib/mem.sh

    /proc/meminfo                                                            M4 Core engine
                                                                                                                Instant alerts
    /proc/stat                                                                    bin/snitchd                   Telegram · email

                                             M2 Processes                       rules · logging
    /proc/loadavg
                                              lib/proc.sh + c/                notify · daily report
                                                                                                                 Daily report
    /proc/[pid]/stat                                                              kill · install
                                                                                                                  once per day
                                                                                  lock (flock)
    /proc/[pid]/status

    kill() signals
                                                M3 CPU
                                                                                                               M5 Dashboard
                                                lib/cpu.sh
                                                                                                                   lib/dash.sh

              Figure 4.1 — Collectors read the kernel; the core engine decides and reports; the dashboard shows it live

4.1 One sampling cycle, step by step
1. cron runs snitchd sample every 5 minutes.
2. M4 takes a lock ( flock ) so two runs can never overlap.
3. M4 calls the collectors: mem_summary , mem_top , proc_state_counts , proc_zombies , cpu_usage ,
    cpu_load , cpu_top .

4. M4 appends one row to each CSV file.
5. M4 checks each rule (low memory, high CPU, zombie, big process). A broken rule creates an event; if
   that rule has not alerted within the cool-down window, a message is sent.
6. If it is past the daily-report hour and today’s report has not been sent, M4 builds and sends it.
7. snitchd exits. Nothing runs until the next cycle.


4.2 Repository layout

  snitchd/
  ├── bin/snitchd              # M4 · entry point, parses commands
  ├── lib/
  │   ├── common.sh            # M4 · config, paths, helpers (shared)
  │   ├── mem.sh               # M1 · memory collector
  │   ├── proc.sh              # M2 · process collector
  │   ├── cpu.sh               # M3 · CPU collector
  │   ├── rules.sh             # M4 · thresholds, events, cool-down
  │   ├── notify.sh            # M4 · Telegram + email
  │   ├── report.sh            # M4 · daily report
  │   └── dash.sh              # M5 · live dashboard
  ├── c/
  │   ├── zombie_maker.c       # M2 · creates a zombie on purpose
  │   ├── orphan_maker.c       # M2 · creates an orphan on purpose
  │   └── cpu_burner.c         # M3 · busy loop for the CPU demo
  ├── tests/
  │   ├── run.sh               # M5 · test runner
  │   ├── test_mem.sh test_proc.sh test_cpu.sh test_rules.sh
  │   └── fixtures/            # fake /proc trees
  ├── config/snitchd.conf.example
  ├── systemd/snitchd.service snitchd.timer
  ├── install.sh   Makefile   README.md   CLAUDE.md


Shared Contracts
Agree on these in week 1 and do not change them alone. They are what lets five people build
separately and still have the parts fit.

5.1 The /proc root rule (most important)
Every module reads kernel files through one variable, never through a hard-coded /proc :

  # lib/common.sh
  PROC="${SNITCHD_PROC:-/proc}"

  # in your module — correct
  total=$(awk '/^MemTotal:/ {print $2}' "$PROC/meminfo")
  # wrong — cannot be tested
  total=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)

Why: tests point SNITCHD_PROC at a folder of fake files in tests/fixtures/ . Then we can test exact
numbers, a fake zombie, or a full-memory machine without breaking a real computer.

5.2 Function interfaces
Each collector is a Bash file of functions. Functions print results to standard output. Summaries print
key=value lines; lists print one row per line with fields separated by tabs. Sizes are in kB, percentages
have one decimal place.

 Module       Function                       Prints

 M1           mem_summary                    total_kb= used_kb= avail_kb= avail_pct= swap_total_kb=
                                             swap_used_kb= swap_used_pct=

 M1           mem_top N                      N rows: pid rss_kb comm , largest first

 M2           proc_list                      one row per process: pid ppid state uid tty_nr comm

 M2           proc_state_counts              total= R= S= D= T= Z= I=

 M2           proc_zombies                   rows: pid ppid comm parent_comm

 M2           proc_orphans                   rows: pid ppid comm (see M2 for the rule)

 M2           proc_tree [PID]                indented tree for display

 M2           proc_info PID                  pid= ppid= state= comm= uid= rss_kb= nice= threads=

 M3           cpu_usage SECONDS              cpu_pct= ncpu=

 M3           cpu_load                       load1= load5= load15= running= total_threads=

 M3           cpu_ctxt SECONDS               ctxt_per_sec=

 M3           cpu_top N SECONDS              N rows: pid cpu_pct comm , busiest first

 M4           notify "text"                  sends to every enabled channel; prints instead when
                                             SNITCHD_DRY_RUN=1


 M4           log_row FILE "csv,row"                    appends a row, writing the header first if the file is new

5.3 Configuration file
Location: ~/.config/snitchd/snitchd.conf , permissions 600 (owner read/write only) because it holds
the Telegram token and email password. snitchd refuses to start if the file is readable by others.

  SAMPLE_INTERVAL_MIN=5
  MEM_AVAIL_MIN_PCT=10                       # alert when available RAM drops below this
  SWAP_USED_MAX_PCT=50
  CPU_MAX_PCT=90                             # must be exceeded in 2 samples in a row
  PROC_RSS_MAX_MB=2048                       # one process using more than this is a hog
  ALERT_COOLDOWN_MIN=60                      # same alert at most once per hour
  DAILY_REPORT_HOUR=21                       # send the daily summary after 9 PM
  TELEGRAM_ENABLED=1
  TELEGRAM_BOT_TOKEN=""
  TELEGRAM_CHAT_ID=""
  EMAIL_ENABLED=0
  EMAIL_TO=""

5.4 State folder and CSV files
Everything snitchd writes goes in ~/.local/state/snitchd/ .

 File                           Columns

  memory.csv                    timestamp, total_kb, used_kb, avail_kb, avail_pct, swap_used_kb, swap_used_pct,
                                top_pid, top_comm, top_rss_kb

  cpu.csv                       timestamp, cpu_pct, load1, load5, load15, ctxt_per_sec, top_pid, top_comm, top_cpu_pct

  procs.csv                     timestamp, total, running, sleeping, disk_wait, stopped, zombie

  events.csv                    timestamp, rule, severity, pid, comm, detail, notified (0/1)

  last_report                   date of the last daily report (YYYY-MM-DD)

  cooldown/<rule>               empty files; their modification time is when that rule last alerted

  seen_zombies                  zombie PIDs from the previous sample

Timestamps use ISO format from date '+%Y-%m-%dT%H:%M:%S' so files sort and plot correctly.

5.5 Command-line interface

 Command                                     What it does                                                                 Owner

  snitchd status                             one-screen summary (the cover of this guide)                                 M4

  snitchd dashboard                          live view, refreshes every 2 s, q to quit                                    M5

  snitchd sample                             one full cycle (what cron runs)                                              M4

  snitchd top [--mem|--cpu]                  biggest users of RAM or CPU                                                  M1/M3
 [N]

  snitchd zombies / orphans                  list problem processes with their parents                                    M2


  snitchd tree [PID]                         process tree                                          M2

  snitchd kill PID                           safe termination with confirmation                    M4

  snitchd report [--dry-run]                 build and send the daily report now                   M4

  snitchd test-alert                         send a test message to check Telegram/email           M4

  snitchd install /                          add or remove the cron job                            M4
  uninstall

  Version 2 (docs/build-plan.md, "Version 2"):

  snitchd dashboard                          opens the web app on 127.0.0.1                                M5
  snitchd dashboard --terminal               the live terminal view described above                        M5
  snitchd config get                         prints KEY=value lines; the token only as set / not set       M4
  snitchd config set KEY                     reads the value from standard input; refuses a bad value      M4
                                             (exit code 1) and leaves the file unchanged
  snitchd bot [install|uninstall]            Telegram control; run it, or add / remove its service         M4

5.6 Coding rules
 • Start every script with #!/usr/bin/env bash and set -uo pipefail . (Not -e : processes vanish while
   we read them, and that must not crash snitchd.)
 • Prefix functions with your module: mem_ , proc_ , cpu_ , dash_ . Use local for every variable inside a
   function.
 • Allowed tools: awk , sed , grep , sort , head , date , curl , flock , tput . Not allowed for data: ps ,
    top , free , pgrep , vmstat .

 • Run shellcheck on your files before every pull request. Zero warnings.
 • A process can disappear between listing it and reading it. Always read with 2>/dev/null and skip it if
   the read fails.

```
