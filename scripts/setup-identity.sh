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
