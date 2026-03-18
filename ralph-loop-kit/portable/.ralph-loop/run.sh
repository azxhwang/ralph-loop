#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
STATE_DIR="${ROOT_DIR}/.ralph"
KIT_DIR="${ROOT_DIR}/.ralph-loop"
LOG_DIR="${STATE_DIR}/logs"
PROMPT_DIR="${STATE_DIR}/prompts"

AGENT="codex"
REVIEWER="claude"
TASK_PATH=""
REQUIREMENTS_TEXT=""
REQUIREMENTS_FILE=""
VERIFY_COMMAND=""
MAX_ITERATIONS="6"

usage() {
  cat <<'EOF'
Usage:
  bash .ralph-loop/run.sh \
    --agent codex|claude \
    --reviewer codex|claude \
    --task path/to/spec.md \
    --requirements "extra constraints" \
    --verify-command "./.ralph-loop/verify-project.sh" \
    --max-iterations 6
EOF
}

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "missing command: $1"
}

run_agent() {
  local agent="$1"
  local prompt_file="$2"
  local log_file="$3"

  case "$agent" in
    codex)
      require_cmd codex
      codex exec \
        -C "$ROOT_DIR" \
        -c approval_policy=\"never\" \
        --sandbox workspace-write \
        "$(cat "$prompt_file")" | tee "$log_file"
      ;;
    claude)
      require_cmd claude
      claude -p \
        --dangerously-skip-permissions \
        --output-format text \
        --max-turns 20 \
        "$(cat "$prompt_file")" | tee "$log_file"
      ;;
    *)
      die "unsupported agent: $agent"
      ;;
  esac
}

write_worker_prompt() {
  local prompt_file="$1"

  cat >"$prompt_file" <<EOF
You are the WORKER in a Ralph Loop running inside a Git repository.

Fresh context only. Persist all memory through files in ${STATE_DIR}.

Required reads:
1. ${STATE_DIR}/task.md
2. ${STATE_DIR}/owner-requirements.md
3. ${STATE_DIR}/plan.md if it exists
4. ${STATE_DIR}/review-feedback.txt if it exists
5. ${KIT_DIR}/templates/review-contract.md
6. Inspect the repository before editing

Repository root: ${ROOT_DIR}
Verification command: ${VERIFY_COMMAND}

Rules:
- This is a single iteration only.
- Do not ask the user questions.
- Prioritize the latest reviewer feedback first.
- Make real repository changes, not just notes.
- Update ${STATE_DIR}/plan.md with remaining work.
- Append a short iteration note to ${STATE_DIR}/progress.md.
- Write a concise result summary to ${STATE_DIR}/work-summary.txt.
- Run ${VERIFY_COMMAND} before claiming completion.
- Create ${STATE_DIR}/work-complete.txt only if the requested task is actually complete and verification passes.
- End after one iteration of work.
EOF
}

write_reviewer_prompt() {
  local prompt_file="$1"

  cat >"$prompt_file" <<EOF
You are the REVIEWER in a Ralph Loop running inside a Git repository.

Fresh context only. Review based on repository state, not on intent.

Required reads:
1. ${STATE_DIR}/task.md
2. ${STATE_DIR}/owner-requirements.md
3. ${STATE_DIR}/plan.md if it exists
4. ${STATE_DIR}/work-summary.txt
5. ${STATE_DIR}/verification.txt
6. ${KIT_DIR}/templates/review-contract.md
7. Inspect actual changed files

Repository root: ${ROOT_DIR}
Verification command: ${VERIFY_COMMAND}

You must re-run:
  ${VERIFY_COMMAND}

Decision rule:
- Write SHIP to ${STATE_DIR}/review-result.txt only if the task is complete, verification passes, and the implementation matches the requirements.
- Otherwise write REVISE to ${STATE_DIR}/review-result.txt and write concrete next-step feedback to ${STATE_DIR}/review-feedback.txt.

Be strict:
- Reject partial implementations.
- Reject failing verification.
- Reject scope drift.
- Reject "done in spirit but not in repo" results.
EOF
}

