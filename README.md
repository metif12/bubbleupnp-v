# BubbleUPnP V

[![build-release](https://github.com/metif12/bubbleupnp-v/actions/workflows/build-release.yml/badge.svg)](https://github.com/metif12/bubbleupnp-v/actions/workflows/build-release.yml)
[![releases](https://img.shields.io/github/v/release/metif12/bubbleupnp-v)](https://github.com/metif12/bubbleupnp-v/releases)
[![license](https://img.shields.io/github/license/metif12/bubbleupnp-v)](LICENSE)

A cross-platform UPnP/DLNA media controller written in [V](https://vlang.io) with
[ui2](https://github.com/vlang/ui), modelled on the feature set of
[BubbleUPnP for DLNA/Chromecast](https://play.google.com/store/apps/details?id=com.bubblesoft.android.bubbleupnp).

One declarative VML document (`app.vml`) drives the same UI on every ui2 backend.
The custom `gg` renderer is used everywhere via `-d ui2_custom_rendering`, so the
build does not depend on GTK, AppKit, or Win32 widgets.

## What works

- **Real SSDP discovery** — `M-SEARCH` to `239.255.255.250:1900`, response
  parsing, and device-description fetching (`ssdp.v`).
- **Real UPnP SOAP control** — `ContentDirectory.Browse` (DIDL-Lite parsing),
  `AVTransport` (`Play`, `Pause`, `Stop`, `Next`, `Previous`,
  `SetAVTransportURI`, `Seek`), `RenderingControl` (`GetVolume`, `SetVolume`)
  in `upnp.v`.
- **Demo fallback** — a deterministic offline library (artists, albums,
  tracks, videos, photos, radio, playlists) so the app is useful when no DLNA
  devices are on the network.
- **Playback queue** — add/remove/reorder, play all, shuffle, repeat-one,
  repeat-all, history, and a sleep timer (`queue.v`).
- **Local renderer / server** — an embedded HTTP media server on port 18888
  with `Range` support and a `/description.xml` device document (`server.v`),
  plus an external-player fallback (`player.v`).
- **Library search, filters, source navigation, breadcrumbs, dark/light
  themes, volume/seek/quality controls, and JSON settings persistence.**
- **Responsive layout** — geometry is expressed in terms of `root.width`
  and `root.height`; minimum window size is 760×520.

## Building

Requirements: V 0.5.2+ and the ui2 module in `~/.vmodules/ui2` (or a sibling
`ui2` checkout, which V resolves automatically).

```sh
# ui2 (the module is named `ui2`; upstream vlang/ui is the older `ui` module)
git clone --depth 1 https://github.com/vlang/ui2.git ~/.vmodules/ui2
```

The source also builds with the latest official V release zip; no `json2`
dependency is used, and CI resolves and downloads the latest stable V release
at run time. ui2 HEAD uses an internal global, hence `-enable-globals` in every
command; CI additionally patches ui2's Android font path where it still calls
the removed `uint()` builtin.

```sh
# Windows / Linux / BSD / macOS with the custom renderer (one codebase)
v -enable-globals -d ui2_custom_rendering -o bubbleupnp-v .      # Linux/macOS/BSD
v -enable-globals -d ui2_custom_rendering -o bubbleupnp-v.exe .  # Windows

# macOS with native AppKit widgets (optional, more native look)
v -enable-globals -o bubbleupnp-v .

# Run directly
v -enable-globals -d ui2_custom_rendering run .
```

`make windows`, `make linux`, `make macos`, `make native-macos`,
`make android` (needs `$ANDROID_CC` pointing at an NDK clang wrapper), and
`make test` are provided in the `Makefile`.

Android and iOS use ui2's `gg`/Sokol and `uikit` backends respectively; they
need the platform SDK/NDK and a platform launcher, and were **not** built in
this environment (Windows). The V source and VML document are shared with the
desktop build. The Android CI artifact is a source bundle with an experimental
NDK recipe (`scripts/build-android.sh`), not an installable APK — see
[ROADMAP.md](ROADMAP.md) v0.2.

## CI and releases

`.github/workflows/build-release.yml` runs the unit suite, then builds three
artifacts in parallel:

| Job | Runner | Artifact |
| --- | --- | --- |
| `build (linux-amd64)` | ubuntu-latest | `bubbleupnp-v-linux-amd64` |
| `build (windows-amd64)` | windows-latest | `bubbleupnp-v-windows-amd64.exe` |
| `build (android-source)` | ubuntu-latest | `bubbleupnp-v-android-source.tar.gz` (source + NDK recipe) |

Pushing a `v*` tag publishes all three as assets on a generated GitHub Release:

```sh
git tag v0.1.0
git push origin v0.1.0
```

Pushes to `main`, pull requests, and manual `workflow_dispatch` runs build and
upload artifacts without creating a release. The full feature plan is in
[ROADMAP.md](ROADMAP.md).

## Tests

```sh
v test .
```

Covers SSDP response parsing, device-description parsing, DIDL-Lite (including
DIDL 2.0 `res` content), clock parsing, demo library search, queue behaviour,
and app-shell state transitions.

## Honest scope

This is a substantial controller core, not a byte-for-byte clone. Not
implemented:

- Chromecast / Cast protocol and transcoding engine — the quality buttons are
  UI state only.
- Cloud services (Dropbox/OneDrive/Box/TIDAL/Qobuz), SMB shares, and the
  optional BubbleUPnP Server internet-proxy features.
- A native audio/video decode-and-render pipeline; local playback delegates to
  the OS default player or streams through the embedded HTTP server.
- A web/WASM target: ui2's browser backend is still a tracking issue.
