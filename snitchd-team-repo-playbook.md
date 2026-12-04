# snitchd Team Repo Playbook (any AI tool)

Group 9, Team GiKPiK. Repo: **https://github.com/rakibulx33/Snitchd** (SSH: `git@github.com:rakibulx33/Snitchd.git`).

One repo, five members, each member works from his own GitHub account. Members can use **any AI coding tool**
(Claude Code, Codex, agy, Gemini CLI, and others) for their own part. When a member says his name or position, the
AI does that member's part, shows the plan, waits for "yes", then pushes to GitHub over SSH as that member.

---

## 1. How it works

~~~~text
Leader (once)                         Every member (own laptop, own GitHub account, any AI tool)
-------------                         ----------------------------------------------------------
add members as collaborators          git clone git@github.com:rakibulx33/Snitchd.git
run master prompt (section 4)         cd Snitchd  &&  start your AI tool (claude / codex / agy ...)
fill roster.json                      "I am Alif"   (or "member one", "m1")
push main, protect main                    |
                                           v
                                  AI reads AGENTS.md, runs workflows/member.md:
                                    ownership.py resolve  -> finds you in roster.json
                                    ssh-setup             -> SSH login to GitHub
                                    setup-identity.sh     -> GitHub user must be YOU, sets git name/email,
                                                             turns on the team git hooks
                                           |
                                           v
                                  AI shows the PLAN for your part  ->  you say "yes"
                                           |
                                           v
                                  builds your files in small steps, tests, commits as YOU,
                                  pushes your branch (m1-memory ...), opens a pull request
                                           |
                                           v
                                  Leader reviews and merges  ->  commits appear on your GitHub profile
~~~~

Later changes: "Alif: change the swap rule" runs `workflows/modify.md`: short plan, "yes", commit, push.

**Why it works with every AI tool.** The rules do not live inside one tool. They live in the repo:

| Layer | Works with | What it does |
|---|---|---|
| `AGENTS.md` (the "training") | every tool (Codex reads it by itself; `CLAUDE.md` and `GEMINI.md` point to it) | who works, ask approval, never touch others' files |
| `workflows/*.md` + `scripts/` | every tool (plain Markdown and shell/Python) | the exact steps: identify, SSH, plan, ship |
| `.githooks/` (git hooks) | every tool, because the tool must use git | blocks commits on `main`, other members' files, wrong email; blocks force push and pushes to `main` |
| GitHub CI job `ownership` | every tool | on each pull request: the author may only change his own files, with his own email |
| Branch protection on `main` | every tool | only pull requests, CI must pass, no force push |
| `.claude/hooks/guard.py` | Claude Code only | extra live guard, also blocks reading SSH private keys |

Honest limits: a member can skip local git hooks with `--no-verify`. CI then catches wrong files and wrong email on
the pull request, and you (the leader) review every pull request. Look closely at changes under `.github/`,
`.githooks/` and `scripts/`, because a pull request could edit those.

## 2. Roster (who owns what)

"Member one" means module M1. Change the numbers in `roster.json` if your team counts differently.

| Say | Name | Module | Branch | Owns |
|---|---|---|---|---|
| alif, member one, m1 | MD Aoulad Hossain Alif | M1 Memory | `m1-memory` | `lib/mem.sh`, `tests/test_mem.sh` |
| sohan, member two, m2 | Md. Abdullh Al Sohan | M2 Processes | `m2-process` | `lib/proc.sh`, `c/zombie_maker.c`, `c/orphan_maker.c`, `tests/test_proc.sh` |
| mahin, member three, m3 | Mosaddik Hasan Mahin | M3 CPU | `m3-cpu` | `lib/cpu.sh`, `c/cpu_burner.c`, `tests/test_cpu.sh` |
| rakibul, leader, member four, m4 | O.F.M. Rakibul Hasan | M4 Core, alerts, integration | `m4-core` | `bin/snitchd`, `lib/common.sh`, `lib/rules.sh`, `lib/notify.sh`, `lib/report.sh`, config, systemd, Makefile, `AGENTS.md`, `workflows/`, `scripts/`, `.githooks/`, `.github/`, `.claude/`, `docs/` |
| toha, member five, m5 | S.M. Toha | M5 Dashboard and tests | `m5-dashboard` | `lib/dash.sh`, `tests/run.sh`, `tests/fixtures/` |

Each member's detailed task prompts (M1-a, M1-b ...) are in your earlier Claude Code build plan. Save that file as
`docs/build-plan.md`. The AI reads the member's section from there.

## 3. Leader checklist (do once)

**A. Before anything**
1. Every laptop (Ubuntu): `sudo apt install -y git shellcheck python3 openssh-client`, plus the member's AI tool.
   `gh` (GitHub CLI) is optional; without it the AI prints the pull request link instead.
2. Ask each member for his **GitHub username** and the **email for commits**. Best: his GitHub noreply email
   (`ID+username@users.noreply.github.com`, in GitHub, Settings, Emails). Commits count on his profile only when
   that email is linked to his account.
3. Your own roster entry already has `github_user` = `rakibulx33`. You still need your commit email.

**B. GitHub**
4. The repo `rakibulx33/Snitchd` already exists. Settings, Collaborators: add the 4 members with the **Write** role.
   Each member accepts the email invite.
5. Make sure your own SSH works: `ssh -T git@github.com` should say `Hi rakibulx33!`.

**C. Scaffold (your laptop)**
6. `git clone git@github.com:rakibulx33/Snitchd.git && cd Snitchd`, copy `snitchd-team-repo-playbook.md` into it.
7. Start your AI tool and paste the **master prompt** (section 4). With Claude Code, start it as
   `SNITCHD_BOOTSTRAP=1 claude` so its guard allows this first scaffold. Other tools have no live guard, and the git
   hooks are not on yet (they turn on only after `scripts/setup-identity.sh`), so nothing blocks you.
