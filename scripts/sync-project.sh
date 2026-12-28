#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

# Mirror open issues/PRs from a set of GitHub search queries onto a
# Projects v2 board, populating a configured text field with the author
# login and a single-select Status by whose move it is. Reads a JSON spec
# from github/projects/<board>.json:
#
#   {
#     "owner": "alunduil",
#     "title": "Inbox",
#     "login": "alunduil",
#     "filed_by_field": "Filed by",
#     "status_field": "Status",
#     "sources": [
#       { "type": "owner", "logins": [...] },
#       { "type": "author", "login": "..." },
#       { "type": "assignee", "login": "..." }
#     ]
#   }
#
# `login` is whose move the board tracks; owner-source repos are the ones
# they merge in. The status field must declare every option in STATUSES.
# Every run recomputes every item's Status, so hand moves don't stick, and
# items from archived repos leave the board. Each run also archives REDACTED
# items. GitHub gives a board item that type when it won't show the linked
# issue or PR, because it was deleted or the token can't read it.
#
# An open issue or PR whose body carries a line
#
#   Blocked until: YYYY-MM-DD
#
# stays Blocked until that UTC date, then takes its usual column. The
# latest valid date wins. The sync warns about an invalid date and ignores it.
#
# Runs hourly from CI; safe to invoke locally — falls back to ambient
# `gh` auth when GH_PROJECT_SYNC_TOKEN is unset. The scheduled job can't be
# reproduced from a PR (the project-sync secret isn't exposed there), so in
# CI it traces every command and an ERR trap names the failing line; see the
# verbosity block past the source guard. Local runs stay quiet unless
# SYNC_DEBUG is set.
#
# Steady-state cost: two paginated reads of the board node (a lean URL read
# to find additions, then an enriched read the rules run over) plus one
# search per source-leg. Mutations fire only for new URLs, stale field
# values, archived-repo items, and REDACTED items.
#
# Reads go through hand-written GraphQL rather than `gh project
# field-list`/`item-list`: the porcelain over-fetches every field of every
# item (~100 GraphQL points per field-list, ~1 per item), and there is no
# flag to trim it. The lean queries below cost 1–2 points per 100-item page.

# -E (errtrace) propagates the ERR trap set in the executable body into the
# helper functions and the search subshells so a failure anywhere is located.
# inherit_errexit keeps -e on inside command substitutions, so a failed read
# fails the run.
set -Eeuo pipefail
shopt -s inherit_errexit

STATUSES=("Blocked" "In progress" "Drafts" "Needs me" "Waiting on others" "Backlog" "Closed")

