# Third-party software in MPVKit.xcframework

`MPVKit.xcframework` fuses the libraries below into one static framework for iOS and tvOS. They are
built without any GPL or nonfree part: FFmpeg without `--enable-gpl` and with `--enable-version3`,
mpv with `-Dgpl=false`. GMP and Nettle are used under the LGPL version 3 or later, so the framework
as a whole is distributed under the **GNU Lesser General Public License version 3 or later**, in
[`LICENSE`](LICENSE). `avcodec_license()` in the published binary returns
"LGPL version 3 or later", and `Checks/run-checks.sh` refuses any other answer.

Each project keeps its own licence. The licence texts ship next to the framework, in
[`licenses/`](licenses), as read in each project's repository at the version used. The source of
each project is at the address below, at that version. The scripts and patches that build this
framework from those sources are in this repository, so the LGPL libraries can be rebuilt and
replaced: see `STREAMYFIN.md`.

The "mpvkit build" column is the release of `mpvkit/*-build` that `main.swift` downloads, which is
also the name `Library.version` gives it. The "Version" column is the project's own version inside
that release.

| Library | mpvkit build | Project | Version | Licence | Source |
| --- | --- | --- | --- | --- | --- |
| FFmpeg | n9.1 | FFmpeg | n9.1 | LGPL-3.0-or-later (LGPL-2.1-or-later, upgraded by `--enable-version3`) | https://github.com/FFmpeg/FFmpeg |
| libmpv | v0.42.0 | mpv | v0.42.0 | LGPL-2.1-or-later (built with `-Dgpl=false`) | https://github.com/mpv-player/mpv |
| gnutls | 3.8.11 | GnuTLS | 3.8.11 | LGPL-2.1-or-later | https://github.com/gnutls/gnutls |
| gmp | 3.8.11 | GMP | 6.2.1 | LGPL-3.0-or-later OR GPL-2.0-or-later, used under LGPL-3.0-or-later | https://github.com/alisw/GMP |
| nettle | 3.8.11 | Nettle | 3.10 | LGPL-3.0-or-later OR GPL-2.0-or-later, used under LGPL-3.0-or-later | https://git.lysator.liu.se/nettle/nettle |
| libass | 0.17.5 | libass | 0.17.5 | ISC | https://github.com/libass/libass |
| libfreetype | 0.17.5 | FreeType | 2.14.3 | FTL OR GPL-2.0-only, used under FTL | https://github.com/freetype/freetype |
| libfribidi | 0.17.5 | GNU FriBidi | 1.0.16 | LGPL-2.1-or-later | https://github.com/fribidi/fribidi |
| libharfbuzz | 0.17.5 | HarfBuzz | 14.2.0 | MIT ("Old MIT") | https://github.com/harfbuzz/harfbuzz |
| libunibreak | 0.17.5 | libunibreak | 6.1 | Zlib | https://github.com/adah1972/libunibreak |
| vulkan | 1.4.2 | MoltenVK | 1.4.2 | Apache-2.0; includes SPIRV-Cross (Apache-2.0) and cereal (BSD-3-Clause) | https://github.com/KhronosGroup/MoltenVK |
| libshaderc | 2025.5.0 | shaderc | v2025.5 | Apache-2.0; includes glslang (BSD-3-Clause and others, see its licence) and SPIRV-Tools (Apache-2.0) | https://github.com/google/shaderc |
| lcms2 | 2.17.0 | Little CMS | 2.17 | MIT | https://github.com/mm2/Little-CMS |
| libplacebo | 7.387.0 | libplacebo | v7.387.0 | LGPL-2.1-or-later | https://github.com/haasn/libplacebo |
| libdav1d | 1.5.3 | dav1d | 1.5.3 | BSD-2-Clause | https://github.com/videolan/dav1d |
| libdovi | 3.3.2 | libdovi (dovi_tool) | 3.3.2 | MIT | https://github.com/quietvoid/dovi_tool |
| libuavs3d | 1.2.1-fix | uavs3d | 1.0 | Open-Intelligence Open Source License 1.1 | https://github.com/uavs3/uavs3d |
| libuchardet | 0.0.8 | uchardet | v0.0.8 | MPL-1.1 OR GPL-2.0-or-later OR LGPL-2.1-or-later, used under MPL-1.1 | https://gitlab.freedesktop.org/uchardet/uchardet |
| libbluray | 1.4.0 | libbluray | 1.4.0 | LGPL-2.1-or-later | https://code.videolan.org/videolan/libbluray |