parse_args() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --agent)
        AGENT="${2:-}"
        shift 2
        ;;
      --reviewer)
        REVIEWER="${2:-}"
        shift 2
        ;;
      --task)
        TASK_PATH="${2:-}"
        shift 2
        ;;
      --requirements)
        REQUIREMENTS_TEXT="${2:-}"
        shift 2
        ;;
      --requirements-file)
        REQUIREMENTS_FILE="${2:-}"
        shift 2
        ;;
      --verify-command)
        VERIFY_COMMAND="${2:-}"
        shift 2
        ;;
      --max-iterations)
        MAX_ITERATIONS="${2:-}"
        shift 2
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        die "unknown arg: $1"
        ;;
    esac
  done
}

prepare_state() {
  [ -n "$TASK_PATH" ] || die "--task is required"
  [ -f "$TASK_PATH" ] || die "task file not found: $TASK_PATH"
  [ -n "$VERIFY_COMMAND" ] || die "--verify-command is required"
  mkdir -p "$STATE_DIR" "$LOG_DIR" "$PROMPT_DIR"
  cp "$TASK_PATH" "${STATE_DIR}/task.md"

  if [ -n "$REQUIREMENTS_FILE" ]; then
    [ -f "$REQUIREMENTS_FILE" ] || die "requirements file not found: $REQUIREMENTS_FILE"
    cp "$REQUIREMENTS_FILE" "${STATE_DIR}/owner-requirements.md"
  else
    printf '%s\n' "${REQUIREMENTS_TEXT:-No extra owner requirements provided.}" > "${STATE_DIR}/owner-requirements.md"
  fi

  : > "${STATE_DIR}/progress.md"
  : > "${STATE_DIR}/work-summary.txt"
  : > "${STATE_DIR}/review-feedback.txt"
  : > "${STATE_DIR}/review-result.txt"
  rm -f "${STATE_DIR}/work-complete.txt"
  git status --porcelain=v1 > "${STATE_DIR}/baseline-status.txt" || true

  cat > "${STATE_DIR}/plan.md" <<'EOF'
- Read the task and owner requirements
- Inspect the codebase and identify the smallest valid delivery slice
- Implement the slice in repository files
- Run project verification
- Ask reviewer to decide SHIP or REVISE
EOF
}

main() {
  parse_args "$@"
  prepare_state

  local iter=1
  while [ "$iter" -le "$MAX_ITERATIONS" ]; do
    printf '%s\n' "$iter" > "${STATE_DIR}/iteration.txt"
    printf '\n[%s] iteration %s start\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$iter" | tee -a "${STATE_DIR}/progress.md"

    local worker_prompt="${PROMPT_DIR}/worker-${iter}.md"
    local worker_log="${LOG_DIR}/worker-${iter}.log"
    write_worker_prompt "$worker_prompt"
    run_agent "$AGENT" "$worker_prompt" "$worker_log"

    if bash -lc "$VERIFY_COMMAND" > "${STATE_DIR}/verification.txt" 2>&1; then
      :
    else
      printf 'verification failed after worker iteration %s\n' "$iter" >> "${STATE_DIR}/review-feedback.txt"
      cat "${STATE_DIR}/verification.txt" >> "${STATE_DIR}/review-feedback.txt"
      printf '\n' >> "${STATE_DIR}/review-feedback.txt"
    fi

    local reviewer_prompt="${PROMPT_DIR}/reviewer-${iter}.md"
    local reviewer_log="${LOG_DIR}/reviewer-${iter}.log"
    write_reviewer_prompt "$reviewer_prompt"
    run_agent "$REVIEWER" "$reviewer_prompt" "$reviewer_log"

    if [ -f "${STATE_DIR}/review-result.txt" ] && grep -qx 'SHIP' "${STATE_DIR}/review-result.txt"; then
      if bash -lc "$VERIFY_COMMAND" >/dev/null 2>&1; then
        printf 'SHIP\n'
        exit 0
      fi
      printf 'reviewer said SHIP but verification still fails\n' >> "${STATE_DIR}/review-feedback.txt"
    fi

    iter=$((iter + 1))
  done

  printf 'max iterations reached without SHIP\n' >&2
  exit 1
}

main "$@"
