#!/bin/bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
set -euo pipefail

# Prints true when a Renovate update needs the admin's approval to merge, else
# false. One whose plan changes resources needs it, unless Renovate holds the
# update and auto-merge is off. Fails on input it can't read.
#
# Usage: scripts/check-renovate-plan.sh <pull-request.json> <resource-changes>
#
# <pull-request.json> is the response to GET /repos/{owner}/{repo}/pulls/{number}.
# <resource-changes> is the number of managed resources the plan changes.

if [[ $# -ne 2 ]]; then
  echo "usage: ${0##*/} <pull-request.json> <resource-changes>" >&2
  exit 2
fi

pull_request="$1"
resource_changes="$2"

if [[ ! ${resource_changes} =~ ^[0-9]+$ ]]; then
  echo "::error::The plan's resource change count reads as '${resource_changes}'." >&2
  exit 1
fi

# jq exits 0 on an empty file unless the filter calls input.
body="$(jq -nr 'input | .body // ""' "${pull_request}")"
auto_merge="$(jq -nr 'input | .auto_merge != null' "${pull_request}")"

# Release notes quoted in the body can contain the Disabled text, so Enabled
# takes precedence.
case "${body}" in
  *'**Automerge**: Enabled'*) held=false ;;
  *'**Automerge**: Disabled'*) held=true ;;
  *)
    echo "::error::The body states neither automerge Enabled nor Disabled." >&2
    exit 1
    ;;
esac

# Renovate leaves auto-merge on when it holds an update, so GitHub would merge
# the update without the admin.
merges_unattended=true
if [[ ${held} == true && ${auto_merge} == false ]]; then
  merges_unattended=false
fi

if [[ ${resource_changes} != 0 && ${merges_unattended} == true ]]; then
  echo true
else
  echo false
fi
