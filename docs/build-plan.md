# snitchd build plan (Part C of the full report)

The "Owner: [Member N]" labels in the PDF are old. The owner of each module is in roster.json.
Full text: docs/snitchd-full-report.pdf.

## M1 - Memory

```text
M1 — Memory Collector
Owner                                [Member 2]

File                                  lib/mem.sh , tests/test_mem.sh

OS concepts                          Main memory, page cache, swap, resident set size

Reads                                 $PROC/meminfo , $PROC/<pid>/status

M1.1 Goal
Answer two questions correctly: how much memory is really in use, and which processes are using the
most.

M1.2 What to build
mem_summary reads meminfo once and computes:

  used_kb       = MemTotal − MemAvailable
  avail_pct     = MemAvailable ÷ MemTotal × 100
  swap_used_kb = SwapTotal − SwapFree
  swap_used_pct = swap_used_kb ÷ SwapTotal × 100                   # 0 if SwapTotal is 0

Fallback: kernels older than 3.14 have no MemAvailable . If it is missing, estimate it as MemFree + Buffers
+ Cached .

mem_top N loops over every numeric folder in $PROC , reads the VmRSS: line from status , and prints the
N largest. Kernel threads have no VmRSS line — skip them.

  mem_top() {
    local n="${1:-5}" d pid rss comm
    for d in "$PROC"/[0-9]*; do
      pid=${d##*/}
      rss=$(awk '/^VmRSS:/ {print $2}' "$d/status" 2>/dev/null) || continue
      [ -n "$rss" ] || continue
      comm=$(awk '/^Name:/ {print $2}' "$d/status" 2>/dev/null)
      printf '%s\t%s\t%s\n' "$pid" "$rss" "$comm"
    done | sort -t$'\t' -k2,2nr | head -n "$n"
  }

Optimisation once it works: read Name and VmRSS with a single awk call per process instead of two.

M1.3 Edge cases
 • No swap configured → swap values are 0, not an error.
 • Process exits during the loop → skip silently.
 • Values are in kB; convert to GiB only when displaying (divide by 1048576).

M1.4 Tests to write
 • Fixture with known numbers → exact used_kb and avail_pct .
 • Fixture without MemAvailable → fallback is used.


 • Fixture with SwapTotal 0 → no division-by-zero.
 • Three fake processes → mem_top 2 returns the two largest in order; a kernel thread is skipped.

M1.5 Done when
☐ mem_summary matches free -k ’s “available” column within 1% (use free only to check, never inside
snitchd)
☐ mem_top 5 matches the top 5 of ps aux --sort=-rss
☐ All M1 tests pass; shellcheck clean

   V I VA Q U E S T I O N S F O R YO U

   Q: Why not use MemFree as free memory? A: Most “used” RAM is page cache, which the kernel
   frees instantly when needed. MemAvailable counts it as usable; MemFree does not.
   Q: What is RSS? A: The physical RAM a process occupies right now, excluding parts swapped out.

```

## M2 - Processes

