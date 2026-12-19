#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$HERE/merge-approved-pull-request.sh"
ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT
failures=0

REPO=HiromiShikata/entity-relation-diagram-from-ast
HEAD_SHA=0123456789abcdef0123456789abcdef01234567
OLD_SHA=89abcdef0123456789abcdef0123456789abcdef
export REPO HEAD_SHA GH_TOKEN=unused

mkdir -p "$ROOT/bin"
cat > "$ROOT/bin/gh" <<'STUB'
#!/usr/bin/env bash
set -u
echo "$*" >> "$FIX/gh.log"
paginate=no
call="$*"
case "$call" in
  *"--paginate "*)
    paginate=yes
    call="${call/--paginate /}"
    ;;
esac
case "$call" in
  "api repos/$REPO/pulls/"*"/reviews")
    cat "$FIX/reviews.json"
    ;;
  "api repos/$REPO/commits/$HEAD_SHA/pulls")
    cat "$FIX/pulls.json"
    ;;
  "api repos/$REPO/commits/$HEAD_SHA/check-runs")
    if [ -f "$FIX/check_runs_exit" ]; then
      echo "simulated check-runs failure" >&2
      exit "$(cat "$FIX/check_runs_exit")"
    fi
    total=$(jq '.total_count' "$FIX/check_runs.json")
    if [ "$total" -le 30 ]; then
      cat "$FIX/check_runs.json"
    elif [ "$paginate" = yes ]; then
      jq -c '{total_count, check_runs: .check_runs[:30]}' "$FIX/check_runs.json"
      jq -c '{total_count, check_runs: .check_runs[30:]}' "$FIX/check_runs.json"
    else
      jq -c '{total_count, check_runs: .check_runs[:30]}' "$FIX/check_runs.json"
    fi
    ;;
  "api repos/$REPO/commits/$HEAD_SHA/status")
    count=$(jq '.statuses | length' "$FIX/status.json")
    if [ "$count" -le 30 ]; then
      cat "$FIX/status.json"
    elif [ "$paginate" = yes ]; then
      jq -c '{state, statuses: .statuses[:30]}' "$FIX/status.json"
      jq -c '{state, statuses: .statuses[30:]}' "$FIX/status.json"
    else
      jq -c '{state, statuses: .statuses[:30]}' "$FIX/status.json"
    fi
    ;;
  "api repos/$REPO/pulls/"*)
    cat "$FIX/pull.json"
    ;;
  "pr merge "*" -R $REPO --rebase --match-head-commit $HEAD_SHA")
    echo "$*" >> "$FIX/merged.log"
    ;;
  *)
    echo "unexpected gh call: $*" >&2
    exit 3
    ;;
esac
STUB
chmod +x "$ROOT/bin/gh"
export PATH="$ROOT/bin:$PATH"

pull_json() {
  printf '{"number":7,"state":"%s","draft":%s,"head":{"sha":"%s"}}' "$1" "$2" "$3"
}

review_json() {
  printf '{"user":{"login":"%s"},"author_association":"%s","state":"%s","commit_id":"%s","submitted_at":"%s"}' "$1" "$2" "$3" "$4" "$5"
}

OWNER_APPROVED_HEAD=$(review_json owner OWNER APPROVED "$HEAD_SHA" 2026-12-18T10:00:00Z)
OWNER_CHANGES_HEAD=$(review_json owner OWNER CHANGES_REQUESTED "$HEAD_SHA" 2026-12-18T11:00:00Z)
OWNER_COMMENTED_HEAD=$(review_json owner OWNER COMMENTED "$HEAD_SHA" 2026-12-18T12:00:00Z)
OTHER_OWNER_CHANGES_HEAD=$(review_json owner2 OWNER CHANGES_REQUESTED "$HEAD_SHA" 2026-12-18T11:00:00Z)
CONTRIBUTOR_APPROVED_HEAD=$(review_json contributor CONTRIBUTOR APPROVED "$HEAD_SHA" 2026-12-18T10:00:00Z)
OWNER_APPROVED_OLD=$(review_json owner OWNER APPROVED "$OLD_SHA" 2026-12-18T10:00:00Z)

