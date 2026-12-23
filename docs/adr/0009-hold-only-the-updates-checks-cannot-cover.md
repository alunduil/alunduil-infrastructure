<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Hold only the updates checks can't cover

- Status: Proposed
- Date: 2026-12-10

## Context and Problem Statement

[ADR 0008](0008-gate-every-merge-on-code-owner-review.md) lets Renovate
merge its own pull requests without review. Which ones should it merge,
and which should wait for the operator?

- A hold costs the operator's attention, so each one should have a reason.
- Required checks catch a broken update only where they exercise it.
- Review and checks rarely catch a tampered release. Waiting a few days
  gives others time to report it.

## Considered Options

- **Hold breaking updates.** The version number decides. This holds a
  major update that the checks test, and merges a patch that nothing tests.
- **Hold whatever a release job runs**, as [ADR
  0004](0004-approve-each-release-before-it-publishes.md) does. The hold
  guards against a tampered release, which review rarely catches.
- **Hold what required checks can't cover.** Every other update merges,
  after a wait that guards against tampering.

## Decision Outcome

Chosen option: **hold what required checks can't cover.**

Required checks bind every update. The first rule that matches an update
decides whether it merges unattended:

1. **Run by hand: hold.** The operator's manual run exercises the update:
   `just bootstrap`, the NanoPi-NEO3 and TrueNAS runs, and the Foundry image.
   An update that the run doesn't use follows the rules below.
2. **Risk no required check sees: hold.** Any of these counts:
   - The updated code can reach a credential before review. Terraform plans
     are an exception, described below. A tool that runs with credentials only
     after the merge doesn't count.
   - A release bundles the updated code and has consumers.
   - Someone other than Renovate or the hook-fix bot committed to the branch.
   - No required check exercises the dependency. Prefer adding a dry run or
     a required check to holding it.
3. **Own source: merge without the wait.** alunduil, dungeon-studio, or
   qua-world publishes the source.
4. **GitHub's own `actions/*`: merge after the wait.**
5. **Development, CI, and test dependencies: merge.** One with a release date
   waits first.
6. **No release date: hold.** The wait can't apply, so review replaces it.
   Lock file maintenance counts.
7. **Everything else: merge after the wait.**

The wait is three days from the release. An update that fixes a published
vulnerability skips the wait, but every hold still applies. A major or 0.x
update follows the same rules as any other.

### Terraform plans

A plan runs an update's code with credentials before review. Rule 2 doesn't
hold the update for that, because [a reviewer sees only a version
number](../explanation/credential-reachability.md#why-plan-runs-updates-unreviewed).
Unless another rule holds it, the update merges after the wait if its plan
changes nothing. If the plan changes a resource, the update waits for the
operator's approval.

Terraform itself waits for review where a layer applied by hand runs the
pinned version.

### How a hold appears

An update that only waits for the operator never shows a failed check, so red
means broken. It waits as a pending review or, for a planned resource change,
as a paused job. When Renovate's configuration holds an update, the pull
request's body names the rule by its number here and says what to do.

### Hook fixes

The hook-fix bot's exemption depends on two controls. The job that runs the
hooks can't reach the bot's push token. The job that pushes rejects a fix that
touches a workflow or a local action, or that does more than edit files in
place.

### Consequences

- The operator reviews fewer updates, and knows why each one waits.
- A broken update can merge where the required checks have a gap nobody
  knows about.
- A tampered release that nobody reports within three days can use a Terraform
  plan's credentials. If its plan changes nothing, it can then use the
  credentials that apply it. Lock file maintenance reaches the plan's
  credentials with no wait.
- A stolen admin credential can publish a release that merges everywhere
  without the wait.
- Once accepted, this record supersedes ADR 0004's automerge rules. An update
  no longer waits for review only because a release job runs it, and bundled
  code waits only where a release has consumers. ADR 0004's release approval
  stays.
- [ADR 0005](0005-configure-remote-hosts-with-ansible.md) says every tool bump
  waits for review. Now a bump waits only when a rule holds it.