```text
M2 — Process Collector
Owner                                [Member 3]

Files                                 lib/proc.sh , c/zombie_maker.c , c/orphan_maker.c , tests/test_proc.sh

OS concepts                          Process, PCB, process states, fork() / wait() , zombies, orphans

Reads                                 $PROC/<pid>/stat , $PROC/<pid>/status

M2.1 Goal
List every process with its parent and state, count states, and find zombies and orphans with enough
detail to fix them.

M2.2 Reading /proc/<pid>/stat safely
stat is one line of space-separated fields. The trap: field 2, the command name, is inside parentheses
and can contain spaces and even “)” (for example (Web Content) ). So never split the whole line on
spaces. Cut at the last “) ” instead:

   { line=$(<"$PROC/$pid/stat"); } 2>/dev/null || continue
   comm=${line#*(}; comm=${comm%)*}         # text between first ( and last )
   read -r -a f <<< "${line##*) }"           # fields after the last ") "
   state=${f[0]} ppid=${f[1]} tty_nr=${f[4]}
   utime=${f[11]} stime=${f[12]} nice=${f[16]} threads=${f[17]}

Rule: field number n from man 5 proc is at index n − 3 in this array (state is field 3 → index 0; utime is field 14 → index
11).

M2.3 What to build
 • proc_list : one row per process (the base for everything else; M3 and M5 reuse it). Owner UID
       comes from the Uid: line in status .
 • proc_state_counts : count each state letter.
 • proc_zombies : every process with state Z , plus its parent’s name — because the parent is what must
       be fixed.
 • proc_orphans : a process is reported as a likely orphan when (a) it has a controlling terminal ( tty_nr ≠
       0 , so it was started from a shell) and (b) its parent is PID 1 or a process named systemd . Normal
       desktop apps have no terminal, so they are not flagged.
 • proc_tree : build parent→children lists and print them indented (recursion or a stack).
 • proc_info PID : everything about one process; M4’s kill command uses it.


M2.4 The C demo programs

  // c/zombie_maker.c — child exits, parent sleeps without calling wait()
  #include <stdio.h>
  #include <stdlib.h>
  #include <unistd.h>

  int main(int argc, char *argv[]) {
      int seconds = argc > 1 ? atoi(argv[1]) : 120;
      pid_t pid = fork();
      if (pid < 0) { perror("fork"); return 1; }
      if (pid == 0) {                         // child
          printf("child %d exiting now\n", getpid());
          exit(0);                            // becomes a zombie
      }
      printf("parent %d sleeping %ds without wait()\n", getpid(), seconds);
      sleep(seconds);                         // zombie lives while we sleep
      return 0;                               // parent exits → init reaps child
  }

orphan_maker.c is the mirror image: the child prints its PPID, sleeps 3 seconds, prints its PPID again
(now 1 or the subreaper), then sleeps; the parent exits right after fork() . Build both with make ( gcc -
Wall -o c/zombie_maker c/zombie_maker.c ).

M2.5 Edge cases
 • Process names with spaces or brackets → handled by the “last )” rule.
 • PID 1’s parent is 0 → treat 0 as “no parent”.
 • A zombie’s status has no VmRSS → normal.

M2.6 Tests to write
 • Fixture where one process’s name is (Web Content) → parsed correctly.
 • Fixture with one Z process → proc_zombies returns it with the right parent name.
 • Fixture with a tty process whose parent is 1 → reported as orphan; a non-tty process with parent 1 →
   not reported.
 • Integration (real system): run zombie_maker 10 & , then proc_zombies contains its child PID.

M2.7 Done when
☐ State counts match ps -eo stat (checking only)
☐ Zombie from zombie_maker detected every time
☐ Orphan from orphan_maker detected; normal apps not flagged
☐ Both C programs compile with -Wall and zero warnings


   V I VA Q U E S T I O N S F O R YO U

   Q: Why can’t you kill a zombie? A: It has already exited; only its exit status remains. Its parent must
   call wait() , or the parent must die so init adopts and reaps it.
   Q: What happens to an orphan? A: The kernel re-parents it to PID 1 or a subreaper, which will reap it
   when it exits.
   Q: What does fork() return? A: 0 in the child, the child’s PID in the parent, −1 on failure.

```

## M3 - CPU

