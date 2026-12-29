<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Rotate Home Assistant's scrape token

Replaces C-44, the long-lived access token the alloy add-on on A-02 sends as
its scrape's `bearer_token`.

You need to sign in to Home Assistant as the user that owns the token, and
`gcx` configured for the stack.

Home Assistant holds any number of long-lived tokens at once. Leave the old one
in place until step 5, so the scrape keeps authenticating throughout.

1. In Home Assistant, open your profile's **Security** tab. Under
   **Long-lived access tokens**, create a token and copy its value. Give
   it a name the old token doesn't have, and update C-44's heading in the
   [asset register](../reference/asset-register.md) to match.

2. Open **Settings → Add-ons → Grafana Alloy → Configuration → ⋮ → Edit in
   YAML**. Replace the `bearer_token` value inside
   `prometheus.scrape "home_assistant"` with the new token, then save.

3. Restart the add-on from its **Info** tab. Alloy reads `additional_config`
   only at startup.

4. Confirm the scrape authenticates with the new token:

   ```sh
   gcx metrics query 'up{job="home-assistant"}'
   ```

   The result is `1`. On the **Security** tab, the new token's **Last used**
   is recent, from the address the old token was last used from, and the old
   token's stops changing. A result of `0` means Home Assistant rejected the token:
   reopen the YAML and check the saved value.

5. Delete the old token on the **Security** tab.
