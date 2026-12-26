<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Asset register

Lists the personal estate for threat modeling: zones, principals,
trust boundaries, assets, entry points, external dependencies,
encrypted channels, and credentials.
[Credential reachability](../explanation/credential-reachability.md)
follows what each credential leads to.

Verified 2026-11-27.

## Scope

Follows the enumeration [OWASP's threat modeling
process](https://community.owasp.org/Threat_Modeling_Process) asks for.

Out of scope:

- Component inventory fields—model, serial number, firmware version,
  exact location, and per-device addresses. Those live in a private
  Notion inventory.
- Criticality tiers and data classification, which belong to a
  reliability map rather than a threat model.
- The workstation's own configuration, which belongs to
  `alunduil/alunduil-chezmoi`.
- Secret values and their storage paths.
- Hardware identifiers such as Media Access Control (MAC) addresses,
  which public wireless-survey databases can tie to a street address.

An `Unverified` field was out of reach of both the repository and a
live query at the verification date.

## Zones

Network positions, ordered by trust. An asset's exposure is the
least-trusted zone with a path to it, and no asset has more than one.

| ID | Name | Who is in it |
| --- | --- | --- |
| T-1 | Public internet | Anyone |
| T-2 | Home network | `192.168.68.0/22`, ~20 devices, 11 unidentified |
| T-3 | Tailnet | Devices approved onto the tailnet |

A-04 translates addresses between T-1 and T-2, so T-1 reaches a T-2
asset either through a forward or through a vendor cloud the asset dials
out to. One forward exists, for E-01. E-03 and E-08 are cloud paths.
E-05's Server Message Block (SMB), E-06, E-11 and E-12 answer nothing on
the Wide Area Network (WAN) address and have no cloud path.

## Principals

Identities that hold credentials, as distinct from the zones they act
from.

| ID | Name | Identity | Invoked from |
| --- | --- | --- | --- |
| P-1 | Operator | A console, or a shell on A-06 | Whoever holds either |
| P-2 | CI plan | `terraform plan` in Actions | T-1, by pull request |
| P-3 | CI apply | `terraform apply` in Actions | A push to `main` |
| P-4 | Host service | A service with its own credential | The host's holder |
| P-5 | Hook fix | C-25's App token in Actions | A Renovate pull request |
| P-6 | Renovate | Mend's App, ID 2740, on every repository | Mend |
| P-7 | Write collaborator | A person with write access | Their account |
| P-8 | Claude | Anthropic's App, ID 1236702, on every repository | Anthropic |
| P-9 | Codecov | Codecov's App, ID 254, on every repository | Codecov |
| P-10 | Release workflow | A job in `release.yml` | E-13, E-14, E-15, a merge |
| P-11 | `GITHUB_TOKEN` | Actions' token for one job | Any workflow run |
| P-12 | Release App | One per repository, planned in #556, none yet | P-10 |
| P-13 | Release gate | C-39's App, on every repository | A pending deployment |
| P-14 | Hook-fix self-test | C-42's token in Actions | A `renovate-config` PR |

The vendor Apps hold these permissions:

- P-6: `contents`, `workflows`, and `checks` write
- P-8: `contents`, `workflows`, `actions`, and `repository_hooks` write
- P-9: reads contents, and reports checks and statuses

P-11 reads by default, and a job's `permissions:` block can widen that. Tags
and Releases it creates start no workflow, but a dispatch it sends does. Every
managed repository refuses it pull request creation.

## Trust boundaries

Privilege changes that aren't a zone edge. The boundaries between zones
are implied by their order. These sit inside a single host.

| ID | Boundary | Separates |
| --- | --- | --- |
| B-1 | Container isolation on A-01 | A-12 and five other apps from A-01 |
| B-2 | Add-on isolation on A-02 | Eight add-ons from A-02 |

B-1 differs per container.

| Container | Isolation | Reaches |
| --- | --- | --- |
| A-12 | No host mounts, media read-only, non-root | Its datasets |
| Netdata | `/proc`, `/sys`, Docker socket, root | A-01 |
| Scrutiny | `/dev`, `/run/udev`, `MKNOD`, root | A-01's disks |
| alloy | Host network, Docker socket | A-01 |
| Tailscale, `ddns-updater` | Unchecked | `Unverified` |

The TrueNAS catalogue entries for these containers run as root. A-12's
configuration overrides that with a named user.

alloy, Tailscale, and `ddns-updater` each keep a credential in their
application configuration. Reading that configuration exposes it.

B-2 is unchecked.

## Assets

Hosts and devices alunduil owns, and accounts this repository
configures. P-1 administers every asset. `Terraform access` names the
principals that read or change an asset through Terraform.

### A-01: `truenas`

- Description: network storage and application host. Runs
  Plex, Netdata, alloy, Tailscale, `ddns-updater`, and Scrutiny. Its
  alloy is enrolled in Fleet Management as collector `truenas`. Advertises
  `192.168.68.0/22` to the tailnet as a subnet router, and offers an
  exit node. Tailscale serve publishes the web interface on
  the host's tailnet name, with a Tailscale certificate
- Exposed to: T-2, via E-05. T-3, via E-09. A-12 carries its only path
  from T-1
- Terraform access: P-1, through `just truenas`

### A-02: `homeassistant`

- Description: home automation hub. Runs Zigbee2MQTT, Mosquitto, a
  Matter server, an OpenThread Border Router, alloy, Tailscale, SSH,
  and the File editor. Every automation in the house runs here. Its
  Deco integration forwards A-04's system log to alloy as syslog. Only
  A-02 and its add-ons can reach the listener
- Exposed to: T-1, via E-03

### A-03: `slzb-mr4u`

- Description: Zigbee and Thread radio coordinator, carrying every
  Zigbee message the house sends. A-02's Zigbee2MQTT depends on it.
  A-02 reaches the Thread radio the same way, but no Thread devices
  are paired, so that half is unexercised
- Exposed to: T-2, via E-07

### A-04: Deco mesh

- Description: router, Wi-Fi mesh, Domain Name System (DNS) relay, and
  Dynamic Host Configuration Protocol (DHCP). Three units. Owns the DHCP
  reservations that T-2 hostnames follow, and the app that holds them is
  the only place they exist. Translates addresses between T-1 and T-2
- Exposed to: T-1, via E-08. Its management interface also answers 80
  and 443 on the WAN address from inside the network. Whether it
  answers from outside is `Unverified`

### A-05: `nanopi-neo3`

- Description: Tailscale exit node presenting a US address. Sits in
  the American Midwest in a household that isn't alunduil's, and is
  administered remotely from London. Runs alloy, enrolled in Fleet
  Management as collector `NanoPi-NEO3`. Configured by the playbook in
  `ansible/`. Recovery is
  [ADR 0002](../adr/0002-build-nanopi-neo3-recovery-image-with-armbian.md)
- Exposed to: T-3, via E-09

### A-06: `penguin`

- Description: operator workstation, a Crostini container. Runs
  break-glass Terraform applies, `chezmoi`, and Claude Code, so it
  holds the operator's credentials
- Exposed to: no inbound path, since it initiates its own connections

### A-07: Google Cloud

- Description: project `alunduil` in `europe-west1`, holding the
  Terraform state bucket, Secret Manager, the workload identity federation
  pools, and the audit log configuration
- Exposed to: T-1. Its API is public
- Terraform access: P-2, P-3

### A-08: Cloudflare

- Description: zone `alunduil.com`, DNSSEC active. Authoritative DNS
  and zone settings. Every record except `home.alunduil.com` is
  declared in `terraform/alunduil/dns.tf`. That one is written by
  `ddns-updater` on A-01
- Exposed to: T-1, both as a resolver and through a public API
- Terraform access: P-2, P-3

### A-09: GitHub

- Description: account `alunduil`, source of record for every managed
  repository, and the runtime that applies this infrastructure. Repository
  settings are declared in `terraform/alunduil/repositories.tf`
- Exposed to: T-1, via E-02 and E-04
- Terraform access: P-2, P-3

### A-10: Tailscale

- Description: tailnet `tail3af06.ts.net`, joining every host listed
  earlier. Device approval on, key duration 180 days, MagicDNS on, HTTPS
  certificates on, global nameservers pinned to Quad9. Both exit nodes
  carry per-device key-expiry exemptions set outside Terraform. The policy
  file is declared in `terraform/alunduil/tailscale-acl.hujson`
- Exposed to: T-1. Its API is public. It provides T-3
- Terraform access: P-2, P-3

### A-11: Grafana Cloud

- Description: stack `alunduil` in `prod-gb-south-1`. Metrics, logs,
  traces, profiles, and dashboards, syncing from this repository's
  `grafana/` directory through Git Sync. Alerts page P-1 through IRM,
  declared in `terraform/alunduil/alerting.tf`
- Exposed to: T-1. Its API is public
- Terraform access: P-2, P-3

### A-12: Plex

- Description: media server, running as a container on A-01 and reading
  the library from its pool read-only
- Exposed to: T-1, via E-01

## Entry points

Interfaces where data arrives. Each names the asset a client
reaches: the container where B-1 holds, and the host where it doesn't,
which is why E-01 names A-12 and E-11 names A-01.

| ID | Interface | Asset | Reachable from |
| --- | --- | --- | --- |
| E-01 | Plex on 32400 at `plex.alunduil.com` | A-12 | T-1 |
| E-02 | `blog.alunduil.com`, served by GitHub Pages | A-09 | T-1 |
| E-03 | The Nabu Casa remote interface | A-02 | T-1 |
| E-04 | Pull requests to a public repository | A-09 | T-1 |
| E-05 | Web interface on 443, SMB on 445, HTTP on 80 | A-01 | T-2 |
| E-06 | Home Assistant on 8123 | A-02 | T-2 |
| E-07 | Web interface on 80, `_slzb-06._tcp` on 7638 | A-03 | T-2 |
| E-08 | Administration through the Deco app, via D-06 | A-04 | T-1 |
| E-09 | Services published to the tailnet | A-01, A-02, A-05 | T-3 |
| E-11 | Netdata on 20489 | A-01 | T-2 |
| E-12 | Scrutiny on 31054 and 31055 | A-01 | T-2 |
| E-13 | Tag creation, through Git or the API | A-09 | T-1 |
| E-14 | Release creation, through the API | A-09 | T-1 |
| E-15 | `workflow_dispatch` on a release workflow | A-09 | T-1 |

E-13 and E-14 need `Contents` write, and E-15 needs `Actions` write. Each can
start a publish. The
[release path threat model](../explanation/threat-model-release-path.md) walks
all three.

Plex asks a T-1 client to sign in. Its allowed-networks setting covers
every private IPv4 range, so a client already in T-2 reaches it without
signing in.

E-04 reaches P-2's credentials, because `terraform-plan.yml` triggers on
`pull_request` with no environment gate. Plan runs most Renovate updates
[unreviewed](../explanation/credential-reachability.md#why-plan-runs-updates-unreviewed).
A fork's token matches nothing, because the pool in
`terraform/bootstrap/github_oidc.tf` requires this repository.

## External dependencies

Third parties the estate relies on, and what leaves to each. A-07
through A-11 appear here and in Assets: the asset entry records
what the estate holds there, and this one records what reaches the
vendor.

| ID | Service | What leaves |
| --- | --- | --- |
| D-01 | Nabu Casa | A-02's backups, and its remote interface traffic |
| D-02 | Google Drive | A-01's backups and Takeout archives |
| D-03 | Quad9 | Every DNS query from A-10, and from T-2 via A-04 |
| D-04 | UptimeRobot | Probes of E-01, heartbeats from A-02 and A-05 |
| D-05 | Squarespace | Registrar for `alunduil.com`, holding its DS records |
| D-06 | TP-Link cloud | Administration of A-04, telemetry (`Unverified`) |
| D-07 | Google Cloud (A-07) | Terraform state and every secret |
| D-08 | Cloudflare (A-08) | Zone configuration, the home address via C-15 |
| D-09 | GitHub (A-09) | Repositories, CI logs, and Release assets |
| D-10 | Tailscale (A-10) | Node keys and tailnet membership |
| D-11 | Grafana Cloud (A-11) | Telemetry from A-01 to A-06 |
| D-12 | Hackage | Haskell packages, which can't be recalled |
| D-13 | PyPI | `zfs-replicate` distributions |
| D-14 | Gmail | A-05's unattended-upgrade reports, relayed with C-38 |

`woodland-generators` ships through D-09's Release assets, which Foundry
installs from.

## Encrypted channels and secret stores

Records which key exchange or key encapsulation protects each channel and
store, and who picks it. An attacker who records classical `X25519` or RSA
traffic today can decrypt it once a quantum computer breaks those
algorithms. The hybrids `X25519MLKEM768`, `mlkem768x25519-sha256`, and
`sntrup761x25519-sha512` resist that.

Checked 2026-12-26. Signatures and certificates are out of scope, because
breaking one later doesn't expose recorded traffic.

These interfaces have no encryption of their own: E-06, E-11, E-12, and the
E-07 web interface. From T-3, Tailscale (K-07) encrypts them.

### Channels and stores the operator controls

The operator can change the algorithm by configuration, by upgrading, or by
moving the secret.

| ID | Channel or store | Key exchange | Post-quantum |
| --- | --- | --- | --- |
| K-01 | SSH from A-06 to A-02, A-05, and A-09 | `mlkem768x25519-sha256` | Yes |
| K-02 | SSH from A-06 to A-01 | `sntrup761x25519-sha512` | Yes |
| K-03 | E-05's web interface, from T-2 | `X25519` | No |
| K-04 | E-09's web interface on A-01 | `X25519MLKEM768` | Yes |
| K-05 | A-08's edge and origin connections | `X25519MLKEM768` | Yes |
| K-06 | `age` files in `alunduil/alunduil-chezmoi` | `X25519` | No |

#### SSH (K-01, K-02)

A-06's SSH client refuses a classical key exchange with any server. Show
what a connection negotiates:

```bash
ssh -v <host> true 2>&1 | grep 'kex: algorithm:'
```

#### TrueNAS web interface (K-03, K-04)

TrueNAS 25.10 ships OpenSSL 3.0, and ML-KEM needs 3.5, so K-03 stays
classical. Tailscale serve answers K-04 instead.

Offer only the hybrid, from OpenSSL 3.5 or later. An endpoint without it
fails with `handshake failure`.

```bash
openssl s_client -brief -groups X25519MLKEM768 \
  -connect <host>:443 -servername <host> </dev/null
```

A-06 has OpenSSL 3.0 and can't resolve tailnet names. There, forward the
port, then connect to `localhost:8443` from a container that has OpenSSL 3.5
and uses the host network:

```bash
socat TCP-LISTEN:8443,reuseaddr,fork EXEC:'tailscale nc truenas 443'
```

#### Cloudflare (K-05)

No DNS record is proxied, so no traffic uses the zone's TLS settings yet.
Cloudflare prefers the hybrid to an origin that supports it, and falls back
to a classical exchange otherwise.

Both settings need to be on. The token needs Zone Settings Read.

```bash
for setting in tls_1_3 auto_origin_tls_kex; do
  curl -sS -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
    "https://api.cloudflare.com/client/v4/zones/<zone-id>/settings/${setting}"
done
```

#### `age` files (K-06)

The repository is public, so its history exposes deleted files too.
alunduil/alunduil-chezmoi#1437 and alunduil/alunduil-chezmoi#346 revoke the
secrets and retire `age`.

List the files still tracked, then read one file's header. `-> X25519` marks
a classical recipient.

```bash
gh api 'repos/alunduil/alunduil-chezmoi/git/trees/main?recursive=1' \
  --jq '.tree[].path | select(endswith(".age"))'
gh api repos/alunduil/alunduil-chezmoi/contents/<path> \
  -H 'Accept: application/vnd.github.raw' | sed '1d;$d' | base64 -d | head -n 2
```

### Channels and stores a vendor controls

The vendor picks the algorithm, so moving these to a post-quantum exchange is
out of scope.

| ID | Channel or store | Key exchange | Post-quantum |
| --- | --- | --- | --- |
| K-07 | A-10's WireGuard, between devices | ML-KEM-768, X25519 | From v1.106 |
| K-08 | A-10's coordination server | `X25519` | No |
| K-09 | E-01, Plex | `X25519` | No |
| K-10 | E-02, the blog on GitHub Pages | `X25519MLKEM768` | Yes |
| K-11 | E-03, through D-01 | `Unverified` | `Unverified` |
| K-12 | A-04's web interface | RSA | No |
| K-13 | E-08, through D-06 | `Unverified` | `Unverified` |
| K-14 | HTTPS to A-09 | `X25519` | No |
| K-15 | TLS to other vendors | `X25519MLKEM768` | Client-dependent |
| K-16 | HTTPS to D-12 | Elliptic-curve Diffie-Hellman | No |
| K-17 | 1Password, in transit | `X25519MLKEM768` | Yes |
| K-18 | 1Password vault keys | RSA-OAEP, 2048-bit | No |
| K-19 | A-07's secrets and state bucket | None, symmetric | Not applicable |

- K-07: [both devices need
  v1.106](https://tailscale.com/docs/concepts/post-quantum-cryptography), or
  the tunnel falls back to `X25519`. A-01 and A-06 run 1.106.6. The versions on
  A-02 and A-05 are `Unverified`. Tailscale documents no command that shows
  which handshake a tunnel used.
- K-14: SSH to A-09 is K-01.
- K-15: A-07, A-08, A-10's API, A-11, D-02 to D-05, D-13, and D-14 accept the
  hybrid. What each client in the estate offers is `Unverified`.
- K-18: [1Password's security
  design](https://agilebits.github.io/security-design/secureItems.html)
  names the algorithm.
- K-19: at rest in Secret Manager and Cloud Storage, Google's [default
  encryption](https://cloud.google.com/docs/security/encryption/default-encryption)
  wraps AES-256 data keys with other keys it holds. Neither store sets a
  customer-managed key. K-15 covers them in transit.

## Credentials

The credentials this repository declares or documents, in ID order. Fields
with a specific meaning:

- `Grants`: the principal holding the credential or, where no listed
  principal holds it, what it allows.
- `Created by`: `Terraform` means `terraform apply` creates and rotates it.
  `Operator` means someone creates it in a console, and no apply rotates it.
- `Source`: the Terraform file that declares it or the how-to that creates
  it. `None` means nothing here does either.
- `Tracked by`: the issue that changes it, where one exists.

A credential in a provider console with no entry below is an
orphan. Two inventories are complete at the verification date:
Grafana Cloud's, which held C-18, and Google Cloud's OAuth clients, which
held C-23. Nobody has enumerated Cloudflare, GitHub, Tailscale, or
Google Cloud's other credentials.

### C-01: `alunduil-infrastructure deployer (RO)`

- Kind: Cloudflare API token
- Scope: Zone Read, DNS Read, and Zone Settings Read on `alunduil.com`
- Consumer: `terraform plan` in CI
- Grants: P-2
- Created by: Terraform
- Source: `terraform/bootstrap/cloudflare_tokens.tf`

### C-02: `alunduil-infrastructure deployer (RW)`

- Kind: Cloudflare API token
- Scope: Zone Read, DNS Write, and Zone Settings Write on
  `alunduil.com`
- Consumer: `terraform apply` in CI, and `just alunduil`
- Grants: P-3, and P-1 through the break-glass path
- Created by: Terraform
- Source: `terraform/bootstrap/cloudflare_tokens.tf`

### C-03: `github-deployer-ro`

- Kind: Google Cloud service account
- Scope: the `githubDeployerPlanner` custom role, and object read on
  the state bucket
- Consumer: `terraform plan` in CI, restricted to
  `.github/workflows/terraform-plan.yml` at any ref
- Grants: P-2
- Created by: Terraform
- Source: `terraform/bootstrap/service_account_github_deployer_ro.tf`

### C-04: `github-deployer-rw`

- Kind: Google Cloud service account
- Scope: the `githubDeployerApplier` custom role, and object admin on
  the state bucket
- Consumer: `terraform apply` in CI, restricted to
  `.github/workflows/terraform-apply.yml` on `refs/heads/main`
- Grants: P-3
- Created by: Terraform
- Source: `terraform/bootstrap/service_account_github_deployer_rw.tf`

### C-05: `grafana-gcp-reader`

- Kind: Google Cloud service account key
- Scope: `monitoring.viewer`, `logging.viewer`, `logging.viewAccessor`
- Consumer: A-11's Cloud Monitoring and Cloud Logging data sources
- Grants: Google Cloud metrics and logs, to whoever queries A-11
- Created by: Terraform
- Source: `terraform/bootstrap/grafana_gcp_reader.tf`

### C-06: `alunduil-infrastructure-provisioner`

- Kind: Grafana stack service account token
- Scope: stack Admin
- Consumer: the Grafana resources in `terraform/alunduil/`, in both plan
  and apply
- Grants: P-2, P-3
- Created by: Terraform
- Source: `terraform/bootstrap/grafana.tf`

### C-07: Bootstrap Cloudflare token

- Kind: Cloudflare API token, time-limited
- Scope: `User:API Tokens` Edit, plus zone reads
- Consumer: one `terraform/bootstrap/` apply, then expiry
- Grants: P-1
- Created by: Operator
- Source: [`create-bootstrap-cloudflare-token.md`](../how-to/create-bootstrap-cloudflare-token.md)

### C-08: Grafana Cloud access-policy token

- Kind: access-policy token
- Scope: `stacks:read`, `stack-service-accounts:write`,
  `stack-plugins:read|write|delete`, `accesspolicies:read|write|delete`
- Consumer: one `terraform/bootstrap/` apply
- Grants: P-1
- Created by: Operator
- Source: [`create-grafana-git-sync-token.md`](../how-to/create-grafana-git-sync-token.md)

### C-10: Git Sync GitHub App

- Kind: GitHub App ID, installation ID, and private key
- Scope: `Contents`, `Pull requests`, and `Webhooks` write, installed
  on `alunduil-infrastructure` alone
- Consumer: A-11's Git Sync, for dashboard pull requests. Plan and apply
  both read the key
- Grants: P-2, P-3
- Created by: Operator
- Source: [`create-git-sync-github-app.md`](../how-to/create-git-sync-github-app.md)

### C-11: Tailscale trust credential (read)

- Kind: workload identity federation client ID
- Scope: tailnet read
- Consumer: the `tailscale` provider during plan
- Grants: P-2
- Created by: Operator
- Source: [`create-tailscale-trust-credential.md`](../how-to/create-tailscale-trust-credential.md)

### C-12: Tailscale trust credential (write)

- Kind: workload identity federation client ID
- Scope: tailnet write
- Consumer: the `tailscale` provider during apply
- Grants: P-3
- Created by: Operator
- Source: [`create-tailscale-trust-credential.md`](../how-to/create-tailscale-trust-credential.md)

### C-13: `GH_PROJECT_SYNC_TOKEN`

- Kind: GitHub classic personal access token
- Scope: `project`, `repo`, and `read:org`, as the account, without
  `workflow`. `repo` lets it write to every repository the account can. The
  sync only reads them
- Consumer: the hourly Projects v2 sync, from the `project-sync`
  environment on `main`
- Grants: the admin role, within those scopes
- Created by: Operator
- Source: [`create-github-project-sync-token.md`](../how-to/create-github-project-sync-token.md)
- Tracked by: #1069

### C-14: Web Analytics beacon

- Kind: Cloudflare site token, public and not a secret
- Scope: beacon submission for `blog.alunduil.com`
- Consumer: client-side JavaScript on the blog
- Grants: nothing, because the value is public and carries no access
- Created by: Operator
- Source: [`create-web-analytics-site.md`](../how-to/create-web-analytics-site.md)

### C-15: Cloudflare dynamic DNS token

- Kind: Cloudflare API token
- Scope: writes the `home.alunduil.com` A record. Its granted
  permissions are `Unverified`
- Consumer: `ddns-updater` on A-01
- Grants: P-4
- Created by: Operator
- Source: `None`
- Tracked by: #269

### C-16: Google Drive credential

- Kind: OAuth grant through a Google OAuth client, desktop app, in
  A-07. Not agentic
- Scope: Drive read and write
- Consumer: A-01's Cloud Sync tasks
- Grants: P-4
- Created by: Operator
- Source: [`configure-truenas-google-drive.md`](../how-to/configure-truenas-google-drive.md).
  Stored in Secret Manager, declared in `terraform/bootstrap/truenas.tf`
- Tracked by: #1347

### C-17: Tailscale auth keys

- Kind: pre-authentication keys
- Scope: device enrolment
- Consumer: enrolling a host by hand, deliberately unmanaged
- Grants: P-1, when enrolling a host
- Created by: Operator
- Source: `None`

### C-18: `vscode-mcp-access`

- Kind: Grafana stack service account holding one token
- Scope: stack Viewer
- Consumer: `Unverified`
- Grants: P-1
- Created by: Operator
- Source: `None`

### C-19: TP-Link account

- Kind: Vendor account
- Scope: administration of A-04, including DHCP, DNS and the forwards
  that define T-2
- Consumer: the Deco app, through D-06
- Grants: P-1
- Created by: Operator
- Source: `None`

### C-20: `alunduil-infrastructure-deployer-ro`

- Kind: Grafana Cloud access-policy token
- Scope: `adaptive-metrics-config:read` and `fleet-management:read` on the
  stack realm
- Consumer: `terraform plan` in CI
- Grants: P-2
- Created by: Terraform
- Source: `terraform/bootstrap/grafana_deployer.tf`

### C-21: `alunduil-infrastructure-deployer-rw`

- Kind: Grafana Cloud access-policy token
- Scope: read and write for `adaptive-metrics-config` and
  `fleet-management` on the stack realm
- Consumer: `terraform apply` in CI, and `just alunduil`
- Grants: P-3, and P-1 through the break-glass path
- Created by: Terraform
- Source: `terraform/bootstrap/grafana_deployer.tf`

### C-22: `alunduil-infrastructure-alloy-push`

- Kind: Grafana Cloud access-policy token
- Scope: `fleet-management:read`, `logs:write`, and `metrics:write` on the
  stack realm
- Consumer: alloy on A-01, as the `GCLOUD_RW_API_KEY` its `remotecfg` block
  and Fleet Management pipelines authenticate with. No deployer reads it
- Grants: P-4
- Created by: Terraform
- Source: `terraform/bootstrap/grafana_alloy_push.tf`

### C-23: Home Assistant Credentials

- Kind: Google OAuth client, TV and limited input, in A-07
- Scope: the Google Calendar API. Its granted scopes are `Unverified`.
  Not agentic, so it can't call Google Workspace Model Context
  Protocol (MCP) servers. The agentic setting is permanent
- Consumer: A-02's Google Calendar integration
- Grants: P-4
- Created by: Operator
- Source: `None`

### C-24: Generative Language API Key

- Kind: Google Cloud API key, in A-07
- Scope: restricted to the Generative Language API
- Consumer: A-02's Google Gemini integration, inferred from the key's
  request traffic
- Grants: P-4
- Created by: Operator
- Source: `None`

### C-25: Hook-fix GitHub App

- Kind: GitHub App ID and private key
- Scope: `Contents` write on every repository it's installed on,
  without `Workflows`. It can create tags and Releases, replace Release
  assets, and push to unprotected branches. `renovate/**` is the only
  protected pattern that admits its pushes
- Consumer: `fix-renovate-hooks.yml` in `renovate-config`, called from
  repos with a `renovate` ruleset. It reads the App's ID and key from Secret
  Manager through the `hook-fix` workload identity pool, whose provider
  admits any ref of that workflow in pull request runs by Renovate, or by
  the self-test App in `renovate-config`
- Grants: P-5
- Created by: Operator
- Source: [`create-hook-fix-github-app.md`](../how-to/create-hook-fix-github-app.md)

### C-26: Grafana GitHub data source App

- Kind: GitHub App ID, installation ID, and private key
- Scope: read-only `Actions`, `Contents`, `Issues`, `Metadata`, and
  `Pull requests`, installed on every `alunduil` repository
- Consumer: A-11's GitHub data source, for the delivery-metrics
  dashboards. Plan and apply read only the two IDs; the operator sets
  the key through the Grafana API
- Grants: GitHub data, to whoever queries A-11
- Created by: Operator
- Source: [`create-grafana-github-app.md`](../how-to/create-grafana-github-app.md)

### C-27: `alunduil-terraform-plan`

- Kind: GitHub App ID and private key
- Scope: read-only `Administration`, `Contents`, `Metadata`, `Pages`, and
  `Webhooks`, installed on every `alunduil` repository
- Consumer: the `integrations/github` provider in `terraform plan`.
  `terraform-plan.yml` reads the App's ID and key from Secret Manager as
  C-03
- Grants: P-2
- Created by: Operator
- Source: [`create-terraform-github-apps.md`](../how-to/create-terraform-github-apps.md)

### C-28: `alunduil-terraform-apply`

- Kind: GitHub App ID and private key
- Scope: `Administration`, `Contents`, `Pages`, and `Webhooks` write,
  installed on every `alunduil` repository
- Consumer: the `integrations/github` provider in `terraform apply`.
  `terraform-apply.yml` reads the App's ID and key from Secret Manager as
  C-04
- Grants: P-3
- Created by: Operator
- Source: [`create-terraform-github-apps.md`](../how-to/create-terraform-github-apps.md)

### C-29: `collection-json.hs` Hackage token

- Kind: Hackage API token
- Scope: authenticates as a Hackage user, so it can upload every package
  that user can. Hackage tokens have no per-package scope
- Consumer: `release.yml`, from the `hackage` environment
- Grants: uploads to D-12
- Created by: Operator
- Source: `None`

### C-30: `network-arbitrary` Hackage token

- Kind: Hackage API token
- Scope: authenticates as a Hackage user, so it can upload every package
  that user can. Hackage tokens have no per-package scope
- Consumer: `release.yml`, from the `hackage` environment
- Grants: uploads to D-12
- Created by: Operator
- Source: `None`

### C-32: `woodland-generators` release token

- Kind: GitHub fine-grained personal access token, with no expiry
- Scope: `Unverified`. It acts as the account, so it holds the admin role's
  ruleset bypasses
- Consumer: `release.yml`, for release-please
- Grants: the admin role, within its scope
- Created by: Operator
- Source: `None`
- Tracked by: #738

### C-33: Codecov upload tokens

- Kind: Codecov repository tokens, one per repository
- Scope: coverage uploads for `collection-json.hs`,
  `network-arbitrary`, `siren-json.hs`, and `woodland-generators`
- Consumer: each repository's CI
- Grants: nothing in the estate
- Created by: Operator
- Source: `None`

### C-34: `blog.alunduil.com analytics (RO)`

- Kind: Cloudflare API token
- Scope: Account Analytics Read on the account holding `alunduil.com`
- Consumer: none. The `blog` workload identity pool's provider admits only
  `pages.yml`, which the blog doesn't have
- Grants: nothing until a workflow reads it
- Created by: Terraform
- Source: `terraform/bootstrap/blog_analytics.tf`
- Tracked by: #1070

### C-35: `truenas.alunduil.com ACME`

- Kind: Cloudflare API token
- Scope: Zone Read and DNS Write on `alunduil.com`
- Consumer: A-01's ACME DNS authenticator, which renews the
  `truenas.alunduil.com` web UI certificate. No deployer reads it
- Grants: P-4
- Created by: Terraform
- Source: `terraform/bootstrap/cloudflare_tokens.tf`, set on A-01 from
  [`configure-truenas-acme-token.md`](../how-to/configure-truenas-acme-token.md)

### C-36: `terraform` TrueNAS API key

- Kind: TrueNAS API key
- Scope: its owner's privileges on A-01, an administrator's
- Consumer: `just truenas` on A-06, over TLS it doesn't verify. No workflow
  reads it
- Grants: P-1
- Created by: Operator
- Source: [`apply-terraform-to-truenas.md`](../how-to/apply-terraform-to-truenas.md),
  stored in the secret `terraform/bootstrap/truenas.tf` declares
- Tracked by: #1109

### C-37: `alunduil-infrastructure-alloy-push-nanopi-neo3`

- Kind: Grafana Cloud access-policy token
- Scope: `fleet-management:read`, `logs:write`, and `metrics:write` on the
  stack realm
- Consumer: alloy on A-05, as the `GCLOUD_RW_API_KEY` its `remotecfg` block
  and Fleet Management pipelines authenticate with. No deployer reads it
- Grants: P-4
- Created by: Terraform
- Source: `terraform/bootstrap/grafana_alloy_push.tf`

### C-38: `nanopi-neo3` Gmail app password

- Kind: Google app password
- Scope: the whole Google account, for clients that sign in with a
  password. Google offers no narrower scope for an app password
  (`Unverified`)
- Consumer: Exim on A-05, relaying through `smtp.gmail.com`. `just nanopi-neo3`
  on A-06 delivers it. No workflow reads it
- Grants: P-4
- Created by: Operator
- Source: [`configure-the-nanopi-neo3.md`](../how-to/configure-the-nanopi-neo3.md),
  stored in the secret `terraform/bootstrap/nanopi_neo3.tf` declares

### C-39: Release gate GitHub App

- Kind: GitHub App private key
- Scope: `Deployments` write and `Actions` read on every repository
- Consumer: none. The `release-gate` workload identity pool's provider admits
  only `deploy.yml` on `main` in `release-gate`, which that repository
  doesn't have
- Grants: P-13
- Created by: Operator
- Source: [`create-release-gate-github-app.md`](../how-to/create-release-gate-github-app.md),
  stored in the secret `terraform/bootstrap/release_gate.tf` declares
- Tracked by: #1248

### C-40: Release gate webhook secret

- Kind: GitHub App webhook secret
- Scope: signs C-39's webhook deliveries, so whoever holds it can forge one
- Consumer: none, for the same reason as C-39. The operator copies it into
  the App's settings
- Grants: nothing until a workflow reads it
- Created by: Terraform
- Source: `terraform/bootstrap/release_gate.tf`
- Tracked by: #1248

### C-41: `release-gate Worker deploy`

- Kind: Cloudflare API token
- Scope: Workers Scripts Write on the account holding `alunduil.com`, so it
  can replace every Worker in the account
- Consumer: none, for the same reason as C-39
- Grants: nothing until a workflow reads it
- Created by: Terraform
- Source: `terraform/bootstrap/release_gate.tf`
- Tracked by: #1248

### C-42: Hook-fix self-test GitHub App

- Kind: GitHub App ID and private key
- Scope: `Contents` and `Pull requests` write on `renovate-config`, without
  `Workflows`. Its pushes start workflows there, and it can create tags and
  Releases. Code-owner review keeps it off the default branch
- Consumer: `hook-fix-selftest.yml` in `renovate-config`, which opens
  `renovate/hook-fix-selftest-*` pull requests to test
  `fix-renovate-hooks.yml`. It reads the App's ID and key from Secret
  Manager through the `hook-fix-selftest` workload identity pool, whose
  provider admits any ref of that workflow
- Grants: P-14
- Created by: Operator
- Source: [`create-hook-fix-selftest-github-app.md`](../how-to/create-hook-fix-selftest-github-app.md)

### C-43: `alunduil-infrastructure-alloy-push-homeassistant`

- Kind: Grafana Cloud access-policy token
- Scope: `logs:write` and `metrics:write` on the stack realm
- Consumer: the alloy add-on on A-02, for its log and metric pushes. No
  deployer reads it
- Grants: P-4
- Created by: Terraform
- Source: `terraform/bootstrap/grafana_alloy_push.tf`

## Maintenance

Adding or removing an asset, entry point, dependency, encrypted channel,
or credential updates this register in the same pull request, and the
verification date at the top changes with it. A credential, or a change to
who can obtain one, also updates
[Credential reachability](../explanation/credential-reachability.md). IDs
aren't reused.