8. Fill `roster.json`: your commit email and each member's `github_user` and `email`. Then
   `python3 scripts/gen-codeowners.py`.
9. Copy into `docs/`: `build-plan.md` (your Claude Code build plan), `contracts.md` (Part B of the full report:
   the `$PROC` rule, function outputs, CSV columns), and the two PDFs.
10. Write the **skeleton** the others depend on: `lib/common.sh` (with `PROC="${SNITCHD_PROC:-/proc}"`), a minimal
    `bin/snitchd`, and the folders. Members start only after this is on GitHub.
11. Commit everything straight to `main` (allowed only now) and push:
    `git add -A && git commit -m "core: scaffold team repo" && git push -u origin main`
12. Now turn the rules on for yourself: `scripts/setup-identity.sh m4`, then use plain `claude` (no bootstrap).
    From now on you also work on a branch (`m4-core`) and open pull requests.

**D. Protect `main`** (GitHub, Settings, Rules or Branches)
13. Require a pull request before merging, 1 approval. Require status checks **test** and **ownership**. Block force
    pushes and branch deletion.
    Do **not** turn on "Require review from Code Owners": the author owns his own files and could never approve.
    CODEOWNERS is only used to request reviews. Your own pull requests need one approval from someone else
    (for example Toha), or you use your admin bypass.

**E. Members start**
14. Send each member: `git clone git@github.com:rakibulx33/Snitchd.git && cd Snitchd`, start his AI tool, and say
    `I am <your name>` (see section 6 for the exact start prompt).

## 4. Master prompt (paste into your AI tool in step 7)

~~~~text
Read snitchd-team-repo-playbook.md in this folder.

Do section 5 of the playbook: create every file listed under "### `path`" at exactly that path, with exactly the
content in its code block. Create these empty folders with a .gitkeep file: bin, lib, c, config, systemd, docs,
tests/fixtures. Make these executable: everything in scripts/, everything in .githooks/, .claude/hooks/guard.py,
tests/run.sh.