# classify <login> <owned-logins-json> [today]: read a JSON array of
# BOARD_ITEMS_QUERY item nodes on stdin and emit one row per item with a
# content URL, and one per unarchived REDACTED item:
#
#   item-id  url  filed  want-filed  status  want-status
#
# Fields are split on the ASCII unit separator (0x1f) because `read` merges
# runs of whitespace separators such as tab, dropping empty fields.
# `today` (YYYY-MM-DD) defaults to the current UTC date. want-status is
# REMOVE for an item whose repo is archived, and ARCHIVE, with an empty url,
# for a REDACTED item. Archiving, unlike deleting, can be undone if access
# returns. Dependencies block only issues:
# GitHub has none on PRs. An issue's linked PR is looked up among the board's
# PRs, so one missing from the board is ignored. Drafts holds PRs only.
# An issue without my open PR goes by its assignees: In progress if I'm
# one, Waiting on others if only others are, bots included, else Backlog.
classify() {
  jq -r --arg me "$1" --argjson owned "$2" --arg today "${3:-$(date -u +%F)}" \
    --arg filed "${FILED_BY_FIELD_NAME}" --arg status "${STATUS_FIELD_NAME}" '
    def mine: .author.login == $me;
    def owned: .repository.owner.login as $o | $owned | index($o) != null;
    def my_review: [.latestOpinionatedReviews.nodes[]? | select(.author.login == $me) | .state] | first;
    def rerequested: [.reviewRequests.nodes[]?.requestedReviewer.login] | index($me) != null;
    def needs_my_work:
      .reviewDecision == "CHANGES_REQUESTED"
      or (.statusCheckRollup.state | IN("FAILURE", "ERROR"))
      or .mergeable == "CONFLICTING";
    def awaiting_author: my_review == "CHANGES_REQUESTED" and (rerequested | not);
    def others_move: .isDraft or (mine and (owned | not)) or awaiting_author;
    def pr_column:
      if mine and .isDraft then "Drafts"
      elif mine and needs_my_work then "In progress"
      elif others_move then "Waiting on others"
      else "Needs me"
      end;
    def issue_column: pr_column | if . == "Drafts" then "In progress" else . end;
    def linked_pr_column($prs):
      [.closedByPullRequestsReferences.nodes[]? | select(mine) | $prs[.url] // empty] | first;
    def assignees: [.assignees.nodes[]?.login];
    def assigned_column:
      if assignees | index($me) then "In progress"
      elif assignees | length > 0 then "Waiting on others"
      else "Backlog"
      end;
    # strptime accepts 2026-02-30 and 2026-6-1, but only a real YYYY-MM-DD
    # date formats back unchanged.
    def is_date: (. + "T00:00:00Z" | try (fromdateiso8601 | todate[:10]) catch null) == .;
    def warn($message): $message + "\n" | stderr | empty;
    def blocked_until:
      .url as $url
      | [(.body // "") | splits("\r?\n") | select(startswith("Blocked until:"))
         | (ltrimstr("Blocked until: ") | sub("\\s+$"; "")) as $date
         | if $date | is_date then $date
           else warn("warning: ignoring \"" + . + "\" on " + $url)
           end]
      | max;
    def column($prs):
      if .repository.isArchived then "REMOVE"
      elif .state != "OPEN" then "Closed"
      elif blocked_until > $today then "Blocked"
      elif .__typename == "PullRequest" then pr_column
      elif .issueDependenciesSummary.blockedBy > 0 then "Blocked"
      else linked_pr_column($prs) // assigned_column
      end;
    # Search spells bot logins "name[bot]"; GraphQL drops the suffix.
    # Filed by uses the search spelling.
    def filed_by: if .author.__typename == "Bot" then .author.login + "[bot]" else .author.login // "unknown" end;
    def value($field; $key): [.fieldValues.nodes[]? | select(.field.name == $field) | .[$key]] | first // "";
    def item_row($prs):
      [ .id,
        .content.url,
        value($filed; "text"),
        (.content | filed_by),
        value($status; "name"),
        (.content | column($prs)) ];
    def unarchived_redacted: .type == "REDACTED" and (.isArchived | not);
    def redacted_row: [.id, "", "", "", value($status; "name"), "ARCHIVE"];

    map(select(.content.url)) as $items
    | ($items
       | map(.content | select(.__typename == "PullRequest" and .state == "OPEN") | {key: .url, value: issue_column})
       | from_entries) as $prs
    | ($items[] | item_row($prs)), (.[] | select(unarchived_redacted) | redacted_row)
    | join("\u001f")'
}

# retry <command...>: run the command, backing off between failed attempts,
# and print the output of the attempt that succeeds. GitHub's 502s and
# secondary rate limits clear within a couple of minutes.
retry() {
  local delays=(30 60 120) out
  until out=$("$@"); do
    ((${#delays[@]})) || return
    echo "retrying in ${delays[0]}s: $*" >&2
    sleep "${delays[0]}"
    delays=("${delays[@]:1}")
  done
  printf '%s\n' "$out"
}

# Run the paginated board query $1 and emit each item node as a compact
# JSON line.
board_pages() {
  local query=$1 cursor="" resp
  while :; do
    resp=$(retry gh api graphql -F id="${PROJECT_ID}" -F cursor="${cursor}" -f query="${query}")
    jq -c '.data.node.items.nodes[]' <<<"${resp}"
    [[ $(jq -r '.data.node.items.pageInfo.hasNextPage' <<<"${resp}") == true ]] || break
    cursor=$(jq -r '.data.node.items.pageInfo.endCursor' <<<"${resp}")
  done
}

# shellcheck disable=SC2016 # $id/$cursor are GraphQL variables, not shell
BOARD_URLS_QUERY='
  query($id: ID!, $cursor: String) {
    node(id: $id) {
      ... on ProjectV2 {
        items(first: 100, after: $cursor) {
          pageInfo { hasNextPage endCursor }
          nodes { content { ... on Issue { url } ... on PullRequest { url } } }
        }
      }
    }
  }'

# The item state classify reads. latestOpinionatedReviews holds one review
# per reviewer, so first: 20 covers any realistic reviewer count. A page
# holds 50 items because 100 PR-heavy items approach GitHub's 10-second
# GraphQL timeout.
# shellcheck disable=SC2016 # $id/$cursor are GraphQL variables, not shell
BOARD_ITEMS_QUERY='
  query($id: ID!, $cursor: String) {
    node(id: $id) {
      ... on ProjectV2 {
        items(first: 50, after: $cursor) {
          pageInfo { hasNextPage endCursor }
          nodes {
            id type isArchived
            content {
              __typename
              ... on Issue {
                url state body author { __typename login }
                repository { isArchived owner { login } }
                issueDependenciesSummary { blockedBy }
                assignees(first: 10) { nodes { login } }
                closedByPullRequestsReferences(first: 5, includeClosedPrs: false) {
                  nodes { url author { login } }
                }
              }
              ... on PullRequest {
                url state body isDraft author { __typename login }
                repository { isArchived owner { login } }
                reviewDecision mergeable
                statusCheckRollup { state }
                reviewRequests(first: 20) { nodes { requestedReviewer { ... on User { login } } } }
                latestOpinionatedReviews(first: 20) { nodes { state author { login } } }
              }
            }
            fieldValues(first: 8) {
              nodes {
                ... on ProjectV2ItemFieldTextValue { text field { ... on ProjectV2FieldCommon { name } } }
                ... on ProjectV2ItemFieldSingleSelectValue { name field { ... on ProjectV2FieldCommon { name } } }
              }
            }
          }
        }
      }
    }
  }'

# edit_item <item-id> <field-id> <value-flag> <value>: set one field on a
# board item.
edit_item() {
  gh project item-edit --project-id "${PROJECT_ID}" \
    --id "$1" --field-id "$2" "$3" "$4" >/dev/null
}

# Emit one gh-search argument string per source-leg. Two legs per source
# (issues + prs). The trailing word-split on $leg in the consumer is
# intentional; arguments are jq-controlled, not user input.
search_legs() {
  jq -r '
    .sources[] |
    if .type == "owner" then
      ([.logins[] | "--owner=" + .] | join(" ")) as $owners |
      "issues " + $owners,
      "prs " + $owners
    elif .type == "author" then
      "issues --author=" + .login,
      "prs --author=" + .login
    elif .type == "assignee" then
      "issues --assignee=" + .login,
      "prs --assignee=" + .login
    else
      error("unknown source type: " + .type)
    end
  ' "${SPEC}"
}

# Emit the URL of every open issue and PR the spec's sources match, once
# each.
open_urls() {
  search_legs | while IFS= read -r leg; do
    # shellcheck disable=SC2086 # $leg holds jq-controlled gh-search arguments
    retry gh search ${leg} --state=open --archived=false \
      --limit "${SEARCH_LIMIT}" --json url --jq '.[].url'
  done | sort -u
}

# Skip the executable body when sourced (e.g. by sync-project.bats).
if [[ ${BASH_SOURCE[0]} != "${0}" ]]; then
  # shellcheck disable=SC2317 # reached only when sourced, which shellcheck can't see
  return 0 2>/dev/null || true
fi

# CI troubleshooting verbosity. The ERR trap turns a silent `exit 1` into a
# located, named failure (it disables xtrace first so its own echo isn't
# traced). xtrace then shows every gh/jq call. Single-quoted trap body so
# $LINENO/$BASH_COMMAND expand when it fires, not when it's installed.
# shellcheck disable=SC2154 # rc is assigned (rc=$?) at the top of the trap body
trap 'rc=$?; { set +x; } 2>/dev/null; echo "sync-project: failed (exit ${rc}) at ${BASH_SOURCE##*/}:${LINENO}: ${BASH_COMMAND}" >&2' ERR

want_xtrace=""
if [[ -n ${CI:-} || -n ${SYNC_DEBUG:-} ]]; then
  want_xtrace=1
  PS4='+ ${BASH_SOURCE##*/}:${LINENO}: '
  set -x
fi

if [[ $# -ne 1 ]]; then
  echo "usage: $0 <spec.json>" >&2
  exit 64
fi

SPEC=$1
[[ -r ${SPEC} ]] || {
  echo "error: cannot read spec '${SPEC}'" >&2
  exit 1
}

PROJECT_OWNER=$(jq -r '.owner' "${SPEC}")
PROJECT_TITLE=$(jq -r '.title' "${SPEC}")
LOGIN=$(jq -r '.login // empty' "${SPEC}")
OWNED_LOGINS=$(jq -c '[.sources[] | select(.type == "owner") | .logins[]]' "${SPEC}")
FILED_BY_FIELD_NAME=$(jq -r '.filed_by_field' "${SPEC}")
STATUS_FIELD_NAME=$(jq -r '.status_field // empty' "${SPEC}")
SEARCH_LIMIT=1000

if [[ -z ${LOGIN} || -z ${STATUS_FIELD_NAME} ]]; then
  echo "spec '${SPEC}' needs both login and status_field" >&2
  exit 1
fi

if [[ -n ${GH_PROJECT_SYNC_TOKEN:-} ]]; then
  # Assign with xtrace off so the token never lands in the trace stream.
  # (Actions also masks the secret, but don't rely on masking alone.)
  { set +x; } 2>/dev/null
  export GH_TOKEN=${GH_PROJECT_SYNC_TOKEN}
  if [[ -n ${want_xtrace} ]]; then set -x; fi
fi

# Resolve the project by title so disaster-recovery (board recreation)
# doesn't strand this script on a hard-coded number.
project_match=$(
  gh project list --owner "${PROJECT_OWNER}" --limit 100 --format json \
    --jq ".projects | map(select(.title == \"${PROJECT_TITLE}\"))"
)
if [[ $(jq 'length' <<<"${project_match}") -ne 1 ]]; then
  echo "expected exactly one project titled '${PROJECT_TITLE}' under @${PROJECT_OWNER}" >&2
  exit 1
fi
PROJECT_ID=$(jq -r '.[0].id' <<<"${project_match}")
PROJECT_NUMBER=$(jq -r '.[0].number' <<<"${project_match}")

# Field IDs (and single-select option IDs) come from one lean GraphQL
# query on the opaque project node ID, which works whether the owner is a
# user or an org. Resolved once here; the item loop is then a pure lookup.
fields_json=$(
  # shellcheck disable=SC2016 # $id is a GraphQL variable, not shell
  gh api graphql -F id="${PROJECT_ID}" --jq '.data.node.fields.nodes' -f query='
    query($id: ID!) {
      node(id: $id) {
        ... on ProjectV2 {
          fields(first: 50) {
            nodes {
              __typename
              ... on ProjectV2FieldCommon { id name }
              ... on ProjectV2SingleSelectField { id name options { id name } }
            }
          }
        }
      }
    }'
)

FILED_BY_FIELD_ID=$(jq -r --arg n "${FILED_BY_FIELD_NAME}" \
  'map(select(.name == $n))[0].id // empty' <<<"${fields_json}")
if [[ -z ${FILED_BY_FIELD_ID} ]]; then
  echo "no field named '${FILED_BY_FIELD_NAME}' on project '${PROJECT_TITLE}'" >&2
  exit 1
fi

status_field_json=$(jq --arg n "${STATUS_FIELD_NAME}" \
  'map(select(.name == $n))[0]' <<<"${fields_json}")
STATUS_FIELD_ID=$(jq -r '.id // empty' <<<"${status_field_json}")
if [[ -z ${STATUS_FIELD_ID} ]]; then
  echo "no field named '${STATUS_FIELD_NAME}' on project '${PROJECT_TITLE}'" >&2
  exit 1
fi
declare -A status_option_id
for name in "${STATUSES[@]}"; do
  status_option_id[$name]=$(jq -r --arg n "${name}" \
    '.options[] | select(.name == $n) | .id' <<<"${status_field_json}")
  if [[ -z ${status_option_id[$name]} ]]; then
    echo "field '${STATUS_FIELD_NAME}' is missing option '${name}'" >&2
    exit 1
  fi
done

# Each read finishes into a variable before its loop runs, so a failed read
# stops the script.
board_urls=$(board_pages "${BOARD_URLS_QUERY}" | jq -r '.content.url // empty')
declare -A on_board
while IFS= read -r url; do
  [[ -n $url ]] && on_board[$url]=1
done <<<"${board_urls}"

added=0
updated=0
removed=0
archived=0
skipped=0

search_urls=$(open_urls)
while IFS= read -r url; do
  [[ -z $url || -n ${on_board[$url]:-} ]] && continue
  printf 'adding %s\n' "$url"
  gh project item-add "${PROJECT_NUMBER}" \
    --owner "${PROJECT_OWNER}" --url "$url" >/dev/null
  added=$((added + 1))
done <<<"${search_urls}"

rows=$(board_pages "${BOARD_ITEMS_QUERY}" | jq -s . | classify "${LOGIN}" "${OWNED_LOGINS}")
while IFS=$'\x1f' read -r item_id url filed want_filed status want_status; do
  [[ -n $item_id ]] || continue
  if [[ $want_status == REMOVE ]]; then
    printf 'removing %s (archived repo)\n' "$url"
    gh project item-delete "${PROJECT_NUMBER}" \
      --owner "${PROJECT_OWNER}" --id "$item_id" >/dev/null
    removed=$((removed + 1))
    continue
  fi
  if [[ $want_status == ARCHIVE ]]; then
    printf 'archiving %s (content deleted or unreadable)\n' "$item_id"
    gh project item-archive "${PROJECT_NUMBER}" \
      --owner "${PROJECT_OWNER}" --id "$item_id" >/dev/null
    archived=$((archived + 1))
    continue
  fi

  changed=0
  if [[ $filed != "$want_filed" ]]; then
    printf 'updating filed by on %s (%s -> %s)\n' \
      "$url" "${filed:-<none>}" "$want_filed"
    edit_item "$item_id" "${FILED_BY_FIELD_ID}" --text "$want_filed"
    changed=1
  fi
  if [[ $status != "$want_status" ]]; then
    printf 'updating status on %s (%s -> %s)\n' \
      "$url" "${status:-<none>}" "$want_status"
    edit_item "$item_id" "${STATUS_FIELD_ID}" \
      --single-select-option-id "${status_option_id[$want_status]}"
    changed=1
  fi
  if [[ $changed -eq 1 ]]; then
    updated=$((updated + 1))
  else
    skipped=$((skipped + 1))
  fi
done <<<"${rows}"

printf 'done: added=%d updated=%d removed=%d archived=%d skipped=%d\n' \
  "$added" "$updated" "$removed" "$archived" "$skipped"
