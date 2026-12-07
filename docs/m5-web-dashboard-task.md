# Task for M5 (Toha): web dashboard

From the team leader (M4), 2026-12-07.

## Goal

All dashboard work, web and terminal, is yours. Telegram control is the leader's part: do not build it.

`snitchd dashboard` opens a web page in the browser. From that page the user can see, configure and control
everything snitchd does.

## First: fix the Ctrl+C bug

Ctrl+C in the terminal dashboard sometimes leaves the cursor hidden (6 of 12 tries). A trap can run while
stdout is redirected to a file. In `lib/dash.sh`:

- in `dash_main`, before the `trap` lines: `exec 7>&1`
- in `dash_cleanup`: `tput cnorm >&7 2>/dev/null || true` and `tput sgr0 >&7 2>/dev/null || true`

## Commands

| Command | Result |
|---|---|
| `snitchd dashboard` | starts the local web server and opens the browser |
| `snitchd dashboard --terminal` | the terminal dashboard you already built (keep it) |

`bin/snitchd` already passes the arguments to `dash_main`, so no change in M4 files is needed.

## Files

- `lib/web.py`: the server. Python 3 standard library only, no packages to install.
- `lib/web.html`: one page, with its CSS and JavaScript inside. No files loaded from the internet.
- `lib/dash.sh`: `dash_main` chooses web or terminal.
- `tests/test_web.sh`: tests (`tests/run.sh` picks it up by itself).
- `README.md`: how to use it, with screenshots.

`install.sh` already copies everything in `lib/`.

**Language:** `AGENTS.md` allows Python 3 (standard library only) for `lib/web.py`. The collectors stay in
Bash: the server calls snitchd's own functions and commands, and does not read `/proc` itself.

**Settings:** read them with `snitchd config get` and change them only with `snitchd config set KEY` (value on
standard input). Never write the config file yourself. The leader builds this command; until it is on `main`,
build the other pages first.

## What the page must do

| Area | Contents |
|---|---|
| Live | memory, swap, CPU, load, process counts, top RAM and CPU, current alert |
| History | memory and CPU over time from the CSV files, list of alerts from `events.csv` |
| Processes | zombies, orphans, process tree, kill a process |
| Settings | every setting in `config/snitchd.conf.example` |
| Control | send test alert, show or send the daily report, turn the cron job on or off |

## Security rules (all required)

1. Listen on `127.0.0.1` only, never `0.0.0.0`.
2. Make a new random key at every start. Open the browser with it, and refuse any request without it.
3. Refuse requests whose `Host` header is not `127.0.0.1:<port>` or `localhost:<port>`.
4. Anything that changes something uses POST.
5. Never send the Telegram bot token to the browser. The page may set a new one, not read the old one.
6. Never write the config file directly. Use `snitchd config set`, and show its error when it refuses a value.
7. Run commands as a list of arguments, never through a shell string.
8. Killing goes through `snitchd kill`, so PID 1, zombies and other users' processes stay refused. The page
   asks for confirmation first, and asks again before SIGKILL.
9. Process names are untrusted text: show them as text, never as HTML.

## Done when

- [ ] Ctrl+C restores the terminal every time
- [ ] `snitchd dashboard` opens the page; every area above works
- [ ] A request without the key, or with a wrong `Host`, is refused (tested)
- [ ] A bad setting value is refused and the config file is unchanged (tested)
- [ ] The bot token never appears in any response (tested)
- [ ] `make test` passes
- [ ] You can explain every part in the viva

If you need a change in a file you do not own, write a note to the leader.

## Still yours from before

README screenshots and the final report.
