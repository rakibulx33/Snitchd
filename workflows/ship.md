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
