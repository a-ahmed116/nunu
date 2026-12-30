# Cursor: tasks and rules

- Part 1 is for the owner: what to send and when.
- Parts 2 and 3 are for Cursor.

---

## Part 1: what to send

| Step | Where | What | Parallel |
|---|---|---|---|
| 1 | folder `nunu` | TASK 1 | no, alone |
| 2 | Claude Code | review of branch `mobile-app` | - |
| 3 | folders `nunu-ui`, `nunu-core`, `nunu-native` | TASK 2A, TASK 2B, TASK 2C, one in each | yes, all three |
| 4 | your phones | Gate A in `DEVICE_TESTS.md`, can run during step 3 | - |
| 5 | folder `nunu` | TASK 1B, only if the iPhone window failed | no |
| 6 | Claude Code | review of the three branches | - |
| 7 | folder `nunu` | TASK 3, after Gate A passed and 2A, 2B and 2C are finished | no |
| 8 | your phones | Gate B | - |
| 9 | folder `nunu` | TASK 4 | no |

Message, with the task name changed each time:

```
Read docs/mobile/CURSOR_PROMPTS.md. Follow Part 2 and carry out TASK 1 from Part 3 completely.
```

Add your notes under the message for these tasks:

| Task | Notes to add |
|---|---|
| 1B | which of A2, A3, A6 failed, what the window showed, the diagnostics log |
| 3 | "differences from the documents" of the three reports, Gate A notes |
| 4 | the Gate B table with your notes, the diagnostics log |

Before step 3, once, from the `nunu` folder:

```bash
git worktree add ../nunu-ui -b mobile-ui mobile-app
git worktree add ../nunu-core -b mobile-core mobile-app
git worktree add ../nunu-native -b mobile-native mobile-app
```

---

## Part 2: rules

Part 1 is for the owner; do not carry it out. Do only the TASK named in the message. `mobile/AGENTS.md` and the documents it lists apply in full. If the message also contains general rules, this file, `mobile/AGENTS.md` and `docs/mobile` win over them.

### This project

- Requested by the owner: commits and pushes on the task's own branch, the `flutter build` commands, emulator runs, screenshots, and "Mobile iOS" workflow runs named in `PLAN.md`. Never push to `master`. Never force-push.
- Write and run exactly the phase's Tests block, nothing less and nothing more.
- Gradle builds, pub downloads and Mac workflow runs can be silent for more than 10 minutes. Allow them up to 40 minutes.
- Only `docs/mobile/PIP_NOTES.md` may be created or changed in the docs. Report any other needed change.
- Do not create worktrees. If this folder already is one, that is intended.

### Subagents

These rules replace any general rule that makes subagents read-only or forbids `/multitask`.

- Subagents may write code only in TASK 2A, 2B and 2C, after the main agent has finished and committed the shared parts. At most 3 at a time.
- Each subagent gets its own list of files, and no file is on two lists. Shared files (theme, core widgets, `.arb`, router, injection, `pubspec.yaml`, state classes) are changed only by the main agent.
- TASK 2A: the main agent builds the shared widgets and the rim first, then one subagent per screen group.
- TASK 2B: subagents write only the separate pure rules (battery alerts, alert limits, cry, movement, waking, night, night log, timer) and their tests. The main agent writes discovery, server, peer link and Blocs.
- TASK 2C: the main agent fixes the shared names, numbers and structure, then one subagent for Android and one for iPhone.
- Each subagent prompt names the documents and sections to read and the exact files to write. Subagents never commit, push, start builds or start other subagents.
- The main agent reads every line they return, runs the tests, does all visual comparison itself, and commits.
- In TASK 1, 1B, 3 and 4, subagents only read and search.

### Flutter

- Strings: `.arb` files (`app_en.arb`, `app_ar.arb`) and `flutter gen-l10n`. No hardcoded user-facing text.
- Theme: `Theme.of(context)` and the tokens in `lib/core/theme` (`AppColors`, `AppSpacing`, `AppTextStyles`). No inline hex and no raw `TextStyle` outside theme files.
- State: Bloc → Repository → DataSource. A Bloc never touches plugins, sockets or storage. Sealed events and states, explicit states for waiting, success and error.
- State completeness: every part that waits for something shows its waiting, success and error state. A retry shows the waiting state first, never the old error while the retry runs.
- Structure: `features/<name>/{data,domain,presentation}/`. Routing: `go_router`, paths as constants in `route_names.dart`.
- Error keys go through `localizeError(l10n, key)` before display. Never show raw Bloc error strings.
- RTL: `EdgeInsetsDirectional` with start and end, never left and right.
- Enums: `factory Enum.fromValue()` on the enum, no outside parsing function.
- Overlays: bottom sheets for actions and choices.
- Typography: readable size and strong contrast. No `Colors.grey` or low opacity on primary or actionable text, except where the design gives an exact value. Use the theme text styles.
- A widget used in more than one place gets its own file: `core/widgets/` across features, the feature's `widgets/` otherwise. Look for an existing one first.
- Packages: `freezed` for models, events and states; `json_serializable` for `toJson` and `fromJson`, never hand-written parsing, with range checks after it; `get_it` for wiring through `getIt<T>()`, no manual singletons; `shared_preferences` for preferences.
- Android manifest: `android:allowBackup="false"` and `android:fullBackupContent="false"`.
- New screen or route: constant in `route_names.dart`, `go_router` entry, strings in both `.arb` files, `gen-l10n`.
- New `freezed` or `json_serializable` model: run `build_runner`. Generated files stay out of git, as `PLATFORM.md` says.
- `flutter analyze` with zero issues.