Then check your work:
1. `bash -n` on every .sh file and on .githooks/*, `python3 -m py_compile` on every .py file, and load roster.json
   and .claude/settings.json with python3 json.
2. `python3 scripts/ownership.py resolve "member one"` must print m1, and `resolve "I am Sohan"` must print m2.
3. `make test` must pass (the placeholder runner passes with zero tests).
4. Test .claude/hooks/guard.py: pipe a fake Edit event for lib/cpu.sh with `.claude/.active_member` = m1 and confirm
   exit code 2; with m3 confirm exit code 0. Remove .claude/.active_member afterwards.

Do not push anything. Do not run git push. Do not run scripts/setup-identity.sh. Do not fill in github_user or email,
I will do it by hand. When done, list the files you created and what I must fill in next.
~~~~

## 5. Files

Create each file with exactly this content (the master prompt does it for you).

### `roster.json`

~~~~json
{
  "repo": "git@github.com:rakibulx33/Snitchd.git",
  "default_branch": "main",
  "leader": "m4",
  "shared": [
    "tests/fixtures/"
  ],
  "members": {
    "m1": {
      "name": "MD Aoulad Hossain Alif",
      "module": "M1 Memory",
      "aliases": [
        "alif",
        "aoulad",
        "member one",
        "member 1",
        "member1",
        "m1",
        "memory"
      ],
      "github_user": "TODO",
      "email": "TODO",
      "branch_prefix": "m1-",
      "branch": "m1-memory",
      "owns": [
        "lib/mem.sh",
        "tests/test_mem.sh"
      ],
      "tasks": "docs/build-plan.md  (section: M1 - Memory)"
    },
    "m2": {
      "name": "Md. Abdullh Al Sohan",
      "module": "M2 Processes",
      "aliases": [
        "sohan",
        "abdullh",
        "member two",
        "member 2",
        "member2",
        "m2",
        "processes",
        "process"
      ],
      "github_user": "TODO",
      "email": "TODO",
      "branch_prefix": "m2-",
      "branch": "m2-process",
      "owns": [
        "lib/proc.sh",
        "c/zombie_maker.c",
        "c/orphan_maker.c",
        "tests/test_proc.sh"
      ],
      "tasks": "docs/build-plan.md  (section: M2 - Processes)"
    },
    "m3": {
      "name": "Mosaddik Hasan Mahin",
      "module": "M3 CPU",
      "aliases": [
        "mahin",
        "mosaddik",
        "member three",
        "member 3",
        "member3",
        "m3",
        "cpu"
      ],
      "github_user": "TODO",
      "email": "TODO",
      "branch_prefix": "m3-",
      "branch": "m3-cpu",
      "owns": [
        "lib/cpu.sh",
        "c/cpu_burner.c",
        "tests/test_cpu.sh"
      ],
      "tasks": "docs/build-plan.md  (section: M3 - CPU)"
    },
    "m4": {
      "name": "O.F.M. Rakibul Hasan",
      "module": "M4 Core engine, alerts, integration",
      "aliases": [
        "rakibul",
        "ofm",
        "member four",
        "member 4",
        "member4",
        "m4",
        "leader",
        "group leader",
        "team lead",
        "core"
      ],
      "github_user": "rakibulx33",
      "email": "TODO",
      "branch_prefix": "m4-",
      "branch": "m4-core",
      "owns": [
        "bin/snitchd",
        "lib/common.sh",
        "lib/rules.sh",
        "lib/notify.sh",
        "lib/report.sh",
        "tests/test_rules.sh",
        "config/",
        "systemd/",
        "install.sh",
        "Makefile",
        "README.md",
        "CLAUDE.md",
        "roster.json",
        ".claude/",
        ".github/",
        ".gitignore",
        "scripts/",
        "docs/",
        "AGENTS.md",
        "GEMINI.md",
        "workflows/",
        ".githooks/"
      ],
      "tasks": "docs/build-plan.md  (section: M4 - Core engine) + leader duties"
    },
    "m5": {
      "name": "S.M. Toha",
      "module": "M5 Dashboard and tests",
      "aliases": [
        "toha",
        "sm toha",
        "member five",
        "member 5",
        "member5",
        "m5",
        "dashboard",
        "tests"
      ],
      "github_user": "TODO",
      "email": "TODO",
      "branch_prefix": "m5-",
      "branch": "m5-dashboard",
      "owns": [
        "lib/dash.sh",
        "tests/run.sh",
        "tests/fixtures/"
      ],
      "tasks": "docs/build-plan.md  (section: M5 - Dashboard and tests)"
    }
  }
}
~~~~

### `AGENTS.md`

~~~~markdown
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
- Read kernel files only through `PROC="${SNITCHD_PROC:-/proc}"`. No `ps`, `top`, `free`, `htop`, `pgrep`.
- Skip a process quietly if its `/proc/<pid>` folder disappears while reading.
- Done means: works on a fake `/proc` fixture, shellcheck is clean, tests written and passing,
  and the member can explain the code.

## 7. Leader duties (only when the active member is the leader, M4)

- `workflows/status.md` shows every branch, open pull requests, and the contribution numbers.
- The leader reviews and merges pull requests on GitHub (merge commit or rebase keeps each author's name;
  squash also credits the pull request author). Look closely at any change in `.github/`, `.githooks/`, `scripts/`.
- After the leader changes `roster.json`, run `python3 scripts/gen-codeowners.py` and commit.
~~~~

### `CLAUDE.md`

~~~~markdown
@AGENTS.md

Claude Code extras: the slash commands in `.claude/commands/` are shortcuts for the files in `workflows/`.
`.claude/hooks/guard.py` is an extra safety net. All rules are in AGENTS.md.
~~~~

### `GEMINI.md`

~~~~markdown
# Instructions for Gemini, agy and similar tools

Read `AGENTS.md` in the root of this repo now, and follow it exactly. It is the single source of truth for every
AI tool used in this team repo. The step-by-step procedures are in `workflows/`.
~~~~

### `workflows/member.md`

~~~~markdown
# Start a session as a team member

Input: what the person said about who he is (a name, an alias, or a position like "member one").

1. Run `python3 scripts/ownership.py resolve "<what he said>"`.
   - A member id (m1..m5): continue.
   - NONE or AMBIGUOUS: ask "Who are you? Tell me your name or member number." Do not guess.
2. Tell him in one line who you think he is (name and module) so he can correct you.
3. Connect GitHub: follow `workflows/ssh-setup.md`. It ends with `scripts/setup-identity.sh <id>` printing READY.
   Do not go on until you see READY. If it says WRONG ACCOUNT, stop and tell him.
4. Sync the repo: `git fetch origin`, switch to the member's `branch` from `roster.json` (create it from
   `origin/main` if it does not exist yet), then `git rebase origin/main`.
5. Read the member's `tasks` reference in the roster (his module section of `docs/build-plan.md`),
   `docs/contracts.md`, and his current files. Find out what is done and what is next.
6. Show a short plan in easy English: files, functions, tests, "done when".
   End with: "Approve? Say yes, or tell me what to change."
7. Stop and wait. After a clear "yes", work step by step. Commit each step. Run `workflows/ship.md` after each
   finished step. Do not ask again unless something unexpected comes up (a contract problem, a file that belongs
   to someone else).
~~~~

### `workflows/ssh-setup.md`

~~~~markdown
# Connect this computer to GitHub over SSH

Goal: the member can push to the team repo over SSH as himself. Explain each step in one easy sentence.
Run commands for the person where your tool allows it. Anything with a passphrase he types himself in his own
terminal (in Claude Code: type `!` before the command).

1. Check: run `scripts/ssh-check.sh`. If it prints a GitHub username, go to step 4. If it prints NO_AUTH, go on.
2. Is there a key? Run `ls ~/.ssh/*.pub`.
   - There is a `.pub` file: show it with `cat` (the `.pub` file only), go to step 3.
   - There is none: ask him to run these himself:
     `ssh-keygen -t ed25519 -C "<his roster email>"`
     `eval "$(ssh-agent -s)" && ssh-add ~/.ssh/id_ed25519`
     Wait until he says it is done. Never read or print the private key.
3. Add the public key to GitHub: show the `.pub` line, tell him to open https://github.com/settings/ssh/new, paste it,
   title it "snitchd laptop", and save. The first connection asks to trust github.com: the fingerprint must match the
   one in GitHub's documentation. Wait for "done", then run `scripts/ssh-check.sh` again.
4. Run `scripts/setup-identity.sh <id>`. It does everything else: it checks that the GitHub username equals the
   roster `github_user` for this member, sets git name and email for this repo only, turns on the team git hooks,
   points `origin` to the SSH URL, and tests access.
   - READY: good, report it in one line.
   - WRONG ACCOUNT (exit 2): stop. Say: "This computer is signed in as X, but <name> is Y."
   - TODO in roster (exit 3): stop. Ask him to tell the leader to fill his GitHub username and email in `roster.json`.
   - Cannot reach the repo (exit 4): the leader has not added him as a collaborator, or he has not accepted the invite.
5. Tip to give him: the commit email should be his GitHub noreply address (`ID+username@users.noreply.github.com`)
   so pushes are accepted when "Block command line pushes that expose my email" is on. Commits count on his GitHub
   profile only when that email is linked to his account.
~~~~

### `workflows/ship.md`

~~~~markdown
# Test, rebase, push, pull request (after the plan was approved)

1. Check the current branch starts with the member's `branch_prefix`. Never ship from `main`.
2. `git status`: everything changed must be in his own files (`owns` or `shared`). If a file belongs to someone
   else, stop and tell him.
3. Run his module test (for example `bash tests/test_mem.sh`) and then `make test`. If anything fails, fix it
   first. Never push red.
4. `git fetch origin && git rebase origin/main`. Conflicts in his own files: fix them. A conflict in someone
   else's file: stop and ask the leader.
5. Show `git log --oneline origin/main..HEAD` and `git diff --stat origin/main`. If the diff has files that were not
   in the approved plan, ask before pushing. Otherwise push without asking again.
6. `git push -u origin <branch>` (plain push, never force).
7. Pull request: if `gh` works, check `gh pr view` and create one with `gh pr create --fill --base main` if there is
   none. If `gh` is not set up, print `https://github.com/rakibulx33/Snitchd/pull/new/<branch>` for him.
8. Tell him in 3 lines: what was pushed, the branch, and the pull request link.
~~~~

### `workflows/modify.md`

~~~~markdown
# Change something in a member's part

Input: a member's name or position first, then what to change ("Alif: set the swap limit to 60").

1. Resolve the member as in `workflows/member.md` step 1. If he is not the active member, run `workflows/member.md`
   for him first (including the SSH check).
2. Read the member's current files and recent commits on his branch.
3. If the change touches another member's file, or changes a contract: do not do it. Say who owns it and what to
   ask. Stop.
4. Write a short plan for the change: what changes, which files, which tests change, how you will check it.
   End with "Approve? yes / change something". Wait.
5. After "yes": make the change in small steps, run the module test and `make test`, commit, then follow
   `workflows/ship.md`.
6. Explain the change in easy English so the member can explain it in the viva.
~~~~

### `workflows/status.md`

~~~~markdown
# Leader only: branches, pull requests, who contributed what

Only the leader (`leader` in `roster.json`) may use this. If the active member is not the leader, say so and stop.

1. `git fetch --all --prune`.
2. For each member in the roster show: branch, last commit (date and message), commits ahead of and behind
   `origin/main`, or "no branch yet".
3. `gh pr list` (if `gh` works) with the check status of each.
4. `scripts/contributions.sh origin/main` for the numbers on `main`.
5. Finish with 3 lines: who is blocked, who has not pushed yet, what the leader should review or merge next.
~~~~

### `scripts/ownership.py`

~~~~python
#!/usr/bin/env python3
"""snitchd rules engine. Used by git hooks, CI, and any AI tool (Claude Code, Codex, agy, ...).
   ownership.py resolve "<what the person said>"   -> m1..m5 | NONE | AMBIGUOUS m1 m3
   ownership.py get <id> <field>                    -> prints name, email, github_user, branch, branch_prefix ...
   ownership.py repo                                -> prints the repo URL
   ownership.py pre-commit                          -> git pre-commit check
   ownership.py pre-push                            -> git pre-push check (reads refs on stdin)
   ownership.py ci --login L --base REF --head REF [--roster FILE]"""
import json, os, re, subprocess, sys

def die(msg):
    print("snitchd rules: " + msg, file=sys.stderr)
    sys.exit(1)

def git(*a):
    return subprocess.run(["git", *a], capture_output=True, text=True).stdout.strip()

def load(path):
    try:
        return json.load(open(path))
    except Exception as e:
        die("cannot read roster (" + str(e) + ")")

def under(rel, p):
    return rel == p or (p.endswith("/") and rel.startswith(p))

def allowed_for(r, m):
    return m["owns"] + r.get("shared", [])

def violations(r, mid, files):
    allow = allowed_for(r, r["members"][mid])
    return [f for f in files if not any(under(f, p) for p in allow)]

def owner_of(r, f):
    for m in r["members"].values():
        if any(under(f, p) for p in m["owns"]):
            return m["name"]
    return "the leader"

def by_email(r, email):
    for k, m in r["members"].items():
        if m["email"].lower() == email.lower() and email.lower() != "todo":
            return k
    return None

def by_login(r, login):
    for k, m in r["members"].items():
        if m["github_user"].lower() == login.lower() and login.lower() != "todo":
            return k
    return None

def explain(r, mid, bad):
    return "; ".join(f + " (belongs to " + owner_of(r, f) + ")" for f in bad)

def main():
    a = sys.argv[1:]
    if not a:
        die(__doc__)
    cmd = a[0]
    roster_path = "roster.json"
    if "--roster" in a:
        roster_path = a[a.index("--roster") + 1]
    if cmd in ("resolve", "get", "repo", "pre-commit", "pre-push") and not os.path.exists(roster_path):
        root = git("rev-parse", "--show-toplevel")
        if root:
            roster_path = os.path.join(root, "roster.json")
    r = load(roster_path)

    if cmd == "resolve":
        text = " ".join(a[1:]).lower()
        hits = []
        for k, m in r["members"].items():
            keys = [x.lower() for x in m["aliases"]] + [m["name"].lower()]
            if any(re.search(r"(?<![a-z0-9])" + re.escape(x) + r"(?![a-z0-9])", text) for x in keys):
                hits.append(k)
        print(hits[0] if len(hits) == 1 else ("AMBIGUOUS " + " ".join(hits) if hits else "NONE"))
        return
    if cmd == "get":
        m = r["members"].get(a[1])
        if not m or a[2] not in m:
            sys.exit(1)
        v = m[a[2]]
        print(" ".join(v) if isinstance(v, list) else v)
        return
    if cmd == "repo":
        print(r["repo"])
        return

    if os.environ.get("SNITCHD_BOOTSTRAP") == "1" and cmd in ("pre-commit", "pre-push"):
        return

    if cmd == "pre-commit":
        email = git("config", "--local", "user.email")
        mid = by_email(r, email)
        if not mid:
            die("this repo's git email ('" + email + "') is not in roster.json. Run: scripts/setup-identity.sh <your id>")
        m = r["members"][mid]
        br = git("rev-parse", "--abbrev-ref", "HEAD")
        if not br.startswith(m["branch_prefix"]):
            die("you are on branch '" + br + "'. " + m["name"] + " may commit only on branches starting with '"
                + m["branch_prefix"] + "' (example: " + m["branch"] + "). Never on main.")
        files = git("diff", "--cached", "--name-only", "--no-renames").splitlines()
        bad = violations(r, mid, files)
        if bad:
            die("these files are not yours: " + explain(r, mid, bad) + ". Unstage them (git restore --staged <file>) "
                "and ask the owner or open a GitHub issue.")
        return

    if cmd == "pre-push":
        email = git("config", "--local", "user.email")
        mid = by_email(r, email)
        if not mid:
            die("git email '" + email + "' is not in roster.json. Run: scripts/setup-identity.sh <your id>")
        m = r["members"][mid]
        for line in sys.stdin:
            parts = line.split()
            if len(parts) != 4:
                continue
            lref, lsha, rref, rsha = parts
            if set(lsha) == {"0"}:
                die("deleting remote branches is not allowed.")
            if rref in ("refs/heads/main", "refs/heads/master"):
                die("never push to main. Push your own branch; the leader merges the pull request.")
            if not rref.startswith("refs/heads/" + m["branch_prefix"]):
                die(m["name"] + " may push only branches starting with '" + m["branch_prefix"] + "' (you tried " + rref + ").")
            if set(rsha) != {"0"}:
                ok = subprocess.run(["git", "merge-base", "--is-ancestor", rsha, lsha]).returncode == 0
                if not ok:
                    die("this push would rewrite history (or the remote has newer commits). No force push. "
                        "Run: git fetch origin && git rebase origin/" + rref.split("/")[-1] + " ... or ask the leader.")
        return

    if cmd == "ci":
        login = a[a.index("--login") + 1]
        base = a[a.index("--base") + 1]
        head = a[a.index("--head") + 1]
        mid = by_login(r, login)
        if not mid:
            die("pull request author '" + login + "' is not in roster.json")
        m = r["members"][mid]
        files = git("diff", "--name-only", "--no-renames", base + "..." + head).splitlines()
        bad = violations(r, mid, files)
        errs = []
        if bad:
            errs.append("files outside " + m["name"] + "'s part: " + explain(r, mid, bad))
        emails = set(git("log", "--no-merges", "--format=%ae", base + ".." + head).splitlines())
        wrong = [e for e in emails if e.lower() != m["email"].lower()]
        if wrong:
            errs.append("commit email(s) " + ", ".join(sorted(wrong)) + " do not match the roster email for " + m["name"])
        if errs:
            die(" | ".join(errs))
        print("ownership ok: " + m["name"] + " changed " + str(len(files)) + " file(s), all inside his part")
        return
    die("unknown command " + cmd)

main()
~~~~

### `scripts/setup-identity.sh`

~~~~bash
#!/usr/bin/env bash
# Usage: scripts/setup-identity.sh m1   (m1..m5)
# Checks that this computer's GitHub SSH login belongs to that member, then sets his git name and email
# for THIS repo only, turns on the team git hooks, and checks the remote.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
mid="${1:-}"
[ -n "$mid" ] || { echo "usage: scripts/setup-identity.sh m1..m5" >&2; exit 1; }
get() { python3 scripts/ownership.py get "$mid" "$1"; }
name=$(get name) || { echo "unknown member id: $mid" >&2; exit 1; }
email=$(get email); gh_user=$(get github_user); repo=$(python3 scripts/ownership.py repo)
if [ "$email" = "TODO" ] || [ "$gh_user" = "TODO" ]; then
  echo "roster.json still has TODO for $name. Ask the leader to fill github_user and email." >&2; exit 3
fi
user=$(scripts/ssh-check.sh) || { echo "SSH to GitHub is not ready. Follow workflows/ssh-setup.md steps 1 to 3." >&2; exit 1; }
if [ "${user,,}" != "${gh_user,,}" ]; then
  echo "WRONG ACCOUNT: this computer is signed in to GitHub as '$user', but $name is '$gh_user'. Stop." >&2; exit 2
fi
git config --local user.name "$name"
git config --local user.email "$email"
git config --local core.hooksPath .githooks
mkdir -p .claude && echo "$mid" > .claude/.active_member
url=$(git remote get-url origin 2>/dev/null || true)
case "$url" in
  git@github.com:*) ;;
  *) git remote set-url origin "$repo" 2>/dev/null || git remote add origin "$repo" ;;
esac
if ! git ls-remote origin HEAD >/dev/null 2>&1; then
  echo "Cannot reach the repo. The leader must add you as a collaborator and you must accept the invite." >&2; exit 4
fi
echo "READY: $name ($mid), GitHub user $user, email $email, team git hooks on."
~~~~

### `scripts/ssh-check.sh`

~~~~bash
#!/usr/bin/env bash
# Prints the GitHub username this computer's SSH key logs in as. Exit 1 if not logged in.
out=$(ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new -T git@github.com 2>&1)
user=$(printf '%s' "$out" | sed -n 's/^Hi \([^!]*\)!.*/\1/p')
if [ -n "$user" ]; then echo "$user"; exit 0; fi
echo "NO_AUTH: $out" >&2
exit 1
~~~~