CHECKS_PASSED='{"total_count":1,"check_runs":[{"name":"test","status":"completed","conclusion":"success"}]}'
CHECKS_IN_PROGRESS='{"total_count":1,"check_runs":[{"name":"test","status":"in_progress","conclusion":null}]}'
CHECKS_FAILURE='{"total_count":1,"check_runs":[{"name":"test","status":"completed","conclusion":"failure"}]}'
CHECKS_CANCELLED='{"total_count":1,"check_runs":[{"name":"test","status":"completed","conclusion":"cancelled"}]}'
CHECKS_EMPTY='{"total_count":0,"check_runs":[]}'
STATUSES_NONE='{"state":"success","statuses":[]}'
STATUSES_FAILURE='{"state":"failure","statuses":[{"context":"ci/circleci: build-lint-test","state":"failure"}]}'
STATUSES_PENDING='{"state":"pending","statuses":[{"context":"ci/circleci: build-lint-test","state":"pending"}]}'
STATUSES_SUCCESS='{"state":"success","statuses":[{"context":"ci/circleci: build-lint-test","state":"success"}]}'
STATUSES_31_LAST_FAILURE_RUNS=""
for status_index in $(seq 1 30); do
  STATUSES_31_LAST_FAILURE_RUNS+="${STATUSES_31_LAST_FAILURE_RUNS:+,}{\"context\":\"ci/check-$status_index\",\"state\":\"success\"}"
done
STATUSES_31_LAST_FAILURE="{\"state\":\"failure\",\"statuses\":[$STATUSES_31_LAST_FAILURE_RUNS,{\"context\":\"ci/check-31\",\"state\":\"failure\"}]}"
STATUSES_31_ALL_SUCCESS_RUNS=""
for status_index in $(seq 1 31); do
  STATUSES_31_ALL_SUCCESS_RUNS+="${STATUSES_31_ALL_SUCCESS_RUNS:+,}{\"context\":\"ci/check-$status_index\",\"state\":\"success\"}"
done
STATUSES_31_ALL_SUCCESS="{\"state\":\"success\",\"statuses\":[$STATUSES_31_ALL_SUCCESS_RUNS]}"
CHECKS_PAGINATED='{"total_count":31,"check_runs":[{"name":"test","status":"completed","conclusion":"success"}]}'
CHECKS_OWN_JOB_IN_PROGRESS='{"total_count":2,"check_runs":[{"name":"merge-approved-pull-request","status":"in_progress","conclusion":null},{"name":"test","status":"completed","conclusion":"success"}]}'
CHECKS_SKIPPED='{"total_count":2,"check_runs":[{"name":"recheck-title","status":"completed","conclusion":"skipped"},{"name":"test","status":"completed","conclusion":"success"}]}'
CHECKS_31_PASSED_RUNS=""
for run_index in $(seq 1 31); do
  CHECKS_31_PASSED_RUNS+="${CHECKS_31_PASSED_RUNS:+,}{\"name\":\"check-$run_index\",\"status\":\"completed\",\"conclusion\":\"success\"}"
done
CHECKS_31_PASSED="{\"total_count\":31,\"check_runs\":[$CHECKS_31_PASSED_RUNS]}"
OWNER_DISMISSED_HEAD=$(review_json owner OWNER DISMISSED "$HEAD_SHA" 2026-12-18T12:00:00Z)

# Each row: name|pull state|pull draft|pull head sha|reviews JSON array|check-runs JSON|expected merge (yes/no)|expected exit code
cases=(
"merged when owner approved the head and every check passed|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_PASSED|$STATUSES_NONE|yes|0"
"no merge when the owner's latest review requests changes|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD,$OWNER_CHANGES_HEAD]|$CHECKS_PASSED|$STATUSES_NONE|no|0"
"no merge when another owner requests changes|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD,$OTHER_OWNER_CHANGES_HEAD]|$CHECKS_PASSED|$STATUSES_NONE|no|0"
"no merge when the owner's latest review is a comment after the approval|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD,$OWNER_COMMENTED_HEAD]|$CHECKS_PASSED|$STATUSES_NONE|no|0"
"no merge when only a contributor approved the head|open|false|$HEAD_SHA|[$CONTRIBUTOR_APPROVED_HEAD]|$CHECKS_PASSED|$STATUSES_NONE|no|0"
"no merge when the owner approved an older commit|open|false|$HEAD_SHA|[$OWNER_APPROVED_OLD]|$CHECKS_PASSED|$STATUSES_NONE|no|0"
"no merge when a check run is in progress|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_IN_PROGRESS|$STATUSES_NONE|no|0"
"no merge when a check run failed|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_FAILURE|$STATUSES_NONE|no|0"
"no merge when a check run was cancelled|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_CANCELLED|$STATUSES_NONE|no|0"
"no merge when there are no check runs|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_EMPTY|$STATUSES_NONE|no|0"
"no merge when check runs list fewer runs than total_count|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_PAGINATED|$STATUSES_NONE|no|0"
"merged while the merge job's own check run is in progress|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_OWN_JOB_IN_PROGRESS|$STATUSES_NONE|yes|0"
"merged when a check run was skipped and the rest passed|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_SKIPPED|$STATUSES_NONE|yes|0"
"merged when all 31 paginated check runs passed|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_31_PASSED|$STATUSES_NONE|yes|0"
"no merge when the owner's latest review is dismissed after an approval|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD,$OWNER_DISMISSED_HEAD]|$CHECKS_PASSED|$STATUSES_NONE|no|0"
"no merge when the pull request is a draft|open|true|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_PASSED|$STATUSES_NONE|no|0"
"no merge when the pull request is closed|closed|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_PASSED|$STATUSES_NONE|no|0"
"no merge when the pull request head differs from HEAD_SHA|open|false|$OLD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_PASSED|$STATUSES_NONE|no|0"
"no merge when a commit status failed while check runs passed|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_PASSED|$STATUSES_FAILURE|no|0"
"no merge when a commit status is pending while check runs passed|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_PASSED|$STATUSES_PENDING|no|0"
"merged when a commit status succeeded and check runs passed|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_PASSED|$STATUSES_SUCCESS|yes|0"
"merged when there are no commit statuses and check runs passed|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_PASSED|$STATUSES_NONE|yes|0"
"no merge when the 31st commit status on page two failed|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_PASSED|$STATUSES_31_LAST_FAILURE|no|0"
"merged when all 31 commit statuses across two pages succeeded|open|false|$HEAD_SHA|[$OWNER_APPROVED_HEAD]|$CHECKS_PASSED|$STATUSES_31_ALL_SUCCESS|yes|0"
)

