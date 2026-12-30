# Nunu mobile: implementation plan

Six long Cursor requests, plus one spare for the iPhone window. Each is self-contained and ends with something that can be checked.

```
1  Foundation + floating window spike ──▶ Gate A (owner, real phones)
        │
        ├─▶ 2A  Screens          branch mobile-ui      ┐ can start right after 1,
        ├─▶ 2B  Session logic    branch mobile-core    ├ all three at the same time
        └─▶ 2C  Native camera    branch mobile-native  ┘
                    │
Gate A passed ──────┴─▶ 3  Connect everything ──▶ Gate B (owner) ──▶ 4  Fixes and release
```

2A, 2B and 2C do not depend on the result of Gate A. Phase 3 does.

Branches: phase 1 works on `mobile-app`, created from `master`. 2A, 2B and 2C each branch from the end of phase 1 in their own git worktree. Phase 3 merges the three back into `mobile-app`.

**Every phase**: read `mobile/AGENTS.md` first. Finish all steps without asking, except where a step says stop. Commit in small commits on the phase branch and push it. End with the report described in `AGENTS.md`.

---

## Phase 1: foundation and floating window spike

Goal: a working project with every configuration file in place, and proof that live LAN video keeps playing in the floating window on both systems. Test screen only, no design work.

1. Confirm `.github/workflows/mobile-ios.yml` exists on `master`. If it does not, stop and say so: iPhone builds cannot be started without it.
2. Create the project and the plugin with the commands in `PLATFORM.md`. Copy every file from its table. Merge the plist additions. Set iPhone only, portrait, `ar` as development region.
3. Fonts and images into place, `AppColors`, `AppTextStyles`, `AppSpacing`, `AppTheme`, `route_names.dart`, `app_router.dart` with a placeholder for each route in `PRODUCT.md`, `Clock`, `get_it` setup, both `.arb` files with **all** strings from `DESIGN.md` section 7, the metrics files and `PRODUCT.md`.
4. `nunu_native` Dart API exactly as in `ARCHITECTURE.md` section 10. On both platforms implement: floating window, service, sounds, keep screen on, brightness, battery, open settings. Analysis and night methods return a clean "not implemented" result for now.
   - Android: wire `PipController`, `onUserLeaveHint` through `ActivityPluginBinding.addOnUserLeaveHintListener`, `MonitorService`.
   - iPhone: wire `PipController.swift`. Read `FlutterRTCVideoPlatformView.h` and `FlutterWebRTCPlugin.h` in the pub cache for the exact names.
5. Shared contract for phase 2, `freezed` classes with no logic, so the three branches compile against the same types:
   - `features/session/domain/`: `PeerMessage` union (section 6), `LinkState`, `FaultKind`, `SensitivityLevel`, `EventKind`, `NightEvent`, `NearbyPhone`, `JoinTarget`.
   - `features/parent/presentation/bloc/`: `FindPhoneState` and event, `LiveState` and event. `LiveState` holds: status, timer, battery and whether it is low, sound on, torch (`none/off/on`), night on, controls visible, unseen events, log (minutes and events), sheet or confirm open, alarm on, last picture time, in window.
   - `features/baby/presentation/bloc/`: `BabyState` and event: `waiting`, `qr`, `live`, `dim`, `blocked`; watcher count, timer, glow.
   - `features/settings/`: `AppSettings` and `SettingsCubit`.
   - Repository interfaces for session, discovery and settings.
6. Test screen at route `/spike`, opened first in this phase: Start as baby, Start as parent, discovered list, video, mute, a "cycle rim" switch that changes the rim every 5 s (it must also run while the window is open), link state and candidate types as text. It uses a simple version of discovery, the WebSocket server and one peer connection following sections 3 to 5, **including the refusal rules in section 4**.
7. Diagnostics log and screen as in `IOS_BUILD.md`, behind `NUNU_DIAGNOSTICS`.
8. Build Android debug. Install on the running emulator if there is one, open `/spike`, enter the window with `adb shell input keyevent HOME`, take a screenshot and look at it.
9. Push. Run the `Mobile iOS` workflow with `compile`. Fix **all** errors shown before the next run. At most 8 runs. When green, run it once with `ipa`.

Done when: `flutter analyze` is clean, the Android app opens the spike screen, the iPhone workflow is green with an IPA attached, and the report gives the owner the APK path, the run link and the Gate A list.

**Tests**

```bash
cd mobile
flutter analyze
flutter test test/features/session/domain/peer_message_test.dart test/features/session/data/session_server_test.dart
flutter build apk --debug
```

