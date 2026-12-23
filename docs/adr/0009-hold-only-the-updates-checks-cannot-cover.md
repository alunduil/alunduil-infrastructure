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

- **Hold breaking updates.** The version number decides. A tested major
  update waits, and an untested patch merges.
- **Hold whatever a release job runs**, as [ADR
  0004](0004-approve-each-release-before-it-publishes.md) does. This relies on
  review to catch a tampered release.
- **Hold what required checks can't cover.** Every other update merges,
  after a wait that guards against tampering.

## Decision Outcome

Chosen option: **hold what required checks can't cover.**

Required checks bind every update. The wait is three days from the release. An
update that fixes a published vulnerability skips the wait, but every hold
still applies. A major or 0.x update follows the same rules as any other.

The first rule that matches an update decides whether it merges unattended:

1. **Run by hand: hold.** The operator tests the update by running
   `just bootstrap`, `just nanopi-neo3`, `just truenas`, or the Foundry image.
   A Terraform version waits if a hand-applied layer runs it.
2. **Risk no required check sees: hold.** Any of these counts:
   - The updated code can reach a credential before review, except in a
     [Terraform plan](#terraform-plans). A tool that gets credentials
     only after the merge doesn't count.
   - A release bundles the updated code and has consumers.
   - Someone other than Renovate or the hook-fix bot committed to the branch.
   - No required check exercises the dependency. Where possible, add a check
     instead of a hold.
3. **Own source: merge without the wait.** alunduil, dungeon-studio, or
   qua-world publishes the source.
4. **GitHub's own `actions/*`: merge after the wait.**
5. **Development, CI, and test dependencies: merge.** One with a release date
   waits first.
6. **No release date: hold.** The wait can't apply, so review replaces it.
   Lock file maintenance counts as undated.
7. **Everything else: merge after the wait.**

### Terraform plans

A plan runs an update's code with credentials before review. Holding the
update wouldn't help, because [a reviewer sees only a version
number](../explanation/credential-reachability.md#why-plan-runs-updates-unreviewed).
The plan's result decides instead. If the plan changes a resource, the update
waits for the operator's approval. If it changes nothing, the numbered rules
apply.

### How a hold appears

A held update shows a pending review, or a paused job if its plan changes a
resource. A failed check always means something is broken. When Renovate's
configuration holds an update, the pull request's body cites the rule's number
and says what to do.

### Hook fixes

The hook-fix bot's exemption depends on two controls:

- The hooks run in a job that can't reach the bot's push token.
- The push job accepts only in-place edits to files other than workflows and
  local actions.

### Consequences

- The operator reviews fewer updates, and knows why each one waits.
- A broken update can merge through an unknown gap in the required checks.
- If nobody reports a tampered release within the wait, it can use a Terraform
  plan's credentials. If its plan changes nothing, it can also use the
  credentials that apply it. Lock file maintenance reaches the plan's
  credentials with no wait.
- A stolen admin credential can publish a release that merges everywhere
  without the wait.
- This decision replaces ADR 0004's automerge rules, but not its release
  approval. Updates to a release job's tools follow the numbered rules, and
  bundled code waits only if the release has consumers.
- Contrary to [ADR 0005](0005-configure-remote-hosts-with-ansible.md), a tool
  bump waits for review only when a rule holds it.
