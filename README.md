# snitchd

A lightweight Linux process and resource watchdog written in Bash. `snitchd` reads kernel statistics directly from `/proc` (without relying on `ps`, `top`, `free`, `pgrep`, or `vmstat`), logs history to CSV files, alerts on memory/CPU/zombie issues via Telegram or email, sends a daily summary report, and includes a live terminal dashboard.

## Features

- **Memory monitoring (`lib/mem.sh`)**: tracks real available memory (`MemAvailable` with `MemFree + Buffers + Cached` fallback for older kernels), swap usage, and top memory-consuming processes (`VmRSS`).
- **Process monitoring (`lib/proc.sh`)**: lists processes safely (handling spaces and `)` in command names), counts process states, builds process trees, and detects **zombies** and **orphans**.
- **CPU monitoring (`lib/cpu.sh`)**: measures two-sample CPU utilization, load averages, context-switch rates, and per-process CPU usage.
- **Alerts and daily report**: runs from cron or a systemd timer, keeps CSV history, warns about low memory, swap, high CPU, a full disk, RAM hogs, zombies and leftover processes, each with a cool-down, and sends a daily summary.
- **Watches itself**: `snitchd health`, a warning in the dashboard, a Telegram warning from the bot when samples stop, and an optional heartbeat URL for an outside service.
- **Pause instead of kill**: `snitchd pause PID` stops a process from using the CPU (it keeps its memory); `snitchd resume PID` continues it. Nothing is ever paused or killed automatically.
- **Telegram buttons**: a leftover-process alert offers Pause / Kill / Keep, a zombie alert offers End parent / Ignore (needs `snitchd bot install`).
- **Terminal dashboard**: everything above on one screen, driven by the arrow keys.

## Terminal dashboard

```bash
snitchd dashboard
```

Screens: **F1 Live**, **F2 History**, **F3 Processes**, **F4 Settings**, **F5 Control**, plus **Report** (`6`) and **Help** (`h`). Live shows side-by-side memory and CPU tables, and Processes shows state boxes, on terminals of at least 112x24; smaller ones show one table.

| Key | What it does |
| --- | --- |
| `F1`-`F5` or `1`-`5`, `←` `→`, Tab | change screen (in state boxes: Tab changes box) |
| `↑` `↓`, PgUp, PgDn | choose a line or card, on into the next table or box |
| Enter | process details / change a setting / run an action |
| `k` | kill (asks first; `SIGKILL` only if `SIGTERM` was ignored and you agree) |
| `z` | pause or resume the selected process |
| `s` / `f` / `/` | sort / filter (all, mine, zombies, orphans, paused) / search (Esc cancels) |
| `v` | Processes: state boxes or table |
| `p` or `F6` | freeze the screen |
| `F7` | refresh now |
| `q`, Esc | back; `q` on Live quits |

The mouse works on tabs, rows, cards, `[KILL]`, `[PAUSE]` / `[RESUME]` and Yes / No.

Every setting can be changed on the Settings screen: Enter opens a number, `←` `→` change it (or type it), Enter saves, Esc cancels; Space switches on/off; `r` restores the default. Secrets are typed hidden and never shown. The Actions screen switches sampling and Telegram control on or off, takes a sample, sends a test alert or the report, resumes paused processes and checks the watchdog.

## Requirements

On Ubuntu / Debian:

```bash
sudo apt install git curl make gcc cron util-linux gawk findutils shellcheck python3   # python3: only for Telegram control and setup
```

Optional for email alerts:

```bash
sudo apt install msmtp
```

## Installation

1. Clone the repository and run the installer:

```bash
git clone https://github.com/rakibulx33/Snitchd.git
cd Snitchd
./install.sh
```

`./install.sh` will:
- Copy `bin/`, `lib/`, `c/`, `config/`, `systemd/`, and `scripts/` to `~/.local/share/snitchd`
- Link `~/.local/bin/snitchd`
- Compile the C demo programs (`zombie_maker`, `orphan_maker`, `cpu_burner`) if `gcc` is installed
- Create `~/.config/snitchd/snitchd.conf` with permissions `600` (if it does not already exist)
- Install the cron job to run `snitchd sample`

2. If `~/.local/bin` is not in your `PATH`, add it to `~/.bashrc`:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

### Update and uninstall

To update, run `git pull` and `./install.sh` again; your config is kept.

```bash
./uninstall.sh           # removes the program, cron job and services; keeps config and logs
./uninstall.sh --purge   # removes config and logs too
```

### Alternative: systemd user timer (instead of cron)

Use **either** cron (`snitchd install`) **or** the systemd user timer, not both:

```bash
snitchd uninstall
mkdir -p ~/.config/systemd/user
cp systemd/snitchd.service systemd/snitchd.timer ~/.config/systemd/user/
systemctl --user enable --now snitchd.timer
```

## Configuration

Settings live in `~/.config/snitchd/snitchd.conf`. Because it holds your Telegram bot token, **`snitchd` refuses to start if group or other users can read it** (`chmod 600 ~/.config/snitchd/snitchd.conf`).

Default settings (from `config/snitchd.conf.example`):

