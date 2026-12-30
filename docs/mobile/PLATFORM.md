# Nunu mobile: Android and iPhone configuration

Files in `config/` are ready to copy. The table says where each goes. Do not retype them.

| Source in `docs/mobile/config/` | Destination |
|---|---|
| `pubspec.yaml` | `mobile/pubspec.yaml` |
| `l10n.yaml` | `mobile/l10n.yaml` |
| `android/app.build.gradle.kts` | `mobile/android/app/build.gradle.kts` |
| `android/AndroidManifest.xml` | `mobile/android/app/src/main/AndroidManifest.xml` |
| `android/MainActivity.kt` | `mobile/android/app/src/main/kotlin/dev/amrdarwish/nunu/MainActivity.kt` |
| `android/res/**` | `mobile/android/app/src/main/res/**` |
| `ios/Info.plist.additions.xml` | merge its keys into `mobile/ios/Runner/Info.plist` |
| `plugin/pubspec.yaml` | `mobile/packages/nunu_native/pubspec.yaml` |
| `plugin/android/build.gradle.kts`, `consumer-rules.pro` | `mobile/packages/nunu_native/android/` |
| `plugin/android/AndroidManifest.xml` | `mobile/packages/nunu_native/android/src/main/` |
| `plugin/android/*.kt` | `mobile/packages/nunu_native/android/src/main/kotlin/dev/amrdarwish/nunu_native/` |
| `plugin/android/ic_stat_nunu.xml` | `mobile/packages/nunu_native/android/src/main/res/drawable/` |
| `plugin/ios/Package.swift` | `mobile/packages/nunu_native/ios/nunu_native/Package.swift` |
| `plugin/ios/PipController.swift` | `mobile/packages/nunu_native/ios/nunu_native/Sources/nunu_native/` |
| `ci/mobile-check.yml`, `ci/mobile-ios.yml` | `.github/workflows/`, on `master` before Phase 1 |
| `ci/codemagic.yaml` | repository root, on `master` before Phase 1 |
| `../design/assets/ReadexPro-Variable.ttf` | `mobile/assets/fonts/` |
| `../design/assets/role-*.png` | `mobile/assets/images/` |
| `../design/assets/yamnet.tflite`, `sounds/*.wav` | `mobile/packages/nunu_native/android/src/main/assets/` |
| `../design/assets/sounds/*.wav` | `mobile/packages/nunu_native/ios/nunu_native/Sources/nunu_native/Sounds/` |

## Identity and versions

| Item | Value |
|---|---|
| App id, both platforms | `dev.amrdarwish.nunu` |
| Name | Nunu, نونو (Android shows نونو on Arabic phones; iPhone shows Nunu) |
| Flutter | 3.47.2 (Dart 3.13.2), the version installed on the owner's machine |
| Android | min 26 (Android 8, first with picture in picture), target 36, compile 37 |
| iPhone | iOS 15.0 (first with video call picture in picture and the built-in cry classifier) |

### Traps already found. Do not "fix" these

