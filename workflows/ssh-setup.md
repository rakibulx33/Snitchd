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
