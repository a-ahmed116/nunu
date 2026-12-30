# iPhone builds without a Mac

Two ways to build, same result: an unsigned `Nunu.ipa`. SideStore signs it with your own Apple ID when it installs it.

## Free limits

| Service | Free each month | What that gives |
|---|---|---|
| Codemagic, personal account | 500 minutes on Mac M2 ([docs](https://docs.codemagic.io/billing/pricing/)) | the larger allowance |
| GitHub Actions, private repository | $12 of compute ([docs](https://docs.github.com/en/billing/concepts/product-billing/github-actions)) | much less on a Mac, since Mac minutes cost about ten times Linux ones |

GitHub is easier for Cursor because it can start and read a run by itself. Use it for compile checks. When GitHub's allowance runs low, use Codemagic. GitHub stops builds at the limit unless you have set a spending budget, so there is no surprise bill by default.

## Build with GitHub

1. Push the branch.
2. GitHub, Actions, "Mobile iOS", Run workflow, choose the branch and `ipa`.
3. When it is green, download `Nunu-ipa` at the bottom of the run page. It is kept for 3 days.

A workflow can be started by hand only once its file exists on the default branch, so both workflow files go to `master` before the first Cursor request.

From a terminal:

```bash
gh workflow run mobile-ios.yml --ref <branch> -f kind=compile
gh run list --workflow mobile-ios.yml --limit 1
gh run watch <run id> --exit-status
gh run view <run id> --log-failed
gh run download <run id> -n Nunu-ipa
```

## Build with Codemagic

1. Sign in at codemagic.io with GitHub, on a personal account (teams do not get the free minutes).
2. Add the `nunu` repository. It finds `codemagic.yaml`.
3. Start "Nunu unsigned IPA" on the branch, then download `Nunu.ipa`.

## Install with SideStore

One-time setup, from the [SideStore guide](https://docs.sidestore.io/docs/installation/prerequisites): an iPhone on iOS 15 or later with a passcode, a computer once (Linux works), your Apple ID, and the on-device VPN app the guide names.

Each time:

1. Turn the VPN on.
2. Save `Nunu.ipa` to Files on the iPhone.
3. SideStore, My Apps, plus, pick the file.
4. Turn the VPN off before testing Nunu, so it cannot affect local network traffic.
5. First run: allow Local Network, then camera and microphone.

Limits of a free Apple ID: 3 apps at a time including SideStore, 10 app ids a week ([SideStore FAQ](https://docs.sidestore.io/docs/faq)), and the app must be refreshed in SideStore every 7 days or it stops opening. Always install over the existing app. The app id never changes, so it uses one of the 10.

## Finding errors on the iPhone

There is no attached debugger. In builds made with `--dart-define=NUNU_DIAGNOSTICS=true` a long press on the Settings title opens a plain diagnostics screen: link state, candidate types, audio session category, floating window state, frames shown in the window, and the last 200 log lines with a copy button. Addresses, ids and names are left out. The workflow passes this define for `ipa` builds until Phase 4 removes it.
