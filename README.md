# VidiCam

**VidiCam** is a Flutter video recording application supporting both **Single Camera** capture (front/rear switching) and **Dual Camera** concurrent capture (Picture-in-Picture and Split-Screen layouts), complete with an in-app recording library, video review player, and system gallery export.

---

## Features

- **Single Camera & Live Flip-in-One-Take**
  - Live edge-to-edge camera viewfinder with front/rear lens switching—including **mid-recording camera flipping** that stitches all segments into a single continuous MP4 via native `VideoComposer`.
  - Supports **480p (SD)**, **720p HD (Default)**, and **1080p Full HD** quality presets (`CameraQuality`).
  - Toggleable microphone audio capture.
- **Dual Camera Recording (Hardware Concurrent + Universal 2-Step Fallback)**
  - **Hardware Concurrent Mode:** Simultaneous front and rear camera streaming on supported Android 11+ (`CameraManager.getConcurrentCameraIds()`) and iOS (`AVCaptureMultiCamSession`) devices.
  - **Universal 2-Step Dual Video Mode (All Devices):** On single-ISP phones without concurrent hardware streams, VidiCam records **Step 1 (Main Camera)** and **Step 2 (Reaction Camera)**, then composites both into a single **Picture-in-Picture (PiP)** or **Split-Screen** MP4 via native OpenGL/EGL + `MediaCodec` (`VideoComposer.kt`).
  - Switch between **Picture-in-Picture (PiP)** and **Split-Screen** layouts and swap primary/secondary lenses.
- **Emulator Demo Mode**
  - Built-in simulated camera preview and recording fallback when camera hardware is unavailable.
- **In-App Video Library & Review**
  - Persistent local manifest (`recordings_manifest.json`) reconciled with MP4 files on disk.
  - Instant post-recording review screen with seekable playback, aspect-ratio-aware video rendering, metadata badges, and delete confirmation.
  - **Save to System Gallery** (exports to `Pictures/VidiCam` on Android / Photos album on iOS via `gal`) and **Share** via `share_plus`.

---

## Tech Stack & Architecture

- **Framework:** Flutter (Dart SDK `^3.13.4`)
- **Architecture:** `@flutter-blueprints` **Provider Modular MVC** (`domain/` abstractions → `data/` repositories/services → thin `ChangeNotifier` `controllers/` → passive `views/`)
- **State Management & DI:** `provider` (`MultiProvider` in `lib/app.dart`)
- **Media & Storage:** `camera`, `video_player`, `path_provider`, `path`, `gal`, `share_plus`, `shared_preferences`, `permission_handler`, `intl`, `uuid`

---

## Project Structure

```text
lib/
├── main.dart                          # App bootstrap & service initialization
├── app.dart                           # VidiCamApp & MultiProvider DI graph
├── core/
│   ├── constants/                     # AppStrings, AppDimensions, AppDurations
│   ├── error/                         # Typed AppFailure hierarchy & ErrorMapper
│   ├── theme/                         # AppColors, AppTheme, AppTypography
│   └── utils/                         # FileUtils, Formatters
├── shared/
│   └── widgets/                       # GlassCard, PremiumIconButton, RecordButton, StatusPill
└── features/
    ├── camera/
    │   ├── models/                    # CameraCapability, CameraQuality, DualCameraLayout, RecordingMode
    │   ├── domain/                    # ICameraService, PermissionRepository, VideoComposerRepository
    │   ├── data/                      # SingleCameraService, DualCameraService, PermissionService, VideoComposerService
    │   ├── controllers/               # CameraController
    │   └── views/                     # CameraScreen + controls, mode switch, PiP/Split previews, timer badge
    ├── library/
    │   ├── models/                    # RecordingItem
    │   ├── domain/                    # VideoLibraryRepository
    │   ├── data/                      # LocalVideoLibraryRepository
    │   ├── controllers/               # LibraryController
    │   └── views/                     # VideoLibraryScreen + thumbnail card, delete dialog, empty view
    ├── review/
    │   ├── domain/                    # GalleryExportRepository
    │   ├── data/                      # GalGalleryExportRepository
    │   ├── controllers/               # VideoPlaybackController
    │   └── views/                     # VideoReviewScreen
    └── settings/
        ├── models/                    # AppSettings
        ├── domain/                    # SettingsRepository
        ├── data/                      # SharedPrefsSettingsRepository
        ├── controllers/               # SettingsController
        └── views/                     # SettingsScreen
android/
└── app/src/main/kotlin/com/vidicam/vidicam/
    ├── MainActivity.kt
    ├── DualCameraManager.kt
    └── VideoComposer.kt
ios/
└── Runner/
    ├── AppDelegate.swift
    └── DualCameraSessionManager.swift
test/
├── unit/                              # Model, formatter, settings, and controller tests
└── widget/                            # Widget tests for controls, dialogs, and error/demo flows
```

---

## Getting Started

### Prerequisites
- Flutter SDK (`>= 3.13.4`)
- Android Studio / Android SDK (`minSdk 24`, `compileSdk 37`, Java 17) or Xcode (for iOS)

### Run Locally
```bash
flutter pub get
flutter run
```

### Static Analysis & Tests
```bash
flutter analyze
flutter test
```

---

## Building for Release

### Android App Bundle (`.aab`) — Google Play Store
```bash
flutter build appbundle --release
```
Output: `build/app/outputs/bundle/release/app-release.aab`

### Split APKs (`.apk`) — Direct Device Testing / Sideloading
```bash
flutter build apk --release --split-per-abi
```
Outputs in `build/app/outputs/flutter-apk/`:
- `app-arm64-v8a-release.apk` (modern 64-bit Android devices)
- `app-armeabi-v7a-release.apk` (32-bit Android devices)
- `app-x86_64-release.apk` (x86_64 emulators/Chromebooks)