### `scripts/contributions.sh`

~~~~bash
#!/usr/bin/env bash
# Who contributed what. Usage: scripts/contributions.sh [ref]   (default origin/main)
set -uo pipefail
ref="${1:-origin/main}"
echo "== Commits per author ($ref) =="
git shortlog -sne "$ref"
echo
echo "== Lines added / removed per author =="
git log "$ref" --format='AUTHOR:%an' --numstat | awk '
  /^AUTHOR:/ { a = substr($0, 8); next }
  NF == 3 && $1 != "-" { add[a] += $1; del[a] += $2 }
  END { for (a in add) printf "%-32s +%d  -%d\n", a, add[a], del[a] }' | sort
echo
echo "== Last commit per author =="
git log "$ref" --format='%an|%ad|%s' --date=short | awk -F'|' '!seen[$1]++ { printf "%-32s %s  %s\n", $1, $2, $3 }'
~~~~

### `scripts/gen-codeowners.py`

~~~~python
#!/usr/bin/env python3
"""Builds .github/CODEOWNERS from roster.json so GitHub asks the right owner to review."""
import json
r = json.load(open("roster.json"))
lines = ["# generated by scripts/gen-codeowners.py - edit roster.json, not this file"]
for m in r["members"].values():
    for p in m["owns"]:
        lines.append("/%s @%s" % (p, m["github_user"]))
