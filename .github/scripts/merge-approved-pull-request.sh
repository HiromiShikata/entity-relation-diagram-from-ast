#!/usr/bin/env bash
set -euo pipefail

: "${REPO:?REPO is required}"
: "${HEAD_SHA:?HEAD_SHA is required}"

handle_pull_request() {
  local number="$1"
  local pull_summary state draft pull_head_sha
  local reviews review_decision check_summary

  pull_summary=$(gh api "repos/$REPO/pulls/$number" | jq -r '[.state, (.draft | tostring), .head.sha] | join(" ")')
  read -r state draft pull_head_sha <<< "$pull_summary"
  if [ "$state" != open ]; then
    echo "skip pull request $number: state is $state"
    return 0
  fi
  if [ "$draft" != false ]; then
    echo "skip pull request $number: it is a draft"
    return 0
  fi
  if [ "$pull_head_sha" != "$HEAD_SHA" ]; then
    echo "skip pull request $number: head $pull_head_sha is not $HEAD_SHA"
    return 0
  fi

  reviews=$(gh api --paginate "repos/$REPO/pulls/$number/reviews" | jq -s 'add // []')
  review_decision=$(printf '%s' "$reviews" | jq -r --arg sha "$HEAD_SHA" '
    [.[] | select(.author_association == "OWNER")]
    | group_by(.user.login)
    | map(max_by(.submitted_at))
    | if any(.state == "CHANGES_REQUESTED") then "changes-requested"
      elif any(.state == "APPROVED" and .commit_id == $sha) then "approved"
      else "not-approved" end')
  if [ "$review_decision" = changes-requested ]; then
    echo "skip pull request $number: an owner requested changes"
    return 0
  fi
  if [ "$review_decision" != approved ]; then
    echo "skip pull request $number: no owner approved $HEAD_SHA"
    return 0
  fi

  check_summary=$(gh api --paginate "repos/$REPO/commits/$HEAD_SHA/check-runs" | jq -rs '
    (map(.check_runs) | add // []) as $runs
    | .[0].total_count as $total
    | ($runs | map(select(.name != "merge-approved-pull-request"))) as $listed
    | ($runs | map(select(.name == "merge-approved-pull-request")) | length) as $self
    | if ($total - $self) != ($listed | length) then "not-passed"
      elif ($listed | length) == 0 then "none"
      elif all($listed[]; .status == "completed" and (.conclusion == "success" or .conclusion == "skipped")) then "passed"
      else "not-passed" end')
  if [ "$check_summary" != passed ]; then
    echo "skip pull request $number: check runs for $HEAD_SHA are $check_summary"
    return 0
  fi

  status_problems=$(gh api --paginate "repos/$REPO/commits/$HEAD_SHA/status" | jq -rs '[.[].statuses[] | select(.state != "success") | "\(.context) is \(.state)"] | join(", ")')
  if [ -n "$status_problems" ]; then
    echo "skip pull request $number: commit status $status_problems"
    return 0
  fi

  gh pr merge "$number" -R "$REPO" --squash --match-head-commit "$HEAD_SHA"
  echo "merged pull request $number at $HEAD_SHA"
}

pr_numbers=$(gh api "repos/$REPO/commits/$HEAD_SHA/pulls" | jq -r '.[].number')
if [ -z "$pr_numbers" ]; then
  echo "skip: no pull request has $HEAD_SHA as its head commit"
  exit 0
fi
for number in $pr_numbers; do
  handle_pull_request "$number"
done
