# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

mock_provider "github" {
  source = "./tests/mocks"
}

variables {
  name = "example"
}

run "no_collaborators" {
  command = plan

  assert {
    condition     = length(github_repository_collaborators.this.user) == 0
    error_message = "A personal repository has no user collaborators; contributors work from forks."
  }

  assert {
    condition     = length(github_repository_collaborators.this.team) == 0
    error_message = "A personal repository has no team collaborators."
  }
}
