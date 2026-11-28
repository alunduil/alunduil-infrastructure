# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

mock_provider "github" {
  source = "./tests/mocks"
}

variables {
  name = "example"
}

run "collaborators_get_write_access" {
  command = plan

  variables {
    collaborators = ["octocat", "hubot"]
  }

  assert {
    condition = (
      toset([for u in github_repository_collaborators.this.user : u.username]) == toset(["octocat", "hubot"])
      && alltrue([for u in github_repository_collaborators.this.user : u.permission == "push"])
    )
    error_message = "Every listed collaborator must get write access."
  }
}

run "no_collaborators_still_manages_the_list" {
  command = plan

  assert {
    condition     = length(github_repository_collaborators.this.user) == 0
    error_message = "A repository without collaborators must still declare an empty list, so an apply removes anyone added outside Terraform."
  }
}
