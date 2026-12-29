<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Rotate Home Assistant's scrape token

Replaces C-45, the token alloy on A-02 uses to scrape Home Assistant's metrics.

You need the Home Assistant login of the user that owns the token, and `gcx`
configured for the stack.

Home Assistant accepts the old and new tokens at once, so the scrape keeps
working until you delete the old one in step 6.

1. Open your Home Assistant profile's **Security** tab. Under
   **Long-lived access tokens**, create a token with a new name and copy its
   value.

2. Rename C-45's heading in the
   [asset register](../reference/asset-register.md) to the new name.

3. Open **Settings → Add-ons → Grafana Alloy → Configuration → ⋮ → Edit in
   YAML**. Replace the `bearer_token` value with the new token, then save.

4. Alloy reads its configuration only at startup, so restart the add-on from
   its **Info** tab.

5. Check the scrape:

   ```sh
   gcx metrics query 'up{job="home-assistant"}'
   ```

   A `1`, with the new token's **Last used** recent on the **Security** tab,
   means the new token works. A `0` means Home Assistant rejected it: check
   the value saved in step 3.

6. Delete the old token on the **Security** tab.
