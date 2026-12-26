<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Hold only the updates that checks can't cover

- Status: Proposed
- Date: 2026-12-10

## Context and Problem Statement

[ADR 0008](0008-gate-every-merge-on-code-owner-review.md) lets Renovate
merge its own pull requests without review. Which should merge
unattended, and which should wait for the operator?

- Every held update costs the operator a review.
- Required checks can't catch a fault in code they don't run.
- Review and checks rarely catch a tampered release. Waiting a few days
  gives others time to report it.

## Considered Options

- **Hold breaking updates.** The version number decides. A tested major
  update is held, and an untested patch merges.
- **Hold whatever a release job runs**, as [ADR
  0004](0004-approve-each-release-before-it-publishes.md) does. It relies on
  review to catch a tampered release.
- **Hold what required checks can't cover.** Other updates merge, most
  of them after a three-day wait.

## Decision Outcome

Chosen option: **hold what required checks can't cover.**

No update merges until its required checks pass. Renovate waits three
days after a release before it opens a pull request. A fix for a published
vulnerability skips the wait but not the holds. A major or 0.x update follows
the same rules as any other.

The first matching rule decides:

1. **Exercised by hand: hold.** One of the operator's manual runs uses the
   update: `just bootstrap`, `just nanopi-neo3`, `just truenas`, or a manual
   test of the Foundry Virtual Tabletop image. A Terraform core update matches
   if a layer applied by hand runs the pinned version.
2. **Unchecked risk: hold.** Any one of these is enough:
   - The update's code can reach a credential before review, except in a
     [Terraform plan](#terraform-plans). A tool that gets credentials
     only after the merge doesn't count.
   - The repository's own release bundles that code and has consumers.
   - Someone other than Renovate or the [hook-fix bot](#hook-fixes) committed
     to the branch.
   - No required check exercises the update. Where possible, add a check
     instead of a hold.
3. **Own releases: merge without the wait.** alunduil, dungeon-studio, or
   qua-world publishes the source.
4. **GitHub's own `actions/*`: merge after the wait.**
5. **Development, CI, and test dependencies: merge.** Those with a
   release date wait first.
6. **No release date: hold.** The wait can't apply, so review replaces it.
   This includes lock file maintenance, even for the dependencies in rule 5.
7. **Everything else: merge after the wait.**

### Terraform plans

A plan runs an update's code with credentials before review. That risk is
[accepted](../explanation/credential-reachability.md#why-plan-runs-updates-unreviewed).
The numbered rules apply to these updates too. If a rule would merge an update
whose plan changes a resource, the update is held for the operator's approval.

### How a hold appears

A held update shows a pending review, or a paused job if its plan changes a
resource. A failed check always means something is broken. When Renovate's
configuration holds an update, the pull request's body cites the rule's number
and says what to do.

### Hook fixes

The hook-fix bot pushes pre-commit fixes to Renovate's branches. Rule 2 can
exempt it because of two controls:

- The hooks run in a job that can't reach the bot's push token.
- The push job accepts only in-place edits to files other than workflows and
  local actions.

### Consequences

- The operator reviews fewer updates.
- A broken update can merge through an unknown gap in the required checks.
- A tampered release can use a Terraform plan's credentials if nobody reports
  it within three days. If its plan changes nothing, it can also use the
  apply credentials. Vulnerability fixes and lock file maintenance reach the
  plan's credentials with no wait.
- A stolen operator credential can publish a release that merges everywhere
  without the wait.
- This decision replaces ADR 0004's automerge rules, but not its release
  approval. Updates to a release job's tools follow the numbered rules, and
  bundled code is held only if the release has consumers.
- Contrary to [ADR 0005](0005-configure-remote-hosts-with-ansible.md), an
  update to `mise.toml` or `mise.lock` needs review only when a rule holds it.
