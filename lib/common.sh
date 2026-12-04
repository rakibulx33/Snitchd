#!/usr/bin/env bash
# snitchd shared helpers (M4). Sourced by bin/snitchd and every lib/*.sh. Do not run directly.
set -uo pipefail

# Contract 5.1: every module reads kernel files through $PROC, never a hard-coded /proc.
PROC="${SNITCHD_PROC:-/proc}"
STATE_DIR="${SNITCHD_STATE:-$HOME/.local/state/snitchd}"
CONFIG_FILE="${SNITCHD_CONFIG:-$HOME/.config/snitchd/snitchd.conf}"

die() { echo "snitchd: $*" >&2; exit 1; }
