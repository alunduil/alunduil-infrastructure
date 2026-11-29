#!/usr/bin/env bats
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

setup() {
  script="${BATS_TEST_DIRNAME}/detect-plan-changes.sh"
  compare="${BATS_TEST_DIRNAME}/lib/compare-mise-plan-tools.py"
  export GITHUB_REPOSITORY=owner/repo NUMBER=1 BASE_SHA=base HEAD_SHA=head
  export PLAN_TOOLS='terraform promtool'
  export TREES="${BATS_TEST_TMPDIR}/trees"
  mkdir -p "${TREES}/merge-base" "${TREES}/head" "${BATS_TEST_TMPDIR}/bin"
  printf '[tools]\nprek = "0.5.11"\nterraform = "1.17.2"\n' >"${TREES}/merge-base/mise.toml"

  # Serves the pull request's files from FILES and each commit's contents
  # from TREES/<sha>/.
  cat >"${BATS_TEST_TMPDIR}/bin/gh" <<'EOF'
#!/bin/bash
for arg; do [[ ${arg} == repos/* ]] && endpoint="${arg}"; done
case "${endpoint}" in
  */pulls/*/files) printf '%s\n' "${FILES}" ;;
  */compare/*) echo merge-base ;;
  */contents/*)
    path="${endpoint#*/contents/}"
    cat "${TREES}/${path#*ref=}/${path%%\?*}" 2>/dev/null
    ;;
esac
EOF
  chmod +x "${BATS_TEST_TMPDIR}/bin/gh"
  PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
  cd "${BATS_TEST_TMPDIR}" || return
}

# Writes the head's mise.toml from the given content.
head_mise_toml() {
  printf '%s\n' "$1" >"${TREES}/head/mise.toml"
}

# detect <changed files, one per line>
detect() {
  run env FILES="$1" "${script}" "${compare}"
}

@test "a change outside the planned paths plans nothing" {
  detect README.md
  [[ ${output} == false ]]
}

@test "a Terraform change plans" {
  detect terraform/alunduil/main.tf
  [[ ${output} == true ]]
}

@test "a bump to a tool plan never installs plans nothing" {
  head_mise_toml $'[tools]\nprek = "0.5.12"\nterraform = "1.17.2"'
  detect mise.toml
  [[ ${output} == false ]]
}

@test "a bump to a plan tool plans" {
  head_mise_toml $'[tools]\nprek = "0.5.11"\nterraform = "1.18.0"'
  detect mise.toml
  [[ ${output} == true ]]
}

@test "a tool bump beside a Terraform change plans" {
  head_mise_toml $'[tools]\nprek = "0.5.12"\nterraform = "1.17.2"'
  detect $'mise.toml\nterraform/alunduil/main.tf'
  [[ ${output} == true ]]
}

@test "a mise file missing at the merge base plans" {
  printf 'lockfile_version = 3\n' >"${TREES}/head/mise.lock"
  detect mise.lock
  [[ ${output} == true ]]
}
