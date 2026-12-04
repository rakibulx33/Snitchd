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
