#!/usr/bin/env bats
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

bats_require_minimum_version 1.5.0

old=55cc8345863c7cc4c66a329aec7e433d2d1c52a9
new=0400d5f644dc74513175e3cd8d07132dd4860809

setup() {
  script="${BATS_TEST_DIRNAME}/github-action-pins-only.sh"

  cd "${BATS_TEST_TMPDIR}" || return
  git init -q -b main
  git config user.email test@example.com
  git config user.name test
  mkdir -p action
  cat >action/action.yml <<EOF2
runs:
  steps:
    - uses: actions/cache@${old} # v6
    - uses: jdx/mise-action@${old} # v4
    - uses: actions/cache/restore@${old}  # v6
      with:
        path: x
EOF2
  git add . && git commit -qm base
  base="$(git rev-parse HEAD)"
}

# Commits the working tree and runs the script from base to that commit.
detect() {
  git add -A && git commit -qm head
  run --separate-stderr "${script}" "${base}" "$(git rev-parse HEAD)"
}

@test "swapping a GitHub-owned action's SHA passes" {
  sed -i "s|actions/cache@${old} # v6|actions/cache@${new} # v6.1.0|" action/action.yml
  detect
  [[ ${output} == true ]]
}

@test "changing only a GitHub-owned action's version comment passes" {
  sed -i "s|actions/cache@${old} # v6|actions/cache@${old} # v6.1.0|" action/action.yml
  detect
  [[ ${output} == true ]]
}

@test "a subpath swap with a two-space comment passes" {
  sed -i "s|actions/cache/restore@${old}|actions/cache/restore@${new}|" action/action.yml
  detect
  [[ ${output} == true ]]
}

@test "swapping a third-party action's SHA holds" {
  sed -i "s|jdx/mise-action@${old}|jdx/mise-action@${new}|" action/action.yml
  detect
  [[ ${output} == false ]]
}

@test "a pin swap beside another change holds" {
  sed -i "s|actions/cache@${old}|actions/cache@${new}|; s|path: x|path: y|" action/action.yml
  detect
  [[ ${output} == false ]]
}

@test "a pin swap beside a change to another file holds" {
  sed -i "s|actions/cache@${old}|actions/cache@${new}|" action/action.yml
  echo x >README.md
  detect
  [[ ${output} == false ]]
}

@test "swapping to a tag holds" {
  sed -i "s|actions/cache@${old} # v6|actions/cache@v6.1.0|" action/action.yml
  detect
  [[ ${output} == false ]]
}

@test "swapping to an abbreviated SHA holds" {
  sed -i "s|actions/cache@${old}|actions/cache@${new:0:7}|" action/action.yml
  detect
  [[ ${output} == false ]]
}

@test "swapping one GitHub-owned action for another holds" {
  sed -i "s|actions/cache@${old}|actions/checkout@${new}|" action/action.yml
  detect
  [[ ${output} == false ]]
}

@test "an owner that only starts with actions holds" {
  sed -i "s|actions/cache@${old}|actions-x/cache@${new}|" action/action.yml
  detect
  [[ ${output} == false ]]
}

@test "moving a pin to another step holds" {
  sed -i "s|    - uses: actions/cache@${old}|      uses: actions/cache@${new}|" action/action.yml
  detect
  [[ ${output} == false ]]
}

@test "a mode change beside a pin swap holds" {
  sed -i "s|actions/cache@${old}|actions/cache@${new}|" action/action.yml
  chmod +x action/action.yml
  detect
  [[ ${output} == false ]]
}

@test "an empty diff holds" {
  git commit -q --allow-empty -m head
  run --separate-stderr "${script}" "${base}" HEAD
  [[ ${output} == false ]]
}

@test "a base commit outside the repository fails" {
  run "${script}" 0000000000000000000000000000000000000000 HEAD
  [[ ${status} -ne 0 ]]
  [[ ${output} != *true* ]]
}
