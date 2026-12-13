# VidiCam

A Flutter video-recording app with **single-camera** capture (including live front/rear flipping mid-recording) and **dual-camera** recording in Picture-in-Picture and split-screen layouts — plus an in-app recording library, review player, and export to the system gallery.

Built by [Asuquo Eyah](https://github.com/eyahAsuquo) as a portfolio project exploring camera hardware, native platform channels, and video composition in Flutter.

<!-- TODO: Add screenshots or a short demo GIF here.
     Suggested shots: camera screen, dual-camera PiP mode, library, review player.
     Example: ![Camera screen](docs/screenshots/camera.png) -->

## Features

- **Single camera, flip in one take** — live edge-to-edge viewfinder with front/rear switching, including mid-recording camera flips stitched into one continuous MP4 by a native `VideoComposer`. 480p / 720p (default) / 1080p quality presets and toggleable microphone audio.
- **Dual camera recording** — simultaneous front + rear capture on supported hardware (Android 11+ concurrent cameras, iOS `AVCaptureMultiCamSession`), with a universal two-step fallback for single-ISP phones: record the main camera, record the reaction camera, then composite both into a PiP or split-screen MP4 using native OpenGL/EGL + `MediaCodec`.
- **Layout controls** — switch between Picture-in-Picture and split-screen, swap primary/secondary lenses.
- **In-app library & review** — persistent recording manifest reconciled with MP4 files on disk, seekable playback with metadata badges, delete confirmation, save to system gallery (`Pictures/VidiCam` on Android, Photos on iOS) and share.
- **Emulator demo mode** — simulated camera preview/recording fallback when no camera hardware is available, so the app can be explored on an emulator.

## Tech stack

- **Framework:** Flutter / Dart
- **Architecture:** Provider-based modular MVC — `domain/` abstractions → `data/` repositories & services → thin `ChangeNotifier` controllers → passive views, wired with `MultiProvider`
- **State management & DI:** `provider`
- **Media & storage:** `camera`, `video_player`, `path_provider`, `gal`, `share_plus`, `shared_preferences`, `permission_handler`
- **Native code:** Kotlin (`DualCameraManager`, `VideoComposer`) on Android, Swift (`DualCameraSessionManager`) on iOS, connected via platform channels

## Project structure

```
lib/
├── main.dart            # App bootstrap & service initialization
├── app.dart             # VidiCamApp & MultiProvider DI graph
├── core/                # Constants, typed errors, theme, utils
├── shared/widgets/      # Reusable UI (GlassCard, RecordButton, ...)
└── features/
    ├── camera/          # Models, domain, data, controllers, views
    ├── library/         # Recording library
    ├── review/          # Video review & gallery export
    └── settings/        # App settings (SharedPreferences-backed)

android/app/src/main/kotlin/com/vidicam/vidicam/
├── MainActivity.kt
├── DualCameraManager.kt
└── VideoComposer.kt

ios/Runner/
├── AppDelegate.swift
└── DualCameraSessionManager.swift

test/
├── unit/                # Model, formatter, settings, controller tests
└── widget/              # Widget tests for controls, dialogs, error/demo flows
```

## Getting started

Prerequisites: Flutter SDK, Android Studio / Android SDK (minSdk 24, Java 17) or Xcode for iOS. A physical device is recommended for dual-camera features; the emulator runs in demo mode.

```bash
flutter pub get
flutter run
```

Run analysis and tests:

```bash
flutter analyze
flutter test
```

Build a release APK for device testing:

```bash
flutter build apk --release --split-per-abi
```

## Status & roadmap

Active portfolio project. Single-camera recording, dual-camera PiP/split-screen, library, review, and gallery export are implemented. Planned next: <!-- TODO: list the Tier 3 features from your notes, e.g. filters, trimming, cloud backup -->.

## What I learned building this

- Working with concurrent camera streams and their hardware limits across Android and iOS
- Bridging Flutter to native Kotlin/Swift through platform channels
- Compositing video natively (OpenGL/EGL + MediaCodec) instead of relying on plugins
- Structuring a Flutter app with domain/data/controller/view layers and Provider

## Author

**Asuquo Eyah** — Flutter developer
GitHub: [@eyahAsuquo](https://github.com/eyahAsuquo)
<!-- TODO: add email / LinkedIn / portfolio link -->
