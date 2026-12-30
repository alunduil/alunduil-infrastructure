<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Credential reachability

Why a leak of one credential can spread beyond what it was granted, and which
controls limit that.

Verified 2026-11-20.

## Scope

Written for the operator weighing a new credential or judging how far a
leak spreads. It assumes the
[asset register](../reference/asset-register.md), whose IDs name every
node here.

The graphs draw what an actor could obtain, including paths that have never
run. The edges come from reading configuration. Some have run in normal use.
[Release control behaviour](../reference/release-control-behaviour.md)
records tests of tag rulesets and of tagging without `Workflows`.
Nobody has tested any edge as an attack.

Out of scope:

- P-1, which reaches every node. Drawing those edges would hide the rest.
- Paths inside T-2 hosts, including credentials on A-01 and A-02.
- What a vendor credential can do once used, such as C-12 changing the
  tailnet.
- The Terraform state bucket, which C-03 can read and C-04 can write. The
  code keeps keys out of that state, but nobody has read it to confirm.
- Whether a change to `alunduil-chezmoi`'s default branch reaches A-06
  without review.
- Credentials nobody has listed. Issue #542 sweeps the provider consoles.
- Routes that start a release other than a tag or a default branch, such as
  `workflow_dispatch`. Issue #1077 inventories them.

## Why a narrow grant can reach far

The register lists what each credential is granted, while reach adds
whatever that grant can obtain in turn. The hook-fix key (C-25) holds
`Contents` write to push formatting fixes. Its fix can automerge to `main` in
this repository, which runs `terraform apply`. Reach depends on the whole
graph, so reviewing credentials one at a time misses it.

Keeping a new credential to one repository contains a leak only if nothing
else joins that repository to the others. The hook-fix key and the Projects
token (C-13) both join repositories this way.

## How credentials connect

