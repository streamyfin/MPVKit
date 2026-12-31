# MPVKit for Streamyfin

[![mpv](https://img.shields.io/badge/mpv-v0.42.0-blue.svg)](https://github.com/mpv-player/mpv)
[![ffmpeg](https://img.shields.io/badge/ffmpeg-n9.1-blue.svg)](https://github.com/FFmpeg/FFmpeg)
[![license](https://img.shields.io/badge/license-LGPL--3.0--or--later-blue.svg)](LICENSE)

[mpv](https://mpv.io) and FFmpeg for iOS and tvOS, as one static `MPVKit.xcframework`. It is the
player inside [Streamyfin](https://github.com/streamyfin/streamyfin) on iPhone, iPad and Apple TV.

This is a fork of [mpvkit/MPVKit](https://github.com/mpvkit/MPVKit) that follows its releases and
adds:

- an AVFoundation video output (`vo=avfoundation`), drawing into an `AVSampleBufferDisplayLayer`:
  Picture in Picture, VideoToolbox decoding, subtitles composited into the picture, HDR and Dolby
  Vision;
- audio outputs that leave an audio session the app configured as it is, and fall back to stereo
  on routes whose channel layout mpv cannot use;
- https certificates judged by iOS and tvOS when `tls-verify` is on, mpv's default, and no CA file
  is set, and custom headers that stay with their server after a redirect, except on HLS segments,
  which still get them on another host;
- HLS that reuses its connections without libcurl;
- one combined framework, built without GPL or nonfree parts, checked on the iPhone and Apple TV
  simulators before every release.

Every difference from upstream, and how to follow upstream and publish, is in
[STREAMYFIN.md](STREAMYFIN.md).

## Installation

With CocoaPods, from the podspec of a release:

```ruby
pod 'MPVKit', :podspec => 'https://raw.githubusercontent.com/streamyfin/MPVKit/1.1.1-av2/MPVKit.podspec'
```

iOS and tvOS 15.0 or later, devices and simulators. Then:

```swift
import MPVKit
```

`Package.swift` is upstream's and serves upstream's binaries, not this build.

## Licence

The framework is distributed under the GNU Lesser General Public License version 3 or later, in
[LICENSE](LICENSE). Each library inside keeps its own licence: [THIRD_PARTY.md](THIRD_PARTY.md)
lists them with their versions and sources, and their texts are in [licenses/](licenses). Both ship
next to the framework in every release zip.

## Thanks

- [mpvkit](https://github.com/mpvkit/MPVKit) and its maintainers, whose build this fork follows,
  and [kingslay/FFmpegKit](https://github.com/kingslay/FFmpegKit), where it started.
- [Alex Kim](https://github.com/Alexk2309), who wrote the AVFoundation video output and started
  this fork.
- Everyone who sent a fix or a report, upstream and here.
