# Nunu

Baby monitor. The Flutter app is in `mobile/`, its docs start at `docs/mobile/README.md`. The older web app is in `app/`, `worker/` and `shared/`. This repo is public: no names, addresses, device ids, local paths or keys in code, docs or commit messages.

## Deploy the mobile app

Running the iPhone build with `kind=ipa` on `mobile-app` **is the release**: once the laptop is set up, the new version installs on the iPhones without anyone pressing anything. Use `kind=compile` to only check that it builds.

Always deliver iPhone and Android together, from the same commit.

### 1. Prepare

1. All work is merged into `mobile-app`.
2. Raise the build number in `mobile/pubspec.yaml` (`1.0.0+9` to `1.0.0+10`). Without a higher number the phones ignore the build.
3. In `mobile/`: `dart run build_runner build --delete-conflicting-outputs`, then `flutter analyze` and `flutter test`. A release is the one time the full test suite runs.
4. Commit, scan for secrets, push `mobile-app`, and wait for the "Mobile check" workflow to pass.

### 2. iPhone

```bash
gh workflow run mobile-ios.yml --ref mobile-app -f kind=ipa
gh run list --workflow mobile-ios.yml -L 1
gh run watch <run id> --exit-status
```

It takes about 10 minutes. The result is the unsigned artifact `Nunu-ipa`, kept for 3 days. Keep the artifact name, the file name `Nunu.ipa` and the branch: the laptop looks for exactly these.

From there it is automatic:

1. `tools/sidelight-feed/nunu_feed.py` on the always-on laptop checks GitHub every 3 minutes, verifies the build and offers it at `https://127.0.0.1:8443/source.json`, which only the laptop can open.
2. It restarts Sidelight, which reads that link about a minute later, signs the app and installs it over Wi-Fi. It waits while Nunu is in use or the iPhone is away.

On the laptop:

| Need | Command |
|---|---|
| First setup, or after changing the script | `/usr/bin/python3 <path to new nunu_feed.py> setup` |
| State and last messages | `python3 ~/.local/share/nunu-feed/nunu_feed.py status` |
| Undo everything | `python3 ~/.local/share/nunu-feed/nunu_feed.py remove` |

Setup needs a fine-grained GitHub token with only Actions: Read-only on this repo. The user creates it and types it on the laptop, never in a chat. Each iPhone needs the link added once in Sidelight, with the Apple account that already signs Nunu.

To install by hand instead: `gh run download <run id> -n Nunu-ipa`, then drop `Nunu.ipa` on the Sidelight window.

### 3. Android

In `mobile/`:

```bash
flutter build apk --release --split-per-abi --target-platform android-arm64,android-x64 --dart-define=NUNU_DIAGNOSTICS=true
```

Send `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` to the user, who installs it by hand over the old version. Build it on the same computer every time: it is signed with that computer's debug key, and Android refuses an update signed with another one.

### 4. Check before reporting

- Both files have the new build number and come from the same commit.
- The Android file has the same signer as the previous one and starts.
- Say what was not tried on a real phone.

`npm run deploy` belongs to the old web app and does not release the mobile app.
