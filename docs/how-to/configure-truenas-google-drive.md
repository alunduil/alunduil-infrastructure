<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Configure TrueNAS's Google Drive credential

TrueNAS's Cloud Sync tasks reach Google Drive through an OAuth client in
the `alunduil` Google Cloud project. Set the client up once, then give
its credential to TrueNAS. To replace the client or authorize it again,
see the last section.

## Prerequisites

- `gcloud` authenticated with write access to Secret Manager in `alunduil`.
- `rclone` and `jq` on the workstation, and a browser on the same machine.
- `just bootstrap` applied, so the `truenas-google-drive-*` secrets exist.

## Create the client

1. Open [Google Auth Platform](https://console.cloud.google.com/auth/overview?project=alunduil).
2. Under **Audience**, check that the user type is **External** and the
   publishing status reads **In production**. If it reads **Testing**,
   select **Publish app** and confirm: grants to an app in Testing
   expire after seven days.
3. Under **Data Access**, add the scope
   `https://www.googleapis.com/auth/drive` and save. Leave the
   verification fields empty and don't submit the app for verification:
   an unverified app still serves your own account.
4. Under **Clients**, create a client of type **Desktop app**, named
   `truenas-cloud-sync`. Leave it non-agentic.
5. Download the client's JSON file from the dialog that follows.

## Store and authorize the client

```sh
just configure-truenas-drive
```

At the prompt, give the path to the JSON file. Then approve access in the
browser that opens. Continue past Google's warning that it hasn't
verified the app, since the app is yours. The command then prints the
values for TrueNAS. Delete the JSON file afterwards, since it holds the
client secret.

## Give the credential to TrueNAS

1. In the TrueNAS web UI, open **Credentials → Backup Credentials**, then
   the Google Drive credential.
2. Select **Configure manually**.
3. Paste each value `just configure-truenas-drive` printed into the field
   of the same name, and save. **Access Token** is a collapsed row below
   the two client fields that reads **Token set**. Select the row to open
   it, and replace the whole value. To print the values again:

   ```sh
   for field in client-id client-secret token; do
     gcloud secrets versions access latest --project=alunduil \
       --secret "truenas-google-drive-${field}"
     echo
   done
   ```

4. Run a Cloud Sync task that uses the credential, and confirm it
   succeeds. Run it again more than an hour later: a token from another
   client can work until it expires, then fails with
   `unauthorized_client`.
5. Revoke the previous grant at
   <https://myaccount.google.com/connections>.

## Replace or reauthorize the client

To replace the client, create a new one as in
[Create the client](#create-the-client), then supply its JSON file:

```sh
TRUENAS_DRIVE_CLIENT_FILE=<path> just configure-truenas-drive
```

To authorize the stored client again after the grant is revoked:

```sh
TRUENAS_DRIVE_REAUTHORIZE=1 just configure-truenas-drive
```

Then [give the credential to TrueNAS](#give-the-credential-to-truenas).
