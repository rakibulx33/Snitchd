# snitchd

A lightweight Linux process and resource watchdog written in Bash. `snitchd` reads kernel statistics directly from `/proc` (without relying on `ps`, `top`, `free`, `pgrep`, or `vmstat`), logs history to CSV files, alerts on memory/CPU/zombie issues via Telegram or email, sends a daily summary report, and includes a live terminal dashboard.

## Features

- **Memory monitoring (`lib/mem.sh`)**: tracks real available memory (`MemAvailable` with `MemFree + Buffers + Cached` fallback for older kernels), swap usage, and top memory-consuming processes (`VmRSS`).
- **Process monitoring (`lib/proc.sh`)**: lists processes safely (handling spaces and `)` in command names), counts process states, builds process trees, and detects **zombies** and **orphans**.
- **CPU monitoring (`lib/cpu.sh`)**: measures two-sample CPU utilization, load averages, context-switch rates, and per-process CPU usage.
- **Rules, alerts & daily report (`bin/snitchd`, `lib/rules.sh`, `lib/notify.sh`, `lib/report.sh`)**: runs on a cron/systemd schedule with `flock` mutual exclusion, logs CSV history, enforces per-rule alert cool-downs, supports safe `snitchd kill PID` confirmation, and sends a daily summary.
- **Live dashboard (`lib/dash.sh`, `lib/web.py`, `lib/web.html`)**: local web dashboard (`snitchd dashboard`) on `127.0.0.1` with Live metrics, CSV History charts, Zombie/Orphan/Tree/Kill process management, Settings, and Control tabs; plus a flicker-free 6-tab terminal dashboard (`snitchd dashboard --terminal`) with color-coded bars and `q` / `Ctrl+C` terminal cleanup.

## Screenshots

Taken with demo processes (`zombie_maker`, `cpu_burner`, `sleep`, `python3`) on a real machine.

### Web dashboard (`snitchd dashboard`)

**Live**: memory, swap, CPU, process states and top consumers

![Live tab](docs/screenshots/web-live.png)

**History**: charts and alert events from the CSV logs

![History tab](docs/screenshots/web-history.png)

**Processes**: zombies, orphans, process list and safe kill

![Processes tab](docs/screenshots/web-processes.png)

**Settings**

![Settings tab](docs/screenshots/web-settings.png)

**Control**: turn sampling on or off, test alert, daily report

![Control tab](docs/screenshots/web-control.png)

### Terminal dashboard (`snitchd dashboard --terminal`)

![Terminal dashboard](docs/screenshots/terminal.png)

## Requirements

On Ubuntu / Debian:

```bash
sudo apt install git curl make gcc cron util-linux gawk findutils shellcheck python3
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
ALERT_COOLDOWN_MIN=60          # same alert at most once per hour
DAILY_REPORT_HOUR=21           # send the daily summary after 9 PM (0 to 23)
TELEGRAM_ENABLED=1
TELEGRAM_BOT_TOKEN=""
TELEGRAM_CHAT_ID=""
EMAIL_ENABLED=0
EMAIL_TO=""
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

Then send `/help` to your bot. It understands `/status`, `/top`, `/zombies`, `/report`, `/settings`, `/set KEY VALUE`, `/sampling on|off`, and `/kill PID` followed by `/confirm CODE`.

## Commands

| Command | Description |
| --- | --- |
| `snitchd status` | One-screen summary of memory, swap, CPU, processes, and recent alerts |
| `snitchd dashboard` | Start the local web dashboard on `127.0.0.1` with a random per-run key and open it in the browser |
| `snitchd dashboard --terminal` | Live 6-tab terminal dashboard (keys `1`–`6` switch tabs, `q` or `Ctrl+C` quits) |
| `snitchd sample` | Run one locked collection, CSV logging, rule check, and daily report check |
| `snitchd top [--mem\|--cpu] [N]` | Show top `N` (default 5) processes by RAM or CPU |
| `snitchd zombies` | List zombie processes (`Z` state) with their parent PID and name |
| `snitchd orphans` | List likely orphan processes (controlling terminal + parent PID 1 / `systemd`) |
| `snitchd tree [PID]` | Show indented process tree (all processes or subtree of `PID`) |
| `snitchd kill PID` | Safe termination (`SIGTERM` first, then optional `SIGKILL`; refuses PID 1 and zombies) |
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