# Sets LAST_RC, LAST_OUT and LAST_MERGED for the stubbed run of the script.
run_case() {
  local state="$1" draft="$2" pr_head="$3" reviews="$4" checks="$5" statuses="$6"
  local fix
  fix=$(mktemp -d "$ROOT/case.XXXXXX")
  printf '%s' "$statuses" > "$fix/status.json"
  printf '[%s]' "$(pull_json "$state" "$draft" "$pr_head")" > "$fix/pulls.json"
  pull_json "$state" "$draft" "$pr_head" > "$fix/pull.json"
  printf '%s' "$reviews" > "$fix/reviews.json"
  printf '%s' "$checks" > "$fix/check_runs.json"
  if [ -n "${CHECK_RUNS_EXIT:-}" ]; then
    printf '%s' "$CHECK_RUNS_EXIT" > "$fix/check_runs_exit"
  fi
  set +e
  LAST_OUT=$(FIX="$fix" bash "$SCRIPT" 2>&1)
  LAST_RC=$?
  set -e
  LAST_MERGED=no
  if [ -f "$fix/merged.log" ] && grep -q "^pr merge 7 " "$fix/merged.log"; then
    LAST_MERGED=yes
  fi
}

if [ ! -f "$SCRIPT" ]; then
  echo "FAIL script missing: $SCRIPT"
  exit 1
fi

for row in "${cases[@]}"; do
  IFS='|' read -r name state draft pr_head reviews checks statuses want_merge want_rc <<< "$row"
  run_case "$state" "$draft" "$pr_head" "$reviews" "$checks" "$statuses"
  if [ "$LAST_MERGED" = "$want_merge" ] && [ "$LAST_RC" = "$want_rc" ]; then
    if [ "$want_merge" = no ] && [ -z "$LAST_OUT" ]; then
      echo "FAIL $name: no log line naming the reason"
      failures=$((failures + 1))
    else
      echo "PASS $name"
    fi
  else
    echo "FAIL $name: merged=$LAST_MERGED (want $want_merge) rc=$LAST_RC (want $want_rc)"
    echo "$LAST_OUT"
    failures=$((failures + 1))
  fi
done

CHECK_RUNS_EXIT=1
run_case open false "$HEAD_SHA" "[$OWNER_APPROVED_HEAD]" "$CHECKS_PASSED" "$STATUSES_NONE"
unset CHECK_RUNS_EXIT
if [ "$LAST_RC" != 0 ] && [ "$LAST_MERGED" = no ]; then
  echo "PASS gh check-runs failure exits non-zero and merges nothing"
else
  echo "FAIL gh check-runs failure exits non-zero and merges nothing: rc=$LAST_RC merged=$LAST_MERGED"
  echo "$LAST_OUT"
  failures=$((failures + 1))
fi

if [ "$failures" -ne 0 ]; then
  echo "$failures case(s) failed"
  exit 1
fi
echo "All cases passed"