```text
M3 — CPU Collector
Owner                                [Member 4]

Files                                 lib/cpu.sh , c/cpu_burner.c , tests/test_cpu.sh

OS concepts                          CPU scheduling, CPU utilisation, load, context switches, nice and priority

Reads                                 $PROC/stat , $PROC/loadavg , $PROC/<pid>/stat , $PROC/<pid>/status

M3.1 Goal
Measure how busy the CPU is, how much work is waiting, how often the scheduler switches processes,
and which processes use the most CPU.

M3.2 Overall CPU usage — the two-sample method
The first line of /proc/stat holds total ticks since boot:

  cpu    user nice system idle iowait irq softirq steal guest guest_nice
  cpu    84211 120 22034 1873002 4120 0 1820 0 0 0

  total    = user + nice + system + idle + iowait + irq + softirq + steal
  idle_all = idle + iowait
  # read twice, SECONDS apart
  cpu_pct = (Δtotal − Δidle_all) ÷ Δtotal × 100

Do not add guest and guest_nice: the kernel already counts them inside user and nice. ncpu = number of cpuN lines.

M3.3 Per-process CPU (for cpu_top )

  ticks        = utime + stime                                 # fields 14 and 15 of /proc/<pid>/stat
  cpu_pct      = Δticks ÷ (CLK_TCK × SECONDS) × 100             # CLK_TCK=$(getconf CLK_TCK), usually 100

Take a snapshot of every PID’s ticks, sleep, take a second snapshot, and compare PIDs present in both.
Store the first snapshot in an associative array ( declare -A ). A multi-threaded process can exceed
100% on a multi-core CPU — this is correct and matches top .

M3.4 Load and context switches
 • cpu_load : /proc/loadavg is 0.84 0.71 0.66 2/1203 98123 . The fourth field is running/total threads.
 • cpu_ctxt : the ctxt line in /proc/stat is a count since boot; read it twice and divide the difference
   by the interval.
 • For proc_info and the dashboard: voluntary_ctxt_switches and nonvoluntary_ctxt_switches from
    status . A CPU-bound process has mostly non-voluntary switches (pre-empted); an I/O-bound one
   has mostly voluntary switches.


M3.5 Demo program
cpu_burner.c : a loop that never sleeps ( for(;;) x++; with volatile ). Run it to show CPU jumping to
100% of one core, then run a second copy with nice -n 19 and show in the dashboard that the nice
process gets less CPU — a live scheduling demonstration.

M3.6 Tests to write
 • Two fixture versions of /proc/stat with known deltas → exact cpu_pct . (Make the function accept
   two snapshots so tests do not need to sleep.)
 • Δtotal = 0 → returns 0, no division error.
 • Fixture loadavg → exact fields.

M3.7 Done when
☐ cpu_usage 1 within ±5% of top on an idle and a busy system
☐ cpu_top shows cpu_burner first at about 100%
☐ nice demo shows the difference clearly

   V I VA Q U E S T I O N S F O R YO U

   Q: Why read /proc/stat twice? A: It holds totals since boot. Usage is a rate, so we need the change
   over a known time.
   Q: Voluntary vs non-voluntary switch? A: Voluntary: the process blocked (waiting for I/O). Non-
   voluntary: the scheduler pre-empted it when its time slice ended.
   Q: What does nice 19 do? A: Gives the process the lowest weight, so the scheduler gives it a smaller
   share of CPU time.

```

## M4 - Core engine

