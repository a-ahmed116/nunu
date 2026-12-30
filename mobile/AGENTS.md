# Nunu mobile: rules for coding agents

Flutter app for Android and iPhone in this folder. The web app in the repository root is a separate product; do not change it unless a step says so.

## Read before working

1. `docs/mobile/PRODUCT.md`: what it does. Items marked **[owner]** are final.
2. `docs/mobile/ARCHITECTURE.md`: how it works, protocol, numbers, native API.
3. `docs/mobile/PLATFORM.md`: configuration, versions and known traps.
4. `docs/mobile/DESIGN.md`: look, sizes, copy, screenshot check.
5. `docs/mobile/PLAN.md`: your phase, its limits and its tests.

If two documents disagree, the order above decides. Report the conflict.

## Always

- No comments in code: no explanations, banners, doc comments or commented-out code. Use clear names. The first line of `Package.swift` is required by Swift and stays.
- Search for an existing widget, helper or model before writing one. Extend it instead of copying.
- Bloc → Repository → DataSource. Blocs never touch plugins, sockets or storage.
- `freezed` for models, events and states. `get_it` for wiring. `go_router` with constants from `route_names.dart`.
- All text through the `.arb` files, Arabic and English together. No text that is not in the documents.
- `EdgeInsetsDirectional` and friends, never left and right. Colours and text styles only from `lib/core/theme/`.
- Every value from another phone, a QR code or the network is untrusted: check type, length and range, and drop what does not fit.
- Never log addresses, ids, names or SDP in release builds.
- Release every timer, stream, socket, track, camera, lock and service you start, also on errors.
- Exact package versions as given. No new package, no `dependency_overrides`, no change of target or compile SDK without stopping to report.
- No analytics, no crash service, no internet request of any kind.
- No secrets, keys or certificates in the repository.

## Testing

- Run exactly the commands in your phase's Tests block. No full suite, no extra tools.
- Test the behaviour, with exact results. Fake only the edges: WebRTC, Bonjour, the native plugin, the clock.
- Never delete, skip or loosen a failing test to get past it.
- `pump(duration)`, not `pumpAndSettle`, while the rim is moving.
- iPhone code cannot be compiled here. It counts as built only when the `Mobile iOS` workflow is green. Mac minutes are limited: fix every error from a run before starting the next.

## Working alone

You run for a long time without anyone answering. Make the sensible choice, note it and continue. Stop only when a step says stop, when an **[owner]** rule cannot be met, or when something outside `mobile/` and the listed files would have to change.

Work only on your phase's branch. Never merge into or push to `master`. Never force-push.

## Report

End with a short report: what was built, commands run with their real results, what was not run or not proven and why, choices you made, differences from the documents, and what the owner must do next. Never state a result you did not see.
