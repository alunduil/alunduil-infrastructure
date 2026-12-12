#!/usr/bin/env bats
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
#
# Unit tests for the checks and token handling in
# configure-truenas-drive-secrets.sh.

setup() {
  # shellcheck source=configure-truenas-drive-secrets.sh disable=SC1091
  source "${BATS_TEST_DIRNAME}/configure-truenas-drive-secrets.sh"
  unset TRUENAS_DRIVE_CLIENT_ID TRUENAS_DRIVE_CLIENT_SECRET TRUENAS_DRIVE_REAUTHORIZE

  # Every secret reads as stored. The sourced script calls this stub, and the
  # linter can't follow that.
  # shellcheck disable=SC2329
  secret_is_populated() { return 0; }
}

@test "a Google client ID passes through unchanged" {
  result="$(check_client_id 123-abc.apps.googleusercontent.com)"
  [[ ${result} == "123-abc.apps.googleusercontent.com" ]]
}

@test "a client ID from another issuer is rejected" {
  run check_client_id 123-abc
  [[ ${status} -eq 1 ]]
  [[ ${output} == *"must end in .apps.googleusercontent.com"* ]]
}

@test "a token carrying a refresh token passes through unchanged" {
  token='{"access_token":"a","refresh_token":"r","expiry":"2026-12-12T00:00:00Z"}'
  result="$(check_token "${token}")"
  [[ ${result} == "${token}" ]]
}

@test "a token without a refresh token is rejected" {
  run check_token '{"access_token":"a","expires_in":3599}'
  [[ ${status} -eq 1 ]]
  [[ ${output} == *"no refresh token"* ]]
}

@test "only the token between rclone's markers reaches stdout" {
  rclone_output='If your browser does not open automatically go to the following link: http://127.0.0.1:53682/auth
Waiting for code...
Got code
Paste the following into your remote machine --->
{"refresh_token":"r"}
<---End paste'
  result="$(extract_token <<<"${rclone_output}" 2>/dev/null)"
  [[ ${result} == '{"refresh_token":"r"}' ]]
}

@test "rclone's progress reaches stderr" {
  result="$(extract_token <<<'Waiting for code...' 2>&1 >/dev/null)"
  [[ ${result} == "Waiting for code..." ]]
}

@test "a supplied client replaces a stored token" {
  TRUENAS_DRIVE_CLIENT_SECRET=new run needs_token
  [[ ${status} -eq 0 ]]
}

@test "a stored token with no request to replace it is kept" {
  run needs_token
  [[ ${status} -ne 0 ]]
}

@test "reauthorizing replaces a stored token" {
  TRUENAS_DRIVE_REAUTHORIZE=1 run needs_token
  [[ ${status} -eq 0 ]]
}

@test "a rotation supplying only the client ID is rejected" {
  TRUENAS_DRIVE_CLIENT_ID=new.apps.googleusercontent.com run check_rotation
  [[ ${status} -eq 1 ]]
  [[ ${output} == *"together"* ]]
}

@test "a rotation supplying both client values passes" {
  TRUENAS_DRIVE_CLIENT_ID=new.apps.googleusercontent.com TRUENAS_DRIVE_CLIENT_SECRET=s \
    run check_rotation
  [[ ${status} -eq 0 ]]
}

@test "an unreadable client stops before rclone runs" {
  # Reached only through authorize; the linter can't follow that.
  # shellcheck disable=SC2329
  stored() { return 1; }
  # shellcheck disable=SC2329
  rclone() { echo "rclone ran"; }
  run authorize
  [[ ${status} -ne 0 ]]
  [[ ${output} != *"rclone ran"* ]]
}

@test "an empty client stops before rclone runs" {
  # shellcheck disable=SC2329
  stored() { :; }
  # shellcheck disable=SC2329
  rclone() { echo "rclone ran"; }
  run authorize
  [[ ${status} -eq 1 ]]
  [[ ${output} == *"the stored client is empty"* ]]
}
