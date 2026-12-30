#!/bin/bash
# Checks a built MPVKit.xcframework on a simulator, without an app.
#
#   Checks/run-checks.sh <MPVKit.xcframework> <ios|tvos>
#
# Prints one "ok" or "FAIL" line per check and exits 0 only when every line is "ok".
# The simulator is $UDID when set, otherwise the first available iPhone or Apple TV. The script
# shuts down only a simulator it booted itself. mpv's own log for each check goes to $CHECKS_LOG_DIR
# (a temporary folder by default) and is printed when that check fails.
set -euo pipefail

if [ $# -ne 2 ]; then
    echo "usage: $0 <MPVKit.xcframework> <ios|tvos>" >&2
    exit 2
fi
XCFRAMEWORK=$(cd "$1" && pwd)
PLATFORM=$2
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# The app's deployment target: the check must link the way the app does.
MIN_OS=16.4
# Upper bound for HLS connections: mpv 0.41 used 4 for this playlist, one per segment would be 21.
MAX_HLS_CONNECTIONS=6

case "$PLATFORM" in
    ios) SLICE=ios-arm64_x86_64-simulator SDK=iphonesimulator OS=ios DEVICE_KIND=iPhone RUNTIME=iOS ;;
    tvos) SLICE=tvos-arm64_x86_64-simulator SDK=appletvsimulator OS=tvos DEVICE_KIND="Apple TV" RUNTIME=tvOS ;;
    *) echo "platform must be ios or tvos, got $PLATFORM" >&2; exit 2 ;;
esac

WORK=$(mktemp -d)
LOG_DIR=${CHECKS_LOG_DIR:-$WORK/logs}
mkdir -p "$LOG_DIR"
SERVER_PIDS=()
BOOTED_BY_US=""
cleanup() {
    for pid in "${SERVER_PIDS[@]+"${SERVER_PIDS[@]}"}"; do kill "$pid" 2>/dev/null || true; done
    if [ -n "$BOOTED_BY_US" ]; then xcrun simctl shutdown "$BOOTED_BY_US" >/dev/null 2>&1 || true; fi
    rm -rf "$WORK"
}
trap cleanup EXIT

FAILURES=0
report() { # report <ok|FAIL> <line>
    printf '%-4s %s\n' "$1" "$2"
    if [ "$1" != ok ]; then FAILURES=$((FAILURES + 1)); fi
}

# --- Build the check program against the simulator slice ---------------------------------------
ARCH=$(uname -m)
BINARY="$WORK/mpvkit-check"
FRAMEWORKS=(MPVKit Foundation AVFAudio AVFoundation AudioToolbox CoreAudio CoreVideo CoreFoundation CoreMedia
    CoreImage CoreGraphics CoreText Metal QuartzCore VideoToolbox Security UIKit IOSurface OpenGLES IOKit)
LINK=()
for framework in "${FRAMEWORKS[@]}"; do LINK+=(-framework "$framework"); done
xcrun -sdk "$SDK" clang -fobjc-arc -target "$ARCH-apple-$OS$MIN_OS-simulator" \
    -F "$XCFRAMEWORK/$SLICE" "$HERE/mpvkit-check.m" -o "$BINARY" \
    "${LINK[@]}" -lbz2 -lc++ -liconv -lxml2 -lz -lresolv -lexpat >"$LOG_DIR/link.log" 2>&1 ||
    { cat "$LOG_DIR/link.log" >&2; exit 2; }