Not used in this app, do not add: `dio`, `flutter_secure_storage`, `cached_network_image`, shimmer skeletons, the standard `AppBar`, pagination.

### Flutter tests

- Finish all edits for a step before running `flutter test`, and pass every file of that run in one command.
- Limit hangs: `--timeout 60s` per test and the shell `timeout` around the command. A hang is a failure with a cause, not a wait.
- Never `pumpAndSettle` while an animation loops; use `pump(duration)`. Never await `bloc.close()` while a `BlocBuilder` or `BlocConsumer` is still mounted.
- No `flutter clean`, no reinstalls.
- Never delete or skip a failing test.

---

## Part 3: tasks

### TASK 1: Foundation and floating window

Read mobile/AGENTS.md, then all documents it lists. Carry out Phase 1 of docs/mobile/PLAN.md completely, on a new branch mobile-app from master.

Copy the files in docs/mobile/config as they are; the Android ones were compiled, the Swift one was not. Do not upgrade packages or change SDK levels: the reasons are under "Traps already found" in PLATFORM.md.

You may push mobile-app and start the "Mobile iOS" workflow with gh, within the run limit. Work through all nine steps without waiting for me. Run only the commands in the phase's Tests block plus the builds the steps name.

Finish with the report from AGENTS.md, the APK path, the workflow run link, and the Gate A list from docs/mobile/DEVICE_TESTS.md.

### TASK 1B: Only if the iPhone floating window failed

Read mobile/AGENTS.md and docs/mobile/ARCHITECTURE.md section 9. On branch mobile-app the iPhone floating window failed on a real iPhone at Gate A.

What I saw: in the owner's message
Diagnostics log: in the owner's message

First explain the cause from the log and the code of flutter_webrtc 1.8.0 in the pub cache. Then go through the six steps for a blank or frozen window in section 9, in order. Because each try costs me an install by hand, put a switch for every applicable variant on the spike screen, so that one build lets me test all of them, and log which one is active.

Record the attempts in docs/mobile/PIP_NOTES.md. Push, get the "Mobile iOS" workflow green in at most 5 runs, then build one ipa. Tell me exactly which variants to try and what to report back. Do not start any other phase.

### TASK 2A: Screens

Read mobile/AGENTS.md, then all documents it lists, then docs/mobile/design/metrics-live.md and metrics-screens.md. Carry out Phase 2A of docs/mobile/PLAN.md completely on the current branch mobile-ui.

The approved pictures in docs/mobile/design/screens are the target. Build natively; do not convert the HTML. Look at each picture before you build its screen. After each round of the comparison script, open every comparison sheet, list the differences you see, and fix them. Do at least three full rounds and do not stop while a visible difference remains.

Stay inside the folders the phase allows. Two other agents are working on the session logic and the native code at the same time. Push only mobile-ui. Work without waiting for me and finish with the report from AGENTS.md.

### TASK 2B: Session logic

Read mobile/AGENTS.md, then all documents it lists. Carry out Phase 2B of docs/mobile/PLAN.md completely on the current branch mobile-core.

ARCHITECTURE.md sections 3 to 9 and 11 are exact: names, limits, times and refusal rules. The web version has the same behaviour; when a detail is unclear, read app/core/peer.ts, app/core/watchdog.ts, app/core/batteryAlerts.ts and shared/peerProtocol.ts in the repository root. The documents win over the web code, and the web version's server, light levels and charger rules do not apply.

Stay inside the folders the phase allows. Two other agents are working on the screens and the native code at the same time. Push only mobile-core. Work without waiting for me and finish with the report from AGENTS.md, including the table that maps each rule to its file.

### TASK 2C: Camera, sound and detection

Read mobile/AGENTS.md, then all documents it lists. Carry out Phase 2C of docs/mobile/PLAN.md completely on the current branch mobile-native.

Before writing, read these in the pub cache for flutter_webrtc 1.8.0: LocalVideoTrack.java, LocalAudioTrack.java, VideoProcessingAdapter.h and .m, LocalVideoTrack.h, LocalAudioTrack.h, AudioProcessingAdapter.h, CameraUtils on both systems. Follow the frame ownership rules in ARCHITECTURE.md section 8 exactly; breaking them crashes the camera thread.

Stay inside packages/nunu_native and the one line in the spike screen. Two other agents are working on the screens and the session logic at the same time. Push only mobile-native. You may start the "Mobile iOS" workflow within the run limit. Work without waiting for me and finish with the report from AGENTS.md. Do not claim anything about picture quality in a dark room; that is tested on real phones.

### TASK 3: Connect everything

Read mobile/AGENTS.md, then all documents it lists. Gate A passed. Carry out Phase 3 of docs/mobile/PLAN.md completely on branch mobile-app, starting with merging mobile-core, mobile-native and mobile-ui.

Notes from the three reports: in the owner's message
Gate A notes: in the owner's message

Go through every screen and state in PRODUCT.md and check that it can be reached in the running app, that its data comes from its Bloc, and that everything it switches on is switched off again when it closes. You may push mobile-app and start the "Mobile iOS" workflow within the run limit.

Work without waiting for me. Finish with the report from AGENTS.md, the APK path, the workflow run link, and the Gate B list from docs/mobile/DEVICE_TESTS.md. Separate clearly what you saw working from what only a real phone can show.

### TASK 4: Fixes and release

Read mobile/AGENTS.md, then all documents it lists. Carry out Phase 4 of docs/mobile/PLAN.md on branch mobile-app.

Gate B results: in the owner's message
Diagnostics log: in the owner's message

Find the cause of each failure before changing anything. Work without waiting for me. Finish with a table: problem, cause, fix, how it was checked, and whether I must test it again on a phone.