An arrow means the source can obtain or act through the target. A dashed
arrow is an [accepted trust](#why-renovate-and-the-claude-app-are-accepted).
An arrow to a box applies to everything inside it. A number on an edge is the
issue tracking that path.

The graphs leave out what connects to nothing:

- C-07, C-08, C-14, C-15, C-16, C-17, C-18, C-19, C-22, C-23, C-24, C-35,
  C-36, C-37, C-43, and C-45 have no edge apart from P-1 and the host that
  consumes them.
- C-46 reads A-01's sensors, chassis power status, and system event log.
  Whether it can sign in to E-16's web interface or SSH is `Unverified`.
  C-47 controls A-01's power and console, boots A-01 from virtual media, and
  changes E-16's users and network settings. A T-2 client can try to crack
  either, as
  [E-16 in the asset register](../reference/asset-register.md#entry-points)
  explains.
- C-34, C-39, C-40, and C-41 have no edge because nothing reads them.
- C-44 reaches only D-15.
- C-38 has no mapped edge, but it signs in to the whole Google account that
  receives A-05's mail. What that account's mail can reset is `Unverified`.
- C-33 and the Codecov App (P-9) lead nowhere further, though any P-7 on a
  repository holding a C-33 token can read it.

### From a foothold to a release

The next graph continues from P-2 and P-3.

```mermaid
flowchart LR
  hook["Hook code in a Renovate update"]
  upstream["Action, tool, or provider code in a Renovate update"]
  p7["P-7 Write collaborator"]
  p6["P-6 Renovate"]
  p8["P-8 Claude App"]
  c25["C-25 Hook-fix App"]
  c42["C-42 Self-test App"]
  c10["C-10 Git Sync App"]
  c28["C-28 Apply App"]
  c13["C-13 Projects token"]
  c32["C-32 woodland-generators token"]
  tokens["C-29, C-30 Hackage tokens"]
  p2["P-2 CI plan"]
  p3["P-3 CI apply"]
  job["Release jobs"]
  d12["D-12 Hackage"]
  d13["D-13 PyPI"]

  subgraph refs["Repository branches, tags, and assets"]
    branch["renovate/** branches"]
    pr["Pull request branch in this repository"]
    infra["main in this repository"]
    other["Default branches elsewhere"]
    tag["Release tags and Releases"]
    assets["Foundry module assets"]
  end

  hook -->|"fix pushed as C-25, one repository"| branch
  upstream -->|"Renovate pins it"| branch
  p7 -->|"creates a tag, #1055"| tag

  p6 -.->|"writes"| refs
  c28 -->|"administers every repository"| refs
  c13 -->|"as the account, no workflow scope"| refs
  c32 -->|"as the account, scope Unverified"| refs

  p8 -.->|"pushes workflow changes"| pr
  p8 -.->|"creates, #1055"| tag
  p8 -.->|"replaces"| assets

  c25 -->|"pushes"| branch
  c25 -->|"pushes, if a pull request is open"| pr
  c25 -->|"creates, #1055"| tag
  c25 -->|"replaces, woodland-generators#915"| assets
  c10 -->|"pushes"| pr
  c42 -->|"opens a self-test pull request whose run reads"| c25
  c42 -->|"creates in renovate-config, #1055"| tag

  branch -->|"Renovate automerges, #1057"| infra
  branch -->|"Renovate automerges, #1057"| other
  tag -->|"workflow at the tag runs"| job
  other --> job

  pr -->|"plan runs the branch's script"| p2
  branch -->|"plan runs most updates unreviewed"| p2
  infra -->|"terraform-apply.yml runs"| p3
  infra -->|"Hourly job reads, #1069"| c13
  job --> tokens
  job -->|"trusted publishing"| d13
  tokens --> d12
```

### What CI holds

C-28 here also administers every repository in the previous graph.

```mermaid
flowchart LR
  p2["P-2 CI plan"]
  p3["P-3 CI apply"]
  c03["C-03 Plan service account"]
  c04["C-04 Apply service account"]
  c01["C-01 Cloudflare read"]
  c02["C-02 Cloudflare write"]
  c06["C-06 Grafana stack Admin"]
  c10["C-10 Git Sync App"]
  c11["C-11 Tailscale read"]
  c12["C-12 Tailscale write"]
  c20["C-20 Grafana Cloud read"]
  c21["C-21 Grafana Cloud write"]
  c27["C-27 Plan App"]
  c28["C-28 Apply App"]
  c05["C-05 Grafana's Google Cloud reader"]
  c26["C-26 Grafana's GitHub reader"]

  p2 --> c03
  c03 --> c01
  c03 --> c11
  c03 --> c20
  c03 --> c27
  c03 --> c06
  c03 --> c10
  p3 --> c04
  c04 --> c06
  c04 --> c10
  c04 --> c02
  c04 --> c12
  c04 --> c21
  c04 --> c28
  c06 -->|"queries through"| c05
  c06 -->|"queries through"| c26
```

## Why merging and tagging are the boundaries

Two events decide how far unreviewed code gets: reaching a default branch and
creating a tag.

### Merging

The apply service account (C-04) admits only `terraform-apply.yml` on `main`,
so a pull request branch runs with CI plan's credentials. That keeps it from
the Apply App and from the Cloudflare, Tailscale, and Grafana Cloud write
credentials. CI plan still holds Grafana stack Admin (C-06) and the Git Sync
App (C-10).

Renovate updates bring third-party code, so a moved tag or a compromised
release reaches those credentials with no compromise at Mend. The admin
[accepts that risk](#why-plan-runs-updates-unreviewed). Plan runs every
Renovate branch before review, so hook-fix commits cross this boundary
unreviewed. Required checks don't stop them:

- They don't inspect who wrote a commit or what it means.
- They match by name, so an App that can report checks, such as Codecov (P-9),
  could satisfy one (#429).

### Tagging

A release needs no merge, because the workflow at a tag runs from whatever
commit the tag names. `Contents` write is enough to create one, which is how
write collaborators (P-7), the Claude App (P-8), and the hook-fix key (C-25)
reach the registries without passing through a default branch. C-25 reaches
the registries this way even without `Workflows` ([release control
behaviour](../reference/release-control-behaviour.md#tagging-without-workflows)).

No ruleset or environment rule stops a new tag. Branch rulesets don't cover
tags, and `immutable-tags` blocks updating and deleting a tag but not creating
one. Environment tag patterns don't help, because whoever creates the tag
chooses its name.

## Why one hub is necessary and two aren't

Three nodes connect most of the graph. Only the Apply App's reach comes from
its job.

The Apply App (C-28) administers every repository because Terraform manages
their settings from CI. No fix removes that authority, so the defense is
limiting what reaches it. Anything reaching `main` in this repository
reaches everything else.

The hook-fix key (C-25) connects repositories because one reusable workflow
serves them all with one key. Hook code alone is more contained: its fix is
pushed with an App token covering one repository, so it reaches that
repository's default branch and release. It reaches other repositories only
when that repository is `alunduil-infrastructure`. Removing the edge from
`renovate/**` to the default branches disconnects hook code from everything
else.

The Projects token (C-13) updates one board and only reads repositories. Its
`repo` scope still covers every repository the account can write to, in other
organizations too. No test, documentation, or source shows whether the admin
role's ruleset bypass exempts a classic token such as C-13 ([not
established](../reference/release-control-behaviour.md#not-established)). Any
merge to `main` reaches C-13, because the hourly job runs its script from
`main`, and no review hold covers that script.

## Why plan runs updates unreviewed

The defense against a tampered release is Renovate's three-day wait, which
gives others time to report it. Review adds little, because a reviewer sees
only a version number. Lock file maintenance skips the wait, so nothing guards
plan's credentials from it. It merges only after review.

A tampered release that nobody reports in time can use CI plan's credentials.
If its plan changes nothing, it merges and can use `terraform-apply.yml`'s
write credentials. An update whose plan changes a resource waits for the admin
to approve it. That wait catches broken updates, not tampered ones.

## Why Renovate and the Claude App are accepted

Renovate (P-6) reaches everything the hook-fix key does, and more, because its
App can also write workflows and checks. No required check binds it, since it
could edit the workflow or report the result itself.

Rulesets name the App by its ID, so another actor can't claim its bypass.
Compromising it means compromising Mend, which could already choose the
package versions these repositories run, so restricting the App further gains
little. Hook-fix differs because it runs third-party code and commits the
output, which needs no compromise at Mend.

A path existing only through P-6 therefore needs no fix of its own. C-25 is
one. Its provider admits only Renovate's pull request runs, and C-25 gives
Renovate nothing it lacks.

Each of those runs calls the commit of `fix-renovate-hooks.yml` that its
repository's default branch pins. Whoever merges into that branch chooses the
code that reads C-25. Every caller requires a code owner to approve the last
push. So does `renovate-config`, whose commits reach every caller.

The self-test App (C-42) is the one exception. Its pull request runs in
`renovate-config` also read C-25, and they call the branch's own copy of the
workflow. C-42 can't write workflows, so that copy comes from a commit already
in `renovate-config`. #1289 checks whether it can differ from the default
branch's.

The Claude App (P-8) reaches tags, assets, and pull request branches on every
repository. No ruleset names it, so it can't land on a default branch alone.
It's accepted for a different reason: the operator uses it on every repository,
so narrowing it now would stop that work. `alunduil-chezmoi#856` tracks
repo-scoped identities for sessions, which could replace it. Compromising it
means compromising Anthropic, the same kind of trust as Mend, without the
ruleset bypass.
