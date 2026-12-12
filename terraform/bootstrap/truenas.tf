# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

# The TrueNAS API key, read by `just truenas`. An empty shell:
# scripts/configure-truenas-secrets.sh adds the version, so the key never
# reaches this layer's state. No deployer is granted access, because no
# workflow reaches TrueNAS.
resource "google_secret_manager_secret" "truenas_api_key" {
  project   = google_project.env.project_id
  secret_id = "truenas-api-key"

  replication {
    auto {}
  }

  depends_on = [google_project_service.secretmanager]
}

# TrueNAS's Google Drive credential (C-16): the OAuth client and the token its
# consent returns. Empty shells: scripts/configure-truenas-drive-secrets.sh adds
# the versions. No deployer is granted access, for the same reason as above.
resource "google_secret_manager_secret" "truenas_google_drive" {
  for_each = toset(["client-id", "client-secret", "token"])

  project   = google_project.env.project_id
  secret_id = "truenas-google-drive-${each.key}"

  replication {
    auto {}
  }

  depends_on = [google_project_service.secretmanager]
}
