#!/usr/bin/env bash
# Prints the GitHub username this computer's SSH key logs in as. Exit 1 if not logged in.
out=$(ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new -T git@github.com 2>&1)
user=$(printf '%s' "$out" | sed -n 's/^Hi \([^!]*\)!.*/\1/p')
if [ -n "$user" ]; then echo "$user"; exit 0; fi
echo "NO_AUTH: $out" >&2
exit 1
