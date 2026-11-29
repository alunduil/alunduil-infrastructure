#!/bin/bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
set -euo pipefail

# Prints true when a pull request changes what terraform-plan.yml's plan job
# runs, else false.
#
# Usage: scripts/detect-plan-changes.sh <compare-mise-plan-tools.py>
#
# Reads GITHUB_REPOSITORY, NUMBER, BASE_SHA, HEAD_SHA, and PLAN_TOOLS.

if [[ $# -ne 1 ]]; then
  echo "usage: ${0##*/} <compare-mise-plan-tools.py>" >&2
  exit 2
fi

compare="$1"
mise_files='mise\.(toml|lock)'

files="$(gh api --paginate "repos/${GITHUB_REPOSITORY}/pulls/${NUMBER}/files" \
  --jq '.[] | .filename, (.previous_filename // empty)')"

fetch() {
  gh api -H 'Accept: application/vnd.github.raw' \
    "repos/${GITHUB_REPOSITORY}/contents/$1?ref=$2"
}

same_for_plan_tools() {
  local merge_base path
  merge_base="$(gh api "repos/${GITHUB_REPOSITORY}/compare/${BASE_SHA}...${HEAD_SHA}" \
    --jq .merge_base_commit.sha)" || return 1
  while read -r -u 3 path; do
    fetch "${path}" "${merge_base}" >base.toml || return 1
    fetch "${path}" "${HEAD_SHA}" >head.toml || return 1
    python3 -I "${compare}" base.toml head.toml || return 1
  done 3< <(grep -xE "${mise_files}" <<<"${files}")
}

if grep -qxE "${mise_files}" <<<"${files}" && same_for_plan_tools; then
  files="$(grep -vxE "${mise_files}" <<<"${files}" || true)"
fi

if grep -Eq \
  -e '^terraform/alunduil/' \
  -e '^terraform/modules/' \
  -e '^\.github/workflows/terraform-plan\.yml$' \
  -e '^\.github/actions/mise/' \
  -e '^\.github/actions/terraform-providers/' \
  -e '^scripts/detect-plan-changes\.sh$' \
  -e '^scripts/lib/compare-mise-plan-tools\.py$' \
  -e '^scripts/export-terraform-credentials\.sh$' \
  -e '^scripts/eval-recording-rules\.sh$' \
  -e '^scripts/test-dora-alert\.sh$' \
  -e '^mise\.toml$' \
  -e '^mise\.lock$' \
  <<<"${files}"; then
  echo true
else
  echo false
fi
