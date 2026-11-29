#!/usr/bin/env bats
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

setup() {
  script="${BATS_TEST_DIRNAME}/compare-mise-plan-tools.py"
  PLAN_TOOLS="$(awk '/^  PLAN_TOOLS:/ { sub(/^  PLAN_TOOLS: */, ""); print }' \
    "${BATS_TEST_DIRNAME}/../../.github/workflows/terraform-plan.yml")"
  [[ -n ${PLAN_TOOLS} ]]
  export PLAN_TOOLS

  cat >"${BATS_TEST_TMPDIR}/base.toml" <<'EOF'
[settings]
locked = true

[tools]
prek = "0.5.11"
promtool = "3.16.0"
terraform = "1.17.2"
EOF
}

# Compare base.toml with a copy the given sed script edits.
compare_edit() {
  sed "$1" "${BATS_TEST_TMPDIR}/base.toml" >"${BATS_TEST_TMPDIR}/head.toml"
  run python3 -I "${script}" "${BATS_TEST_TMPDIR}/base.toml" "${BATS_TEST_TMPDIR}/head.toml"
}

@test "a bump to a tool plan never installs counts as unchanged" {
  compare_edit "s/^prek = .*/prek = \"0.5.12\"/; \$a just = \"1.59.0\""
  [[ ${status} -eq 0 ]]
}

@test "a bump to a plan tool counts as changed" {
  compare_edit 's/^promtool = .*/promtool = "3.17.0"/'
  [[ ${status} -eq 1 ]]
}

@test "a settings change counts as changed" {
  compare_edit 's/^locked = true/locked = false/'
  [[ ${status} -eq 1 ]]
}

@test "renaming a plan tool to its backend-qualified key counts as changed" {
  compare_edit 's/^terraform =/"aqua:hashicorp\/terraform" =/'
  [[ ${status} -eq 1 ]]
}

@test "adding a backend-qualified key beside a plan tool counts as changed" {
  compare_edit "\$a \"aqua:hashicorp/terraform\" = \"1.0.0\""
  [[ ${status} -eq 1 ]]
}

@test "a file that fails to parse counts as changed" {
  compare_edit "\$a [tools"
  [[ ${status} -ne 0 ]]
}
