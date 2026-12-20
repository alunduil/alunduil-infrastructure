#!/usr/bin/env bats
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
#
# terraform-plan.yml waits for the admin in jobs that name an environment. Such
# a job holds nothing unless repositories.tf requires its check and puts an
# approval on its environment.

setup() {
  repo_root="${BATS_TEST_DIRNAME}/.."
  workflow="${repo_root}/.github/workflows/terraform-plan.yml"
  # The entry ends at the first closing brace at its own indentation.
  entry="$(awk '
    /^    "alunduil-infrastructure" = \{/ { on = 1 }
    on { print }
    on && /^    \}/ { exit }
  ' "${repo_root}/terraform/alunduil/repositories.tf")"
  mapfile -t jobs < <(yq '.jobs | to_entries | .[]
    | select(.value.environment) | .key' "${workflow}")
  # An empty read would pass vacuously.
  [[ -n ${entry} && ${#jobs[@]} -gt 0 ]]
}

# job_field <job-id> <field>
job_field() {
  job="$1" field="$2" yq '.jobs[strenv(job)][strenv(field)]' "${workflow}"
}

@test "the ruleset requires every approval job" {
  local job
  for job in "${jobs[@]}"; do
    grep -qF "\"$(job_field "${job}" name)\"," <<<"${entry}"
  done
}

@test "every approval job's environment needs an approval" {
  local job
  for job in "${jobs[@]}"; do
    grep -qE "\"$(job_field "${job}" environment)\" += \{ approval = " <<<"${entry}"
  done
}

@test "every approval job checks for an approval in its own environment" {
  local job named
  for job in "${jobs[@]}"; do
    named="$(job="${job}" yq '.jobs[strenv(job)].steps[-1].env.ENVIRONMENT' "${workflow}")"
    [[ ${named} == "$(job_field "${job}" environment)" ]]
  done
}

@test "no approval job waits inside a concurrency group" {
  local job
  for job in "${jobs[@]}"; do
    [[ $(job_field "${job}" concurrency) == null ]]
  done
}
