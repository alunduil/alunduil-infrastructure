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
: "${PLAN_TOOLS:?names the tools that plan installs}"

base="$1"
head="$2"
merge_base="$(git merge-base "${base}" "${head}")"
mise_files='mise\.(toml|lock)'
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT

# Without rename detection, a rename lists both its old and new paths.
files="$(git diff --name-only --no-renames "${merge_base}" "${head}")"

# Keeps only the tools in PLAN_TOOLS and every backend-qualified key, since a
# key such as "aqua:hashicorp/terraform" can name one of them. Key order means
# nothing to mise, so keys are sorted.
plan_filter="$(
  cat <<'EOF'
(strenv(PLAN_TOOLS) | split(" ")) as $plan
| .tools |= with_entries(select(
    (.key as $k | $plan | any_c(. == $k)) or (.key | test(":"))))
| sort_keys(..)
EOF
)"

# Usage: plan_view <commit> <path> <out>
plan_view() {
  git show "$1:$2" | yq -p toml -o json "${plan_filter}" >"$3"
}

same_for_plan_tools() {
  local path
  while read -r -u 3 path; do
    plan_view "${merge_base}" "${path}" "${work}/base.json" || return 1
    plan_view "${head}" "${path}" "${work}/head.json" || return 1
    cmp -s "${work}/base.json" "${work}/head.json" || return 1
  done 3< <(grep -xE "${mise_files}" <<<"${files}")
}

# Drops lock sidecars under .mise/locks/<tool>/ for tools outside PLAN_TOOLS:
# only installing <tool> reads them. Backend-qualified names stay, since one
# can name a PLAN_TOOLS entry.
drop_unplanned_sidecars() {
  awk -F / -v plan=" ${PLAN_TOOLS} " '
    !($1 == ".mise" && $2 == "locks" && NF > 3 && $3 !~ /:/ \
      && index(plan, " " $3 " ") == 0)
  '
}

if same_for_plan_tools; then
  files="$(grep -vxE "${mise_files}" <<<"${files}" | drop_unplanned_sidecars || true)"
fi

# mise reads config files in every directory from the repository root down to
# a step's working directory.
if grep -Eq \
  -e '^terraform/alunduil/' \
  -e '^terraform/modules/' \
  -e '^\.github/workflows/terraform-plan\.yml$' \
  -e '^\.github/workflows/terraform-apply\.yml$' \
  -e '^\.github/actions/mise/' \
  -e '^\.github/actions/terraform-providers/' \
  -e '^scripts/detect-plan-changes\.sh$' \
  -e '^scripts/export-terraform-credentials\.sh$' \
  -e '^scripts/eval-recording-rules\.sh$' \
  -e '^scripts/test-dora-alert\.sh$' \
  -e '(^|/)\.?mise(\.[^/]+)?\.(toml|lock)$' \
  -e '(^|/)\.?mise/' \
  -e '(^|/)\.?miserc(\.local)?\.toml$' \
  -e '(^|/)\.tool-versions$' \
  <<<"${files}"; then
  echo true
else
  echo false
fi
