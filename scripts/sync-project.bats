#!/usr/bin/env bats
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT
#
# Tests for sync-project.sh. They run classify on fixture item nodes and run
# the whole script against a stub gh. The hourly run covers the live board.

# shellcheck disable=SC2034 # these globals are read by the sourced helpers
setup() {
  bats_require_minimum_version 1.5.0
  FILED_BY_FIELD_NAME='Filed by'
  STATUS_FIELD_NAME='Status'
  # shellcheck source=sync-project.sh disable=SC1091
  source "${BATS_TEST_DIRNAME}/sync-project.sh"
  # shellcheck disable=SC2329 # retry calls it between attempts
  sleep() { :; }
}

# Board item node around content $1. Content defaults to an open item by
# someone else in an owned repo.
item() {
  jq -nc --argjson c "$1" --argjson fv "${2:-[]}" '{
    id: "i1",
    content: ({state: "OPEN", author: {login: "someone"},
               repository: {isArchived: false, owner: {login: "me"}}} + $c),
    fieldValues: {nodes: $fv}
  }'
}

ISSUE=https://github.com/me/r/issues/1
PR=https://github.com/me/r/pull/2

issue() { item "$(jq -c --arg url "$ISSUE" '{__typename: "Issue", url: $url} + .' <<<"${1:-{\}}")" "${2:-[]}"; }
pr() { item "$(jq -c --arg url "$PR" '{__typename: "PullRequest", url: $url} + .' <<<"${1:-{\}}")" "${2:-[]}"; }

# Issue content linking the PR at URL $1 (default $PR), authored by $2.
linked_pr() {
  jq -nc --arg url "${1:-$PR}" --arg author "$2" \
    '{closedByPullRequestsReferences: {nodes: [{url: $url, author: {login: $author}}]}}'
}

# Issue content assigned to the given logins.
assigned() {
  jq -nc '{assignees: {nodes: ($ARGS.positional | map({login: .}))}}' --args "$@"
}

TODAY=2026-06-15

# classify rows for the given item nodes, as login "me" owning repos under
# "me", on TODAY.
rows() {
  printf '%s\n' "$@" | jq -s . | classify me '["me"]' "$TODAY"
}

# Content JSON whose body is the given lines.
body() {
  jq -nc '{body: ($ARGS.positional | join("\n"))}' --args "$@"
}

# Column classify picks for the item with the given URL.
column_of() {
  local url=$1
  shift
  rows "$@" | awk -F $'\x1f' -v url="$url" '$2 == url { print $6 }'
}

@test "archived repo items are removed" {
  run column_of "$ISSUE" "$(issue '{"repository": {"isArchived": true, "owner": {"login": "me"}}}')"
  [[ $output == REMOVE ]]
}

@test "closed issues and merged PRs are Closed" {
  [[ $(column_of "$ISSUE" "$(issue '{"state": "CLOSED"}')") == Closed ]]
  [[ $(column_of "$PR" "$(pr '{"state": "MERGED"}')") == Closed ]]
}

@test "an issue with an open blocker is Blocked, even with my open PR" {
  run column_of "$ISSUE" \
    "$(issue "$(linked_pr "" me | jq -c '. + {issueDependenciesSummary: {blockedBy: 1}}')")" \
    "$(pr '{"author": {"login": "me"}, "isDraft": true}')"
  [[ $output == Blocked ]]
}

@test "an issue or PR is Blocked until the date its body names" {
  [[ $(column_of "$ISSUE" "$(issue "$(body 'Context.' 'Blocked until: 2026-06-16')")") == Blocked ]]
  [[ $(column_of "$PR" "$(pr "$(body 'Blocked until: 2026-06-16')")") == Blocked ]]
}

@test "an item takes its usual column on and after its Blocked until date" {
  [[ $(column_of "$ISSUE" "$(issue "$(body 'Blocked until: 2026-06-15')")") == Backlog ]]
  [[ $(column_of "$PR" "$(pr "$(body 'Blocked until: 2026-06-14')")") == "Needs me" ]]
}

@test "a closed item is Closed whatever its Blocked until date" {
  run column_of "$ISSUE" "$(issue "$(body 'Blocked until: 2027-01-01' | jq -c '. + {state: "CLOSED"}')")"
  [[ $output == Closed ]]
}

@test "the latest of several Blocked until dates wins" {
  run column_of "$ISSUE" "$(issue "$(body 'Blocked until: 2026-07-01' 'Blocked until: 2026-01-01')")"
  [[ $output == Blocked ]]
}

@test "an invalid Blocked until date is warned about and ignored" {
  local line
  for line in 'Blocked until: 2026-02-30' 'Blocked until: next week' 'Blocked until: 2026-6-20' 'Blocked until:2026-06-20'; do
    run --separate-stderr column_of "$ISSUE" "$(issue "$(body "$line")")"
    [[ $output == Backlog ]]
    [[ $stderr == *"$line"*"$ISSUE"* ]]
  done
}

