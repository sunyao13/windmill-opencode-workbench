#!/usr/bin/env bash
set -euo pipefail

: "${REPO_URL:?REPO_URL is required}"
: "${PROMPT:?PROMPT is required}"

REPO_NAME="${REPO_NAME:-$(basename "${REPO_URL%.git}")}"
BASE_BRANCH="${BASE_BRANCH:-main}"
WORK_BRANCH="${WORK_BRANCH:-ai/windmill-$(date +%Y%m%d-%H%M%S)}"
MODEL="${MODEL:-}"
AGENT="${AGENT:-}"
AUTO_COMMIT="${AUTO_COMMIT:-false}"
AUTO_PUSH="${AUTO_PUSH:-false}"
GIT_USER_NAME="${GIT_USER_NAME:-windmill-opencode}"
GIT_USER_EMAIL="${GIT_USER_EMAIL:-windmill-opencode@example.local}"
REPOS_ROOT="${REPOS_ROOT:-/workspace/repos}"
PROJECT_DIR="${REPOS_ROOT}/${REPO_NAME}"

mkdir -p "${REPOS_ROOT}"

if [[ ! -d "${PROJECT_DIR}/.git" ]]; then
  git clone "${REPO_URL}" "${PROJECT_DIR}"
fi

cd "${PROJECT_DIR}"
git remote set-url origin "${REPO_URL}"
git fetch origin --prune
git checkout "${BASE_BRANCH}"
git pull --ff-only origin "${BASE_BRANCH}"
git checkout -B "${WORK_BRANCH}"

git config user.name "${GIT_USER_NAME}"
git config user.email "${GIT_USER_EMAIL}"

cmd=(opencode run --dir "${PROJECT_DIR}" --title "${WORK_BRANCH}")
if [[ -n "${MODEL}" ]]; then
  cmd+=(--model "${MODEL}")
fi
if [[ -n "${AGENT}" ]]; then
  cmd+=(--agent "${AGENT}")
fi
cmd+=("${PROMPT}")

echo "Running: ${cmd[*]}"
"${cmd[@]}"

echo
echo "Git status after OpenCode:"
git status --short

if [[ "${AUTO_COMMIT}" == "true" ]]; then
  if [[ -n "$(git status --porcelain)" ]]; then
    git add -A
    git commit -m "${COMMIT_MESSAGE:-chore: apply OpenCode task}"
  else
    echo "No changes to commit."
  fi
fi

if [[ "${AUTO_PUSH}" == "true" ]]; then
  git push -u origin "${WORK_BRANCH}"
fi
