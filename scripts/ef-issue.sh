#!/usr/bin/env bash
# One open issue per EF Sync failure streak. EF Sync (.github/workflows/ef-sync.yml) calls this:
#   ef-issue.sh report "<title>" <body-file>   comment on the open ef-sync issue, or open one
#   ef-issue.sh close  "<comment>"             comment on and close every open ef-sync issue
# The open issue is found by the `ef-sync` label, or by a title that starts with "EF Sync" when
# the label is missing. Tested by scripts/ef-issue-test.sh (a stub `gh`).
set -euo pipefail

repo="${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is not set}"
cmd="${1:?usage: ef-issue.sh report <title> <body-file> | close <comment>}"

open_issues() {
  gh issue list --repo "$repo" --state open --limit 100 --json number,title,labels \
    --jq '[.[] | select((.labels | map(.name) | index("ef-sync")) or (.title | startswith("EF Sync")))] | sort_by(.number) | .[].number'
}

case "$cmd" in
  report)
    title="${2:?title}"
    body_file="${3:?body file}"
    first=$(open_issues | head -1)
    if [ -n "$first" ]; then
      gh issue comment "$first" --repo "$repo" --body-file "$body_file"
      echo "commented on #$first"
    else
      gh issue create --repo "$repo" --title "$title" --body-file "$body_file" --label ef-sync \
        || gh issue create --repo "$repo" --title "$title" --body-file "$body_file"
    fi
    ;;
  close)
    comment="${2:?comment}"
    for number in $(open_issues); do
      gh issue close "$number" --repo "$repo" --comment "$comment"
      echo "closed #$number"
    done
    ;;
  *)
    echo "unknown command: $cmd" >&2
    exit 64
    ;;
esac
