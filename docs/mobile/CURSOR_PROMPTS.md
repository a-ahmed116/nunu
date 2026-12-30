# Cursor prompts

One prompt is one request. Paste each whole, in agent mode, with the repository root open. Order and dependencies are in `PLAN.md`.

## 1. Foundation and floating window

```
Read mobile/AGENTS.md, then all documents it lists. Carry out Phase 1 of docs/mobile/PLAN.md completely, on a new branch mobile-app from master.

Copy the files in docs/mobile/config as they are; the Android ones were compiled, the Swift one was not. Do not upgrade packages or change SDK levels: the reasons are under "Traps already found" in PLATFORM.md.

You may push mobile-app and start the "Mobile iOS" workflow with gh, within the run limit. Work through all nine steps without waiting for me. Run only the commands in the phase's Tests block plus the builds the steps name.

Finish with the report from AGENTS.md, the APK path, the workflow run link, and the Gate A list from docs/mobile/DEVICE_TESTS.md.
```

## 1B. Only if the iPhone floating window failed

Fill in the two parts in brackets.

```
Read mobile/AGENTS.md and docs/mobile/ARCHITECTURE.md section 9. On branch mobile-app the iPhone floating window failed on a real iPhone at Gate A.

What I saw: [which of A2, A3, A6 failed, and what the window showed]
Diagnostics log: [paste]

First explain the cause from the log and the code of flutter_webrtc 1.8.0 in the pub cache. Then go through the six steps for a blank or frozen window in section 9, in order. Because each try costs me an install by hand, put a switch for every applicable variant on the spike screen, so that one build lets me test all of them, and log which one is active.

Record the attempts in docs/mobile/PIP_NOTES.md. Push, get the "Mobile iOS" workflow green in at most 5 runs, then build one ipa. Tell me exactly which variants to try and what to report back. Do not start any other phase.
```

## 2A, 2B, 2C: three requests at the same time

Before starting, create the three working folders once, from the repository root:

```bash
git worktree add ../nunu-ui -b mobile-ui mobile-app
git worktree add ../nunu-core -b mobile-core mobile-app
git worktree add ../nunu-native -b mobile-native mobile-app
```

Open each folder in its own Cursor window.

### 2A, in `nunu-ui`

```
Read mobile/AGENTS.md, then all documents it lists, then docs/mobile/design/metrics-live.md and metrics-screens.md. Carry out Phase 2A of docs/mobile/PLAN.md completely on the current branch mobile-ui.

The approved pictures in docs/mobile/design/screens are the target. Build natively; do not convert the HTML. Look at each picture before you build its screen. After each round of the comparison script, open every comparison sheet, list the differences you see, and fix them. Do at least three full rounds and do not stop while a visible difference remains.

Stay inside the folders the phase allows. Two other agents are working on the session logic and the native code at the same time. Push only mobile-ui. Work without waiting for me and finish with the report from AGENTS.md.
```

### 2B, in `nunu-core`

```
Read mobile/AGENTS.md, then all documents it lists. Carry out Phase 2B of docs/mobile/PLAN.md completely on the current branch mobile-core.

ARCHITECTURE.md sections 3 to 9 and 11 are exact: names, limits, times and refusal rules. The web version has the same behaviour; when a detail is unclear, read app/core/peer.ts, app/core/watchdog.ts, app/core/batteryAlerts.ts and shared/peerProtocol.ts in the repository root. The documents win over the web code, and the web version's server, light levels and charger rules do not apply.

Stay inside the folders the phase allows. Two other agents are working on the screens and the native code at the same time. Push only mobile-core. Work without waiting for me and finish with the report from AGENTS.md, including the table that maps each rule to its file.
```

### 2C, in `nunu-native`

```
Read mobile/AGENTS.md, then all documents it lists. Carry out Phase 2C of docs/mobile/PLAN.md completely on the current branch mobile-native.

Before writing, read these in the pub cache for flutter_webrtc 1.8.0: LocalVideoTrack.java, LocalAudioTrack.java, VideoProcessingAdapter.h and .m, LocalVideoTrack.h, LocalAudioTrack.h, AudioProcessingAdapter.h, CameraUtils on both systems. Follow the frame ownership rules in ARCHITECTURE.md section 8 exactly; breaking them crashes the camera thread.

Stay inside packages/nunu_native and the one line in the spike screen. Two other agents are working on the screens and the session logic at the same time. Push only mobile-native. You may start the "Mobile iOS" workflow within the run limit. Work without waiting for me and finish with the report from AGENTS.md. Do not claim anything about picture quality in a dark room; that is tested on real phones.
```

## 3. Connect everything

Only after Gate A passed and all three reports are in. Work in the main folder on `mobile-app`.

```
Read mobile/AGENTS.md, then all documents it lists. Gate A passed. Carry out Phase 3 of docs/mobile/PLAN.md completely on branch mobile-app, starting with merging mobile-core, mobile-native and mobile-ui.

Notes from the three reports: [paste "differences from the documents" from each]
Gate A notes: [paste, or "none"]

Go through every screen and state in PRODUCT.md and check that it can be reached in the running app, that its data comes from its Bloc, and that everything it switches on is switched off again when it closes. You may push mobile-app and start the "Mobile iOS" workflow within the run limit.

Work without waiting for me. Finish with the report from AGENTS.md, the APK path, the workflow run link, and the Gate B list from docs/mobile/DEVICE_TESTS.md. Separate clearly what you saw working from what only a real phone can show.
```

## 4. Fixes and release

```
Read mobile/AGENTS.md, then all documents it lists. Carry out Phase 4 of docs/mobile/PLAN.md on branch mobile-app.

Gate B results: [paste the table with your notes]
Diagnostics log: [paste]

Find the cause of each failure before changing anything. Work without waiting for me. Finish with a table: problem, cause, fix, how it was checked, and whether I must test it again on a phone.
```

## Reviewing between requests

After each report, ask Claude Code to review the branch before the next request. It returns a list of fixes that goes into the next prompt, so a mistake in one phase does not cost a request of its own.
