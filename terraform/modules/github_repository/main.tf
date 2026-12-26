# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

locals {
  # Merge commits are the only merge method that breaks linear history.
  merge_commits = var.merge_method == "merge"

  # Only jobs that report on every pull request belong here; a required check
  # that never reports blocks every merge.
  shared_required_checks = ["Run pre-commit hooks"]
}

resource "github_repository" "this" {
  name         = var.name
  description  = var.description
  homepage_url = var.homepage_url
  topics       = var.topics

  visibility                  = "public"
  has_issues                  = true
  has_projects                = false
  has_wiki                    = false
  has_discussions             = var.has_discussions
  allow_merge_commit          = local.merge_commits
  allow_squash_merge          = var.merge_method == "squash"
  allow_rebase_merge          = false
  squash_merge_commit_title   = "PR_TITLE"
  squash_merge_commit_message = "PR_BODY"
  merge_commit_title          = "MERGE_MESSAGE"
  merge_commit_message        = "PR_TITLE"
  delete_branch_on_merge      = true
  archive_on_destroy          = true

  # GitHub auto-merge never applies Renovate's ruleset bypass, so Renovate
  # merges its pull requests through its own merge call instead.
  allow_auto_merge = false

  security_and_analysis {
    secret_scanning {
      status = "enabled"
    }
    secret_scanning_push_protection {
      status = "enabled"
    }
  }

  dynamic "template" {
    for_each = var.template != null ? [var.template] : []
    content {
      owner                = template.value.owner
      repository           = template.value.repository
      include_all_branches = template.value.include_all_branches
    }
  }
}

resource "github_branch_default" "this" {
  repository = github_repository.this.name
  branch     = var.default_branch
}

locals {
  # Mode "always" lets the admin push directly, not only merge.
  admin_bypass_actor = {
    actor_id    = 5 # built-in repository "admin" role
    actor_type  = "RepositoryRole"
    bypass_mode = "always"
  }

  renovate_actor = {
    actor_id   = 2740 # GET /apps/renovate
    actor_type = "Integration"
  }

  hook_fix_actor = {
    actor_id    = 5305353 # docs/how-to/create-hook-fix-github-app.md
    actor_type  = "Integration"
    bypass_mode = "always"
  }
}

# Rulesets rather than classic github_branch_protection: rulesets are GitHub's
# strategic mechanism and the only one with first-class bypass actors. Bypass
# actors are per ruleset, so each ruleset holds one policy and a bypass skips
# that policy alone.
resource "github_repository_ruleset" "default" {
  name        = "default"
  repository  = github_repository.this.name
  target      = "branch"
  enforcement = "active"

  depends_on = [github_branch_default.this]

  conditions {
    ref_name {
      include = ["~DEFAULT_BRANCH"]
      exclude = []
    }
  }

  bypass_actors {
    actor_id    = local.admin_bypass_actor.actor_id
    actor_type  = local.admin_bypass_actor.actor_type
    bypass_mode = local.admin_bypass_actor.bypass_mode
  }

  # No required_signatures: GitHub already signs the merges it makes, so it
  # would be redundant on the default branch while adding friction to direct
  # pushes.
  rules {
    deletion                = true
    non_fast_forward        = true
    required_linear_history = !local.merge_commits
  }
}

moved {
  from = github_repository_ruleset.default_branch
  to   = github_repository_ruleset.default
}

# The admin bypasses because a solo maintainer can't satisfy a required review.
resource "github_repository_ruleset" "review" {
  name        = "review"
  repository  = github_repository.this.name
  target      = "branch"
  enforcement = "active"

  depends_on = [github_branch_default.this]

  conditions {
    ref_name {
      include = ["~DEFAULT_BRANCH"]
      exclude = []
    }
  }

  # Mode "pull_request" lets Renovate merge its pull requests without letting
  # it push to the default branch.
  dynamic "bypass_actors" {
    for_each = concat(
      [local.admin_bypass_actor],
      var.required_status_checks.renovate_automerge ? [merge(local.renovate_actor, { bypass_mode = "pull_request" })] : [],
    )
    content {
      actor_id    = bypass_actors.value.actor_id
      actor_type  = bypass_actors.value.actor_type
      bypass_mode = bypass_actors.value.bypass_mode
    }
  }

  rules {
    # Code owner review applies even when the review count is 0, but only if
    # the default branch has a CODEOWNERS file.
    pull_request {
      required_approving_review_count   = 0
      require_code_owner_review         = true
      dismiss_stale_reviews_on_push     = true
      require_last_push_approval        = true
      required_review_thread_resolution = true
    }
  }
}

