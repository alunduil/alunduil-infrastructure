<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Configure TrueNAS's Google Drive credential

TrueNAS's Cloud Sync tasks reach Google Drive through C-16, an OAuth grant
to a client in the `alunduil` Google Cloud project. Follow this guide to
create that client, authorize it, and give it to TrueNAS. Run it again
when the grant stops working.

## Prerequisites

- `gcloud` authenticated with write access to Secret Manager in `alunduil`.
- `rclone` and `jq` on the workstation, and a browser on the same machine.
- `just bootstrap` applied, so the `truenas-google-drive-*` secrets exist.

## Create the client

Google offers no API for creating OAuth clients, so this step happens in
the Cloud console. An app left in Testing expires its grants after seven
days, so publish it.

1. Open [Google Auth Platform](https://console.cloud.google.com/auth/overview?project=alunduil).
2. Under **Audience**, select **Publish app** and confirm, so the
   publishing status reads **In production**.
3. Under **Data Access**, add the scope
   `https://www.googleapis.com/auth/drive`.
4. Under **Clients**, create a client of type **Desktop app**, named
   `truenas-cloud-sync`. Leave it non-agentic.
5. Copy the client ID and the client secret from the dialog that follows.

## Store and authorize the client

```sh
just configure-truenas-drive
```

Paste the client ID and secret at the prompts, then approve access in the
browser that opens. Google warns that it hasn't verified the app; continue
past the warning, since you own the app.

To replace the client, supply both values:

```sh
TRUENAS_DRIVE_CLIENT_ID=<id> TRUENAS_DRIVE_CLIENT_SECRET=<secret> just configure-truenas-drive
```

To authorize the stored client again after the grant is revoked:

```sh
TRUENAS_DRIVE_REAUTHORIZE=1 just configure-truenas-drive
```

## Give the credential to TrueNAS

1. In the TrueNAS web UI, open **Credentials → Backup Credentials**, then
   the Google Drive credential.
2. Select **Configure manually**.
3. Print each value and paste it into its field: `client-id` into **OAuth
   Client ID**, `client-secret` into **OAuth Client Secret**, and `token`
   into **Access Token**. Then save.

   ```sh
   for field in client-id client-secret token; do
     gcloud secrets versions access latest --project=alunduil \
       --secret "truenas-google-drive-${field}"
     echo
   done
   ```

4. Run a Cloud Sync task that uses the credential, and confirm it
   succeeds.

Revoke the previous grant at
<https://myaccount.google.com/connections> once the task succeeds.
