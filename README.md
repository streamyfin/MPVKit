# MPVKit (AVFoundation Fork)

[![mpv](https://img.shields.io/badge/mpv-v0.41.0-blue.svg)](https://github.com/mpv-player/mpv)
[![ffmpeg](https://img.shields.io/badge/ffmpeg-n8.1-blue.svg)](https://github.com/FFmpeg/FFmpeg)
[![license](https://img.shields.io/badge/license-GPL--3.0-red.svg)](LICENSE)

This is a fork of [MPVKit](https://github.com/mpvkit/MPVKit) with **AVFoundation video output (`vo_avfoundation`)** support for iOS.

## Acknowledgments

Special thanks to the [MPVKit](https://github.com/mpvkit/MPVKit) team for creating and maintaining the original project that makes it possible to use `libmpv` on Apple platforms. This fork builds upon their excellent work.

Original project forked from [kingslay/FFmpegKit](https://github.com/kingslay/FFmpegKit).

## What's Different in This Fork?

This fork includes the **`vo_avfoundation`** video output driver, which:

- Renders video directly to `AVSampleBufferDisplayLayer`
- Enables **Picture-in-Picture (PiP)** support on iOS
- Uses hardware-accelerated VideoToolbox decoding
- Supports composite OSD for subtitle rendering in PiP

## ⭐ Support This Project

I'm doing this out of the goodness of my heart! If you find this project useful, please consider:

- ⭐ **Starring** this repository
- 👤 **Following** me on GitHub ([@Alexk2309](https://github.com/Alexk2309))

Your support helps me continue maintaining and improving this project. Thank you! 🙏

## License

**This fork is licensed under GPL v3.0.**

This build uses the GPL-licensed components including samba protocol support and other GPL libraries. By using this fork, you agree to the terms of the GPL v3.0 license.

See [LICENSE](LICENSE) for full details.

---

## Installation

### Swift Package Manager

Add to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/Alexk2309/MPVKit-ios.git", from: "0.41.0-av")
],
targets: [
    .target(
        name: "YourApp",
        dependencies: [
            .product(name: "MPVKit-GPL", package: "MPVKit-ios"),
        ]
    ),
]
```

Or use Xcode: File → Add Package Dependencies → Enter `https://github.com/Alexk2309/MPVKit-ios.git` → Select version `0.41.0-av` or later.

Supported platforms: **iOS 14+**, **tvOS 14+** (device + simulator).

### Usage

```swift
import MPVKit
```

## How to Build

All builds use the GPL configuration (this fork ships GPL-licensed components like libsmbclient).

```bash
# Default: build all supported platforms (ios, isimulator, tvos, tvsimulator)
make gpl platform=ios,tvos,tvsimulator,isimulator

# Or restrict to a subset
make gpl platform=ios,isimulator

# Clean all build artifacts and caches
make clean

# See full help
make help
```

The build produces a single combined framework at `dist/MPVKit-combined/MPVKit.xcframework.zip` (used by SPM consumers).

For a faster iteration loop on libmpv source changes only (skips rebuilding FFmpeg/openssl/etc.), use [scripts/rebuild-libmpv.sh](scripts/rebuild-libmpv.sh).

## Releasing a New Version

Releases are built on GitHub Actions by [release-combined.yml](.github/workflows/release-combined.yml). Apps take them through [MPVKit.podspec](MPVKit.podspec), read at the release tag, which downloads the release's `MPVKit.xcframework.zip`.

1. Set the new version in `s.version` in `MPVKit.podspec` (for example `0.41.0-av6`), and update the release notes in the workflow if needed.
2. Merge into `avfoundation-ao-tvos`. The push builds the combined xcframework (about 25 minutes) and, since that version has no release yet, creates the tag and a pre-release with `MPVKit.xcframework.zip`.
3. Point the app at `https://raw.githubusercontent.com/streamyfin/MPVKit/<version>/MPVKit.podspec`.

A push whose version already has a release only builds: a published binary is never replaced. Pull requests build without publishing. Running the workflow by hand from the Actions tab follows the same rule, with an optional version.

## Use the Local Build in the Demo Apps

After `make gpl`, the combined `MPVKit.xcframework` is available at `dist/MPVKit-combined/xcframework/MPVKit.xcframework`. To make the demo apps (or your own project) consume the local build instead of downloading the released zip, swap the remote `binaryTarget` in [Package.swift](Package.swift) for a local path:

```swift
.binaryTarget(
    name: "MPVKit",
    path: "dist/MPVKit-combined/xcframework/MPVKit.xcframework"
),
```

Then reset Swift Package caches in Xcode (File → Packages → Reset Package Caches) so it picks up the local artifact.

## Related Projects

* [moltenvk-build](https://github.com/mpvkit/moltenvk-build)
* [libplacebo-build](https://github.com/mpvkit/libplacebo-build)
* [libdovi-build](https://github.com/mpvkit/libdovi-build)
* [libshaderc-build](https://github.com/mpvkit/libshaderc-build)
* [libluajit-build](https://github.com/mpvkit/libluajit-build)
* [libass-build](https://github.com/mpvkit/libass-build)
* [libbluray-build](https://github.com/mpvkit/libbluray-build)
* [libsmbclient-build](https://github.com/mpvkit/libsmbclient-build)
* [gnutls-build](https://github.com/mpvkit/gnutls-build)
* [openssl-build](https://github.com/mpvkit/openssl-build)
