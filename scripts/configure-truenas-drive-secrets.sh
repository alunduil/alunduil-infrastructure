#!/bin/bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
#
# Populates TrueNAS's Google Drive credential (C-16) in the Secret Manager
# shells terraform/bootstrap/truenas.tf declares: the OAuth client's ID and
# secret, then a token from a browser consent that `rclone authorize` runs.
# Supplying TRUENAS_DRIVE_CLIENT_ID or TRUENAS_DRIVE_CLIENT_SECRET rotates the
# client; TRUENAS_DRIVE_REAUTHORIZE=1 replaces only the token.

set -euo pipefail

# shellcheck source=scripts/lib/secret-manager.sh disable=SC1091
source "$(dirname "${BASH_SOURCE[0]}")/lib/secret-manager.sh"

# shellcheck disable=SC2034 # read by lib/secret-manager.sh
SETUP_DOC="docs/how-to/configure-truenas-google-drive.md"

NAME_PREFIX="truenas-google-drive"

check_client_id() {
  [[ ${1} == *.apps.googleusercontent.com ]] \
    || die "the client ID must end in .apps.googleusercontent.com"
  printf '%s' "${1}"
}

check_client_secret() {
  [[ ${1} != *[[:space:]]* ]] || die "the client secret must not contain whitespace"
  printf '%s' "${1}"
}

# rclone prints the token between these markers and its progress around them.
# The progress goes to stderr so the operator sees the consent link; only the
# token reaches stdout.
extract_token() {
  awk '
    /^Paste the following into your remote machine --->$/ { grab = 1; next }
    /^<---End paste$/ { grab = 0; next }
    grab { print; next }
    { print > "/dev/stderr" }
  '
}

# Without a refresh token, the syncs stop when the first access token expires.
require_refresh_token() {
  jq -e '.refresh_token | type == "string" and length > 0' <<<"${1}" >/dev/null 2>&1 \
    || die "rclone returned no refresh token"
}

stored() {
  gcloud secrets versions access latest --secret "${NAME_PREFIX}-${1}" \
    --project "${PROJECT_ID}"
}

# The client reaches rclone through its environment, not its arguments, so the
# secret stays out of the process list. An empty value would let rclone fall
# back to its own client, whose token TrueNAS can't refresh.
authorize() {
  local id secret
  id="$(stored client-id)" || return
  secret="$(stored client-secret)" || return
  [[ -n ${id} && -n ${secret} ]] || die "the stored client is empty"
  RCLONE_DRIVE_CLIENT_ID="${id}" RCLONE_DRIVE_CLIENT_SECRET="${secret}" \
    rclone authorize drive | extract_token
}

rotating_client() {
  [[ -n ${TRUENAS_DRIVE_CLIENT_ID:-}${TRUENAS_DRIVE_CLIENT_SECRET:-} ]]
}

# A client ID and secret only work as a pair, so a rotation supplies both.
# Supplying one would leave the new client beside the old client's token.
check_rotation() {
  ! rotating_client \
    || [[ -n ${TRUENAS_DRIVE_CLIENT_ID:-} && -n ${TRUENAS_DRIVE_CLIENT_SECRET:-} ]] \
    || die "set TRUENAS_DRIVE_CLIENT_ID and TRUENAS_DRIVE_CLIENT_SECRET together"
}

client_is_stored() {
  secret_is_populated "${NAME_PREFIX}-client-id" \
    && secret_is_populated "${NAME_PREFIX}-client-secret"
}

# A new client needs a new token, since a grant belongs to the client that
# requested it.
needs_token() {
  [[ ${TRUENAS_DRIVE_REAUTHORIZE:-} == 1 ]] \
    || rotating_client \
    || ! secret_is_populated "${NAME_PREFIX}-token"
}

ensure_token() {
  if ! needs_token; then
    echo "${NAME_PREFIX}-token already set."
    return 0
  fi

  if ! client_is_stored; then
    echo "Leaving ${NAME_PREFIX}-token empty until the client is stored; see ${SETUP_DOC}" >&2
    return 0
  fi

  command -v rclone >/dev/null || die "rclone not found in PATH"
  command -v jq >/dev/null || die "jq not found in PATH"

  echo "Approve Drive access for the TrueNAS backups in the browser that opens." >&2
  local token
  token="$(authorize)"
  require_refresh_token "${token}"
  printf '%s' "${token}" | add_secret_version "${NAME_PREFIX}-token"

  echo "Stored a new token. Update TrueNAS's credential; see ${SETUP_DOC}" >&2
}

# Skip the executable body when sourced (e.g. by
# configure-truenas-drive-secrets.bats).
if [[ ${BASH_SOURCE[0]} != "${0}" ]]; then
  # shellcheck disable=SC2317 # reached only when sourced, which shellcheck can't see
  return 0 2>/dev/null || true
fi

command -v gcloud >/dev/null || die "gcloud CLI not found in PATH"
check_rotation

ensure_secret "${NAME_PREFIX}-client-id" "TrueNAS Google Drive OAuth client ID" \
  "${TRUENAS_DRIVE_CLIENT_ID:-}" check_client_id

# Hide only the secret's answer: lib/secret-manager.sh reads it through this.
read_answer() {
  local value
  read -r -s -p "${1} (input hidden, Enter to skip): " value
  echo >&2
  printf '%s' "${value}"
}

ensure_secret "${NAME_PREFIX}-client-secret" "TrueNAS Google Drive OAuth client secret" \
  "${TRUENAS_DRIVE_CLIENT_SECRET:-}" check_client_secret

ensure_token
