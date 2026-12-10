#!/usr/bin/env bats
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

setup() {
  script="${BATS_TEST_DIRNAME}/check-unattended-plan.sh"
  comparison="${BATS_TEST_TMPDIR}/comparison.json"
  renovate="$(commit '"renovate[bot]"' true)"
  hook_fix="$(commit '"alunduil-hook-fix[bot]"' false)"
}

# commit <author-login-json> <verified>
commit() {
  jq -nc --argjson login "$1" --argjson verified "$2" \
    '{author: {login: $login}, commit: {verification: {verified: $verified}}}'
}

# write_comparison <total-commits> [commit-json]...
write_comparison() {
  jq -n --argjson total "$1" \
    '{commits: $ARGS.positional, total_commits: $total}' \
    --jsonargs "${@:2}" >"${comparison}"
}

# check_branch <head-ref>
check_branch() {
  run "${script}" "$1" "${comparison}"
}

# check <commit-json>...
check() {
  write_comparison $# "$@"
  check_branch renovate/grafana-4.x-lockfile
}

@test "accepts verified Renovate commits" {
  check "${renovate}" "${renovate}"
  [[ ${status} -eq 0 ]]
}

@test "rejects lock file maintenance" {
  write_comparison 1 "${renovate}"
  check_branch renovate/lock-file-maintenance
  [[ ${status} -eq 1 ]]
}

@test "rejects lock file maintenance on a prefixed branch" {
  write_comparison 1 "${renovate}"
  check_branch renovate/truenas-lock-file-maintenance
  [[ ${status} -eq 1 ]]
}

@test "rejects a hook fix on top of Renovate's commit" {
  check "${renovate}" "${hook_fix}"
  [[ ${status} -eq 1 ]]
}

@test "rejects a hook fix under a later Renovate commit" {
  check "${hook_fix}" "${renovate}"
  [[ ${status} -eq 1 ]]
}

@test "rejects a signed hook fix" {
  check "$(commit '"alunduil-hook-fix[bot]"' true)"
  [[ ${status} -eq 1 ]]
}

@test "rejects an unverified commit claiming to be Renovate's" {
  check "$(commit '"renovate[bot]"' false)"
  [[ ${status} -eq 1 ]]
}

@test "rejects a commit GitHub matches to no account" {
  check "${renovate}" "$(commit null true)"
  [[ ${status} -eq 1 ]]
}

@test "rejects a comparison with commits left out" {
  write_comparison 2 "${renovate}"
  check_branch renovate/grafana-4.x-lockfile
  [[ ${status} -eq 1 ]]
}

@test "rejects a comparison with no commits" {
  check
  [[ ${status} -eq 1 ]]
}

@test "rejects a comparison that reads as empty" {
  : >"${comparison}"
  check_branch renovate/grafana-4.x-lockfile
  [[ ${status} -ne 0 ]]
}
