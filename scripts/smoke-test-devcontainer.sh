#!/bin/bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
set -euo pipefail

# Checks the dev container from inside it: mise installed every tool, the
# hooks and tests pass, and a commit runs the hooks.
#
# Usage: scripts/smoke-test-devcontainer.sh

cd "$(dirname "${BASH_SOURCE[0]}")/.."

missing="$(mise ls --missing)"
if [[ -n ${missing} ]]; then
  printf 'mise has not installed:\n%s\n' "${missing}" >&2
  exit 1
fi

prek run --all-files --show-diff-on-failure
just test

# A hook that the container's setup installed stays, so a broken one fails the
# commit.
if [[ ! -e "$(git rev-parse --git-path hooks/pre-commit)" ]]; then
  prek install
fi

# A worktree leaves the caller's checkout alone.
branch="smoke-test-devcontainer-$$"
work="$(mktemp -d)"
cleanup() {
  git worktree remove --force "${work}/tree" || true
  git branch --quiet -D "${branch}" || true
  rm -rf "${work}"
}
trap cleanup EXIT
git worktree add --quiet -b "${branch}" "${work}/tree"

# mise refuses config outside its trusted paths.
export MISE_TRUSTED_CONFIG_PATHS="${MISE_TRUSTED_CONFIG_PATHS:+${MISE_TRUSTED_CONFIG_PATHS}:}${work}/tree"
(
  cd "${work}/tree"
  git -c user.name='Smoke test' -c user.email=smoke-test@invalid -c commit.gpgsign=false \
    commit --allow-empty --message 'Smoke-test the dev container'
)
