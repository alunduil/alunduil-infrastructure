#!/bin/bash
# SPDX-FileCopyrightText: 2026 Alex Brandt
# SPDX-License-Identifier: MIT
#
# Pre-commit hook that keeps KCOV_SHA256 in step with KCOV_VERSION. Renovate
# updates only the version, and the hook-fix App commits this hook's edit to
# Renovate's branch.
#
# Usage: scripts/refresh-kcov-checksum.sh INSTALLER
# Exits 1 after rewriting INSTALLER, or without touching it when the download
# fails.
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: ${0##*/} INSTALLER" >&2
  exit 2
fi
INSTALLER="$1"

# shellcheck source=scripts/install-kcov.sh disable=SC1091
source "${INSTALLER}"

if ! TARBALL_SHA256="$(curl -fsSL --retry 3 "${KCOV_TARBALL_URL}" | sha256sum | cut -d' ' -f1)"; then
  echo "${0##*/}: can't download ${KCOV_TARBALL_URL}" >&2
  exit 1
fi

if [[ ${TARBALL_SHA256} == "${KCOV_SHA256}" ]]; then
  exit 0
fi

sed -i "s/^KCOV_SHA256=\"[^\"]*\"/KCOV_SHA256=\"${TARBALL_SHA256}\"/" "${INSTALLER}"
echo "${0##*/}: set KCOV_SHA256 for kcov ${KCOV_VERSION} in ${INSTALLER}" >&2
exit 1
