# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

# Every step is idempotent; safe to re-run after partial failure. The Grafana and
# Cloudflare tokens are created by hand, so every run needs a fresh pair — see
# docs/how-to/bootstrap.md.
[doc("Manual surface: state bucket → bootstrap layer → App credentials → CI secrets (here, blog.alunduil.com) → Projects v2 board fields.")]
bootstrap: && configure-hook-fix configure-hook-fix-selftest configure-release-gate configure-truenas-drive projects
    scripts/bootstrap-terraform-state.sh
    terraform -chdir=terraform/bootstrap init
    terraform -chdir=terraform/bootstrap apply
    scripts/configure-terraform-github-secrets.sh
    scripts/configure-git-sync-secrets.sh
    scripts/configure-grafana-github-secrets.sh
    scripts/configure-tailscale-secrets.sh
    scripts/configure-truenas-secrets.sh
    scripts/configure-github-secrets.sh

[doc("Store the hook-fix App's ID and private key in Secret Manager.")]
configure-hook-fix:
    scripts/configure-hook-fix-secrets.sh

[doc("Store the hook-fix self-test App's ID and private key in Secret Manager.")]
configure-hook-fix-selftest:
    scripts/configure-hook-fix-selftest-secrets.sh

[doc("Store the release gate App's private key in Secret Manager.")]
configure-release-gate:
    scripts/configure-release-gate-secrets.sh

[doc("Store TrueNAS's Google Drive OAuth client in Secret Manager and authorize it in the browser.")]
configure-truenas-drive:
    scripts/configure-truenas-drive-secrets.sh

[doc("Apply the Projects v2 board fields declared in github/projects/*.json.")]
projects:
    github/projects/bootstrap.sh

# Credentials: gcloud CLI auth with secretAccessor for the secret fetches,
# gcloud application-default for the google provider and GCS backend, and an
# authenticated gh for the github provider. Command substitution strips the
# PEM's trailing newline, as the plan/apply workflows' GITHUB_ENV heredoc does.
# Restoring it would leave local and CI applies flipping the base64 that
# grafana.tf encodes.
[doc("Break-glass local apply for the alunduil environment.")]
alunduil:
    #!/usr/bin/env bash
    set -euo pipefail
    # Every credential below is assigned before being exported: folded into one
    # statement, export's own success becomes the exit status and a failed fetch
    # reaches terraform as an empty value.
    export_secret() {
        local value
        value="$(gcloud secrets versions access latest --secret="$2" --project=alunduil)"
        export "$1=${value}"
    }
    export_secret TF_VAR_cloudflare_api_token cloudflare-api-token-deployer-rw
    export_secret TF_VAR_grafana_service_account_token grafana-provisioner-token
    export_secret TF_VAR_grafana_deployer_token grafana-deployer-token-rw
    export_secret TF_VAR_grafana_git_sync_app_private_key grafana-git-sync-app-private-key
    export_secret TF_VAR_grafana_git_sync_app_id grafana-git-sync-app-id
    export_secret TF_VAR_grafana_git_sync_app_installation_id grafana-git-sync-app-installation-id
    export_secret TF_VAR_grafana_github_app_id grafana-github-app-id
    export_secret TF_VAR_grafana_github_app_installation_id grafana-github-app-installation-id
    # No runner here to mint an OIDC token, so the operator supplies one.
    export_secret TF_VAR_tailscale_client_id tailscale-client-id-rw
    TF_VAR_tailscale_identity_token="${TAILSCALE_IDENTITY_TOKEN:?set to an OIDC token the tailnet trusts; see docs/how-to/create-tailscale-trust-credential.md}"
    export TF_VAR_tailscale_identity_token
    # The github provider reads GITHUB_TOKEN. CI injects a Terraform App token;
    # break-glass runs under the operator's identity.
    GITHUB_TOKEN="$(gh auth token)"
    export GITHUB_TOKEN
    terraform -chdir=terraform/alunduil init
    terraform -chdir=terraform/alunduil apply

# Credentials: gcloud CLI auth with secretAccessor on truenas-api-key, and
# gcloud application-default for the GCS backend. Needs a route to TrueNAS.
[doc("Plan and apply the TrueNAS configuration. No workflow runs this.")]
truenas:
    #!/usr/bin/env bash
    set -euo pipefail
    # Assigned before export, so a failed fetch stops here rather than
    # reaching terraform as an empty key.
    TRUENAS_API_KEY="$(gcloud secrets versions access latest --secret=truenas-api-key --project=alunduil)"
    export TRUENAS_API_KEY
    terraform -chdir=terraform/truenas init
    terraform -chdir=terraform/truenas apply

# Credentials: gcloud CLI auth with secretAccessor on the box's Alloy push token
# and Gmail app password, and read access to bootstrap-outputs.json.
[doc("Configure the NanoPi-NEO3 with Ansible over the tailnet.")]
[positional-arguments]
nanopi-neo3 *args:
    ansible-galaxy collection install -r ansible/requirements.yml
    ansible-playbook --inventory ansible/inventory.yml --limit nanopi-neo3 "$@" ansible/site.yml

# Argument list matches the one ci.yml hands kcov, so a local run covers
# what CI covers.
[doc("Run bats unit tests for shell helpers.")]
test:
    bats --recursive github/projects scripts

[doc("Run Terraform module tests against a mocked provider.")]
test-terraform:
    terraform -chdir=terraform/modules/github_repository init -backend=false -input=false
    terraform -chdir=terraform/modules/github_repository test
    terraform -chdir=terraform/modules/workflow_secret_reader init -backend=false -input=false
    terraform -chdir=terraform/modules/workflow_secret_reader test
