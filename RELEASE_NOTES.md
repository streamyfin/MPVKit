# MPVKit 1.1.1-av2

mpvkit 1.1.1 (mpv 0.42.0, FFmpeg 9.1) for iOS and tvOS, as one static `MPVKit.xcframework`. Same mpv
and FFmpeg as 1.1.1-av1, with fixes for https servers, anamorphic video and subtitles.

## Changes for apps

- **https certificates:** with `tls-verify` on, mpv's default, and no `tls-ca-file`, iOS and tvOS now
  judge the certificate of every https connection, redirects included. A film redirected to a server
  with another certificate authority plays. Any authority the device trusts is then accepted. Keep
  `tls-ca-file` if your server uses a private authority the device does not trust, or to accept only
  the authorities you choose, public or private: with a CA file, nothing changes. Otherwise, stop
  setting it. A connection the system has not judged after 15 seconds is refused.
- **Custom headers:** `http-header-fields` stay with the host and port of the address you open. Each
  redirect is compared with that first address, not with the one before it. The same host moving from
  http to https on the default ports keeps them, and still has them if it then goes back to http. A
  redirect to another server, or to http when the address you open is https, goes on without them,
  except `Accept`, `Accept-Encoding`, `Content-Length`, `Content-Type` and `Range`, which the request
  depends on: put no secret in those. If a server redirects to another name and needs its headers
  there, use its final address. HLS segments on another host still get them.
- **Anamorphic video:** the picture has its real shape. A 720x480 DVD rip flagged 16:9 was drawn
  squashed.
- **Two subtitle tracks:** `sid` and `secondary-sid` both show. Only one of the two did before.
- **Subtitles in pause:** a track turned off in pause leaves the picture at once, and a change asked
  for while the picture is being drawn is no longer lost. Another track inside the file, picked in
  pause, still shows only once playback resumes.
- **Software decoded video:** on iPhone and iPad, subtitles also show on yuv420p frames.
- **Linking:** the framework now needs `Security`. The podspec and the module map name it.

The framework is built with Xcode 27.

## Our patches

On mpv:

- `0100-vo-avfoundation`: the AVFoundation video output (Picture in Picture, VideoToolbox,
  composited subtitles, HDR and Dolby Vision). Alex Kim, Fredrik Burmester. Pixel shape by Morgan
  Prior, two subtitle tracks by demrom.
- `0101-ao-audiounit-stereo-fallback`: stereo when a route refuses or garbles its channel layout.
  Fredrik Burmester.
- `0102-ao-keep-the-host-audio-session`: an audio session the app configured stays as it is.
- `0103-demux-lavf-reuse-hls-connections`: HLS reuses its connections without libcurl.

On FFmpeg, both new:

- `0100-tls-gnutls-ask-the-system-on-apple`: the certificates above.
- `0101-http-keep-custom-headers-with-their-server`: the headers above.

## Licence

LGPL version 3 or later, with no GPL or nonfree part. `LICENSE`, `THIRD_PARTY.md` and `licenses/`
sit next to the framework in the zip and list every library inside, with its version, licence and
source.

## Thanks

To Morgan Prior and demrom for their fixes, to mpvkit and its maintainers for the build this release
follows, and to everyone who sent a report.