1. **Target stays 36.** Apps that target 37 lose local network access unless the user grants `ACCESS_LOCAL_NETWORK` at runtime. With target 36 the permission must not be declared or requested ([Android docs](https://developer.android.com/privacy-and-security/local-network-permission)).
2. **Compile must be 37.** `flutter_local_notifications` 23 and `permission_handler` 13 are built against it.
3. **`flutter_bloc` 9.1.2, `bloc` 9.2.2, `bloc_test` 10.0.1.** Newer patch versions need Dart 3.14, which this Flutter does not have.
4. **`build_runner` 2.16.1 and `freezed` 4.0.1.** Newer `build_runner` conflicts with `bloc_test` 10.0.1.
5. **No `battery_plus`, `wakelock_plus`, `screen_brightness`, `audioplayers`, `flutter_tts`, `tflite_flutter`.** The first conflicts with `bonsoir` over `dbus`; `wakelock_plus` conflicts with `battery_plus`; `flutter_tts` and `tflite_flutter` have no Swift Package Manager support; the rest are a few native lines in `nunu_native`.
6. **`flutter_webrtc` 1.8.0 exactly.** The plugin's Gradle line `io.github.webrtc-sdk:android:150.7871.10` must match the version that `flutter_webrtc` uses. Change both together or neither.
7. The build prints a warning that `flutter_webrtc` applies the Kotlin Gradle Plugin. Harmless with Flutter 3.47.2; it is another reason not to upgrade Flutter during this work.
8. Any package change needs `flutter pub get` to succeed first; do not use `dependency_overrides`.

## Create the project

```bash
flutter create --org dev.amrdarwish --project-name nunu --platforms android,ios --empty mobile
cd mobile
flutter create --template=plugin --org dev.amrdarwish --project-name nunu_native --platforms android,ios packages/nunu_native
rm -rf packages/nunu_native/example packages/nunu_native/test packages/nunu_native/android/src/test
```

`mobile/` already holds `AGENTS.md`; `flutter create` keeps it. Then copy the files above. The plugin's `ios/nunu_native.podspec` can be deleted; the project uses Swift Package Manager only.

## Android

### Permissions and why

| Permission | Reason |
|---|---|
| INTERNET | all sockets, including local ones |
| ACCESS_NETWORK_STATE, ACCESS_WIFI_STATE, CHANGE_WIFI_MULTICAST_STATE | discovery on the local network |
| CAMERA, RECORD_AUDIO | baby phone; camera also for the QR scan |
| MODIFY_AUDIO_SETTINGS | WebRTC audio |
| WAKE_LOCK | keep running with the screen off |
| VIBRATE | siren pattern, `[0, 600, 300]` repeating |
| POST_NOTIFICATIONS | alerts, Android 13 and later |
| FOREGROUND_SERVICE and its CAMERA, MICROPHONE, MEDIA_PLAYBACK types | the monitor service |

Runtime requests: camera and microphone on `/baby`, camera on `/parent/scan`, notifications once after the first live picture.

### Points to respect

- `singleTask` keeps one activity when returning from the floating window or a notification.
- `configChanges` must keep `screenSize|smallestScreenSize|screenLayout|orientation`, or entering the floating window restarts the activity.
- Do not start `MonitorService` for the baby before both permissions are granted: Android 14 throws.
- Start the service while the app is in front. The floating window counts as in front only partly, so start it at the first live frame, not when leaving.
- Edge to edge is forced on Android 15 and later. Draw behind the bars; use `SystemUiMode.edgeToEdge` on all screens and `immersiveSticky` on BabyDim and in the hidden state of Live.
- Launch theme: background `#070B0A`, no logo flash, both light and dark.

### Release signing

Debug signing until the owner asks for a store release. An app signed on another machine cannot update this one; uninstall first.

## iPhone

### Info.plist

Merge `config/ios/Info.plist.additions.xml`. It replaces the template's orientation list; remove the iPad list and set `TARGETED_DEVICE_FAMILY = 1` in the Xcode project file. Set `CFBundleDevelopmentRegion` to `ar`.

| Key | Reason |
|---|---|
| NSLocalNetworkUsageDescription, NSBonjourServices | discovery and local sockets; without the service type listed, discovery finds nothing |
| NSCameraUsageDescription, NSMicrophoneUsageDescription | without them the app crashes when asking. They also switch these permissions on inside `permission_handler`, which reads this file at build time |
| UIBackgroundModes `audio` | sound in the background and picture in picture |
| CFBundleLocalizations | lets iOS offer both languages |
| ITSAppUsesNonExemptEncryption | avoids a store question later |

### No paid Apple account

The app is installed with SideStore and a free Apple ID. These need a paid account and must not be added: push notifications, multicast entitlement, critical alerts, time-sensitive notifications, app groups. Bonjour browsing and local notifications do not need any of them. Do not add a `Runner.entitlements` file.

### Build settings

- `IPHONEOS_DEPLOYMENT_TARGET = 15.0` in all configurations (the template already has it).
- Swift Package Manager only, no `Podfile`. `flutter_native_splash` is a development tool here and is not linked. If a build asks for CocoaPods, find the package that lacks `Package.swift` and report it; do not add a Podfile.
- `flutter_webrtc`'s header files are imported in Swift with `import flutter_webrtc` and `import WebRTC`. The published `livekit_client` package does the same with the same `Package.swift` layout.
- Nobody on this project has a Mac. Swift errors are found only by the `Mobile iOS` workflow. See `IOS_BUILD.md`.

### Views and scenes

The Flutter template uses scenes. To find the source view for the floating window use the key window's `rootViewController.view` of the active `UIWindowScene`, read when attaching, never cached at start.

## Icon and splash

Launcher icon source: `mobile/assets/images/icon.png` is the 1024×1024 RGB app icon, and `mobile/assets/images/icon_foreground.png` is its transparent adaptive foreground. Both show a sleeping baby's face with two sound arcs on each side, in cream and mint on `#070B0A`, from `design/logo/nunu-icon.svg` and `design/logo/nunu-mark.svg`. Run `flutter_launcher_icons` separately to generate launcher files. Native Android and iPhone launch screens show the Arabic word نونو between the logo's sound arcs, with the last waw forming a sleeping baby's face. The picture comes from `design/logo/nunu-word.svg` and `mobile/tool/build_launch_logo.py` renders it at the platform asset sizes.

## Repository

- `.github/workflows/ci.yml` runs the web checks. Its triggers ignore `mobile/**`, `docs/**` and `codemagic.yaml` so mobile work does not run them.
- Root `eslint` and `tsconfig` must not pick up `mobile/`. Add `mobile` to the ESLint ignores.
- `mobile/.gitignore` from the template is enough. Commit `pubspec.lock`. Do not commit `*.freezed.dart`, `*.g.dart` or `lib/core/l10n/generated/`; add them to `mobile/.gitignore`. CI and every build generate them.
