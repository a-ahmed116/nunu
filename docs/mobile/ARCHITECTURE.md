# Nunu mobile: architecture

Read `PRODUCT.md` first. Facts below marked **checked** were verified against package source or official docs on 2026-12-30. Facts marked **unproven** must be proven on a real phone.

## 1. Overview

```
Baby phone                                   Parent phone
----------                                   ------------
Bonsoir broadcast  _nunu._tcp   ── mDNS ──▶  Bonsoir discovery
WebSocket server   ws://ip:port ◀─ LAN ───▶  WebSocket client     (session setup only)
RTCPeerConnection  ◀═══════ WebRTC, host candidates only ═══════▶ RTCPeerConnection
  camera + mic tracks ─────────────────────▶ Flutter view, native floating window, speaker
  data channel "ctl"  ◀────────────────────▶ status, events, commands
nunu_native: frame processor, cry detector   nunu_native: floating window, sounds, service
```

No internet is used. No server exists. `iceServers` is always the empty list.

## 2. Code layout

```
mobile/
  AGENTS.md
  assets/images/            icon.png, icon_foreground.png, logo_day.png, logo_night.png
  assets/fonts/             ReadexPro-Variable.ttf
  lib/
    main.dart
    app.dart
    core/
      di/injection.dart
      l10n/generated/
      router/app_router.dart, route_names.dart
      theme/app_colors.dart, app_spacing.dart, app_text_styles.dart, app_theme.dart
      time/clock.dart
      widgets/              shared widgets (DESIGN.md section 4)
    features/
      settings/{data,domain,presentation}
      role/presentation
      privacy/presentation
      session/{data,domain}        LAN link, protocol, watchdog, shared by both roles
      parent/{data,domain,presentation}
      baby/{data,domain,presentation}
  packages/nunu_native/     local plugin: all Kotlin and Swift lives here
  test/                     mirrors lib/
  test/screens/             screenshot harness (DESIGN.md section 6)
```

Rules: Bloc → Repository → DataSource. A Bloc never touches `flutter_webrtc`, `bonsoir`, sockets, `nunu_native` or storage. Pure logic (protocol, watchdog, detection scoring, night decision, alert limits) is plain Dart with an injected `Clock`, so it is unit tested without Flutter.

Models, events and states: `freezed`. JSON: `json_serializable`. DI: `get_it`. Navigation: `go_router` with constants in `route_names.dart`.

Deviations from the usual stack, on purpose: no `dio` and no `flutter_secure_storage` (no HTTP, no tokens), custom back button instead of `AppBar` (design), no `cached_network_image` (no remote images).

## 3. Discovery

- Service type `_nunu._tcp`. Bonsoir uses Android NSD and Apple Bonjour. **checked**
- The baby phone broadcasts while on `/baby`, in every state, and re-broadcasts when its state changes.
- Service name: `nunu-<id>`. TXT record, all strings: `v` = `1`, `id` = 16 random bytes base64url (new for every app launch, `Random.secure()`), `n` = device name up to 40 characters, `s` = `ready` or `busy`.
- Device name: Android `manufacturer model` unless the model already starts with the manufacturer; iPhone `modelName` from `device_info_plus` ("iPhone 13").
- TXT values are untrusted. Wrong `v`, malformed `id`, or port outside 1024-65535: ignore the entry. Trim and strip control characters from `n`.
- Discovery runs only while `/parent` is visible, and again briefly to find the same `id` after the address changes.

### QR payload

`nunu://join?v=1&id=<id>&a=<ip>[,<ip>]&p=<port>&n=<name>` with the phone's LAN addresses. Size must stay under 200 characters. The code refreshes when addresses change.

The parent accepts only: scheme `nunu`, host `join`, `v=1`, valid `id`, port in range, 1 to 4 addresses that parse with `InternetAddress.tryParse` and are private or link-local IPv4 (10/8, 172.16/12, 192.168/16, 169.254/16). Anything else is refused. This stops a printed QR code from sending the app to an address on the internet. IPv6 is refused because the baby server listens on IPv4 only. The same address filter applies to addresses from mDNS.

## 4. Session setup over WebSocket

Baby: `HttpServer.bind(InternetAddress.anyIPv4, 0)`, one path `/v1`, `WebSocketTransformer.upgrade` with subprotocol `nunu.v1`. Runs only while `/baby` is open.