open(".github/CODEOWNERS", "w").write("\n".join(lines) + "\n")
print("wrote .github/CODEOWNERS")
~~~~

### `.githooks/pre-commit`

~~~~bash
#!/usr/bin/env bash
exec python3 "$(git rev-parse --show-toplevel)/scripts/ownership.py" pre-commit
~~~~

### `.githooks/pre-push`

~~~~bash
#!/usr/bin/env bash
exec python3 "$(git rev-parse --show-toplevel)/scripts/ownership.py" pre-push
~~~~

### `.github/workflows/ci.yml`

~~~~yaml
name: ci
on:
  pull_request:
  push:
    branches: [main]
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Shellcheck
        run: shellcheck -x bin/snitchd lib/*.sh || true
      - name: Tests
        run: make test
  ownership:
    if: github.event_name == 'pull_request'
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      - name: Take the rules from the target branch, not from the pull request
        run: |
          git show "origin/${{ github.base_ref }}:roster.json" > /tmp/roster.json
          git show "origin/${{ github.base_ref }}:scripts/ownership.py" > /tmp/ownership.py
      - name: Check that the author only changed his own part
        run: |
          python3 /tmp/ownership.py ci --roster /tmp/roster.json \
            --login "${{ github.event.pull_request.user.login }}" \
            --base "origin/${{ github.base_ref }}" --head HEAD
~~~~

### `.github/PULL_REQUEST_TEMPLATE.md`

~~~~markdown
## Whose part is this?
Member / module:

## What did you build or change?
(2 to 4 lines, easy words)

## How did you test it?
- [ ] `make test` passes
- [ ] I can explain every line (viva)

## Did you change a contract (function name, output format, CSV column)?
- [ ] No
- [ ] Yes, and the team agreed (link the issue)
~~~~

### `.claude/settings.json`

~~~~json
{
  "permissions": {
    "allow": [
      "Bash(git status:*)",
      "Bash(git diff:*)",
      "Bash(git log:*)",
      "Bash(git add:*)",
      "Bash(git commit:*)",
      "Bash(git push:*)",
      "Bash(git fetch:*)",
      "Bash(git rebase:*)",
      "Bash(git switch:*)",
      "Bash(git branch:*)",
      "Bash(git config --local:*)",
      "Bash(git remote:*)",
      "Bash(git ls-remote:*)",
      "Bash(make:*)",
      "Bash(bash tests/:*)",
      "Bash(shellcheck:*)",
      "Bash(scripts/ssh-check.sh)",
      "Bash(scripts/contributions.sh:*)",
      "Bash(ssh -T git@github.com)",
      "Bash(gh pr create:*)",
      "Bash(gh pr list:*)",
      "Bash(gh pr view:*)",
      "Bash(gh pr checks:*)",
      "Bash(scripts/setup-identity.sh:*)",
      "Bash(python3 scripts/ownership.py:*)"
    ],
    "deny": [
      "Bash(git push --force:*)",
      "Bash(git push -f:*)",
      "Bash(sudo:*)",
      "Bash(rm -rf:*)",
      "Read(.env)",
      "Read(**/snitchd.conf)"
    ]
  },
  "hooks": {
    "SessionStart": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "rm -f \"$CLAUDE_PROJECT_DIR/.claude/.active_member\"; echo 'snitchd team repo. Nobody is identified yet. Ask who is working (name or member number) and follow CLAUDE.md.'"
          }
        ]
      }
    ],
    "PreToolUse": [
      {
        "matcher": "Bash|Read|Grep|Glob|Edit|Write|MultiEdit|NotebookEdit",
        "hooks": [
          {
            "type": "command",
            "command": "python3 \"$CLAUDE_PROJECT_DIR/.claude/hooks/guard.py\""
          }
        ]
      }
    ]
  }
}
~~~~

