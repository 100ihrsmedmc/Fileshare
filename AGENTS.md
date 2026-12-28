# AGENTS.md

Repository notes for future sessions.

## What this project is

`Fileshare` (repo name: Fileshare) is a Flutter app that moves files between Android and iOS
phones over the local network only — no internet, no server, no account. One UI, Android + iOS,
English + Arabic (RTL).

The original request included "make the second phone act as a USB SSD and transfer apps over a
cable". That is not implementable: iOS exposes no USB device-mode API to apps, Android mass
storage (UMS) needs root + configfs, and APK/IPA are platform-specific binaries. That reality is
documented in `README.md`; do not "fix" it by pretending otherwise.

## Commands

```bash
flutter pub get
flutter analyze                 # must stay clean
flutter test                    # 31 tests, all real code paths (no mocks)
flutter build apk --release --split-per-abi
python3 tool/generate_icons.py  # regenerates android + ios launcher icons (needs pillow)
```

iOS needs macOS: `flutter build ios --release --no-codesign`, then wrap `Runner.app` in
`Payload/` and zip it as an `.ipa`. CI does this on `macos-14`.

## Architecture

- `lib/net/protocol.dart` — wire constants, ids, pairing code, `JoinLink` (`fileshare://join?…`),
  file-name sanitising. Pure Dart, fully unit tested.
- `lib/net/discovery.dart` — UDP beacons on port 45214 (broadcast + per-subnet `/24` + unicast),
  peers expire after 10s.
- `lib/net/server.dart` — `HttpServer` on 45213: `/info`, `/unlock`, `/outbox`, `HEAD|POST
  /upload` (chunked, resumable via `.part` files), `/download`. Emits `ServerEvent`s.
- `lib/net/client.dart` — dials a peer, unlocks with the code, uploads with resume, downloads.
- `lib/state/controller.dart` — `ChangeNotifier` that owns server, discovery, transfer queues,
  trusted codes, and `state.json` persistence. UI reads it through `AppScope`.
- `lib/ui/` — Send / Receive / History / Settings tabs, peer sheet, QR scanner, shared widgets.

## Conventions and gotchas

- Material widgets come from `package:material_ui/material_ui.dart` in this Flutter version;
  `package:flutter/material.dart` is gone. `GlobalMaterialLocalizations.delegates` comes from the
  same package.
- Any `ListTile`/`SwitchListTile` must sit under a `Material` ancestor — `GlassCard` already
  inserts a transparent one. Removing it re-triggers a framework assertion.
- `AppController` notifies listeners *before* persisting settings so the UI never waits on I/O.
- Widget tests must wrap real file/network work in `tester.runAsync`; the fake async zone never
  completes real I/O futures.
- Never log or commit the pairing code or keystore. `android/key.properties` and `*.jks` are
  git-ignored; see `docs/SIGNING.md`.

## Build notes

- Flutter lives at `/workspace/tools/flutter` (`export PATH=/workspace/tools/flutter/bin:$PATH`).
- `macos-14` is rejected by this account ("configuration 'macos-14-arm64-us-default' is not supported"); the iOS job needs `macos-15` and can sit queued for 20+ minutes before a runner appears.
- Release workflow: tag `v*` builds APKs on Linux and the unsigned IPA on macOS, then attaches whatever exists. The iOS job is failure-tolerant; re-run it from the Actions UI or `gh run rerun --failed`.
- Skills live in `.agents/skills/` (vendored from OpenHands/extensions plus `unslop`).
- Tests: `flutter test` (57 cases, including `test/cable_link_test.dart` which drives a fake iPhone through usbmux, lockdown and AFC).
