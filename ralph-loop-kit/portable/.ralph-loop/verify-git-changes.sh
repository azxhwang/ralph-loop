#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
STATE_DIR="${ROOT_DIR}/.ralph"

[ -d "$STATE_DIR" ] || { echo "missing .ralph state directory"; exit 1; }
[ -f "${STATE_DIR}/baseline-status.txt" ] || { echo "missing baseline-status.txt"; exit 1; }

cd "$ROOT_DIR"

if rg -n '^(<<<<<<<|=======|>>>>>>>)' . --glob '!*.log' --glob '!.ralph/**' >/dev/null 2>&1; then
  echo "merge conflict markers found"
  exit 1
fi

baseline_status="$(cat "${STATE_DIR}/baseline-status.txt")"
current_status="$(git status --porcelain=v1 || true)"
delta_status="$(comm -13 <(printf '%s\n' "$baseline_status" | sort) <(printf '%s\n' "$current_status" | sort) || true)"

if [ -z "$(printf '%s\n' "$delta_status" | sed '/^$/d')" ]; then
  echo "no repository delta detected since loop start"
  exit 1
fi

if [ ! -s "${STATE_DIR}/work-summary.txt" ]; then
  echo "missing work-summary.txt"
  exit 1
fi

printf 'baseline verifier passed\n'
