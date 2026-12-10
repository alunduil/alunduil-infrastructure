#!/usr/bin/env bats
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

setup() {
  script="${BATS_TEST_DIRNAME}/check-renovate-commits.sh"
  comparison="${BATS_TEST_TMPDIR}/comparison.json"
  renovate='{"author": {"login": "renovate[bot]"}, "commit": {"verification": {"verified": true}}}'
  unsigned='{"author": {"login": "renovate[bot]"}, "commit": {"verification": {"verified": false}}}'
  hook_fix='{"author": {"login": "alunduil-hook-fix[bot]"}, "commit": {"verification": {"verified": false}}}'
  signed_hook_fix='{"author": {"login": "alunduil-hook-fix[bot]"}, "commit": {"verification": {"verified": true}}}'
  unknown='{"author": null, "commit": {"verification": {"verified": true}}}'
}

# check <commit-json>...
check() {
  jq -n '{commits: $ARGS.positional, total_commits: ($ARGS.positional | length)}' \
    --jsonargs "$@" >"${comparison}"
  run "${script}" "${comparison}"
}

@test "accepts verified Renovate commits" {
  check "${renovate}" "${renovate}"
  [[ ${status} -eq 0 ]]
}

@test "rejects a hook fix on top of Renovate's commit" {
  check "${renovate}" "${hook_fix}"
  [[ ${status} -ne 0 ]]
}

@test "rejects a signed hook fix" {
  check "${renovate}" "${signed_hook_fix}"
  [[ ${status} -ne 0 ]]
}

@test "rejects a hook fix under a later Renovate commit" {
  check "${hook_fix}" "${renovate}"
  [[ ${status} -ne 0 ]]
}

@test "rejects an unverified commit claiming to be Renovate's" {
  check "${unsigned}"
  [[ ${status} -ne 0 ]]
}

@test "rejects a commit GitHub matches to no account" {
  check "${renovate}" "${unknown}"
  [[ ${status} -ne 0 ]]
}

@test "rejects a comparison with commits left out" {
  jq -n --argjson commit "${renovate}" \
    '{commits: [$commit], total_commits: 2}' >"${comparison}"
  run "${script}" "${comparison}"
  [[ ${status} -ne 0 ]]
}

@test "rejects a comparison with no commits" {
  check
  [[ ${status} -ne 0 ]]
}

@test "rejects a comparison that reads as empty" {
  : >"${comparison}"
  run "${script}" "${comparison}"
  [[ ${status} -ne 0 ]]
}
