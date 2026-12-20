#!/usr/bin/env bats
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

setup() {
  script="${BATS_TEST_DIRNAME}/check-run-approval.sh"
  approvals="${BATS_TEST_TMPDIR}/approvals.json"
}

# review <state> <login> <environment>
review() {
  jq -nc --arg state "$1" --arg login "$2" --arg environment "$3" \
    '{state: $state, user: {login: $login}, environments: [{name: $environment}]}'
}

# check [review-json]...
check() {
  jq -n '$ARGS.positional' --jsonargs "$@" >"${approvals}"
  run "${script}" terraform-plan admin "${approvals}"
}

@test "accepts the approver's approval among other reviews" {
  check "$(review rejected admin terraform-plan)" "$(review approved admin terraform-plan)"
  [[ ${status} -eq 0 ]]
}

@test "rejects a run nobody reviewed" {
  check
  [[ ${status} -eq 1 ]]
  [[ ${output} == *"no approval from admin in the terraform-plan environment"* ]]
}

@test "rejects the approver's rejection" {
  check "$(review rejected admin terraform-plan)"
  [[ ${status} -eq 1 ]]
}

@test "rejects someone else's approval" {
  check "$(review approved other terraform-plan)"
  [[ ${status} -eq 1 ]]
}

@test "rejects an approval in another environment" {
  check "$(review approved admin terraform-plan-changes)"
  [[ ${status} -eq 1 ]]
}

@test "rejects a response that reads as empty" {
  : >"${approvals}"
  run "${script}" terraform-plan admin "${approvals}"
  [[ ${status} -eq 1 ]]
}
