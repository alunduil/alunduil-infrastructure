# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

mock_provider "github" {
  source = "./tests/mocks"
}

variables {
  name = "example"
}

# These runs only plan: an apply would run the provisioner against GitHub.
run "unmanaged_by_default" {
  command = plan

  assert {
    condition     = length(terraform_data.immutable_releases) == 0
    error_message = "A repository that doesn't opt in must leave the setting alone."
  }
}

run "enabled_needs_no_change" {
  command = plan

  variables {
    immutable_releases = true
  }

  override_data {
    target          = data.github_rest_api.immutable_releases
    values          = { body = "{\"enabled\":true,\"enforced_by_owner\":false}" }
    override_during = plan
  }

  # An unknown trigger, which forces a replacement, would fail this assertion.
  assert {
    condition     = terraform_data.immutable_releases[0].triggers_replace == true
    error_message = "The trigger must be known while the setting is on."
  }
}
