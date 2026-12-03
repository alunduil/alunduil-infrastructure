#!/usr/bin/env bats
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

bats_require_minimum_version 1.5.0

setup() {
  script="${BATS_TEST_DIRNAME}/detect-plan-changes.sh"
  PLAN_TOOLS="$(awk '/^  PLAN_TOOLS:/ { sub(/^  PLAN_TOOLS: */, ""); print }' \
    "${BATS_TEST_DIRNAME}/../.github/workflows/terraform-plan.yml")"
  [[ -n ${PLAN_TOOLS} ]]
  export PLAN_TOOLS

  cd "${BATS_TEST_TMPDIR}" || return
  git init -q -b main
  git config user.email test@example.com
  git config user.name test
  cat >mise.toml <<'EOF'
[settings]
locked = true

[tools]
prek = "0.5.11"
promtool = "3.16.0"
terraform = "1.17.2"
EOF
  echo readme >README.md
  git add . && git commit -qm base
  base="$(git rev-parse HEAD)"
}

# Commits the working tree and runs the script from base to that commit.
detect() {
  git add -A && git commit -qm head
  run --separate-stderr "${script}" "${base}" "$(git rev-parse HEAD)"
}

change_terraform() {
  mkdir -p terraform/alunduil && echo '# x' >terraform/alunduil/main.tf
}

# Usage: change_sidecar <tool>
change_sidecar() {
  mkdir -p ".mise/locks/$1/1.0.0" && echo x >".mise/locks/$1/1.0.0/uv.lock"
}

@test "a change outside the planned paths plans nothing" {
  echo changed >README.md
  detect
  [[ ${output} == false ]]
}

@test "a Terraform change plans" {
  change_terraform
  detect
  [[ ${output} == true ]]
}

@test "a terraform-apply.yml change plans" {
  mkdir -p .github/workflows && echo '# x' >.github/workflows/terraform-apply.yml
  detect
  [[ ${output} == true ]]
}

@test "a bump to a tool that plan never installs plans nothing" {
  sed -i 's/^prek = .*/prek = "0.5.12"/; $a just = "1.59.0"' mise.toml
  detect
  [[ ${output} == false ]]
}

@test "reordering PLAN_TOOLS entries plans nothing" {
  sed -i '/^promtool =/{h;d}; /^terraform =/G' mise.toml
  detect
  [[ ${output} == false ]]
}

@test "a bump to a PLAN_TOOLS entry plans" {
  sed -i 's/^promtool = .*/promtool = "3.17.0"/' mise.toml
  detect
  [[ ${output} == true ]]
}

@test "a settings change plans" {
  sed -i 's/^locked = true/locked = false/' mise.toml
  detect
  [[ ${output} == true ]]
}

@test "renaming a PLAN_TOOLS entry to its backend-qualified key plans" {
  sed -i 's/^terraform =/"aqua:hashicorp\/terraform" =/' mise.toml
  detect
  [[ ${output} == true ]]
}

@test "adding a backend-qualified key beside a PLAN_TOOLS entry plans" {
  echo '"aqua:hashicorp/terraform" = "1.0.0"' >>mise.toml
  detect
  [[ ${output} == true ]]
}

@test "a mise file that fails to parse plans" {
  echo '[tools' >>mise.toml
  detect
  [[ ${output} == true ]]
}

@test "a tool bump beside a Terraform change plans" {
  sed -i 's/^prek = .*/prek = "0.5.12"/' mise.toml
  change_terraform
  detect
  [[ ${output} == true ]]
}

@test "a mise file missing at the merge base plans" {
  echo 'lockfile_version = 3' >mise.lock
  detect
  [[ ${output} == true ]]
}

@test "adding any mise config, lock, or rc file plans" {
  for file in mise.local.toml .mise.toml .config/mise.toml .config/mise/conf.d/x.toml \
    mise.ci.toml mise.local.lock .tool-versions .miserc.toml terraform/mise.toml \
    .mise/config.toml; do
    git reset -q --hard "${base}"
    mkdir -p "$(dirname "${file}")"
    echo '[tools]' >"${file}"
    detect
    [[ ${output} == true ]] || {
      echo "not held: ${file}" >&2
      return 1
    }
  done
}

@test "a lock sidecar for a tool that plan never installs plans nothing" {
  change_sidecar ansible-core
  detect
  [[ ${output} == false ]]
}

@test "a lock sidecar for a PLAN_TOOLS entry plans" {
  change_sidecar terraform
  detect
  [[ ${output} == true ]]
}

@test "a lock sidecar for a backend-qualified tool plans" {
  change_sidecar pypi:terraform
  detect
  [[ ${output} == true ]]
}

@test "moving a file out of the planned paths plans" {
  change_terraform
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

@test "an empty PLAN_TOOLS fails" {
  sed -i 's/^terraform = .*/terraform = "1.18.0"/' mise.toml
  PLAN_TOOLS='' detect
  [[ ${status} -ne 0 ]]
  [[ ${output} != *false* ]]
}
