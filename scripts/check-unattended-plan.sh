#!/bin/bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
set -euo pipefail

# Fails unless a Renovate branch may run the plan without the admin's approval.
#
# Usage: scripts/check-unattended-plan.sh <head-ref> <comparison.json>
#
# <comparison.json> is the response to
# GET /repos/{owner}/{repo}/compare/{base}...{head}.

if [[ $# -ne 2 ]]; then
  echo "usage: ${0##*/} <head-ref> <comparison.json>" >&2
  exit 2
fi

head_ref="$1"
comparison="$2"

# Lock file maintenance skips Renovate's release-age wait.
if [[ ${head_ref} == *lock-file-maintenance* ]]; then
  exit 1
fi

# GitHub verifies a commit by renovate[bot] only when Renovate's App made it.
# The response can leave out commits, so total_commits must match.
jq -ne '
  def by_renovate:
    .author.login == "renovate[bot]" and .commit.verification.verified == true;
  def complete: (.commits | length) == .total_commits and .total_commits > 0;

  input | complete and all(.commits[]; by_renovate)
' "${comparison}" >/dev/null