### `.claude/hooks/guard.py`

~~~~python
#!/usr/bin/env python3
"""snitchd guard: PreToolUse hook. Exit 2 = block (message goes back to Claude).
Best-effort safety net. The real rules are in CLAUDE.md and GitHub branch protection."""
import json, os, re, subprocess, sys

if os.environ.get("SNITCHD_BOOTSTRAP") == "1":      # leader's first scaffold only
    sys.exit(0)

def block(msg):
    print("snitchd guard: " + msg, file=sys.stderr)
    sys.exit(2)

try:
    data = json.load(sys.stdin)
except Exception:
    sys.exit(0)

proj = os.environ.get("CLAUDE_PROJECT_DIR") or data.get("cwd") or os.getcwd()
try:
    roster = json.load(open(os.path.join(proj, "roster.json")))
except Exception:
    block("roster.json is missing or broken. Ask the leader (Rakibul).")

state = os.path.join(proj, ".claude", ".active_member")
active = open(state).read().strip() if os.path.exists(state) else ""
me = roster["members"].get(active)
tool = data.get("tool_name", "")
ti = data.get("tool_input") or {}

def git(*a):
    r = subprocess.run(["git", "-C", proj, *a], capture_output=True, text=True)
    return r.stdout.strip()

def private_ssh_path(text):
    for tok in re.findall(r"\S*\.ssh/\S*", text):
        t = tok.strip("'\"`;,)")
        if not (t.endswith(".pub") or t.endswith("known_hosts") or t.endswith("/config") or t.endswith(".ssh/")):
            return t
    return None