Reject before upgrading when any of these is true: path is not `/v1`; an `Origin` header is present (a web page in a browser on the network must not be able to open the camera); subprotocol is missing; remote address is not private or link-local; 8 sockets are already open.

After upgrading: text frames only, at most 64 KB, at most 30 messages a minute, `hello` within 5 s. Breaking a limit closes the socket.

| Message | From | Fields |
|---|---|---|
| `hello` | parent | `v`, `parentId` (random per launch), `session` (null, or the id being resumed) |
| `welcome` | baby | `session` (random 16 bytes base64url), `name` |
| `declined` | baby | `reason`: `full`, `version`, `ended`, `media` |
| `offer` | baby | `sdp`, `restart` |
| `answer` | parent | `sdp` |
| `bye` | both | none |

- All messages: `{"t": "<name>", ...}`. Unknown `t`, unknown fields' types, missing fields: drop the message.
- A known `session` with the same `parentId` resumes. An unknown `session` gets `declined ended`. The parent never starts a new session by itself; the user taps Connect.
- Ping every 5 s through `WebSocket.pingInterval`.
- Fourth parent: `declined full`.

## 5. WebRTC

- `RTCPeerConnection` with `{'iceServers': [], 'sdpSemantics': 'unified-plan'}`. One per parent. The camera and microphone tracks are shared.
- Baby offers. Non-trickle: wait for gathering to complete, at most 3 s, then send one SDP.
- Drop candidates of any type other than `host` from received SDP.
- Capture 1280×720 at 24 fps, back camera, `echoCancellation: false`, `noiseSuppression: false`, `autoGainControl: true`.
- Sender: `maxBitrate` 4,000,000 and `degradationPreference` maintain-resolution, set after the answer.
- Codec: leave the default order. If the iPhone floating window freezes with H.264, prefer VP8 with `setCodecPreferences` (see section 9).
- Data channel `ctl`: created by the baby, ordered, reliable.

### Link state (per peer)

`connecting → live → reconnecting → live | lost`, and `lost → live` when the link returns.

| Constant | Value |
|---|---|
| gather timeout | 3 s |
| grace after ICE `disconnected` | 2 s, then reconnecting |
| ICE `failed` | reconnecting at once |
| ICE restart offer | at once, then every 5 s while not live |
| lost | 10 s after the link stopped being live |
| first connect timeout | 15 s |

If the WebSocket is closed during a session, the parent reopens it every 2 s with `session`, first at the last address, then at any address discovery finds for the same `id`. A new socket triggers an ICE restart offer.

## 6. Data channel protocol `ctl`

JSON text, at most 2048 characters, strict parsing, unknown messages dropped. The parent never trusts values outside the ranges below.

Baby to parent:

| Message | Fields | When |
|---|---|---|
| `status` | `battery` 0..1 or null, `charging` bool, `camera` bool, `mic` bool, `torch` `off`/`on`/`none`, `night` bool, `nightAuto` bool, `crying` bool, `paused` bool default false, `torchLevel` 0.05..1 or null | every 2 s and on change; also the heartbeat. `torch: on` means a light is on. `torchLevel` null means an older baby phone, or a phone that has a flash but cannot change its strength |
| `level` | `v` 0..1 | 5 times a second |
| `event` | `id` int, `kind` `cry`/`move`/`wake`, `at` ms since session start, `ms` length or null | on start (`ms` null) and on end of a cry |
| `end` | none | baby pressed End |

Parent to baby:

| Message | Fields |
|---|---|
| `settings` | `cry`, `move`: `low`/`medium`/`high`; `autoNight` bool |
| `torch` | `on` bool, `level` 0.05..1 default 1. A level outside that range is dropped |
| `night` | `on` bool |

`settings` is sent on open and on change. With several parents: sensitivities apply per parent (the baby scores once and compares per parent); `autoNight`, `torch` and `night` are last command wins, and every parent sees the result in `status`.

At most 20 commands per second per parent; more are dropped.

## 7. Parent logic

**Watchdog** (tick 500 ms). Faults in priority order: `lost`, `camera`, `mic`. `lost` when no `status` for 10 s or the link is `lost`. `camera` and `mic` come from `status`. Nothing sounds. When the parent app is not in front, each newly appearing `lost` or `camera` fault raises one silent notification. `mic` is not a fault: it only changes the status word to "No sound".

