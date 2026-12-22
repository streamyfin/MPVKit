#!/bin/bash
# Every library the combined framework links must have a row in THIRD_PARTY.md, with the version
# main.swift builds, a licence and a source address.
#
#   Checks/third-party.test.sh
#
# A row reads: | <directory in LIB_DIRS> | <Library.version in main.swift> | <project> | <project version> | <licence> | <https address> |
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SCRIPT="$ROOT/Sources/BuildScripts/create-combined-framework.sh"
MAIN="$ROOT/Sources/BuildScripts/XCFrameworkBuild/main.swift"
NOTICES="$ROOT/THIRD_PARTY.md"

# The directories create-combined-framework.sh fuses, one per line.
lib_dirs() {
    awk '/^ *LIB_DIRS=\(/ { inside = 1; next } inside && /^ *\)/ { exit } inside { gsub(/[" ]/, ""); if ($0 != "") print }' "$SCRIPT"
}

# Library.version in main.swift, "<case> <version>" per line.
library_versions() {
    awk '
        /var version: String/ { inside = 1; next }
        inside && /^    }$/ { exit }
        inside && match($0, /case \.[A-Za-z0-9_]+/) { name = substr($0, RSTART + 6, RLENGTH - 6) }
        inside && match($0, /return "[^"]*"/) { print name, substr($0, RSTART + 8, RLENGTH - 9) }
    ' "$MAIN"
}

trim() { sed -e 's/^ *//' -e 's/ *$//' <<<"$1"; }

FAILURES=0
fail() { echo "FAIL $1"; FAILURES=$((FAILURES + 1)); }

DIRS=$(lib_dirs)
[ -n "$DIRS" ] || fail "no LIB_DIRS found in $SCRIPT"
VERSIONS=$(library_versions)
[ -n "$VERSIONS" ] || fail "no Library.version found in $MAIN"
[ -f "$NOTICES" ] || { fail "THIRD_PARTY.md is missing"; exit 1; }

for dir in $DIRS; do
    expected=$(awk -v name="$dir" '$1 == name { print $2 }' <<<"$VERSIONS")
    if [ -z "$expected" ]; then
        fail "$dir: no Library.version in main.swift"
        continue
    fi
    row=$(grep -E "^\| *$dir *\|" "$NOTICES" || true)
    if [ -z "$row" ]; then
        fail "$dir: no row in THIRD_PARTY.md"
        continue
    fi
    IFS='|' read -r _ _ version _ _ licence source _ <<<"$row"
    version=$(trim "$version")
    licence=$(trim "$licence")
    source=$(trim "$source")
    [ "$version" = "$expected" ] || fail "$dir: THIRD_PARTY.md says $version, main.swift builds $expected"
    [ -n "$licence" ] || fail "$dir: no licence"
    [[ "$source" == https://* ]] || fail "$dir: source is not an https address: $source"
done

# Every licence file THIRD_PARTY.md points to ships with it.
for file in $(grep -oE '\(licenses/[^)]+\)' "$NOTICES" | tr -d '()' | sort -u); do
    [ -f "$ROOT/$file" ] || fail "THIRD_PARTY.md points to $file, which does not exist"
done

if [ "$FAILURES" -eq 0 ]; then
    echo "ok   $(wc -w <<<"$DIRS" | tr -d ' ') libraries listed in THIRD_PARTY.md"
fi
[ "$FAILURES" -eq 0 ]