- `peer_message_test.dart`: one valid message of each kind round-trips; oversize, unknown kind and out-of-range values are dropped.
- `session_server_test.dart`: real server on loopback; a proper client gets `welcome`; a request with an `Origin` header, a missing subprotocol and a wrong path are refused. Allow loopback through an injected address check used only by the test.

Run nothing else.

---

## Phase 2A: all screens

Goal: every picture in `design/screens/` rebuilt in Flutter, driven by the state classes from phase 1 with fixed sample states. No camera, no network, no native code.

May change: `lib/core/{theme,widgets,router,l10n}`, `lib/l10n`, `lib/features/*/presentation/{screens,widgets}`, `assets/`, `test/screens/`, `test/**/presentation/`. Nothing else. Do not change the state classes; if one lacks a field, write it in the report and pass the value in as a widget parameter.

1. Shared widgets from `DESIGN.md` section 4, then `EdgeRim` with all states and motion.
2. App icon and splash as in `PLATFORM.md`.
3. Screens: Choose phone, Settings, Privacy; the five connect screens and Scan; the five baby screens; the live view with controls, hidden state, sheet, end confirmation, lost, reconnecting, battery; the floating window content. Each screen is a `…View` widget that takes its state and callbacks, so phase 3 only has to connect it. `VideoSurface` is a placeholder widget.
4. Screenshot harness as in `DESIGN.md` section 6. Run, compare, open every sheet, fix, repeat. At least three full rounds; keep going until no listed difference remains.
5. Check the `-en` and `-small` renders for overflow, clipped text and wrong mirroring.

Done when: all 32 pictures have a match, each reviewed by eye in its comparison sheet, and the report lists any remaining difference with its reason.

**Tests**

```bash
cd mobile
flutter analyze
flutter test test/screens/screens_test.dart
flutter test test/features/parent/presentation/live_view_test.dart
python3 ../docs/mobile/tools/compare_screens.py
```

- `live_view_test.dart`: tapping the picture calls the toggle; hidden and quiet shows no text, no control, no rim; hidden and crying shows only the rim; lost shows "إيقاف الإنذار"; flash is disabled when the torch is `none`.

Run nothing else.

---

## Phase 2B: session logic

Goal: everything between two phones except the camera processing: discovery, setup, link, protocol, watchdog, alerts, settings, and the Blocs that drive the screens.

May change: `lib/features/*/{data,domain}`, `lib/features/*/presentation/bloc`, `lib/core/{di,time}`, matching tests. Not the views, not `packages/nunu_native`. Add fields to state classes only if a rule cannot be met without them, and list them in the report.

1. `DiscoveryRepository`: Bonsoir broadcast and discovery, TXT and QR rules, iPhone policy denial as its own state.
2. `SessionServer` and `SessionClient`: section 4 in full, with all limits, resume and up to three parents. Replace the simple spike versions.
3. `PeerLink`: section 5 and its timing table. WebRTC sits behind a small interface so the state machine is tested with fakes and a fake clock.
4. Control protocol: section 6, with rate limit and range checks.
5. Pure logic, one file each: `Watchdog`, `BatteryAlerts`, `AlertLimiter`, `CryJudge`, `MotionJudge`, `WakeJudge`, `NightDecider`, `NightLog`, `ConnectionTimer`.
6. `ParentSessionRepository` and `BabySessionRepository` that combine these with `NunuNative`, notifications and the torch rule of 60 s. Android night mode by new video track, section 8. Ten-minute hold for dropped parents.
7. `SettingsCubit` on `shared_preferences`. `FindPhoneBloc`, `LiveBloc`, `BabyBloc`. Baby dim after 30 s, group shift every 2 min.
8. Every subscription, timer, socket, track and peer connection is released when a session ends or a Bloc closes. Ending twice is harmless.

Done when: `flutter analyze` is clean, the tests below pass, and the report maps each rule of `ARCHITECTURE.md` sections 3 to 9 to the file that implements it.

**Tests**

```bash
cd mobile
flutter analyze
flutter test test/features/session test/features/parent/domain test/features/parent/presentation/bloc test/features/baby test/features/settings
```

Keep each file short:

- discovery parse: valid TXT; bad version, id and port ignored. QR: valid; public address, wrong scheme and oversize refused.
- server: welcome, fourth parent `full`, resume with the known id, unknown session `ended`, oversize frame closes the socket, `Origin` refused.
- link: live → reconnecting after 2 s → lost after 10 s → live; restart offers every 5 s.
- watchdog: silence for 10 s raises lost and the siren; stop alarm stays quiet until a new fault; clearing all faults stops the siren.
- judges: one trigger, one near miss, and the end of a cry; `NightDecider`: dark on, light off, manual holds until the room changes.
- battery: 21 to 19 alerts once; no repeat until re-armed; none while charging.
- `bloc_test` for each Bloc: success, failure, and retry from Unreachable going through connecting.