**Status to show**: lost, else camera, else reconnecting, else crying (while `crying` is true, at least 10 s), else video paused, else no sound, else quiet.

**Night log** lives in memory for the session: peak `level` per minute (keep 240 minutes) and events (keep 200). The baby sends times relative to session start; the parent converts to its own clock.

**Alert limits**: same kind at most once per 60 s. Battery levels as in `PRODUCT.md`.

**Local notifications** through `flutter_local_notifications`: Android channels `alerts` (high importance, no sound because the app plays it) and `faults` (max importance, no sound). iOS: `presentSound: false`.

## 8. Baby logic

### Detection

| Detector | Where | Method |
|---|---|---|
| Loudness | native, from microphone samples | RMS over 200 ms, mapped −60..−10 dBFS to 0..1 |
| Crying, Android | native, LiteRT with `yamnet.tflite` | 16 kHz mono float, windows of 15,600 samples, hop 7,800; score of label 20 "Baby cry, infant cry" (**checked**: 521 labels, index 20) |
| Crying, iPhone | native, SoundAnalysis `SNClassifySoundRequest(classifierIdentifier: .version1)` | built into iOS 15 and later, no model file. Look up the baby crying label in `knownClassifications` at start; if no label contains both "baby" and "cry", report the detector as unavailable instead of guessing |
| Movement | native, from raw camera frames before night processing | 64×48 gray, 4 times a second, share of pixels with a difference over 24 |

Native code only produces scores. Dart decides:

- Crying: mean score over 3 s ≥ low 0.55, medium 0.40, high 0.25. Ends after 5 s below.
- Movement: share ≥ low 0.08, medium 0.04, high 0.02 on 2 samples in a row. Ignored for 3 s after the camera, torch, night mode or glow changes.
- Waking: rule in `PRODUCT.md`, using the medium movement threshold.

The iPhone and Android scores come from different models. Keep thresholds in one map per platform so they can be tuned after device tests.

### Night mode

Input: mean luma of the **raw** frame (0-255), once a second. Decision in Dart, picture work in native code.

| Step | Rule |
|---|---|
| dark | mean < 40 for 3 s |
| light | mean > 75 for 5 s, measured with the torch off |
| automatic | dark turns on, light turns off, when `autoNight` is true |
| manual | holds until the next dark or light change |
| glow on | night mode on, torch off, seen < 14 for 5 s |
| glow off | night mode off, torch on, or seen > 60 for 5 s |

Layers when on:

1. **Longer exposure.** 10 fps so the camera can keep the shutter open longer.
   - iPhone: when the camera opens, pick a 1280x720 format with the same pixel type and at least 24 fps, preferring rates up to 60: highest ISO, then the lower rate. After the format change, set both frame durations to 1/24. Night then sets 1/10 s frame duration, `activeMaxExposureDuration` 1/10 s within the format limit, exposure bias +2 within the device limit, far focus when supported, and low-light boost. Restore on exit. The luma `mean` is the day value `seen * min(2^-bias, dayLimit / exposure)`; `seen` is the real average.
   - Android: `setNightExposure` changes the running camera to 10 fps on the same track. `false` means the camera stays at 24 fps and night processing goes on.
2. **Frame processor**, before encoding, black and white:
   - temporal smoothing on luma: `out = prev + a × (cur − prev)`, `a` = 0.25 when the difference is under 12, rising linearly to 1.0 at 40;
   - levels: black point = 2nd percentile, gain = clamp(90 / mean, 1, 6) changing by at most 5% a frame, then gamma 1/1.4;
   - both chroma planes set to 128.
   - Budget: 25 ms a frame at 1280×720 on a mid-range phone. Over budget for 20 frames in a row: skip the temporal step.
3. **Glow**: the baby screen turns solid `#5A0A00` at 35% brightness.

### Native hooks

| Need | Android | iPhone |
|---|---|---|
| raw frames and processing | `(FlutterWebRTCPlugin.sharedSingleton.getLocalTrack(id) as LocalVideoTrack).addProcessor(ExternalVideoFrameProcessing)` **checked, compiles** | `(FlutterWebRTCPlugin.sharedSingleton()?.localTracks?[id] as? LocalVideoTrack)?.addProcessing(...)` **checked in source** |
| microphone samples | `(getLocalTrack(id) as LocalAudioTrack).addSink(AudioTrackSink)` **checked, compiles** | `LocalAudioTrack.addRenderer(RTCAudioRenderer)` **checked in source** |
| remote video | not needed, Flutter draws the window | `remoteTrack(forId:)` **checked in source** |

