#!/usr/bin/env bash

set -euo pipefail

TARGET_DIR="${1:-}"

[ -n "$TARGET_DIR" ] || { echo "usage: bash bootstrap.sh /path/to/target-repo"; exit 1; }
[ -d "$TARGET_DIR" ] || { echo "target repo not found: $TARGET_DIR"; exit 1; }

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

mkdir -p "${TARGET_DIR}/.ralph-loop/templates"
cp "${SCRIPT_DIR}/run.sh" "${TARGET_DIR}/.ralph-loop/run.sh"
cp "${SCRIPT_DIR}/verify-git-changes.sh" "${TARGET_DIR}/.ralph-loop/verify-git-changes.sh"
cp "${SCRIPT_DIR}/templates/review-contract.md" "${TARGET_DIR}/.ralph-loop/templates/review-contract.md"
cp "${SCRIPT_DIR}/templates/task-template.md" "${TARGET_DIR}/.ralph-loop/templates/task-template.md"
cp "${SCRIPT_DIR}/templates/AGENTS.md" "${TARGET_DIR}/.ralph-loop/templates/AGENTS.md"

if [ ! -f "${TARGET_DIR}/.ralph-loop/verify-project.sh" ]; then
  cat > "${TARGET_DIR}/.ralph-loop/verify-project.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

bash ./.ralph-loop/verify-git-changes.sh
echo "Replace .ralph-loop/verify-project.sh with project-specific checks."
EOF
fi

if [ ! -f "${TARGET_DIR}/AGENTS.md" ]; then
  cp "${SCRIPT_DIR}/templates/AGENTS.md" "${TARGET_DIR}/AGENTS.md"
fi

chmod +x "${TARGET_DIR}/.ralph-loop/run.sh"
chmod +x "${TARGET_DIR}/.ralph-loop/verify-git-changes.sh"
chmod +x "${TARGET_DIR}/.ralph-loop/verify-project.sh"

printf 'installed .ralph-loop into %s\n' "$TARGET_DIR"
