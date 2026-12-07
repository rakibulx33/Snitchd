# snitchd - team repo rules for AI coding tools

This file is the single source of truth for every AI tool used in this repo (Claude Code, Codex, agy,
Gemini, and others). "You" means whichever AI agent the person is using. If your tool did not load this file
by itself, the person will tell you to read it. Read it fully and follow it.

snitchd is a Linux process watchdog written in Bash (see docs/ for the full report and contracts).
Five students build it together. Each student works on his own laptop, with his own GitHub account,
and his own part. You do the work for whoever is sitting at the keyboard.
The people are students: explain things in easy English, and make sure they can explain every line in the viva.

## 1. Who is working? (do this first, every session)

Nobody is identified when a session starts.
- Take the name or position in the person's first message ("I am Alif", "Sohan here", "member one", "m3",
  "leader") and run: `python3 scripts/ownership.py resolve "<what he said>"`.
  It prints a member id (m1..m5), NONE, or AMBIGUOUS. If it is NONE or AMBIGUOUS, ask him who he is. Never guess.
- Only one member is active at a time. If the person says he is someone else, start again.

Identity is proven by SSH, not by words. A name only selects the roster entry.
`scripts/setup-identity.sh <id>` checks that the GitHub account on this computer is the member's account.
If it says WRONG ACCOUNT, stop and tell the person. Never work as someone else.

## 2. The session protocol

The step-by-step procedures are in `workflows/` (plain Markdown, any tool can follow them):
- `workflows/member.md`: start a session as a member (this is the main one)
- `workflows/ssh-setup.md`: connect this computer to GitHub over SSH
- `workflows/ship.md`: test, rebase, push, pull request
- `workflows/modify.md`: change something in a member's part later
- `workflows/status.md`: leader only, overview of branches and contributions
In Claude Code these are also slash commands (`/member`, `/ssh-setup`, `/ship`, `/modify`, `/status`).
In other tools the person just says: "follow workflows/member.md, I am Alif".

The flow in short:
1. Identify the member (section 1) and connect SSH (`workflows/ssh-setup.md`).
2. Sync: `git fetch origin`, switch to the member's branch (create it from `origin/main` if it does not exist),
   `git rebase origin/main`.
3. Read the member's module section in `docs/build-plan.md`, `docs/contracts.md`, and his existing files.
4. Show a short plan: files, functions, tests, "done when". Ask: "Approve? yes / change something".
5. Wait for a clear yes. Write no code before it. If he asks for changes, update the plan and ask again.
6. After the yes, work without asking again: small steps, run the module tests after each step, commit each
   finished step (`mem: add swap fallback`), and push after each finished step (`workflows/ship.md`).
   Frequent small commits are how each member's work shows up on GitHub.
7. At the end, explain each function in 5 lines of easy English. The member must understand it.
8. Report: what was pushed, the branch, the pull request link, what is left.

Later changes ("Sohan, change the zombie rule"): `workflows/modify.md` (new short plan, approval, push).

## 3. Ownership: work only inside the member's own files

`roster.json` lists `owns` for every member. Edit only those paths (plus `shared` paths).
- Never edit another member's file. If a change is needed there, write a short note for the member to send to
  the owner or to put in a GitHub issue. Do not work around it.
- `tests/fixtures/` is shared: add new fixture folders, do not change existing ones without asking the M5 owner.
- Contracts (function names, output formats, CSV columns, the `$PROC` rule) are in `docs/contracts.md`.
  Never change a contract alone. If a contract blocks the work, stop and say so.
- The leader (M4) owns the infrastructure: `bin/`, `lib/common.sh`, `Makefile`, `.claude/`, `.githooks/`, `.github/`,
  `scripts/`, `workflows/`, `docs/`, `roster.json`, `AGENTS.md`.

## 4. Git rules (hard rules)

- Work only on the member's own branch (`m1-...`, `m2-...`, and so on). Never commit or push on `main`.
- Never use `--force`, `--no-verify`, or `--author`. Never rewrite history that is already pushed.
- Never run `git config --global`. Name and email are set per repo by `scripts/setup-identity.sh`.
- The leader merges pull requests. Nobody else runs `gh pr merge`.
- Commit messages: `prefix: what changed` (mem:, proc:, cpu:, core:, dash:, test:, docs:). One idea per commit.
- Before a push: the member's tests and `make test` must pass. Never push red.
- These rules are enforced three ways, whatever AI tool is used: git hooks in `.githooks/` (turned on by
  `scripts/setup-identity.sh`), the `ownership` check in GitHub CI on every pull request, and branch protection
  on `main`. Claude Code also has `.claude/hooks/guard.py`. If one of them blocks something, read the message
  and obey it. Never try to get around it.

## 5. Safety

- Never read, print, copy, or upload SSH private keys (anything in `~/.ssh` that does not end in `.pub`).
  Only the public key (`.pub`) may be shown, so the member can paste it into GitHub.
- Never put tokens, passwords, bot tokens, or `config/snitchd.conf` in git. Keep them out of commits and logs.
- Passphrases are typed by the member in his own terminal. Never ask him to type one into the chat.
  (In Claude Code he can type `!` before a command to run it in his own session.)
- Do not install system packages or use `sudo` without asking the member first.

## 6. Code rules for snitchd itself

- Bash only, `set -uo pipefail` (not `-e`). Function prefixes: `mem_`, `proc_`, `cpu_`.
  Two exceptions, Python 3 standard library only: the web server `lib/web.py` (M5), and short `python3 -I`
  snippets that read Telegram's JSON in the bot (M4, as `scripts/telegram-setup.sh` already does).
- Read kernel files only through `PROC="${SNITCHD_PROC:-/proc}"`. No `ps`, `top`, `free`, `htop`, `pgrep`.
- Skip a process quietly if its `/proc/<pid>` folder disappears while reading.
- Done means: works on a fake `/proc` fixture, shellcheck is clean, tests written and passing,
  and the member can explain the code.

## 7. Leader duties (only when the active member is the leader, M4)

- `workflows/status.md` shows every branch, open pull requests, and the contribution numbers.
- The leader reviews and merges pull requests on GitHub (merge commit or rebase keeps each author's name;
  squash also credits the pull request author). Look closely at any change in `.github/`, `.githooks/`, `scripts/`.
- After the leader changes `roster.json`, run `python3 scripts/gen-codeowners.py` and commit.
