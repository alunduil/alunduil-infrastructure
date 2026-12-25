# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

mock_provider "github" {
  source = "./tests/mocks"
}

variables {
  name = "example"
}

run "code_owner_review_gates_everyone_but_the_admin" {
  command = plan

  assert {
    condition     = github_repository_ruleset.review.rules[0].pull_request[0].require_code_owner_review
    error_message = "Every repository must require code owner review."
  }

  assert {
    condition = [
      for actor in github_repository_ruleset.review.bypass_actors :
      "${actor.actor_type}:${actor.actor_id}:${actor.bypass_mode}"
    ] == ["RepositoryRole:5:always"]
    error_message = "Without renovate_automerge, only the admin role may bypass review."
  }
}

run "renovate_bypasses_review_only_by_merging" {
  command = plan

  variables {
    required_status_checks = { renovate_automerge = true }
  }

  assert {
    condition = toset([
      for actor in github_repository_ruleset.review.bypass_actors :
      "${actor.actor_type}:${actor.actor_id}:${actor.bypass_mode}"
    ]) == toset(["RepositoryRole:5:always", "Integration:2740:pull_request"])
    error_message = "Renovate may bypass review only through a pull request."
  }
}