# ---- never touch private keys -------------------------------------------------
if tool in ("Read", "Grep", "Glob"):
    bad = private_ssh_path(json.dumps(ti))
    if bad:
        block("do not read SSH private keys (" + bad + "). Only the .pub file may be shown.")

# ---- file edits: only inside your own files ----------------------------------
if tool in ("Edit", "Write", "MultiEdit", "NotebookEdit"):
    path = ti.get("file_path") or ti.get("notebook_path") or ""
    rel = os.path.relpath(os.path.realpath(path), os.path.realpath(proj)) if path else ""
    if rel.startswith(".."):
        block("editing files outside this repository is not allowed: " + path)
    if not me:
        block("no active member. Ask the person who they are, then run /member <name>.")
    allowed = me["owns"] + roster.get("shared", [])
    if any(rel == p or (p.endswith("/") and rel.startswith(p)) for p in allowed):
        sys.exit(0)
    owner = next((m["name"] for m in roster["members"].values()
                  if any(rel == p or (p.endswith("/") and rel.startswith(p)) for p in m["owns"])), "the leader")
    block(rel + " belongs to " + owner + ", not " + me["name"] + ". "
          "Do not edit it. Tell the member to ask the owner, or open a GitHub issue.")

# ---- shell commands -------------------------------------------------------------
if tool == "Bash":
    cmd = ti.get("command", "")
    chained = re.search(r"[;&|`]|\$\(", cmd)
    bad = private_ssh_path(cmd)
    if bad and (chained or not re.match(r"\s*(ssh-keygen|ssh-add|ssh)\b", cmd)):
        block("do not read SSH private keys (" + bad + "). Only the .pub file may be shown.")

    if re.search(r"git\s+config\s+--global\b.*\buser\.(name|email)", cmd):
        block("set git name/email only for this repo (git config --local), never --global.")

    if re.search(r"\bgh\s+pr\s+merge\b", cmd) and active != roster.get("leader"):
        block("only the leader merges pull requests.")

    is_push = re.search(r"\bgit\b[^;&|]*\bpush\b", cmd)
    is_commit = re.search(r"\bgit\b[^;&|]*\bcommit\b", cmd)
    if is_push or is_commit:
        if re.search(r"--no-verify|--force|--force-with-lease|--delete|--mirror|--author|\s-f\b|\s\+\S", cmd):
            block("that git option is not allowed (no force, no --no-verify, no --author).")
        if not me:
            block("no active member. Run /member <name> first.")
        br = git("rev-parse", "--abbrev-ref", "HEAD")
        if not br.startswith(me["branch_prefix"]):
            block("you are on branch '" + br + "'. " + me["name"] + " may commit and push only on branches "
                  "starting with '" + me["branch_prefix"] + "' (example: " + me["branch"] + "). Never main.")
        if is_push and re.search(r"\b(main|master)\b", cmd):
            block("never push to main. Push your own branch; the leader merges the pull request.")
        if is_commit:
            em = git("config", "--local", "user.email")
            if em.lower() != me["email"].lower():
                block("git email in this repo is '" + em + "' but the roster says '" + me["email"] + "'. Run /ssh-setup.")

sys.exit(0)
~~~~

### `.claude/commands/member.md`

~~~~markdown
---
description: Start a work session as a team member (name, alias, or position like member one)
argument-hint: <name or position>
---

Follow `workflows/member.md` exactly (and the rules in AGENTS.md).
Input from the person: **$ARGUMENTS**
~~~~

### `.claude/commands/ssh-setup.md`

~~~~markdown
---
description: Connect this computer to GitHub over SSH and set the member's git identity
---

Follow `workflows/ssh-setup.md` exactly (and the rules in AGENTS.md).
~~~~

### `.claude/commands/ship.md`

~~~~markdown
---
description: Test, rebase, push the member's branch, open or update the pull request
---

Follow `workflows/ship.md` exactly (and the rules in AGENTS.md).
~~~~

### `.claude/commands/modify.md`

~~~~markdown
---
description: Change something in a member's own part (name first, then the change)
argument-hint: <name> <what to change>
---

Follow `workflows/modify.md` exactly (and the rules in AGENTS.md).
Input from the person: **$ARGUMENTS**
~~~~

### `.claude/commands/status.md`

~~~~markdown
---
description: Leader only: branches, pull requests, contributions
---

Follow `workflows/status.md` exactly (and the rules in AGENTS.md).
~~~~

### `.gitignore`

~~~~text
.claude/.active_member
.claude/settings.local.json
.env
config/snitchd.conf
*.swp
state/
~~~~

### `Makefile`

~~~~makefile
.PHONY: test lint contributions
test:
	@bash tests/run.sh
