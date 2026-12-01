# Roadmap

Status legend: ✅ shipped · 🚧 in progress · ⬜ planned · ❄️ out of scope for now.

## v0.1 — controller core ✅

- [x] Domain model: devices, services, media items, playback state, settings.
- [x] Real SSDP `M-SEARCH` discovery with device-description fetching.
- [x] SOAP `ContentDirectory.Browse` with DIDL-Lite + DIDL 2.0 parsing.
- [x] SOAP `AVTransport` / `RenderingControl` playback, volume, seek.
- [x] Playback queue: shuffle, repeat-all, repeat-one, history, sleep timer.
- [x] Offline demo library fallback and local folder scanning.
- [x] Embedded HTTP media server with byte-range support.
- [x] VML UI: browse, search, now playing, queue, devices, settings, transport bar.
- [x] Dark/light themes, filters, settings persistence.
- [x] Unit tests and CI for Linux and Windows binaries plus an Android source/NDK bundle.
- [x] GitHub Releases with per-platform artifacts when a `v*` tag is pushed.

## v0.2 — packaging and distribution 🚧

- [ ] Produce an installable **Android APK**: wrap the cross-compiled arm64
      binary as `libbubbleupnp-v.so` with a JNI `JNI_OnLoad` entry point and a
      minimal Gradle/AndroidX project. Publish signed APK as a release asset.
- [ ] macOS build job on `macos-latest` (custom gg renderer and native AppKit
      variant) and a `.app` bundle artifact.
- [ ] Linux distribution artifacts: AppImage and/or `.deb` with a desktop
      launcher and icon.
- [ ] Windows installer (or at minimum a zip with the exe and README).
- [ ] Deterministic release naming/version stamping from the git tag.

## v0.3 — protocol depth ⬜

- [ ] Eventing (`EVENTSID` / `NOTIFY` subscriptions) so transport state and
      volume changes pushed by renderers update the UI without polling.
- [ ] `Search` and `SortCriteria` support in `ContentDirectory` rather than
      client-side filtering only.
- [ ] Multi-discovery pass with staggered `MX` values and interface selection
      for hosts with several NICs/VLANs.
- [ ] Device capability probing: hide unsupported transport controls per
      renderer instead of showing SOAP faults.
- [ ] Chromecast / Cast protocol via a separate module (DIAL discovery,
      CastV2 channel, media namespace).

## v0.4 — media experience ⬜

- [ ] Native decode/render backend (mpv or Sokol audio) for true local
      playback instead of delegating to the OS default player.
- [ ] Transcoding pipeline for incompatible formats, subtitles and track
      selection — replace the current quality-button placeholders.
- [ ] Cover-art fetching and caching from `upnp:albumArtURI`, local files,
      and embedded tags.
- [ ] Media downloads with resume and progress.
- [ ] Scrobbling integrations and playlist export/import (M3U, XSPF).

## v0.5 — sources and ecosystem ⬜

- [ ] Cloud sources: WebDAV/Nextcloud, SMB shares, Dropbox/OneDrive/Box.
- [ ] Music services behind pluggable adapters (TIDAL/Qobuz need credentials
      and API licensing).
- [ ] Renderer mode: advertise this device as a UPnP MediaRenderer.
- [ ] Server mode: full `ContentDirectory` SOAP implementation (Browse,
      Search, SortCriteria, DIDL generation) for the embedded HTTP server.
- [ ] BubbleUPnP Server compatibility (internet access, transcoding proxy).

## v0.6 — quality and reach ⬜

- [ ] Accessibility pass: keyboard navigation, focus rings, screen-reader
      labels, contrast verification (WCAG 2.2 AA).
- [ ] Responsive/mobile layout profile for phone-sized windows; larger hit
      targets and a simplified top bar.
- [ ] Localization framework (English first; translations as data files).
- [ ] Web/WASM target once ui2's headless/browser backend ships (currently a
      tracking issue upstream).
- [ ] iOS build and App Store packaging via ui2's `uikit` backend.
- [ ] Performance profiling on low-end devices; throttle redraws while idle.

## Non-goals ❄️

- Bit-for-bit visual or licensing parity with the proprietary BubbleUPnP app.
- Bypassing DRM or providing credentials for commercial streaming services.
- Bundling a full media codec library into the core binary.

## Release process

1. Land changes on `main`; CI runs unit tests and all three builds.
2. Update CHANGELOG/ROADMAP and bump the version where applicable.
3. `git tag v0.x.y && git push origin v0.x.y`.
4. The `build-release` workflow builds Linux, Windows and Android arm64
   artifacts and attaches them to a generated GitHub Release.
5. Manually verify the artifacts on real devices before announcing.
