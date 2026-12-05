#!/usr/bin/env bash
# Proof that EF Sync keeps one issue per failure streak: runs scripts/ef-issue.sh against a stub
# `gh` that records its calls. `bash scripts/ef-issue-test.sh` exits 0 when every case passes.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"
cat > "$work/bin/gh" <<'STUB'
#!/usr/bin/env bash
# `gh issue list` answers from $STUB_OPEN (one number per line); everything else is logged.
if [ "$1 $2" = "issue list" ]; then cat "$STUB_OPEN"; exit 0; fi
echo "gh $*" >> "$STUB_LOG"
STUB
chmod +x "$work/bin/gh"
export PATH="$work/bin:$PATH" GITHUB_REPOSITORY=o/r STUB_LOG="$work/log" STUB_OPEN="$work/open"
echo "body" > "$work/body.md"
fail=0
check() { # name, expected substring count of "gh issue <verb>"
  local name="$1" verb="$2" want="$3" got
  got=$(grep -c "^gh issue $verb" "$work/log" || true)
  if [ "$got" = "$want" ]; then echo "ok   $name"; else echo "FAIL $name: '$verb' x$got, want x$want"; fail=1; fi
}
reset() { : > "$work/log"; printf '%s' "$1" > "$work/open"; }

reset ""
bash "$here/ef-issue.sh" report "EF Sync blocked" "$work/body.md" >/dev/null
check "no open issue: opens one" create 1
check "no open issue: no comment" comment 0

reset $'14\n23\n'
bash "$here/ef-issue.sh" report "EF Sync blocked" "$work/body.md" >/dev/null
check "open issue: comments, does not open another" create 0
check "open issue: one comment" comment 1
grep -q "^gh issue comment 14 " "$work/log" && echo "ok   comments on the oldest (#14)" || { echo "FAIL comments on the oldest"; fail=1; }

reset $'14\n23\n'
bash "$here/ef-issue.sh" close "green" >/dev/null
check "green run: closes every open issue" close 2

reset ""
bash "$here/ef-issue.sh" close "green" >/dev/null
check "green run, nothing open: closes nothing" close 0

exit "$fail"