Sub-component versions: SPIRV-Cross and cereal at the revisions in MoltenVK's
`ExternalRevisions` for v1.4.2; glslang `7a47e2531cb334982b2a2dd8513dca0a3de4373d` and SPIRV-Tools
`262bdab48146c937467f826699a40da0fdfc0f1a`, from shaderc's `DEPS` for v2025.5.

## Licence texts

| File | Covers |
| --- | --- |
| [`LICENSE`](LICENSE) | LGPL-3.0: the framework as a whole, FFmpeg as built, GMP, Nettle |
| [`licenses/GPL-3.0.txt`](licenses/GPL-3.0.txt) | GPL-3.0, which the LGPL-3.0 adds its permissions to |
| [`licenses/LGPL-2.1.txt`](licenses/LGPL-2.1.txt) | mpv, GnuTLS, GNU FriBidi, libplacebo, libbluray |
| [`licenses/Apache-2.0.txt`](licenses/Apache-2.0.txt) | MoltenVK, SPIRV-Cross, shaderc, SPIRV-Tools |
| [`licenses/FFmpeg-LICENSE.md`](licenses/FFmpeg-LICENSE.md) | FFmpeg's own licensing notes |
| [`licenses/mpv-Copyright.txt`](licenses/mpv-Copyright.txt) | mpv's licensing notes |
| [`licenses/FreeType-FTL.txt`](licenses/FreeType-FTL.txt) | FreeType |
| [`licenses/libass-COPYING.txt`](licenses/libass-COPYING.txt) | libass |
| [`licenses/HarfBuzz-COPYING.txt`](licenses/HarfBuzz-COPYING.txt) | HarfBuzz |
| [`licenses/libunibreak-LICENCE.txt`](licenses/libunibreak-LICENCE.txt) | libunibreak |
| [`licenses/LittleCMS-LICENSE.txt`](licenses/LittleCMS-LICENSE.txt) | Little CMS |
| [`licenses/dav1d-COPYING.txt`](licenses/dav1d-COPYING.txt) | dav1d |
| [`licenses/libdovi-LICENSE.txt`](licenses/libdovi-LICENSE.txt) | libdovi |
| [`licenses/cereal-LICENSE.txt`](licenses/cereal-LICENSE.txt) | cereal |
| [`licenses/glslang-LICENSE.txt`](licenses/glslang-LICENSE.txt) | glslang |
| [`licenses/uavs3d-COPYING.txt`](licenses/uavs3d-COPYING.txt) | uavs3d: licence conditions, licence notice and disclaimer |
| [`licenses/uchardet-COPYING.txt`](licenses/uchardet-COPYING.txt) | uchardet |

## Notices

- Portions of this software are copyright © 2006-2026 The FreeType Project (https://freetype.org).
  All rights reserved.
- This software is based in part on the work of the Independent JPEG Group (FFmpeg's
  `libavcodec/jfdctfst.c`, `jfdctint_template.c` and `jrevdct.c`, unchanged here).
- uavs3d: copyright (c) Peking University Shenzhen Graduate School, Peng Cheng Laboratory and
  Guangdong Bohua UHD Innovation Corporation, released under the Open-Intelligence Open Source
  License. Its conditions ask a commercial user or distributor to register at
  www.aitisa.org.cn/OpenI_Statement/. See `licenses/uavs3d-COPYING.txt`.

## Not in the framework

`main.swift` still downloads OpenSSL, Samba (libsmbclient) and LuaJIT, as upstream does, but
`create-combined-framework.sh` leaves them out: Samba is only linked into a GPL build, FFmpeg uses
GnuTLS for TLS, and mpv is built without Lua on iOS and tvOS.
