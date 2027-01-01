# What this fork changes, and how to maintain it

`main` follows [mpvkit/MPVKit](https://github.com/mpvkit/MPVKit) with as few differences as
possible, all listed here. Everything not listed is upstream's file, as is.

## Our differences from upstream

| Where | What | Why |
| --- | --- | --- |
| `Sources/BuildScripts/XCFrameworkBuild/main.swift` | `BuildCombinedFramework().build()` after mpv, `-Dvo-avfoundation=enabled` for every platform, and sixel, dvdnav and x11 turned off | Keeps the upstream file mergeable: everything else of ours is in `streamyfin.swift`. The three turned off leak in from Homebrew and break the app's link |
| `Sources/BuildScripts/XCFrameworkBuild/streamyfin.swift` | Runs `create-combined-framework.sh`, fails the build when it is missing | The app links one framework, not twenty |
| `Sources/BuildScripts/create-combined-framework.sh` | Fuses the libraries into one `MPVKit.xcframework` for iOS and tvOS, zips it with `LICENSE`, `THIRD_PARTY.md` and `licenses/` | One CocoaPods dependency for the app. Leaves out Samba, OpenSSL and LuaJIT, which an LGPL build does not use |
| `Sources/BuildScripts/patch/libmpv/0100-vo-avfoundation.patch` | The AVFoundation video output (Alex Kim, Fredrik Burmester) | Picture in Picture, VideoToolbox, composited subtitles, HDR and Dolby Vision through `AVSampleBufferDisplayLayer`. Also changes `vo.c`, so that a redraw asked for in pause is not lost |
| `…/0101-ao-audiounit-stereo-fallback.patch` | `ao_audiounit` falls back to stereo when the route refuses its channel layout or reports channels mpv cannot use (Fredrik Burmester) | tvOS HDMI routes with Atmos "Continuous Audio Output" otherwise play silence or no audio at all |
| `…/0102-ao-keep-the-host-audio-session.patch` | `ao_audiounit` and `ao_avfoundation` leave a session the app configured as it is | mpv reset the route sharing policy (long-form audio for AirPlay) and the mode each time audio opened, and deactivated the session on close |
| `…/0103-demux-lavf-reuse-hls-connections.patch` | Without libcurl, FFmpeg opens an http(s) HLS manifest itself again | mpv 0.42 (13a4bfbc1) with FFmpeg 9 (17bc88e67f) opened one connection per segment: 41 for 40 segments instead of 4. Remove it when the build gets libcurl |
| `…/0104-demux-keep-unselected-video.patch` | `--demuxer-keep-unselected-video` (off by default): a deselected video track stays in the demuxer cache | The app turns the video off while nothing can show it. Without this, turning it on again reads everything from the server once more |
| `Sources/BuildScripts/patch/FFmpeg/0100-tls-gnutls-ask-the-system-on-apple.patch` | With `tls-verify` on and no `tls-ca-file`, the system (SecTrust) judges the certificate of every https connection | GnuTLS has no CA on iOS and tvOS. A CA file made for one server refused the ones it redirects to ([streamyfin#3027](https://github.com/streamyfin/streamyfin/issues/3027)) |
| `…/0101-http-keep-custom-headers-with-their-server.patch` | A redirect to another host or port, or from https to http, goes on without `http-header-fields` | They often hold secrets. Same rule as the app ([streamyfin#2987](https://github.com/streamyfin/streamyfin/pull/2987)). Not covered: the HLS reader opens segment addresses itself, with the headers, on another host too, for instance when the playlist was redirected there |
| Upstream's `0004-default-tls-verify-off.patch` | Deleted | mpv checks certificates by default. A playback that fails beats a connection that is not verified |
| `Checks/` | A program run on the iPhone and Apple TV simulators against a built framework: licence, codecs and filters, HLS with a required header and its connection count, a redirect to another port without that header, a local playlist, HTTPS with the authority, without it, and with one the system trusts, the audio session, subtitles composited into the frames | What a build must keep, checked on every run |
| `Checks/third-party.test.sh`, `THIRD_PARTY.md`, `licenses/` | Every linked library with its version, licence and source, and the licence texts | Required by the licences, and by the LGPL for relinking |
| `.github/workflows/mpvkit.yml`, `scripts/should-publish.sh` | Build, check, publish | Publishes only a name that has no release yet, and only the zip that passed the checks |
| `MPVKit.podspec`, `RELEASE_NOTES.md` | What the app downloads, and the notes of the next release | |
| `README.md`, `STREAMYFIN.md` | This fork's documents | |

Upstream's own workflows (`build.yml`, `ci.yml`, `test.yml`, `check_version.yml`) stay in the tree,
so merges stay clean, and are disabled in the repository's Actions settings. `Package.swift`,
`Demo/` and `docs/` are upstream's: they point at upstream's binaries, not at this build.

The framework is built without `enable-gpl` and must stay LGPL: `Checks/run-checks.sh` fails when
`avcodec_license()` says anything other than "LGPL version 3 or later".

## Follow a new upstream version

```bash
git fetch https://github.com/mpvkit/MPVKit.git refs/tags/<tag>:refs/tags/upstream-<tag>
git switch -c build/mpvkit-<tag> origin/main
git merge --no-ff upstream-<tag>
```

1. Conflicts: keep upstream's side everywhere except `README.md` (ours) and our lines in
   `main.swift`. If upstream brings back a patch that turns TLS verification off, delete it again.
2. Check that our patches still apply, on a fresh clone of the mpv and FFmpeg versions `main.swift` now builds:

   ```bash
   git clone --depth 1 --branch <mpv version> https://github.com/mpv-player/mpv.git /tmp/mpv
   for p in $(ls Sources/BuildScripts/patch/libmpv/*.patch | sort); do git -C /tmp/mpv apply "$PWD/$p" || echo "FAILED $p"; done
   git clone --depth 1 --branch <FFmpeg version> https://github.com/FFmpeg/FFmpeg.git /tmp/ffmpeg
   for p in $(ls Sources/BuildScripts/patch/FFmpeg/*.patch | sort); do git -C /tmp/ffmpeg apply "$PWD/$p" || echo "FAILED $p"; done
   ```

   A patch that fails is rebased on the new version and keeps its author.
3. Check that the build scripts compile, without building anything:
   `swift build --build-path /tmp/mpvkit-build --package-path Sources/BuildScripts`. Do not run
   `make build` on a workstation: it installs Homebrew packages by itself. The CI builds.
4. Update `THIRD_PARTY.md` for every library whose version changed, reading its licence at the new
   version. `Checks/third-party.test.sh` fails until each row matches `main.swift`.
5. Open a pull request against `main`. The CI builds, runs the checks on both simulators, and keeps
   the zip of the run for 14 days, so the app can be tried on it before anything is published.
6. Merge with a merge commit, never a squash: upstream's history and every author stay.

## Publish a version

Merging into `main` publishes nothing by itself: a release is published only when `s.version` in
`MPVKit.podspec` names a version that has no release yet.

1. In a pull request, set `s.version` (`<upstream version>-av<N>`, for example `1.1.1-av2`) and
   rewrite `RELEASE_NOTES.md` for it.
2. Once it is merged, the run on `main` builds, checks and publishes the release, with
   `RELEASE_NOTES.md` as its notes. Its log shows the sha256 of the zip.
3. The app moves to it by changing `podspecUrl` in its `app.json` to
   `https://raw.githubusercontent.com/streamyfin/MPVKit/<version>/MPVKit.podspec`, and goes back
   the same way.

A published release is never replaced: the workflow refuses an existing name, and nothing else
uploads. A fix ships as a new version.

## Publish a test build

For a tester, from any branch: Actions, "MPVKit", "Run workflow", with a `test_name` such as
`test1`. The run publishes a prerelease named `<podspec version>-test1`, with its own
`MPVKit.podspec`. The app points `podspecUrl` at
`https://github.com/streamyfin/MPVKit/releases/download/<that name>/MPVKit.podspec`.

## Check a framework by hand

```bash
Checks/run-checks.sh <path to MPVKit.xcframework> ios    # or tvos
```

It prints one `ok` or `FAIL` line per check. Set `UDID` to use a given simulator; otherwise it takes
the first iPhone or Apple TV available, and shuts it down again if it had to boot it.