```text
M4 — Core Engine, Alerts and Integration
Owner                                O.F.M. Rakibul Hasan (team lead)

Files                                 bin/snitchd , lib/common.sh , rules.sh , notify.sh , report.sh ,
                                      install.sh , systemd/

OS concepts                          Daemons, cron and timers, signals, mutual exclusion (file locks), file permissions

M4.1 Goal
Turn the three collectors into a working tool: one entry point, scheduled sampling, logging, rules, alerts,
the daily report, safe process termination, and installation. M4 also merges everyone’s work.

M4.2 Entry point and locking

  # bin/snitchd sample (outline)
  exec 9>"$STATE_DIR/lock"
  flock -n 9 || exit 0           # previous run still going → skip this one
  collect → log_row ×4 → rules_check → maybe_daily_report

flock is mutual exclusion from the synchronisation chapter: only one process can hold the lock, so two
cron runs can never write the CSV files at the same time.

M4.3 Rules and cool-down

 Rule                             Fires when                                                                    Severity

  low_memory                       avail_pct < MEM_AVAIL_MIN_PCT                                                high

  swap_pressure                    swap_used_pct > SWAP_USED_MAX_PCT                                            medium

  cpu_high                         cpu_pct > CPU_MAX_PCT in this and the previous sample                        medium

  ram_hog                         one process RSS > PROC_RSS_MAX_MB                                             medium

  zombie                          the same zombie PID is seen in two samples in a row (brief zombies are        low
                                  normal)

Every fired rule writes a row to events.csv . A message is sent only if cooldown/<rule> is older than
ALERT_COOLDOWN_MIN (check with find … -mmin , then touch it after sending). This keeps snitchd from
spamming.

M4.4 Sending messages
Telegram setup (once): message @BotFather on Telegram → /newbot → copy the token. Send any
message to your new bot, then open https://api.telegram.org/bot<TOKEN>/getUpdates and copy
chat.id . Put both in the config file.


  notify_telegram() {
    curl -s --max-time 10 -X POST \
      "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage" \
      -d chat_id="$TELEGRAM_CHAT_ID" \
      --data-urlencode text="$1" >/dev/null
  }

Email (optional): install msmtp , configure it with a Gmail app password (requires 2-step verification),
then printf 'Subject: %s\n\n%s\n' "$subj" "$body" | msmtp "$EMAIL_TO" .

If a send fails (no internet), keep notified=0 in events.csv and retry on the next run. With
SNITCHD_DRY_RUN=1 , print the message instead of sending — tests and demos rely on this.

M4.5 Daily report
When the hour ≥ DAILY_REPORT_HOUR and last_report is not today: use awk on today’s CSV rows to
compute average and peak memory and CPU (with the time of the peak), zombies seen, alerts sent, and
the process that appeared most often as the top RAM user. Send it, then write today’s date to
last_report . See the appendix for the message format.

M4.6 snitchd kill PID
1. Refuse PID 1, snitchd itself, and processes owned by another user (unless run as root).
2. If the target is a zombie, refuse and explain: kill its parent instead (show the parent).
3. Show proc_info and ask Send SIGTERM to 4120 (chrome)? [y/N] .
4. Send kill -TERM ; check $PROC/PID every 0.5 s for up to 5 s.
5. Still alive → ask before kill -KILL . Log the action in events.csv .

M4.7 Install
install.sh copies files to ~/.local/share/snitchd , links ~/.local/bin/snitchd , creates the config
from the example with chmod 600 , and adds the cron line ( crontab -l | grep -v snitchd; echo …) |
crontab - ). cron runs with a minimal PATH , so bin/snitchd must set PATH itself and use absolute
paths.

M4.8 Done when
☐ Fresh Ubuntu install → ./install.sh → samples appear every 5 minutes
☐ Zombie demo produces exactly one Telegram alert per cool-down window
☐ Daily report arrives once per day, not more
☐ Two overlapping snitchd sample runs never corrupt a CSV
☐ snitchd kill refuses PID 1 and zombies


   V I VA Q U E S T I O N S F O R YO U

   Q: Why cron instead of an infinite loop? A: The process exists only for the moment it samples, so it
   uses no memory or CPU in between, and cron restarts it even after a crash or reboot.
   Q: Why flock ? A: Mutual exclusion: if one run is slow, the next must not write the same files at the
   same time (a race condition).
   Q: Why SIGTERM before SIGKILL? A: SIGTERM lets the program save data and clean up. SIGKILL
   cannot be handled and may lose data.

```

## M5 - Dashboard and tests