# --- Pick the simulator ----------------------------------------------------------------------------
if [ -z "${UDID:-}" ]; then
    UDID=$(xcrun simctl list devices available -j | python3 -I -c '
import json, sys
runtime, kind = sys.argv[1], sys.argv[2]
devices = json.load(sys.stdin)["devices"]
for key in sorted(devices, reverse=True):
    if f".SimRuntime.{runtime}-" not in key:
        continue
    for device in devices[key]:
        if device["name"].startswith(kind):
            print(device["udid"])
            sys.exit(0)
sys.exit(1)' "$RUNTIME" "$DEVICE_KIND") || { echo "no available $DEVICE_KIND simulator" >&2; exit 2; }
fi
if ! xcrun simctl list devices | grep -q "$UDID) (Booted)"; then
    xcrun simctl boot "$UDID"
    BOOTED_BY_US=$UDID
fi
xcrun simctl bootstatus "$UDID" >/dev/null

show_log() { tail -n 20 "$LOG_DIR/$1.log" | sed 's/^/    /'; }

# Runs the check program in the simulator: its lines go to $WORK/<name>.out, mpv's log to
# $LOG_DIR/<name>.log, its exit status to CHECK_STATUS.
CHECK_STATUS=0
check() { # check <name> <arguments...>
    local name=$1
    shift
    CHECK_STATUS=0
    xcrun simctl spawn "$UDID" "$BINARY" "$@" >"$WORK/$name.out" 2>"$LOG_DIR/$name.log" || CHECK_STATUS=$?
}

# Forwards the program's lines through report. A program that crashed prints nothing about it, so
# a non-zero exit without a FAIL line, or no result line at all, is a failure of its own.
result() { # result <name> [prefix]
    local name=$1 prefix=${2:-} outcome rest
    while read -r outcome rest; do
        [ -n "$outcome" ] || continue
        case "$rest" in "$prefix"*) report "$outcome" "$rest" ;; *) report "$outcome" "$prefix$rest" ;; esac
    done <"$WORK/$name.out"
    if ! grep -qE '^(ok|FAIL)' "$WORK/$name.out"; then
        report FAIL "$prefix$name printed no result (exit status $CHECK_STATUS)"
    elif [ "$CHECK_STATUS" -ne 0 ] && ! grep -q '^FAIL' "$WORK/$name.out"; then
        report FAIL "${prefix}$name exited with status $CHECK_STATUS"
    fi
    if [ "$CHECK_STATUS" -ne 0 ]; then show_log "$name"; fi
}

free_port() { python3 -I -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])'; }
serve() { # serve <port> [serve.py options...]: starts the counting server and waits until it answers
    local port=$1 scheme=http trust=()
    shift
    case " $* " in *" --tls "*) scheme=https trust=(--cacert "$WORK/cert.pem") ;; esac
    python3 -I "$HERE/serve.py" "$HERE/media/hls" "$port" "$@" >"$LOG_DIR/serve-$port.log" 2>&1 &
    SERVER_PIDS+=($!)
    disown $!
    for _ in $(seq 50); do
        curl -s "${trust[@]+"${trust[@]}"}" "$scheme://127.0.0.1:$port/__stats" >/dev/null 2>&1 && return 0
        sleep 0.1
    done
    echo "server on port $port did not start" >&2
    return 1
}

# 1. Licence: the binary must say LGPL, never GPL or nonfree.
check licence licence
result licence

# 2. The decoders, demuxers and filters the app relies on.
check features features "$HERE/expected-features.txt"
result features

# 3. HLS over HTTP with a required header: every request carries it, and connections are reused.
PORT=$(free_port)
serve "$PORT" --require "X-Test: 1"
check hls play "http://127.0.0.1:$PORT/main.m3u8" "http-header-fields=X-Test: 1"
result hls "hls: "
read -r CONNECTIONS SEGMENTS REFUSED < <(curl -s "http://127.0.0.1:$PORT/__stats" |
    python3 -I -c 'import json, sys; s = json.load(sys.stdin); print(s["connections"], s["segments"], s["refused"])')
if [ "$REFUSED" -eq 0 ] && [ "$CONNECTIONS" -le "$MAX_HLS_CONNECTIONS" ] && [ "$SEGMENTS" -gt 0 ]; then
    report ok "hls: $SEGMENTS segments over $CONNECTIONS connections, $REFUSED refused"
