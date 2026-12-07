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

merge_base="$(git merge-base "$1" "$2")"
raw="$(git diff --raw --no-renames "${merge_base}" "$2")"
numstat="$(git diff --numstat --no-renames "${merge_base}" "$2")"
patch="$(git diff -U0 --no-renames --no-ext-diff --no-color "${merge_base}" "$2")"

# A swap keeps the indentation, list marker, and action; only the SHA and its
# comment change.
pin='^( *(- )?)uses: (actions/[A-Za-z0-9_.-]+(/[A-Za-z0-9_.-]+)*)@[0-9a-f]{40}( +#.*)?$'

only_pin_swaps() {
  local line key swaps=0 in_hunk=false
  local -a removed=() added=()

  # Each path must be a text file modified in place, with its mode kept.
  awk '{ if (substr($1, 2) != $2 || $5 != "M") exit 1 }' <<<"${raw}" || return 1
  ! grep -q '^-' <<<"${numstat}" || return 1

  # Pairs a hunk's removed lines with its added lines in order.
  flush() {
    local i
    [[ ${#removed[@]} -eq ${#added[@]} ]] || return 1
    for i in "${!removed[@]}"; do
      [[ ${removed[i]} == "${added[i]}" ]] || return 1
    done
    swaps=$((swaps + ${#added[@]}))
    removed=() added=()
  }

  while IFS= read -r line; do
    case ${line} in
      'diff --git '*)
        flush || return 1
        in_hunk=false
        ;;
      @@*)
        flush || return 1
        in_hunk=true
        ;;
      *)
        [[ ${in_hunk} == true ]] || continue
        [[ ${line:1} =~ ${pin} ]] || return 1
        key="${BASH_REMATCH[1]}${BASH_REMATCH[3]}"
        case ${line:0:1} in
          -) removed+=("${key}") ;;
          +) added+=("${key}") ;;
          *) return 1 ;;
        esac
        ;;
    esac
  done <<<"${patch}"
  flush || return 1
  [[ ${swaps} -gt 0 ]]
}

if only_pin_swaps; then
  echo true
else
  echo false
fi