```bash
SAMPLE_INTERVAL_MIN=5          # how often cron runs "snitchd sample" (1 to 59 minutes)
MEM_AVAIL_MIN_PCT=10           # alert when available RAM drops below this percent
SWAP_USED_MAX_PCT=50           # alert when swap used goes above this percent
CPU_MAX_PCT=90                 # must be exceeded in 2 samples in a row
PROC_RSS_MAX_MB=2048           # one process using more than this is a hog
DISK_USED_MAX_PCT=90           # alert when a local disk is fuller than this
LEFTOVER_CPU_PCT=5             # report a program left by a closed terminal above this CPU percent
LEFTOVER_RSS_MB=200            # ...or above this much memory (MiB)
ALERT_COOLDOWN_MIN=60          # same alert at most once per hour
DAILY_REPORT_HOUR=21           # send the daily summary after 9 PM (0 to 23)
TELEGRAM_ENABLED=1
TELEGRAM_BOT_TOKEN=""
TELEGRAM_CHAT_ID=""
EMAIL_ENABLED=0
EMAIL_TO=""
HEARTBEAT_URL=""               # optional https address pinged after each sample
```

### Setting up Telegram alerts

1. In Telegram, message `@BotFather` and run `/newbot` to get a bot token.
2. Open your new bot in Telegram and send it any message (e.g. `hi`).
3. Run the helper script and follow the prompts:

```bash
bash ~/.local/share/snitchd/scripts/telegram-setup.sh
```

Or test manually anytime with:

```bash
snitchd test-alert
```

### Controlling snitchd from Telegram

After alerts work, turn on the bot service:

```bash
snitchd bot install
```

Then send `/help` to your bot. It understands `/status`, `/top`, `/zombies`, `/report`, `/settings`, `/set KEY VALUE`, `/sampling on|off`, and `/kill PID` followed by `/confirm CODE`. Alert buttons work once and expire after one hour. Only leftover and zombie alerts carry buttons; `snitchd test-alert` sends a test button while the bot runs.

On a server, also run `loginctl enable-linger`, otherwise the bot stops when you log out. Without the bot and without a heartbeat URL, you only notice that sampling stopped when you look.

## Commands

| Command | Description |
| --- | --- |
| `snitchd status` | One-screen summary of memory, swap, CPU, processes, and recent alerts |
| `snitchd dashboard` | The terminal dashboard (see above) |
| `snitchd sample` | Run one locked collection, CSV logging, rule check, and daily report check |
| `snitchd top [--mem\|--cpu] [N]` | Show top `N` (default 5) processes by RAM or CPU |
| `snitchd zombies` | List zombie processes (`Z` state) with their parent PID and name |
| `snitchd orphans` | List likely orphan processes (controlling terminal + parent PID 1 / `systemd`) |
| `snitchd tree [PID]` | Show indented process tree (all processes or subtree of `PID`) |
| `snitchd kill PID` | Safe termination (`SIGTERM` first, then optional `SIGKILL`; refuses PID 1 and zombies) |
| `snitchd pause PID` / `resume PID\|all` / `held` | Pause a process, let it run again, list paused ones |
| `snitchd health` | Fails when no sample was taken for three intervals |
| `snitchd report [--dry-run]` | Build and send (or print with `--dry-run`) today's summary report |
| `snitchd test-alert` | Send a test notification to check Telegram/email configuration |
| `snitchd install` | Add the `snitchd sample` cron job |
| `snitchd uninstall` | Remove the `snitchd sample` cron job (keeps logs) |
| `snitchd config get` | Show the current settings |
| `snitchd config set KEY` | Change one setting (the value is read from standard input) |
| `snitchd bot [install\|uninstall]` | Run Telegram control, or turn its background service on or off |
| `snitchd --version` | Print the version |

## State & CSV Logs

All runtime data is written under `~/.local/state/snitchd/`:

- `memory.csv` — timestamp, RAM totals/available %, swap usage, top RAM process
- `cpu.csv` — timestamp, CPU %, load averages, context switches/sec, top CPU process
- `procs.csv` — timestamp, process totals and state counts
- `events.csv` — timestamp, fired rule, severity, PID, command, detail, notified (`0`/`1`)
- `cooldown/<rule>` — marker files tracking when each rule last alerted
- `held` — processes paused by snitchd
- `seen_leftover` — leftover candidates from the previous sample
- `seen_zombies` — zombie PIDs from the previous sample (alerts trigger when seen twice in a row)
- `last_report` — `YYYY-MM-DD` date of the last sent daily report

A CSV file or `cron.log` that grows 10% past 100000 lines is trimmed back to its newest 100000. To change the limit, add `SNITCHD_LOG_MAX_ROWS=50000` to the config file.

## Testing & Demos

All collectors read kernel data through `$PROC` (`SNITCHD_PROC`, defaulting to `/proc`), so tests run safely against fake `/proc` trees in `tests/fixtures/` (`basic`, `low_memory`, `no_swap`, `zombie`, `old_kernel`, `weird_names`).

Run the test suite and linter:

```bash
make test
make lint
```

Demo programs compiled during `./install.sh` (located in `~/.local/share/snitchd/c/`):
- `zombie_maker [seconds]` — creates a zombie process until the parent exits
- `orphan_maker` — forks a child that gets re-parented after the parent exits
- `cpu_burner` — busy loop for demonstrating CPU usage and `nice -n 19` scheduling in `snitchd dashboard`

## More

[Architecture](docs/ARCHITECTURE.md) · [Contributing](CONTRIBUTING.md) · [Changelog](CHANGELOG.md) · [MIT License](LICENSE)