@test "an issue moves with the open PR I authored" {
  run column_of "$ISSUE" \
    "$(issue "$(linked_pr "" me)")" \
    "$(pr '{"author": {"login": "me"}, "statusCheckRollup": {"state": "SUCCESS"}, "mergeable": "MERGEABLE"}')"
  [[ $output == "Needs me" ]]
}

@test "an issue with my draft PR is In progress, not Drafts" {
  run column_of "$ISSUE" \
    "$(issue "$(linked_pr "" me)")" \
    "$(pr '{"author": {"login": "me"}, "isDraft": true}')"
  [[ $output == "In progress" ]]
}

@test "an issue ignores a linked PR someone else authored" {
  run column_of "$ISSUE" \
    "$(issue "$(linked_pr "" someone)")" \
    "$(pr)"
  [[ $output == Backlog ]]
}

@test "an issue whose linked PR isn't on the board stays in Backlog" {
  run column_of "$ISSUE" \
    "$(issue "$(linked_pr https://github.com/me/r/pull/9 me)")"
  [[ $output == Backlog ]]
}

@test "an issue assigned to me without my open PR is In progress" {
  run column_of "$ISSUE" "$(issue "$(assigned someone me)")"
  [[ $output == "In progress" ]]
}

@test "an issue assigned only to others is Waiting on others" {
  run column_of "$ISSUE" "$(issue "$(assigned Copilot)")"
  [[ $output == "Waiting on others" ]]
}

@test "an issue moves with my open PR whoever it is assigned to" {
  run column_of "$ISSUE" \
    "$(issue "$(linked_pr "" me | jq -c --argjson a "$(assigned someone)" '. + $a')")" \
    "$(pr '{"author": {"login": "me"}, "isDraft": true}')"
  [[ $output == "In progress" ]]
}

@test "an assigned issue with an open blocker is Blocked" {
  run column_of "$ISSUE" "$(issue "$(assigned me | jq -c '. + {issueDependenciesSummary: {blockedBy: 1}}')")"
  [[ $output == Blocked ]]
}

@test "my draft PR is in Drafts, even with failing CI" {
  [[ $(column_of "$PR" "$(pr '{"author": {"login": "me"}, "isDraft": true}')") == Drafts ]]
  [[ $(column_of "$PR" "$(pr '{"author": {"login": "me"}, "isDraft": true, "statusCheckRollup": {"state": "FAILURE"}}')") == Drafts ]]
}

@test "someone else's draft PR is Waiting on others" {
  run column_of "$PR" "$(pr '{"isDraft": true}')"
  [[ $output == "Waiting on others" ]]
}

@test "my PR with changes requested, failing CI, or a conflict is In progress" {
  [[ $(column_of "$PR" "$(pr '{"author": {"login": "me"}, "reviewDecision": "CHANGES_REQUESTED"}')") == "In progress" ]]
  [[ $(column_of "$PR" "$(pr '{"author": {"login": "me"}, "statusCheckRollup": {"state": "FAILURE"}}')") == "In progress" ]]
  [[ $(column_of "$PR" "$(pr '{"author": {"login": "me"}, "mergeable": "CONFLICTING"}')") == "In progress" ]]
}

@test "my green PR in a repo I don't own is Waiting on others" {
  run column_of "$PR" "$(pr '{"author": {"login": "me"}, "repository": {"isArchived": false, "owner": {"login": "upstream"}}}')"
  [[ $output == "Waiting on others" ]]
}

@test "my green PR in an owned repo Needs me" {
  run column_of "$PR" "$(pr '{"author": {"login": "me"}, "statusCheckRollup": {"state": "SUCCESS"}, "mergeable": "MERGEABLE"}')"
  [[ $output == "Needs me" ]]
}

@test "a PR I requested changes on waits until it re-requests me" {
  local reviewed='"latestOpinionatedReviews": {"nodes": [{"state": "CHANGES_REQUESTED", "author": {"login": "me"}}]}'
  [[ $(column_of "$PR" "$(pr "{${reviewed}}")") == "Waiting on others" ]]
  [[ $(column_of "$PR" "$(pr "{${reviewed}, \"reviewRequests\": {\"nodes\": [{\"requestedReviewer\": {\"login\": \"me\"}}]}}")") == "Needs me" ]]
}

@test "someone else's open PR Needs me" {
  run column_of "$PR" "$(pr)"
  [[ $output == "Needs me" ]]
}

@test "classify reads current field values and keeps empty ones in place" {
  run rows "$(issue '{}' '[{"name": "Needs me", "field": {"name": "Status"}}, {"text": "x", "field": {"name": "Title"}}]')"
  IFS=$'\x1f' read -r id url filed want_filed status want_status <<<"$output"
  [[ $id == i1 && $url == "$ISSUE" && -z $filed && $want_filed == someone ]]
  [[ $status == "Needs me" && $want_status == Backlog ]]
}

@test "classify keeps the search spelling of bot logins in filed by" {
  run rows "$(pr '{"author": {"__typename": "Bot", "login": "renovate"}}')"
  IFS=$'\x1f' read -r _ _ _ want_filed _ _ <<<"$output"
  [[ $want_filed == 'renovate[bot]' ]]
}

@test "classify skips items without a content url (draft items)" {
  run rows '{"id": "d1", "content": {}, "fieldValues": {"nodes": []}}'
  [[ -z $output ]]
}

# Put stub gh and sleep on PATH and write a spec for the stub board. The
# stub answers board reads per $1 and searches per $2. "ok" answers a board
# read with the item nodes in $3 (default none) and a search with no results.
# Anything else fails with a 502 or a secondary rate limit. The stub logs each
# item write to $BATS_TEST_TMPDIR/writes.
stub_gh() {
  local bin=${BATS_TEST_TMPDIR}/bin
  mkdir -p "${bin}"
  jq -nc '[{id: "F", name: "Filed by"},
    {id: "S", name: "Status", options: [$ARGS.positional[] | {id: ., name: .}]}]' \
    --args "${STATUSES[@]}" >"${BATS_TEST_TMPDIR}/fields.json"
  jq -nc --argjson nodes "${3:-[]}" \
    '{data: {node: {items: {pageInfo: {hasNextPage: false}, nodes: $nodes}}}}' \
    >"${BATS_TEST_TMPDIR}/items.json"
  : >"${BATS_TEST_TMPDIR}/writes"
  cat >"${bin}/gh" <<STUB
#!/usr/bin/env bash
case "\$*" in
  "project list"*) echo '[{"id": "P", "number": 1, "title": "Inbox"}]' ;;
  *cursor=*)
    [[ $1 == ok ]] || { echo 'gh: HTTP 502' >&2; exit 1; }
    cat "${BATS_TEST_TMPDIR}/items.json" ;;
  "api graphql"*) cat "${BATS_TEST_TMPDIR}/fields.json" ;;
  "project item-"*) echo "\$*" >>"${BATS_TEST_TMPDIR}/writes" ;;
  search*)
    [[ $2 == ok ]] || { echo 'HTTP 403: You have exceeded a secondary rate limit.' >&2; exit 1; } ;;
  *) echo "unexpected: gh \$*" >&2; exit 1 ;;