lint:
	@shellcheck -x bin/snitchd lib/*.sh
contributions:
	@scripts/contributions.sh
~~~~

### `tests/run.sh`

~~~~bash
#!/usr/bin/env bash
# Placeholder runner (M5 will replace this). Passes while there are no tests yet.
set -uo pipefail
cd "$(dirname "$0")" || exit 1
fail=0; ran=0
for t in test_*.sh; do
  [ -e "$t" ] || continue
  ran=$((ran+1))
  if bash "$t"; then echo "PASS $t"; else echo "FAIL $t"; fail=$((fail+1)); fi
done
echo "ran $ran test file(s), $fail failed"
exit $fail
~~~~


## 6. Using Codex, agy, Claude Code (or another tool)

The member picks any tool he likes. All of them follow the same files.

| Tool | How it gets the rules |
|---|---|
| Claude Code | reads `CLAUDE.md`, which imports `AGENTS.md`. Slash commands `/member`, `/ssh-setup`, `/ship`, `/modify` work. |
| Codex | reads `AGENTS.md` by itself. |
| Gemini CLI | reads `GEMINI.md`, which tells it to read `AGENTS.md`. |
| agy and any other tool | I am not sure which instruction file it loads automatically. If it does not mention the rules, use the start prompt below. It works everywhere. |

**Start prompt (works in any tool; replace the name):**

~~~~text
Read AGENTS.md in this repo and follow it exactly. I am Alif (member one). Follow workflows/member.md for me:
find me in roster.json, connect GitHub over SSH, make sure the GitHub account is mine, show me the plan for my part,
and wait for my yes before writing code. Then build my part and push my branch.
~~~~

**Tool settings that help:**
- Let the tool run `git`, `make`, `bash tests/...`, `scripts/...` and `ssh -T git@github.com` without asking every time,
  but keep asking before anything else (installs, `sudo`, deleting files). Use the tool's own approval setting.
- Passphrases: the member types them in his own terminal, never in the chat.
- The plan approval is a rule in `AGENTS.md`. The tool should still wait for "yes" even if its own approval mode is loose.

## 7. What a member does

~~~~text
You:     I am Alif                      (or: member one / m1 / Alif here)   [or the start prompt above]
AI:      Hi Alif, M1 Memory. Checking GitHub over SSH...
         [first time only] Run this in your own terminal:  ssh-keygen -t ed25519 -C "..."
         Here is your PUBLIC key. Paste it at github.com/settings/ssh/new, then tell me "done".
         READY: signed in as <your GitHub user>. Commits will be made as you. Team git hooks are on.
         Here is the plan for M1: files, functions, tests, done-when.   Approve?
You:     yes
AI:      [writes code in small steps, runs tests, commits as you, pushes branch m1-memory]
         Pushed. Pull request: https://github.com/rakibulx33/Snitchd/pull/new/m1-memory
         Here is what each function does, in easy words (for the viva).
~~~~

Next day, or to change something: `Alif: change the swap limit to 60`. Same loop: short plan, "yes", small commits, push.

Rules every member must know:
- The AI edits only **your** files. Another member's file is blocked (git hook locally, CI on the pull request).
- You never push to `main`. Your branch becomes a pull request, and the leader merges it.
- You must be able to explain every line (viva). Ask the AI "explain this function" before the viva.
- Private SSH keys are never shown to the AI. Only the `.pub` file.

## 8. Leader daily work

- Start your tool, say `leader`, then follow `workflows/status.md` (`/status` in Claude Code): branches, open pull
  requests, who has not pushed, contribution numbers.
- Review each pull request on GitHub, then merge with **Create a merge commit** or **Rebase and merge** (both keep each
  member as author; squash also credits the pull request author).
- Change team rules by editing `AGENTS.md`, `workflows/` or `roster.json` on your branch, then open a pull request.
  Run `python3 scripts/gen-codeowners.py` after roster changes.
- Show the teacher who did what: GitHub, Insights, Contributors, or `make contributions` (commits and lines per author).

## 9. Why commits show on each member's profile

1. The commit **email** is linked to his GitHub account. `scripts/setup-identity.sh` sets it from `roster.json`
   for this repo only.
2. The commit is on the **default branch**. That happens when you merge his pull request.
3. The repo is not a fork, and he is a collaborator.

Before the first merge his work is visible as commits on his branch and in the pull request.

## 10. Troubleshooting

| Problem | Fix |
|---|---|
| `Permission denied (publickey)` | The public key is not added to GitHub, or ssh-agent has no key: `ssh-add ~/.ssh/id_ed25519`, then `scripts/setup-identity.sh <id>`. |
| `Repository not found` on clone or push | The leader did not add him as collaborator, or he did not accept the invite. |
| `GH007: push would publish a private email` | Use the noreply email in `roster.json`, then run `scripts/setup-identity.sh <id>`. |
| `WRONG ACCOUNT` | Another GitHub account's key is loaded. Use the right key, or start again as the right person. |
| `snitchd rules: these files are not yours` | Correct behaviour. Ask the owner, or open an issue. `git restore --staged <file>` to unstage. |
| `snitchd rules: ... not in roster.json` (git email) | Run `scripts/setup-identity.sh <id>` so the repo email matches the roster. |
| CI job `ownership` fails | The pull request changes someone else's file, or a commit has a different email. Fix the commits, do not edit the rules. |
| Push rejected (not fast-forward) | `git fetch origin && git rebase origin/main`, then ship again. Never force push. |
| The AI tool ignores the rules | Use the start prompt in section 6. Git hooks and CI still protect the repo. |
| Two people need the same file | Do not both edit. Put the request in a GitHub issue; the owner (or leader) decides. |

## 11. What you still need to provide

- Your commit email, and each member's GitHub username and commit email (the `TODO` values in `roster.json`).
- `docs/build-plan.md`, `docs/contracts.md` and the two PDFs.
- Your decision if the member numbers should differ from my assumption: M1 = Alif, M2 = Sohan, M3 = Mahin, M4 = you, M5 = Toha.
