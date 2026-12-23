#!/usr/bin/env bats
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
#
# A pull request that Renovate holds tells the admin which merge policy rule
# holds it and what to do.

setup() {
  repo_root="${BATS_TEST_DIRNAME}/.."
  config="${repo_root}/renovate.json"
}

@test "every hold in renovate.json names its policy rule" {
  run jq -r '[.packageRules[] | select(.automerge == false)]
    | if length == 0 then "no holds found" else .[] end
    | select(type == "string" or ([.prBodyNotes[]?
        | select(test("^Held under rule [1-7] of .*#292\\): .+, then merge\\.$"))]
        | length != 1))
    | .description? // .' "${config}"
  [[ ${status} -eq 0 && -z ${output} ]]
}

@test "no rule that automerges carries a hold note" {
  run jq -r '.packageRules[] | select(.automerge != false and has("prBodyNotes"))
    | .description' "${config}"
  [[ ${status} -eq 0 && -z ${output} ]]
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