Run nothing else.

---

## Phase 2C: camera, sound and detection in native code

Goal: the analysis and night half of `nunu_native`, on both systems.

May change: `packages/nunu_native/` only, plus `test/` inside it and one line in `/spike` to show the values.

1. Android: `FrameProcessor` on the `LocalVideoTrack` hook. Raw luma mean once a second, 64×48 movement share 4 times a second, then night processing when enabled. Reuse buffers between frames; allocate nothing per frame except the outgoing one. `frames stopped` after 5 s.
2. iPhone: the same through `ExternalVideoProcessingDelegate`. Read the luma plane of the incoming pixel buffer directly; write a new buffer from a pool; never write into the camera's buffer.
3. Night exposure on iPhone as in section 8, restored on exit and on errors. Android returns false.
4. Microphone: loudness and resampling to 16 kHz mono on one background thread, then LiteRT on Android and SoundAnalysis on iPhone. The model loads once; scoring stays under 100 ms a window or windows are skipped.
5. `moveAnalysisToVideoTrack` moves the hook without a gap in the smoothing state.
6. Keep the pixel and sample maths in plain Kotlin and Swift functions without platform types, so the Kotlin ones are unit tested. Keep the Swift ones identical in structure.
7. Show the values on `/spike`. Build Android, then run the iPhone workflow with `compile`, at most 6 runs.

Done when: both systems build, the Android emulator shows changing luma, movement and loudness values on `/spike`, and night processing visibly changes the emulator camera picture. Quality in a real dark room is measured at Gate B, not here; say so in the report.

**Tests**

```bash
cd mobile
flutter analyze
cd android && ./gradlew :nunu_native:testDebugUnitTest --tests '*FrameMathTest' --tests '*AudioMathTest'
```

- `FrameMathTest`: a dark gradient ends near the target mean without wrapping past 255; a still noisy picture gets less noisy; a moving block is not smeared; movement share is 0 for equal frames and exact for a known change.
- `AudioMathTest`: 48 kHz to 16 kHz keeps a 440 Hz tone at 440 Hz; silence maps to 0 and full scale to 1.

Run nothing else.

---

## Phase 3: connect everything

Starts only after Gate A passed and 2A, 2B and 2C are finished.

1. Merge `mobile-core`, then `mobile-native`, then `mobile-ui` into `mobile-app`. Resolve conflicts by the ownership lists above.
2. Connect every view to its Bloc. `VideoSurface` shows `RTCVideoView`, cover fit, no mirroring; the scanner shows `mobile_scanner`.
3. Floating window: Android builds only video and rim while active. iPhone attaches when the first remote frame arrives and detaches at the end. Rim follows the live status on both.
4. Audio session on iPhone as in section 9. Mute by volume.
5. Permissions, notifications and their taps, services, screen on, brightness, immersive mode. Each one is undone when its screen closes.
6. Remove `/spike` and its code. Keep diagnostics behind its define.
7. Run two instances: Android emulator as baby and a desktop test client, or two emulators with `adb forward`. Emulators do not share a network, so mDNS will not work between them; use the QR payload path with the forwarded address in a debug build only. If this cannot carry media, say so and leave it to Gate B.
8. Walk through every state in `PRODUCT.md` on the emulator, screenshot each, and compare with the design pictures. For the size use `adb shell wm size 1170x2532` and `wm density 480`; reset both after.
9. Android release APK, then the iPhone workflow with `compile` until green, at most 4 runs, then `ipa`.

Done when: both installable files exist, analysis is clean, and the report contains the Gate B list, what was exercised on the emulator, and what only a real phone can show.

**Tests**

```bash
cd mobile
flutter analyze
flutter test test/features/parent/presentation test/features/baby/presentation test/screens/screens_test.dart
flutter build apk --release
```

- Add one widget test per connected screen group: find phone (list → connect → live), live (status from the Bloc reaches the screen; stop alarm sends the event), baby (parent joins → live → dim → tap → live).

Run nothing else.

---

## Phase 4: fixes and release

Input: Gate B results and diagnostics logs, pasted into the prompt.

1. For each failure: find the cause, write a failing test where a unit or widget test can show it, fix it at the root.
2. Tune thresholds only from the owner's notes, in the constants, one change per problem.
3. Turn diagnostics off in `mobile-ios.yml` and `codemagic.yaml`, and check that a release build contains no log lines.
4. Version 1.0.0, short `mobile/README.md`: build, install, and where the docs are.
5. New APK and IPA.

**Tests**

```bash
cd mobile
flutter analyze
flutter test <only the files added or changed>
flutter build apk --release
```

Run nothing else.
