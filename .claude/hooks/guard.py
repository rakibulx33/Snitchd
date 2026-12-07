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
    # after "cd ~/.ssh" a key can be read by its bare name, so do not allow going in at all
    if re.search(r"\b(cd|pushd)\s+[^;&|]*\.ssh\b", cmd):
        block("do not change into the .ssh folder. Show only the .pub file by its full path.")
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
