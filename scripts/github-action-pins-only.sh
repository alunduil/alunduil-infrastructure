#!/bin/bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
set -euo pipefail

# Prints true when a pull request changes nothing but the pins of GitHub-owned
# actions, else false.
#
# Usage: scripts/github-action-pins-only.sh <base-sha> <head-sha>
#
# terraform-plan.yml plans such an update without the admin's approval. Every
# job already trusts GitHub for its runner and OIDC token, and Renovate proposes
# a release only after minimumReleaseAge, which gives GitHub time to pull a
# tampered one.

if [[ $# -ne 2 ]]; then
  echo "usage: ${0##*/} <base-sha> <head-sha>" >&2
  exit 2
fi

head="$2"
merge_base="$(git merge-base "$1" "${head}")"
raw="$(git diff --raw --no-renames "${merge_base}" "${head}")"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT

# Usage: unpinned <commit> <path> <out>
#
# Replaces the SHA and comment of each GitHub-owned action's pin, so two files
# that differ only in those pins come out the same.
unpinned() {
  git show "$1:$2" \
    | sed -E 's/^( *(- )?uses: actions(\/[A-Za-z0-9_.-]+)+)@[0-9a-f]{40}( +#.*)?$/\1@pin/' >"$3"
}

only_pin_swaps() {
  local path
  [[ -n ${raw} ]] || return 1
  # Each path must be modified in place, with its mode kept.
  awk '{ if (substr($1, 2) != $2 || $5 != "M") exit 1 }' <<<"${raw}" || return 1
  while IFS=$'\t' read -r _ path; do
    unpinned "${merge_base}" "${path}" "${work}/base" || return 1
    unpinned "${head}" "${path}" "${work}/head" || return 1
    cmp -s "${work}/base" "${work}/head" || return 1
  done <<<"${raw}"
}

if only_pin_swaps; then
  echo true
else
  echo false
fi
