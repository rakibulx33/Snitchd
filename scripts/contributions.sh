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
