# Leader only: branches, pull requests, who contributed what

Only the leader (`leader` in `roster.json`) may use this. If the active member is not the leader, say so and stop.

1. `git fetch --all --prune`.
2. For each member in the roster show: branch, last commit (date and message), commits ahead of and behind
   `origin/main`, or "no branch yet".
3. `gh pr list` (if `gh` works) with the check status of each.
4. `scripts/contributions.sh origin/main` for the numbers on `main`.
5. Finish with 3 lines: who is blocked, who has not pushed yet, what the leader should review or merge next.
