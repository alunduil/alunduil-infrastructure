#!/usr/bin/env bats
# SPDX-FileCopyrightText: 2026 Alex Brandt
# SPDX-License-Identifier: MIT
#
# Runs refresh-kcov-checksum.sh on a copy of install-kcov.sh, with curl
# stubbed to serve the requested URL as the tarball's content. The checksum
# is therefore right only when the hook downloads the pinned version.

setup() {
  INSTALLER="${BATS_TEST_TMPDIR}/install-kcov.sh"
  cp "${BATS_TEST_DIRNAME}/install-kcov.sh" "${INSTALLER}"
  set_pin KCOV_VERSION v99
  V99_SHA256="$(printf '%s' https://github.com/SimonKagstrom/kcov/archive/refs/tags/v99.tar.gz \
    | sha256sum | cut -d' ' -f1)"

  mkdir "${BATS_TEST_TMPDIR}/bin"
  # shellcheck disable=SC2016 # expands in the stub
  stub_curl 'printf "%s" "${@: -1}"'
  PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
}

stub_curl() {
  printf '#!/bin/bash\n%s\n' "$1" >"${BATS_TEST_TMPDIR}/bin/curl"
  chmod +x "${BATS_TEST_TMPDIR}/bin/curl"
}

# Set the installer's NAME="..." assignment to VALUE.
set_pin() {
  local name="$1" value="$2"
  sed -i "s/^${name}=\"[^\"]*\"/${name}=\"${value}\"/" "${INSTALLER}"
}

save_expected() {
  cp "${INSTALLER}" "${BATS_TEST_TMPDIR}/expected"
}

installer_is_as_expected() {
  diff "${BATS_TEST_TMPDIR}/expected" "${INSTALLER}"
}

refresh() {
  run "${BATS_TEST_DIRNAME}/refresh-kcov-checksum.sh" "${INSTALLER}"
}

@test "a stale checksum is replaced, and nothing else changes" {
  set_pin KCOV_SHA256 "${V99_SHA256}"
  save_expected
  set_pin KCOV_SHA256 stale

  refresh
  [[ ${status} -eq 1 ]]
  installer_is_as_expected
}

@test "a matching checksum passes and changes nothing" {
  set_pin KCOV_SHA256 "${V99_SHA256}"
  save_expected

  refresh
  [[ ${status} -eq 0 ]]
  installer_is_as_expected
}

@test "a failed download fails and changes nothing" {
  save_expected
  stub_curl 'printf partial; exit 22'

  refresh
  [[ ${status} -eq 1 ]]
  [[ ${output} == *"can't download"* ]]
  installer_is_as_expected
}
