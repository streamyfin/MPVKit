#!/bin/bash
# Decides whether a workflow run publishes a release, and under which name.
#
#   scripts/should-publish.sh <event> <ref> <version> [<test_name>]
#
# Prints "publish <name>" or "build-only". Exits 1 when it cannot tell, so the run stops rather
# than risk replacing a release apps already download.
#
# - pull_request: build only, GitHub is not even asked.
# - push to main, or workflow_dispatch on main without a test name: publish <version> if no release
#   has that name yet.
# - workflow_dispatch with a test name, on any branch: publish <version>-<test name>, a prerelease
#   for testers, if no release has that name yet.
# - anything else: build only.
set -euo pipefail

if [ $# -lt 3 ]; then
    echo "usage: $0 <event> <ref> <version> [<test_name>]" >&2
    exit 1
fi
EVENT=$1 REF=$2 VERSION=$3 TEST_NAME=${4:-}

if [ -z "$VERSION" ]; then
    echo "no version: s.version not found in MPVKit.podspec" >&2
    exit 1
fi
# The name becomes a tag, a download address and part of s.version, where CocoaPods only reads
# parts of letters, digits and dashes joined by single dots.
if [ -n "$TEST_NAME" ] && [[ ! "$TEST_NAME" =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*$ ]]; then
    echo "test name '$TEST_NAME' must be letters, digits and dashes, in parts joined by single dots" >&2
    exit 1
fi

case "$EVENT" in
    pull_request)
        echo "build-only"
        exit 0
        ;;
    push)
        NAME=$([ "$REF" = refs/heads/main ] && echo "$VERSION" || true)
        ;;
    workflow_dispatch)
        if [ -n "$TEST_NAME" ]; then
            NAME="$VERSION-$TEST_NAME"
        else
            NAME=$([ "$REF" = refs/heads/main ] && echo "$VERSION" || true)
        fi
        ;;
    *)
        echo "unexpected event $EVENT" >&2
        exit 1
        ;;
esac

if [ -z "$NAME" ]; then
    echo "build-only"
    exit 0
fi

ERRORS=$(mktemp)
trap 'rm -f "$ERRORS"' EXIT
if gh api "repos/$GITHUB_REPOSITORY/releases/tags/$NAME" --silent >/dev/null 2>"$ERRORS"; then
    echo "release $NAME already exists, building without publishing" >&2
    echo "build-only"
elif grep -q "HTTP 404" "$ERRORS"; then
    echo "publish $NAME"
else
    cat "$ERRORS" >&2
    echo "could not check whether release $NAME exists" >&2
    exit 1
fi