# No bypass actors: a merge that bypasses any ruleset skips every rule its
# merger can bypass, so bypassing review would skip these checks too.
resource "github_repository_ruleset" "checks" {
  name        = "checks"
  repository  = github_repository.this.name
  target      = "branch"
  enforcement = "active"

  depends_on = [github_branch_default.this]

  conditions {
    ref_name {
      include = ["~DEFAULT_BRANCH"]
      exclude = []
    }
  }

  rules {
    required_status_checks {
      strict_required_status_checks_policy = var.required_status_checks.require_up_to_date

      dynamic "required_check" {
        for_each = concat(
          local.shared_required_checks,
          var.required_status_checks.ci_results_check ? ["Check CI results"] : [],
          var.required_status_checks.codecov_project_check ? ["codecov/project"] : [],
          var.required_status_checks.contexts,
        )
        content {
          context = required_check.value
        }
      }
    }
  }
}

moved {
  from = github_repository_ruleset.checks[0]
  to   = github_repository_ruleset.checks
}

# With mode "pull_request", these checks also gate the admin's direct pushes.
# Bypassing review skips them too.
resource "github_repository_ruleset" "admin_bypassable_checks" {
  count = length(var.required_status_checks.admin_bypassable_contexts) > 0 ? 1 : 0

  name        = "admin-bypassable-checks"
  repository  = github_repository.this.name
  target      = "branch"
  enforcement = "active"

  depends_on = [github_branch_default.this]

  conditions {
    ref_name {
      include = ["~DEFAULT_BRANCH"]
      exclude = []
    }
  }

  bypass_actors {
    actor_id    = local.admin_bypass_actor.actor_id
    actor_type  = local.admin_bypass_actor.actor_type
    bypass_mode = "pull_request"
  }

  rules {
    required_status_checks {
      dynamic "required_check" {
        for_each = var.required_status_checks.admin_bypassable_contexts
        content {
          context = required_check.value
        }
      }
    }
  }
}

# Without this, anyone who can push to a Renovate branch could add commits to a
# pull request Renovate then merges past review.
resource "github_repository_ruleset" "renovate" {
  count = var.required_status_checks.renovate_automerge ? 1 : 0

  name        = "renovate"
  repository  = github_repository.this.name
  target      = "branch"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["refs/heads/renovate/**"]
      exclude = [for pattern in var.unprotected_renovate_branches : "refs/heads/${pattern}"]
    }
  }

  # Renovate pushes to its branches directly, so it needs mode "always" here.
  # The hook-fix App is the one other actor trusted to add commits that
  # Renovate then merges past review. An App that pushes only to branches it
  # opens gets those branches excluded instead, because a bypass reaches
  # every Renovate branch.
  dynamic "bypass_actors" {
    for_each = [
      local.admin_bypass_actor,
      merge(local.renovate_actor, { bypass_mode = "always" }),
      local.hook_fix_actor,
    ]
    content {
      actor_id    = bypass_actors.value.actor_id
      actor_type  = bypass_actors.value.actor_type
      bypass_mode = bypass_actors.value.bypass_mode
    }
  }

  rules {
    update = true
  }
}

# A tag push can publish to a registry that can't recall an upload, so a moved
# tag leaves the registry and the repository silently disagreeing. The admin
# bypass keeps a botched tag fixable.
resource "github_repository_ruleset" "immutable_tags" {
  name        = "immutable-tags"
  repository  = github_repository.this.name
  target      = "tag"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["~ALL"]
      exclude = []
    }
  }

  bypass_actors {
    actor_id    = local.admin_bypass_actor.actor_id
    actor_type  = local.admin_bypass_actor.actor_type
    bypass_mode = local.admin_bypass_actor.bypass_mode
  }

  # No non_fast_forward: update already blocks fast-forwards.
  rules {
    deletion = true
    update   = true
  }
}

locals {
  release_tag_patterns = distinct(concat(
    flatten([for env in var.environments : env.deployment_tags]),
    var.release_tag_patterns,
  ))
}

# An environment's deployment_tags match a tag's name, not its creator, so only
# this ruleset limits who can create a release tag. Bypass actors are per
# ruleset, so keeping it apart from immutable-tags lets an actor create release
# tags without also being able to move or delete them.
resource "github_repository_ruleset" "release_tags" {
  count = length(local.release_tag_patterns) > 0 ? 1 : 0

  name        = "release-tags"
  repository  = github_repository.this.name
  target      = "tag"
  enforcement = "active"

  conditions {
    ref_name {
      include = [for pattern in local.release_tag_patterns : "refs/tags/${pattern}"]
      exclude = []
    }
  }

  bypass_actors {
    actor_id    = local.admin_bypass_actor.actor_id
    actor_type  = local.admin_bypass_actor.actor_type
    bypass_mode = local.admin_bypass_actor.bypass_mode
  }

  rules {
    creation = true
  }
}

locals {
  # Referencing github_repository.this would defer the read below to apply
  # whenever the repository has a pending change, and force a needless
  # replacement.
  immutable_releases_endpoint = "repos/alunduil/${var.name}/immutable-releases"

  # A repository that doesn't exist yet returns a body without this field.
  immutable_releases_enabled = try(jsondecode(data.github_rest_api.immutable_releases[0].body).enabled, false)
}

data "github_rest_api" "immutable_releases" {
  count = var.immutable_releases ? 1 : 0

  endpoint = local.immutable_releases_endpoint
}