Rules for the Android processor: never release the incoming frame; return the same frame or a new one; keep the timestamp and rotation. Copy microphone data out of the buffer before returning. Never block either callback: hand work to a single background thread and drop work when it is busy.

### Baby faults

`camera` false: video track ended, or no frame for 5 s outside a planned camera switch. `mic` false: audio track ended or no samples for 3 s. With no microphone (refused, or audio capture failed) the baby phone runs video only, `mic` is false at once and the camera is never reopened for it; `startAnalysis` takes an empty `audioTrackId` as picture analysis only. Before a parent connects, the microphone is tested once by recording locally until the first loudness value, 4 s at most. When the baby app leaves the screen, it pauses the video, turns the torch off, and sends `status` with `paused: true`. A camera stop while paused is not a fault. Sound, crying, battery and the connection keep working. After resume, if the camera stopped during the pause and no picture arrives within `cameraDeadAfter`, the stop is treated as a normal camera fault. An older app that omits `paused` is read as not paused.

## 9. Background and picture in picture

### Android

- Parent: `MonitorService` with type `mediaPlayback` from first live frame to session end. Baby: same service with types `camera` and `microphone`, started while the app is in front and after both permissions are granted (Android refuses it otherwise, **checked**). Both hold a partial wake lock and a Wi-Fi lock.
- Floating window: `PipController.kt` (in `config/`). The window is always portrait `9:16`. `setAutoEnterEnabled` on Android 12 and later, `onUserLeaveHint` before that. Flutter draws the window, so the rim is a Flutter widget. While in the window, build only video and rim.
- `setScreenBrightness` uses at least `0.01`. Null gives the system brightness back.
- Flutter keeps drawing in the window because the activity is paused, not stopped. **unproven**, check first.
- The parent page attaches once per remote track after the first frame, and only again when the track id changes.

### iPhone

- Background mode `audio`. The audio session category while watching is `playback` with mode `default`, so sound works with the silent switch on and while locked. Set it with `Helper.setAppleAudioConfiguration`, and check again after the first remote track, because `flutter_webrtc` may change it.
- Muting sets the remote track volume to 0. Do not disable the track or stop audio: a silent but running audio unit keeps the app alive in the background.
- Floating window: `PipController.swift` (in `config/`), Apple's video call API (iOS 15). The window size is `1080x1920`. The picture fills the window. The window shows a native `FlutterRTCVideoPlatformView` (`AVSampleBufferDisplayLayer`, the layer type Apple names for remote video, **checked**) fed by the remote track. `sourceView` is the Flutter view controller's view, and it must already be in a window. Attach runs on the main thread. The same track with a living controller only updates auto-enter. A new content controller is built for every real attach. The parent page attaches once per remote track after the first frame. The rim is a layer border, updated with `setPipRim` only when the rim changes.
- Screen brightness: save the owner's level only when no wish is active. On `willResignActive` restore that level. On `didBecomeActive` apply the wish again. Restore on engine detach too.
- Diagnostics: window supported, attached, possible, will start, started, stopped, failed with domain and code, and the audio category and mode when leaving the screen. A long press on the Settings title opens the diagnostics page. No visible hint.
- The window does not receive touches and cannot have our buttons. **checked**
- **unproven, highest risk in the project**: the window starts by itself when leaving the app, shows moving video, and keeps moving for 30 min. That is why Phase 1 ends with a test on real phones.

If the iPhone window is blank or frozen, try in this order and record the result in `docs/mobile/PIP_NOTES.md`:

1. Confirm the audio session is active with category `playback` before leaving the app.
2. Confirm frames reach the view in the background (count them and log every 5 s).
3. Prefer VP8 so decoding does not depend on the hardware decoder.
4. Create the controller only after the source view is in a window and the first frame has arrived.
5. Replace `FlutterRTCVideoPlatformView` with an own view whose `layerClass` is `AVSampleBufferDisplayLayer`.
6. Add `voip` to `UIBackgroundModes`.

