# Nunu

Nunu turns two phones into a baby monitor: one phone stays by the cot, and the other stays with the parent. Picture and sound travel only over the same Wi-Fi, directly between the two phones, with no server and no account. The app is Flutter, for Android and iPhone.

## Requirements

- Flutter 3.47.2 and Dart 3.13.2, the versions pinned in `pubspec.yaml`.
- JDK 17 or newer. The Android build targets Java 17.
- Android SDK with compile SDK 37. The app runs on Android 8 (API 26) and later. Target SDK is 36.
- A phone or emulator to run the app. An iPhone build needs a Mac, or the GitHub Actions workflow below. iPhone support starts at iOS 15.
- Two phones on one Wi-Fi for a real session. The router must let the phones see each other.

## First setup and run

From `mobile/`:

```bash
flutter pub get
dart run build_runner build
flutter gen-l10n
```

`*.freezed.dart`, `*.g.dart` and `lib/core/l10n/generated/` are not in git. Generate them before analyze, test or run.

```bash
flutter run
```

Allow camera, microphone and local network when the phone asks.

## Folders

```
mobile/
  lib/                    Dart app
    core/                 router, theme, shared widgets
    features/             role, parent, baby, session, settings, privacy
    l10n/                 Arabic and English strings
  packages/nunu_native/   native plugin
    android/              Kotlin
    ios/                  Swift
  android/                Android app shell
  ios/                    iPhone app shell
  test/                   unit and widget tests, screen pictures
  integration_test/       tests that need a device
  assets/                 pictures and the font
docs/mobile/              product, design and phone checks
.github/workflows/        check, iPhone build, iPhone simulator
```

Native camera, microphone, cry detection, the foreground service and the floating window live in `packages/nunu_native`. `android/app` and `ios/Runner` only host the Flutter app.

## Checks

Fast checks, from `mobile/`:

```bash
flutter analyze
flutter test
```

Screen pictures:

```bash
flutter test test/screens/house_pictures_test.dart
flutter test test/screens/live_parts_test.dart
```

The House pictures are written to `build/house/`.

Device tests need a running emulator or a phone:

```bash
flutter devices
flutter test integration_test/session_loop_test.dart -d <device>
```

The other files in `integration_test/` run the same way. `loop_support.dart` is shared code, not a test.

## Release builds

Android, from `mobile/`:

```bash
flutter build apk --release
```

The file is `build/app/outputs/flutter-apk/app-release.apk`. This release build is signed with the debug key, so it can be installed for testing. It is not a store build. GitHub Actions does not publish an Android file.

iPhone: open GitHub Actions, choose the workflow "Mobile iOS", and run it on the branch with `ipa`. When the run is green, download the `Nunu-ipa` artifact. It holds unsigned `Nunu.ipa` and is kept for 3 days. The same workflow with `compile` only checks that the app builds.

Copy `Nunu.ipa` to the iPhone and install it with any sideloading tool that signs the app with the owner's Apple ID. Install over the existing app when updating. On first launch, allow local network, camera and microphone.

## Known limits

- On an iPhone used as the baby phone, iOS stops the camera when the app leaves the screen or the phone locks. The parent then sees a camera fault.
- There are no push alerts. Notifications are local, and only while the parent app is still running.
- If the baby app is restarted, the old session is gone. The parent has to connect again.
- Crying detection is an aid. It can miss a cry or mark a sound that is not a cry.

Two real phones have not been recorded as tested in `docs/mobile/DEVICE_TESTS.md`: the result tables are empty. Emulator tests, widget tests and screen pictures do not prove live video, the floating window, night mode, alerts, or a full night on real phones.
