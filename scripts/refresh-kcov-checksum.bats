#!/usr/bin/env bats
# SPDX-FileCopyrightText: 2026 Alex Brandt
# SPDX-License-Identifier: MIT
#
# Runs refresh-kcov-checksum.sh on a copy of install-kcov.sh, with curl
# stubbed to serve the requested URL as the tarball's content. Each version
# therefore has its own checksum.

setup() {
  INSTALLER="${BATS_TEST_TMPDIR}/install-kcov.sh"
  cp "${BATS_TEST_DIRNAME}/install-kcov.sh" "${INSTALLER}"

  mkdir "${BATS_TEST_TMPDIR}/bin"
  # shellcheck disable=SC2016 # expands in the stub
  stub_curl 'printf "%s" "${@: -1}"'
  PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
}

stub_curl() {
  printf '#!/bin/bash\n%s\n' "$1" >"${BATS_TEST_TMPDIR}/bin/curl"
  chmod +x "${BATS_TEST_TMPDIR}/bin/curl"
}

refresh() {
  run "${BATS_TEST_DIRNAME}/refresh-kcov-checksum.sh" "${INSTALLER}"
}

set_version() {
  sed -i "s/^KCOV_VERSION=.*/KCOV_VERSION=\"$1\"/" "${INSTALLER}"
}

# The checksum the stubbed download gives kcov VERSION.
checksum_of() {
  printf '%s' "https://github.com/SimonKagstrom/kcov/archive/refs/tags/$1.tar.gz" \
    | sha256sum | cut -d' ' -f1
}

@test "a changed version gets its own checksum, and nothing else changes" {
  set_version v99
  sed "s/^KCOV_SHA256=\"[^\"]*\"/KCOV_SHA256=\"$(checksum_of v99)\"/" \
    "${INSTALLER}" >"${BATS_TEST_TMPDIR}/expected"

  refresh
  [[ ${status} -eq 1 ]]
  diff "${BATS_TEST_TMPDIR}/expected" "${INSTALLER}"
}

@test "a matching checksum passes and changes nothing" {
  set_version v99
  refresh
  cp "${INSTALLER}" "${BATS_TEST_TMPDIR}/expected"

  refresh
  [[ ${status} -eq 0 ]]
  diff "${BATS_TEST_TMPDIR}/expected" "${INSTALLER}"
}

@test "a failed download fails and changes nothing" {
  set_version v99
  cp "${INSTALLER}" "${BATS_TEST_TMPDIR}/expected"
  stub_curl 'printf partial; exit 22'

  refresh
  [[ ${status} -eq 1 ]]
  [[ ${output} == *"can't download"* ]]
  diff "${BATS_TEST_TMPDIR}/expected" "${INSTALLER}"
}
