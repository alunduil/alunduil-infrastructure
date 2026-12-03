#!/bin/bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
#
# Installs mise.lock's Terraform onto a GitHub Actions job's PATH, for jobs
# that can't run jdx/mise-action. Reading the lock keeps a single Terraform
# pin.
set -euo pipefail

PLATFORM="linux-x64"
MISE_LOCK="$(dirname "${BASH_SOURCE[0]}")/../mise.lock"
TERRAFORM_LOCK_ENTRY="$(dirname "${BASH_SOURCE[0]}")/lib/terraform_lock_entry.py"

# Echo LOCK's Terraform URL and sha256 for PLATFORM, space-separated.
terraform_lock_entry() {
  local lock="$1" platform="$2"
  python3 "${TERRAFORM_LOCK_ENTRY}" "${lock}" "${platform}"
}

# Stop here when sourced, so the bats suite loads only the functions.
if [[ ${BASH_SOURCE[0]} != "${0}" ]]; then
  # shellcheck disable=SC2317 # reached only when sourced, which shellcheck can't see
  return 0 2>/dev/null || true
fi

: "${RUNNER_TEMP:?run this in a GitHub Actions job}"
: "${GITHUB_PATH:?run this in a GitHub Actions job}"

ENTRY="$(terraform_lock_entry "${MISE_LOCK}" "${PLATFORM}")"
read -r URL SHA256 <<<"${ENTRY}"

BIN_DIR="${RUNNER_TEMP}/bin"
ZIP="${RUNNER_TEMP}/terraform.zip"
curl -fsSL -o "${ZIP}" "${URL}"
echo "${SHA256}  ${ZIP}" | sha256sum --check --quiet -
mkdir -p "${BIN_DIR}"
unzip -o -q "${ZIP}" terraform -d "${BIN_DIR}"
echo "${BIN_DIR}" >>"${GITHUB_PATH}"
