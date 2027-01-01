Pod::Spec.new do |s|
  s.name             = 'MPVKit'
  s.version          = '1.1.1-av2'
  s.summary          = 'mpv and FFmpeg for iOS and tvOS, with an AVFoundation video output'
  s.description      = <<-DESC
    mpvkit 1.1.1 (mpv 0.42.0, FFmpeg 9.1) as one static MPVKit.xcframework for
    iOS and tvOS, built without GPL or nonfree parts (LGPL v3 or later).
    Adds the vo_avfoundation video output (Picture in Picture, VideoToolbox,
    composited subtitles, HDR and Dolby Vision), keeps the audio session the
    app configured, falls back to stereo on channel layouts mpv cannot use,
    lets the system judge https certificates when tls-verify is on and no CA
    file is set, and reuses HLS connections. Third-party notices are in
    THIRD_PARTY.md.
  DESC

  s.homepage         = 'https://github.com/streamyfin/MPVKit'
  s.license          = { :type => 'LGPL-3.0-or-later', :file => 'LICENSE' }
  s.author           = { 'streamyfin' => 'https://github.com/streamyfin' }
  # Follows s.version, the version the release workflow publishes.
  s.source           = { :http => "https://github.com/streamyfin/MPVKit/releases/download/#{s.version}/MPVKit.xcframework.zip" }

  s.ios.deployment_target  = '15.0'
  s.tvos.deployment_target = '15.0'

  s.static_framework = true
  s.requires_arc = true

  # The zip holds MPVKit.xcframework, LICENSE, THIRD_PARTY.md and licenses/ at its root.
  s.vendored_frameworks = 'MPVKit.xcframework'

  # System frameworks
  s.frameworks = [
    'AVFoundation',
    'AudioToolbox',
    'CoreAudio',
    'CoreVideo',
    'CoreFoundation',
    'CoreMedia',
    'Metal',
    'QuartzCore',
    'Security',
    'VideoToolbox'
  ]

  # System libraries
  s.libraries = [
    'bz2',
    'iconv',
    'expat',
    'resolv',
    'xml2',
    'z',
    'c++'
  ]

  # Compiler flags - supports arm64 + x86_64 for simulators
  s.pod_target_xcconfig = {
    'VALID_ARCHS' => 'arm64 x86_64',
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386',
    'EXCLUDED_ARCHS[sdk=appletvsimulator*]' => 'i386'
  }

  s.user_target_xcconfig = {
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386',
    'EXCLUDED_ARCHS[sdk=appletvsimulator*]' => 'i386'
  }

  s.xcconfig = {
    'OTHER_LDFLAGS' => '$(inherited) -ObjC'
  }
end
