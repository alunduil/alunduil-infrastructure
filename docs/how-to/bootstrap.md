<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Run the first-time bootstrap

Stands up CI authentication (Workload Identity Federation, deployer
service accounts, Cloudflare deployer tokens) and populates the GitHub
Actions secrets here, in `blog.alunduil.com`, and in
`release-gate`. Run when starting from
scratch or rotating the core credentials.

## Prerequisites

- A bootstrap Cloudflare API token—see
  [create-bootstrap-cloudflare-token.md](create-bootstrap-cloudflare-token.md).
- The two Terraform GitHub Apps created and installed—see
  [create-terraform-github-apps.md](create-terraform-github-apps.md).
- Grafana Cloud credentials—see
  [create-grafana-git-sync-token.md](create-grafana-git-sync-token.md).
- A Git Sync GitHub App created and installed—see
  [create-git-sync-github-app.md](create-git-sync-github-app.md).
- The hook-fix GitHub App created and installed—see
  [create-hook-fix-github-app.md](create-hook-fix-github-app.md).
- The hook-fix self-test GitHub App created and installed—see
  [create-hook-fix-selftest-github-app.md](create-hook-fix-selftest-github-app.md).
- The release gate GitHub App created and installed—see
  [create-release-gate-github-app.md](create-release-gate-github-app.md).
- The Grafana GitHub data source App created and installed—see
  [create-grafana-github-app.md](create-grafana-github-app.md).
- Two Tailscale trust credentials—see
  [create-tailscale-trust-credential.md](create-tailscale-trust-credential.md).
- TrueNAS's Google Drive OAuth client—see
  [configure-truenas-google-drive.md](configure-truenas-google-drive.md).
- `gh` authenticated with the `project` scope: `gh auth refresh -s project`.

## Run

The Cloudflare and Grafana tokens are created by hand and revoked once
the apply finishes, so every run needs a fresh pair.

```sh
gcloud auth application-default login
export TF_VAR_billing_account_id=XXXXXX-XXXXXX-XXXXXX
export TF_VAR_cloudflare_bootstrap_token=...
export TF_VAR_grafana_cloud_access_policy_token=...

just bootstrap
```

`just bootstrap` then prompts for the two Terraform Apps' IDs and private
keys, read-only for plan and read-write for apply, and stores them in
Secret Manager. Later runs prompt only for an empty one. Set
`TERRAFORM_PLAN_APP_ID`, `TERRAFORM_PLAN_APP_PRIVATE_KEY_FILE`,
`TERRAFORM_APPLY_APP_ID`, and `TERRAFORM_APPLY_APP_PRIVATE_KEY_FILE`
to answer without the prompts.

It then prompts for the Git Sync App's ID, installation ID,
and private key, and stores them in Secret Manager. Later runs skip them.
Set `GIT_SYNC_APP_ID`, `GIT_SYNC_APP_INSTALLATION_ID`, and
`GIT_SYNC_APP_PRIVATE_KEY_FILE` to answer without the prompt, or press
Enter at each to defer until the App exists. To replace a stored key, see
[rotate-git-sync-app-key.md](rotate-git-sync-app-key.md).

It then prompts for the Grafana GitHub data source App's ID, installation
ID, and private key. Later runs prompt only for an empty one. Set
`GRAFANA_GITHUB_APP_ID`, `GRAFANA_GITHUB_APP_INSTALLATION_ID`, and
`GRAFANA_GITHUB_APP_PRIVATE_KEY_FILE` to answer without the prompts, or
press Enter at each to defer until the App exists.

It then prompts the same way for the two Tailscale trust credential client
IDs, read-only for plan and read-write for apply. Set
`TAILSCALE_CLIENT_ID_RO` and `TAILSCALE_CLIENT_ID_RW` to answer without the
prompts, or press Enter at each to defer until the credentials exist.

It also prompts for the hook-fix App's ID and private key, and stores
them in Secret Manager. Later runs prompt only for an empty one. Set
`HOOK_FIX_APP_ID` and `HOOK_FIX_APP_PRIVATE_KEY_FILE` to answer without
the prompts, or press Enter at each to defer until the App exists.

It then prompts the same way for the hook-fix self-test App's ID and
private key. Set `HOOK_FIX_SELFTEST_APP_ID` and
`HOOK_FIX_SELFTEST_APP_PRIVATE_KEY_FILE` to answer without the prompts.

It also prompts for the release gate App's private key, and stores it in
Secret Manager. Later runs skip it. Set `RELEASE_GATE_APP_PRIVATE_KEY_FILE`
to answer without the prompt, or press Enter to defer until the App exists.
After the apply, [set the webhook
secret](create-release-gate-github-app.md#set-the-webhook-secret) in the
App.

It then prompts for TrueNAS's Google Drive OAuth client, as the path to
its JSON file, and opens a browser to authorize the client. Later runs
skip whatever is stored. Set `TRUENAS_DRIVE_CLIENT_FILE` to answer without
the prompt, or press Enter to defer until the client exists.
After a new authorization, it prints the values to [give to
TrueNAS](configure-truenas-google-drive.md#give-the-credential-to-truenas).

The blog's Pages build needs wiring to the federation once, in
`blog.alunduil.com`.