esac
STUB
  printf '#!/bin/sh\n' >"${bin}/sleep"
  chmod +x "${bin}/gh" "${bin}/sleep"
  PATH=${bin}:${PATH}
  jq -n '{owner: "me", title: "Inbox", login: "me", filed_by_field: "Filed by",
    status_field: "Status", sources: [{type: "author", login: "me"}]}' \
    >"${BATS_TEST_TMPDIR}/spec.json"
}

sync() {
  "${BATS_TEST_DIRNAME}/sync-project.sh" "${BATS_TEST_TMPDIR}/spec.json"
}

@test "retry returns the output of the attempt that succeeds" {
  # Each attempt runs in a subshell, so the count lives in a file.
  flaky() {
    local attempts
    attempts=$(($(cat "${BATS_TEST_TMPDIR}/attempts" 2>/dev/null || echo 0) + 1))
    echo "${attempts}" >"${BATS_TEST_TMPDIR}/attempts"
    echo "attempt ${attempts}"
    ((attempts == 3))
  }
  run retry flaky
  [[ $status -eq 0 && $output == *"attempt 3" && $output != *"attempt 2"* ]]
}

@test "retry fails after its last attempt fails" {
  run retry false
  [[ $status -ne 0 ]]
}

@test "the sync finishes when every read succeeds" {
  stub_gh ok ok
  run sync
  [[ $status -eq 0 && $output == *"done: added=0"* ]]
}

@test "a failed board read fails the sync" {
  stub_gh fail ok
  run sync
  [[ $status -ne 0 && $output != *"done:"* ]]
}

@test "a failed search fails the sync" {
  stub_gh ok fail
  run sync
  [[ $status -ne 0 && $output != *"done:"* ]]
}

# Board item nodes holding one REDACTED item whose isArchived is $1.
redacted() {
  jq -nc --argjson archived "$1" \
    '[{id: "r1", type: "REDACTED", isArchived: $archived, content: null}]'
}

@test "an unarchived REDACTED item is archived and counted" {
  stub_gh ok ok "$(redacted false)"
  run sync
  [[ $status -eq 0 && $output == *"archived=1"* ]]
  [[ $(cat "${BATS_TEST_TMPDIR}/writes") == "project item-archive 1 --owner me --id r1" ]]
}

@test "an archived REDACTED item causes no write" {
  stub_gh ok ok "$(redacted true)"
  run sync
  [[ $status -eq 0 && $output == *"archived=0"* ]]
  [[ ! -s ${BATS_TEST_TMPDIR}/writes ]]
}
