#!/bin/bash
# Tests scripts/should-publish.sh with a fake gh on the PATH.
#
#   scripts/should-publish.test.sh
set -uo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# The fake gh answers like `gh api` does: the release JSON, or an HTTP error on stderr and code 1.
# FAKE_GH is "exists", "404" or "500"; every call is appended to $WORK/calls.
mkdir "$WORK/bin"
cat >"$WORK/bin/gh" <<'FAKE'
#!/bin/bash
echo "$*" >>"$FAKE_GH_CALLS"
case "$FAKE_GH" in
    exists) echo '{"tag_name": "x"}' ;;
    404) echo "gh: Not Found (HTTP 404)" >&2; exit 1 ;;
    *) echo "gh: Server Error (HTTP 500)" >&2; exit 1 ;;
esac
FAKE
chmod +x "$WORK/bin/gh"

FAILURES=0
# expect <name> <gh answer> <expected code> <expected output> -- <arguments...>
expect() {
    local name=$1 answer=$2 code=$3 output=$4
    shift 5
    : >"$WORK/calls"
    local got status
    got=$(PATH="$WORK/bin:$PATH" FAKE_GH="$answer" FAKE_GH_CALLS="$WORK/calls" GITHUB_REPOSITORY=owner/repo \
        "$HERE/should-publish.sh" "$@" 2>/dev/null)
    status=$?
    if [ "$status" = "$code" ] && [ "$got" = "$output" ]; then
        echo "ok   $name"
    else
        echo "FAIL $name: code $status, output '$got' (expected $code, '$output')"
        FAILURES=$((FAILURES + 1))
    fi
}

expect "pull request: build only" 404 0 "build-only" -- pull_request refs/pull/9/merge 1.1.1-av1
if [ -s "$WORK/calls" ]; then
    echo "FAIL pull request: gh was called: $(cat "$WORK/calls")"
    FAILURES=$((FAILURES + 1))
else
    echo "ok   pull request: gh never called"
fi
expect "push to main, version published: build only" exists 0 "build-only" -- push refs/heads/main 1.1.1-av1
expect "push to main, version not published: publish" 404 0 "publish 1.1.1-av1" -- push refs/heads/main 1.1.1-av1
if grep -q "repos/owner/repo/releases/tags/1.1.1-av1" "$WORK/calls"; then
    echo "ok   push to main: looks up the release of that version"
else
    echo "FAIL push to main: looked up '$(cat "$WORK/calls")'"
    FAILURES=$((FAILURES + 1))
fi
expect "push to main, lookup error: cannot tell" 500 1 "" -- push refs/heads/main 1.1.1-av1
expect "empty version: cannot tell" 404 1 "" -- push refs/heads/main ""
expect "push to another branch: build only" 404 0 "build-only" -- push refs/heads/other 1.1.1-av1
expect "dispatch on another branch, no test name: build only" 404 0 "build-only" -- workflow_dispatch refs/heads/other 1.1.1-av1
expect "dispatch on another branch, empty test name: build only" 404 0 "build-only" -- workflow_dispatch refs/heads/other 1.1.1-av1 ""
expect "dispatch with a test name: publish the test" 404 0 "publish 1.1.1-av1-test1" -- workflow_dispatch refs/heads/other 1.1.1-av1 test1
expect "dispatch with a test name already published: build only" exists 0 "build-only" -- workflow_dispatch refs/heads/other 1.1.1-av1 test1
expect "dispatch on main, no test name: like a push" 404 0 "publish 1.1.1-av1" -- workflow_dispatch refs/heads/main 1.1.1-av1
expect "test name with a space: refused" 404 1 "" -- workflow_dispatch refs/heads/other 1.1.1-av1 "test 1"
expect "test name with a slash: refused" 404 1 "" -- workflow_dispatch refs/heads/other 1.1.1-av1 "../x"
# The name ends up in s.version, and CocoaPods refuses "1.1.1-av1-test_1" or "1.1.1-av1-test1.".
expect "test name with an underscore: refused" 404 1 "" -- workflow_dispatch refs/heads/other 1.1.1-av1 test_1
expect "test name ending with a dot: refused" 404 1 "" -- workflow_dispatch refs/heads/other 1.1.1-av1 test1.
expect "test name with dotted parts: publish the test" 404 0 "publish 1.1.1-av1-rc.1" -- workflow_dispatch refs/heads/other 1.1.1-av1 rc.1
expect "unknown event: cannot tell" 404 1 "" -- schedule refs/heads/main 1.1.1-av1

[ "$FAILURES" -eq 0 ]
