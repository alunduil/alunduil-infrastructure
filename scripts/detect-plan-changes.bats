#!/usr/bin/env bats
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

bats_require_minimum_version 1.5.0

setup() {
  script="${BATS_TEST_DIRNAME}/detect-plan-changes.sh"
  export PLAN_TOOLS='terraform promtool'
  cd "${BATS_TEST_TMPDIR}" || return
  git init -q -b main
  git config user.email test@example.com
  git config user.name test
  printf '[tools]\nprek = "0.5.11"\nterraform = "1.17.2"\n' >mise.toml
  echo readme >README.md
  git add . && git commit -qm base
  base="$(git rev-parse HEAD)"
}

# Commits the working tree and runs the script from base to that commit.
detect() {
  git add -A && git commit -qm head
  run --separate-stderr "${script}" "${base}" "$(git rev-parse HEAD)"
}

@test "a change outside the planned paths plans nothing" {
  echo changed >README.md
  detect
  [[ ${output} == false ]]
}

@test "a Terraform change plans" {
  mkdir -p terraform/alunduil && echo '# x' >terraform/alunduil/main.tf
  detect
  [[ ${output} == true ]]
}

@test "a bump to a tool plan never installs plans nothing" {
  sed -i 's/^prek = .*/prek = "0.5.12"/' mise.toml
  detect
  [[ ${output} == false ]]
}

@test "a bump to a plan tool plans" {
  sed -i 's/^terraform = .*/terraform = "1.18.0"/' mise.toml
  detect
  [[ ${output} == true ]]
}

@test "a tool bump beside a Terraform change plans" {
  sed -i 's/^prek = .*/prek = "0.5.12"/' mise.toml
  mkdir -p terraform/alunduil && echo '# x' >terraform/alunduil/main.tf
  detect
  [[ ${output} == true ]]
}

@test "a mise file missing at the merge base plans" {
  echo 'lockfile_version = 3' >mise.lock
  detect
  [[ ${output} == true ]]
}

@test "moving a file out of the planned paths plans" {
  mkdir -p terraform/alunduil && echo '# x' >terraform/alunduil/main.tf
  git add -A && git commit -qm planned
  base="$(git rev-parse HEAD)"
  git mv terraform/alunduil/main.tf main.tf
  detect
  [[ ${output} == true ]]
}

@test "a base commit outside the repository fails" {
  run "${script}" 0000000000000000000000000000000000000000 HEAD
  [[ ${status} -ne 0 ]]
  [[ ${output} != *false* ]]
}