# The provider has no resource for this setting
# (integrations/terraform-provider-github#2746). A destroy provisioner would
# turn the setting off when that resource replaces this one.
resource "terraform_data" "immutable_releases" {
  count = var.immutable_releases ? 1 : 0

  depends_on = [github_repository.this]

  # While the setting is off, timestamp() makes the trigger unknown until apply,
  # which forces a replacement. It then resolves to true, so the next plan is
  # clean.
  triggers_replace = local.immutable_releases_enabled ? true : timestamp() != ""

  # gh reads GITHUB_TOKEN from the environment, which the provider also uses.
  provisioner "local-exec" {
    command = "gh api --method PUT \"$ENDPOINT\""
    environment = {
      ENDPOINT = local.immutable_releases_endpoint
    }
  }
}

# Load-bearing for Renovate, not just for the GitHub UI: Renovate's
# vulnerabilityAlerts handling reads this advisory feed to raise its fix PRs,
# and goes quiet if the feed is off.
resource "github_repository_vulnerability_alerts" "this" {
  repository = github_repository.this.name
}

# Off because Renovate owns dependency PRs here and already fixes the
# advisories the feed above surfaces — GitHub's own fix PRs would duplicate it.
# Declared rather than omitted so enabling it in the UI drifts back off.
resource "github_repository_dependabot_security_updates" "this" {
  repository = github_repository.this.name
  enabled    = false
}

# A workflow's own permissions: block overrides this outright, so this governs
# only the jobs that declare none.
resource "github_workflow_repository_permissions" "this" {
  repository                       = github_repository.this.name
  default_workflow_permissions     = "read"
  can_approve_pull_request_reviews = false
}

locals {
  # Actions two or more repos call, counting those nested in composite actions.
  baseline_allowed_action_patterns = [
    "8c6794b6/hpc-codecov-action@*",
    "amannn/action-semantic-pull-request@*",
    "haskell-actions/setup@*",
    "j178/prek-action@*",
    "jdx/mise-action@*",
    "Kleidukos/get-tested@*",
    "Kleidukos/get-tested/setup-get-tested@*",
    "pnpm/action-setup@*",
    "Swatinem/rust-cache@*",
    "tox-dev/action-pre-commit-uv@*",
  ]
}

# A workflow calling an unlisted action fails at job setup, so allow-list a new
# action before merging the workflow that calls it.
resource "github_actions_repository_permissions" "this" {
  repository           = github_repository.this.name
  allowed_actions      = "selected"
  sha_pinning_required = true

  allowed_actions_config {
    github_owned_allowed = true
    verified_allowed     = true
    patterns_allowed     = concat(local.baseline_allowed_action_patterns, var.allowed_action_patterns)
  }
}

resource "github_repository_environment" "this" {
  for_each = var.environments

  repository  = github_repository.this.name
  environment = each.key

  # An environment without an approval keeps GitHub's defaults.
  prevent_self_review = try(each.value.approval.prevent_self_review, false)
  can_admins_bypass   = try(each.value.approval.can_admins_bypass, true)

  dynamic "reviewers" {
    for_each = each.value.approval[*]
    content {
      users = reviewers.value.reviewers
    }
  }

  dynamic "deployment_branch_policy" {
    for_each = length(concat(each.value.deployment_branches, each.value.deployment_tags)) > 0 ? [1] : []
    content {
      protected_branches     = false
      custom_branch_policies = true
    }
  }
}

locals {
  deployment_policies = merge([
    for env_name, env in var.environments : merge(
      {
        for pattern in env.deployment_branches :
        "${env_name}:branch:${pattern}" => { environment = env_name, branch = pattern, tag = null }
      },
      {
        for pattern in env.deployment_tags :
        "${env_name}:tag:${pattern}" => { environment = env_name, branch = null, tag = pattern }
      },
    )
  ]...)
}

resource "github_repository_environment_deployment_policy" "this" {
  for_each = local.deployment_policies

  repository     = github_repository.this.name
  environment    = github_repository_environment.this[each.value.environment].environment
  branch_pattern = each.value.branch
  tag_pattern    = each.value.tag
}

moved {
  from = github_repository_environment_deployment_policy.this["project-sync:main"]
  to   = github_repository_environment_deployment_policy.this["project-sync:branch:main"]
}

resource "github_repository_pages" "this" {
  count = var.pages != null ? 1 : 0

  repository     = github_repository.this.name
  build_type     = var.pages.build_type
  cname          = var.pages.cname
  https_enforced = var.pages.https_enforced

  # source is only valid for build_type = "legacy"; the GitHub API rejects it
  # for workflow builds.
  dynamic "source" {
    for_each = var.pages.build_type == "legacy" ? [1] : []
    content {
      branch = var.default_branch
    }
  }
}

# Contributors to personal repositories work from forks. The empty list makes
# an apply remove any collaborator or invitation added outside Terraform.
resource "github_repository_collaborators" "this" {
  repository = github_repository.this.name
}