```text
M5 — Dashboard, Tests and Documentation
Owner                                [Member 5]

Files                                 lib/dash.sh , tests/run.sh , tests/fixtures/ , README.md , final report

OS concepts                          Signals and trap , terminal I/O, the /proc interface

M5.1 Goal
Make snitchd visible (dashboard), prove it works (tests), and explain it (README and final report). This
role touches every module, so the owner understands the whole system best by the end — a strong
position in the viva.

M5.2 Dashboard

  ┌ snitchd ── hp-victus ── 21:42:07 ─────────────── q to quit ┐
   MEMORY ████████████░░░░░░░░ 61%     9.4 / 15.3 GiB   swap 0%
   CPU     ████░░░░░░░░░░░░░░░░ 23%    load 0.84 0.71 0.66
   PROCS   312 R 2 S 301 D 0 T 0 Z 1
   TOP RAM chrome 3.1G · code 1.2G · gnome-shell 0.4G
   TOP CPU cpu_burner 99% · Xorg 4% · code 2%
   ALERT   zombie pid 4127, parent 4120 (zombie_maker)

 • Loop: draw, then read -rsn1 -t 2 key (waits up to 2 s for a key; q quits). Use cpu_usage with the 2-
   second wait instead of a separate sleep.
 • Use tput civis (hide cursor), tput cup 0 0 (redraw without flicker), colours with tput setaf :
   green < 60%, yellow < 85%, red above.
 • trap 'tput cnorm; tput sgr0; clear; exit' INT TERM EXIT so Ctrl+C always restores the terminal.
 • Width-aware: read tput cols and shorten bars on narrow terminals.

M5.3 Test framework

  # tests/run.sh — tiny framework, no dependencies
  pass=0; fail=0
  assert_eq() {   # assert_eq "name" "expected" "actual"
    if [ "$2" = "$3" ]; then pass=$((pass+1))
    else fail=$((fail+1)); printf 'FAIL %s\n expected: %s\n actual:                         %s\n' "$1" "$2" "$3"; fi
  }
  export SNITCHD_PROC="$PWD/tests/fixtures/basic" SNITCHD_DRY_RUN=1
  for t in tests/test_*.sh; do source "$t"; done
  printf '%d passed, %d failed\n' "$pass" "$fail"; [ "$fail" -eq 0 ]

Fixtures: build them by copying real files ( cp /proc/meminfo tests/fixtures/basic/ ) and then editing
the numbers so the expected answers are easy to calculate by hand. Create scenario folders: basic ,
low_memory , no_swap , zombie , old_kernel (no MemAvailable), weird_names .

Each module owner writes their own test file; M5 owns the runner, the fixtures and the make test target,
and checks that every pull request keeps all tests passing.


M5.4 Documentation
 • README.md : what it is, install, configure Telegram, commands, screenshots.
 • Final report: collect each member’s module section, screenshots of every demo step, test output, and
   the OS-concept mapping table.

M5.5 Done when
☐ Dashboard runs 10 minutes without flicker or leaks; Ctrl+C always restores the terminal
☐ make test runs every module’s tests in under 5 seconds
☐ A teammate can install snitchd using only the README

   V I VA Q U E S T I O N S F O R YO U

   Q: What does trap do? A: Registers a handler that runs when the script receives a signal, like a
   signal handler in C.
   Q: How do you test zombie detection without making a zombie? A: A fixture folder contains a fake
   process whose stat says state Z; we point SNITCHD_PROC at it.

```

## Version 2 - web app and Telegram control

Decided by the team leader on 2026-12-07. Collectors and engine stay as they are.

| Part | Owner | Files |
|---|---|---|
| Settings command (`config get`, `config set`) | M4 | `lib/common.sh`, `bin/snitchd`, `tests/test_rules.sh` |
| Telegram control (`bot`) | M4 | `lib/tgbot.sh`, `bin/snitchd`, `systemd/snitchd-bot.service`, `tests/test_bot.sh` |
| All dashboard work, web and terminal | M5 | `lib/web.py`, `lib/web.html`, `lib/dash.sh`, `tests/test_web.sh`, `README.md` |

Order: the settings command first, because the web app and the bot both use it. M5 can build the other pages
at the same time. Details for M5: `docs/m5-web-dashboard-task.md`.

### Settings command

- The config file is run as shell code, so every key has a strict pattern. Anything else is refused.
- The value comes from standard input, so a token never shows in the process list.
- The file is replaced in one step and keeps permissions 600.
- Changing the sample interval also rewrites the cron line, if there is one.

### Telegram control

| Message | Action |
|---|---|
| `/help`, `/status`, `/top`, `/zombies`, `/report` | view |
| `/settings`, `/set KEY VALUE` | alert limits, cool-down, report hour, interval only |
| `/sampling on` or `off` | add or remove the cron job |
| `/kill PID`, then `/confirm CODE` | kill with confirmation |

- Obeys only the private chat in `TELEGRAM_CHAT_ID`. Ignores everyone else.
- Ignores messages older than 60 seconds, so old commands never run again.
- The confirm code is random, works once and expires in 60 seconds. SIGKILL needs a second confirm.
- Same refusals as `snitchd kill`. Message text is never run as a command.
- The token, chat id and email cannot be changed from Telegram.

### Done when

- [ ] `snitchd dashboard` opens the web app and every area in the task file works
- [ ] A bad setting value is refused and nothing runs
- [ ] A message from another chat, an old message or a wrong code does nothing
- [ ] From the phone: `/status`, change one limit, kill a test process
- [ ] `make test` passes

