#!/bin/bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
set -euo pipefail

# Fails unless the approver approved a workflow run in an environment. GitHub
# creates a missing environment without protection, and its jobs start
# unapproved.
#
# Usage: scripts/check-run-approval.sh <environment> <approver> <approvals.json>
#
# <approvals.json> is the response to
# GET /repos/{owner}/{repo}/actions/runs/{run_id}/approvals.

if [[ $# -ne 3 ]]; then
  echo "usage: ${0##*/} <environment> <approver> <approvals.json>" >&2
  exit 2
fi

environment="$1"
approver="$2"
approvals="$3"

if ! jq -ne --arg environment "${environment}" --arg approver "${approver}" '
  input | any(.[];
    .state == "approved"
    and .user.login == $approver
    and any(.environments[]; .name == $environment))
' "${approvals}" >/dev/null; then
  echo "::error::${environment} let this job start without ${approver}'s approval." >&2
  exit 1
fi