If all fail, stop and report. Do not replace the feature with something else.

### Sounds

`chime.wav`, `battery.wav`, played by `nunu_native`, not by a package, so nothing else changes the audio session. Android: `MediaPlayer` with `USAGE_NOTIFICATION`. iPhone: `AVAudioPlayer`, without calling `setCategory` or `setActive(false)`.

## 10. nunu_native: Dart API

One method channel `nunu/native`, one event channel `nunu/native/events`. This contract is created in Phase 1 with every method present; later phases fill in the native side without changing signatures.

```dart
enum MonitorRole { baby, parent }

enum NunuSound { chime, battery }

enum PipRim { quiet, crying, lost, none }

sealed class NativeEvent {}

final class PipChanged extends NativeEvent { final bool active; }
final class PipFailed extends NativeEvent { final String reason; }
final class BatteryChanged extends NativeEvent { final double? level; final bool charging; }
final class LumaMeasured extends NativeEvent { final double mean; }
final class MotionMeasured extends NativeEvent { final double share; }
final class LoudnessMeasured extends NativeEvent { final double level; }
final class CryMeasured extends NativeEvent { final double score; }
final class CryDetectorUnavailable extends NativeEvent {}
final class CameraFramesStopped extends NativeEvent {}
final class MicSamplesStopped extends NativeEvent {}

abstract interface class NunuNative {
  Stream<NativeEvent> get events;

  Future<bool> isPipSupported();
  Future<bool> attachPip({required String remoteTrackId, required bool autoEnter});
  Future<void> setPipAutoEnter(bool enabled);
  Future<void> setPipRim(PipRim rim);
  Future<void> detachPip();

  Future<void> startService({required MonitorRole role, required String title});
  Future<void> stopService();

  Future<void> startAnalysis({required String videoTrackId, required String audioTrackId});
  Future<void> stopAnalysis();
  Future<void> setNightProcessing(bool enabled);
  Future<bool> setNightExposure(bool enabled);
  Future<bool> isTorchAdjustable();
  Future<bool> setTorchLevel(double level);

  Future<void> play(NunuSound sound);

  Future<void> setKeepScreenOn(bool enabled);
  Future<void> setScreenBrightness(double? value);
  Future<void> watchBattery(bool enabled);
  Future<void> openAppSettings();
}
```

`setNightExposure(true)` changes the running camera to 10 fps on the same track. `setNightExposure(false)` leaves the camera at 24 fps and night processing goes on. `setScreenBrightness(null)` returns control to the system. Both screen calls must be undone when `/baby` or Live closes, also after an error.

`isTorchAdjustable()` is true when the back wide-angle camera has a torch, even before the capture session has started. On Android it is true only on API 35 or later, when the camera in use, or the back camera before it opens, has a flash and `FLASH_TORCH_STRENGTH_MAX_LEVEL` is above 1. `setTorchLevel` 0 turns the flash off. Above 0 is a share of the maximum on iPhone, and on such an Android phone `FLASH_STRENGTH_LEVEL` with `FLASH_MODE_TORCH`, mapping 0.05..1 to 1..max. Other Android phones stay full on. When it is false and the phone has a flash, the screen lamp stays off. When the phone has no flash, the screen lamp follows the whole bar. A flash that refuses to turn on stays off and does not fall back to the lamp. After a night change the last wished flash level is set again.

## 11. Security

| Threat | Handling |
|---|---|
| Someone on the same Wi-Fi watches | accepted by the owner and stated on the Privacy screen; the baby phone always shows how many phones watch |
| Web page in a browser on the network connects | `Origin` header and missing subprotocol are refused |
| Connection from outside the network | only private and link-local remote addresses |
| Hostile QR code | strict parse, private addresses only |
| Flooding | socket, size and rate limits in section 4 and 6 |
| Setup messages are readable on the Wi-Fi | setup uses plain `ws://`. Someone who controls the network could place themselves in the middle. Same exposure as the accepted "anyone on the Wi-Fi can connect". Media itself is always encrypted by WebRTC |
| Logs | never log SDP, addresses, ids or names in release builds |
| Backup | Android backup is off; settings hold only preferences |

Do not set `usesCleartextTraffic` or `NSAllowsArbitraryLoads`. Dart sockets do not need them.