else
    report FAIL "hls: $SEGMENTS segments over $CONNECTIONS connections (at most $MAX_HLS_CONNECTIONS), $REFUSED refused"
fi

# A redirect to another port is followed without that header: the server there refuses it for that reason.
OTHER_PORT=$(free_port)
serve "$OTHER_PORT" --require "X-Test: 1"
FIRST_PORT=$(free_port)
serve "$FIRST_PORT" --require "X-Test: 1" --redirect "http://127.0.0.1:$OTHER_PORT"
check redirect play "http://127.0.0.1:$FIRST_PORT/main0.ts" "http-header-fields=X-Test: 1"
read -r ASKED REFUSED FIRST_REFUSED < <(curl -s "http://127.0.0.1:$OTHER_PORT/__stats" "http://127.0.0.1:$FIRST_PORT/__stats" |
    python3 -I -c 'import json, sys; o, f = map(json.loads, sys.stdin.read().replace("}{", "}\n{").splitlines()); print(o["requests"], o["refused"], f["refused"])')
if [ "$ASKED" -gt 0 ] && [ "$REFUSED" -eq "$ASKED" ] && [ "$FIRST_REFUSED" -eq 0 ]; then
    report ok "redirect: the header stays with its server ($ASKED requests without it on the other port)"
else
    report FAIL "redirect: $ASKED requests on the other port, $REFUSED without the header, $FIRST_REFUSED refused by the first server"
    show_log redirect
fi

# 4. The same playlist from a local path.
check local play "$HERE/media/hls/main.m3u8"
result local "local: "

# 5. HTTPS with certificate verification on: played with the authority, refused without it, and played
#    again without a CA file once the simulator trusts the authority (it is only valid for a day).
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj "/CN=mpvkit-check" \
    -addext "subjectAltName=IP:127.0.0.1" -addext "extendedKeyUsage=serverAuth" -keyout "$WORK/key.pem" -out "$WORK/cert.pem" 2>/dev/null
cat "$WORK/cert.pem" "$WORK/key.pem" >"$WORK/server.pem"
TLS_PORT=$(free_port)
serve "$TLS_PORT" --tls "$WORK/server.pem"
check https-trusted play "https://127.0.0.1:$TLS_PORT/main.m3u8" tls-verify=yes "tls-ca-file=$WORK/cert.pem"
result https-trusted "https with the authority: "
# Here the program must end normally with playback refused: a crash proves nothing.
check https-untrusted play "https://127.0.0.1:$TLS_PORT/main.m3u8" tls-verify=yes
if grep -q '^ok *play: eof' "$WORK/https-untrusted.out"; then
    report FAIL "https without the authority: played, the certificate was not verified"
elif grep -q '^FAIL play:' "$WORK/https-untrusted.out"; then
    report ok "https without the authority: refused ($(grep -m1 -io 'certificate[^.]*' "$LOG_DIR/https-untrusted.log" || echo 'no reason logged'))"
else
    report FAIL "https without the authority: no result (exit status $CHECK_STATUS)"
    show_log https-untrusted
fi
xcrun simctl keychain "$UDID" add-root-cert "$WORK/cert.pem"
check https-system play "https://127.0.0.1:$TLS_PORT/main.m3u8" tls-verify=yes
result https-system "https with an authority the system trusts: "

# 6. Audio session: mpv's audiounit output keeps the category, policy and mode the host set.
check session session "$HERE/media/tone.flac"
result session "session: "

# 7. Subtitles composited into the frames, on the path iPhones use. The clip decodes to yuv420p, which
# Core Image cannot read; nv12 is the format it can, so that one shows the redraw alone.
check overlay overlay "$HERE/media/hls/main.m3u8" "$HERE/media/overlay.srt"
result overlay "overlay: "
check overlay-nv12 overlay "$HERE/media/hls/main.m3u8" "$HERE/media/overlay.srt" vf=format=nv12
result overlay-nv12 "overlay from nv12: "

[ "$FAILURES" -eq 0 ]
