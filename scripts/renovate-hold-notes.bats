#!/usr/bin/env bats
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
#
# A pull request that Renovate holds tells the admin which merge policy rule
# holds it and what to do.

setup() {
  repo_root="${BATS_TEST_DIRNAME}/.."
  config="${repo_root}/renovate.json"
  held='.automerge == false'
  names_policy_rule='(.prBodyNotes // [] | length == 1 and (.[0]
    | test("Held under rule [1-7] of .*#292\\): .+, then merge\\.")))'
}

# Echo the description of each package rule that meets a jq condition.
rules_where() {
  jq -r ".packageRules[] | select($1) | .description" "${config}"
}

# Fail, listing the rules, if any package rule meets a jq condition.
no_rules_where() {
  local rules
  rules="$(rules_where "$1")" || return 1
  echo "${rules}"
  [[ -z ${rules} ]]
}

@test "every hold in renovate.json names its policy rule" {
  # An empty read would pass vacuously.
  [[ -n $(rules_where "${held}") ]]
  no_rules_where "(${held}) and (${names_policy_rule} | not)"
}

@test "no rule that automerges carries a hold note" {
  no_rules_where "(${held} | not) and has(\"prBodyNotes\")"
}

@test "every manually applied layer has the just recipe its note names" {
  local layers layer
  mapfile -t layers < <(jq -r '.packageRules[]
    | select(any(.prBodyNotes[]?; contains("`just {{parentDir}}`")))
    | .matchFileNames[] | split("/")[1]' "${config}")
  [[ ${#layers[@]} -gt 0 ]]
  for layer in "${layers[@]}"; do
    grep -qE "^${layer}:" "${repo_root}/justfile"
  done
}
