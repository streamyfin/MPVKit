# MPVKit 1.1.1-av1

mpvkit 1.1.1 (mpv 0.42.0, FFmpeg 9.1) for iOS and tvOS, as one static `MPVKit.xcframework`.

## Licence

The framework is now LGPL version 3 or later. It has no GPL or nonfree part: Samba (`smb://`),
OpenSSL and LuaJIT are no longer in it. `LICENSE`, `THIRD_PARTY.md` and `licenses/` sit next to
the framework in the zip and list every library inside, with its version, licence and source.

## Changes for apps

- iOS and tvOS 15.0 at least.
- TLS certificates are verified the way mpv does it by default. Upstream's patch that turns
  `tls-verify` off is not applied here. GnuTLS has no access to the system trust store, so set
  `tls-verify` and `tls-ca-file` yourself.
- An audio session the app configured is no longer changed by mpv: its category, route sharing
  policy (long-form audio for AirPlay) and mode stay, and mpv no longer deactivates it on close.
- HLS reuses its connections again. mpv 0.42 without libcurl opened one connection per segment.
- FFmpeg's `avfoundation` input device (camera and microphone capture) is no longer built.

## From mpv 0.42 and FFmpeg 9.1

See the [mpv 0.42.0](https://github.com/mpv-player/mpv/releases/tag/v0.42.0) and
[FFmpeg](https://ffmpeg.org/download.html#releases) release notes, and mpvkit's
[1.1.1](https://github.com/mpvkit/MPVKit/releases/tag/1.1.1).

## Our patches on mpv

- `0100-vo-avfoundation`: the AVFoundation video output (Picture in Picture, VideoToolbox,
  composited subtitles, HDR and Dolby Vision). Alex Kim, Fredrik Burmester.
- `0101-ao-audiounit-stereo-fallback`: stereo when a route refuses or garbles its channel layout.
  Fredrik Burmester.
- `0102-ao-keep-the-host-audio-session`: the audio session above.
- `0103-demux-lavf-reuse-hls-connections`: the HLS connections above.
- `0104-ao-audiounit-declare-the-layout`: 5.1 and 7.1 stay surround on routes that name no channel
  layout but have the channels (Apple TV over Dolby MAT). Other routes keep the stereo of 0101.
- `0105-ao-avfoundation-compressed-passthrough`: E-AC-3 passthrough through `ao=avfoundation`, for
  apps that set `audio-spdif=eac3`. Ported from edde746/mpv-build.

## Thanks

To mpvkit and its maintainers for the build this release follows, to Alex Kim for the
AVFoundation video output, and to everyone who sent a fix or a report.
