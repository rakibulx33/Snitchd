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
