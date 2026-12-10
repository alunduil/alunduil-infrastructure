#!/bin/bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
set -euo pipefail

# Fails unless Renovate made every commit in a comparison.
#
# Usage: scripts/check-renovate-commits.sh <comparison.json>
#
# <comparison.json> is the response to
# GET /repos/{owner}/{repo}/compare/{base}...{head}.

if [[ $# -ne 1 ]]; then
  echo "usage: ${0##*/} <comparison.json>" >&2
  exit 2
fi

# GitHub verifies a commit by renovate[bot] only when Renovate's App made it.
# The response can leave out commits, so total_commits must match.
jq -ne 'input
  | (.commits | length > 0)
    and (.commits | length) == .total_commits
    and all(.commits[];
      .author.login == "renovate[bot]" and .commit.verification.verified == true)
' "$1" >/dev/null
