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

Chosen option: **hold what required checks can't cover.** Every pull request
in the Inbox board's `Needs me` column is there because this policy makes it
manual.

Required checks bind every update. The first rule that matches an update
decides whether it merges unattended:

1. **Applied by hand: hold.** The operator applies the Terraform bootstrap
   layers, the NanoPi-NEO3, and TrueNAS by hand. `alunduil-chezmoi` isn't in
   this group, because `chezmoi update` tries out each change.
2. **Risk no required check sees: hold.** Any of these counts:
   - The updated code can reach a credential before review. What a Terraform
     plan runs counts, including `actions/*`. A tool that runs with the
     operator's credentials only after the merge doesn't count.
   - A release bundles the updated code and has consumers.
   - Someone other than Renovate or the hook-fix bot committed to the branch.
   - No required check exercises the dependency. Prefer adding a dry run or
     a required check to holding it.
3. **Own source: merge without the wait.** alunduil, dungeon-studio,
   or qua-world publishes the source, or the operator built the dependency for
   use across organizations.
4. **GitHub's own `actions/*`: merge after the wait.**
5. **Development, CI, and test dependencies: merge.** One with a release date
   waits first.
6. **No release date: hold.** The wait can't apply, so review replaces it.
7. **Everything else: merge after the wait.**

The wait is three days from the release. A major or 0.x update follows the
same rules as any other.

The hook-fix bot's exemption depends on two controls. A hook can't reach the
bot's push token, and a fix to a Terraform path still triggers the plan's
approval hold.

### Consequences

- The operator reviews fewer updates, and knows why each one waits.
- A broken update can merge where the required checks have a gap nobody
  knows about.
- A stolen admin credential can publish a release that merges everywhere
  without the wait.
- Once accepted, this record supersedes ADR 0004's automerge rules. An update
  to what a release job runs no longer waits for review, and bundled code
  waits only where a release has consumers. ADR 0004's release approval stays.
- [ADR 0005](0005-configure-remote-hosts-with-ansible.md) says every tool bump
  waits for review. Now a bump waits only when a rule holds it.
