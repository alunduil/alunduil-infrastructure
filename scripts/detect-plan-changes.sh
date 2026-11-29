#!/bin/bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
set -euo pipefail

# Prints true when a pull request changes what terraform-plan.yml's plan job
# runs, else false.
#
# Usage: scripts/detect-plan-changes.sh <base-sha> <head-sha>
#
# Reads PLAN_TOOLS. Both commits must be in the current repository.

if [[ $# -ne 2 ]]; then
  echo "usage: ${0##*/} <base-sha> <head-sha>" >&2
  exit 2
fi

compare="$(dirname "${BASH_SOURCE[0]}")/lib/compare-mise-plan-tools.py"
base="$1"
head="$2"
merge_base="$(git merge-base "${base}" "${head}")"
mise_files='mise\.(toml|lock)'
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT

# Without rename detection, a rename lists both its old and new paths.
files="$(git diff --name-only --no-renames "${merge_base}" "${head}")"

same_for_plan_tools() {
  local path
  while read -r -u 3 path; do
    git show "${merge_base}:${path}" >"${work}/base.toml" || return 1
    git show "${head}:${path}" >"${work}/head.toml" || return 1
    python3 -I "${compare}" "${work}/base.toml" "${work}/head.toml" || return 1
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
