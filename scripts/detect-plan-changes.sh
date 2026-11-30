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
: "${PLAN_TOOLS:?names the tools plan installs}"

base="$1"
head="$2"
merge_base="$(git merge-base "${base}" "${head}")"
mise_files='mise\.(toml|lock)'
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT

# Without rename detection, a rename lists both its old and new paths.
files="$(git diff --name-only --no-renames "${merge_base}" "${head}")"

# Keeps only the tools in PLAN_TOOLS and every backend-qualified key, since a
# key such as "aqua:hashicorp/terraform" can name one of them. Sorting keys
# makes reordering compare equal.
plan_filter="$(
  cat <<'EOF'
(strenv(PLAN_TOOLS) | split(" ")) as $plan
| .tools |= with_entries(select(
    (.key as $k | $plan | any_c(. == $k)) or (.key | test(":"))))
| sort_keys(..)
EOF
)"

# Writes a mise config or lockfile at a commit as JSON, filtered for plan.
plan_view() {
  git show "$1:$2" >"${work}/view.toml" || return 1
  yq -p toml -o json "${plan_filter}" "${work}/view.toml" >"$3"
}

same_for_plan_tools() {
  local path
  while read -r -u 3 path; do
    plan_view "${merge_base}" "${path}" "${work}/base.json" || return 1
    plan_view "${head}" "${path}" "${work}/head.json" || return 1
    cmp -s "${work}/base.json" "${work}/head.json" || return 1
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
