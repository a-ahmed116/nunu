# Baby monitor implementation plan

Dec 24, 2026 · @Amr

How to build Nunu (نونو, “little baby” in everyday Arabic), the monitor described in Doc as one React web app on the Cloudflare Workers free plan. The free plan covers the app comfortably, because video and sound never pass through Cloudflare: the server only introduces phones and sends notifications.

## Stack

One repository, one Cloudflare Worker: it serves the built React app as static files and runs a single Durable Object class that introduces phones and sends notifications.

| Layer | Choice | Why |
| --- | --- | --- |
| App | React + TypeScript, built with Vite | Direct use of browser APIs; plain static output |
| Routing and state | React Router (a handful of screens); Zustand for session state | Small, no server rendering needed |
| Styling | CSS Modules with logical properties (`margin-inline-start`, etc.) | Right-to-left Arabic works with no duplicate styles |
| Offline and install | `vite-plugin-pwa` with a custom service worker (Workbox for caching, own code for push) | Opens without internet; push needs our own handler |
| Languages | Own JSON dictionaries (ar, en) and a tiny `t()` helper; `dir` set on `<html>` | Two languages don’t need an i18n library |
| Live video and sound | Browser WebRTC, no library | Two peers on one Wi-Fi; a library adds nothing |
| Crying detection | MediaPipe Audio Classifier (YAMNet model, “Baby cry” class), run in a Web Worker | Runs offline in the browser, no server |
| Movement detection | Own frame-difference code on a 64×48 grayscale frame, in a Web Worker | Cheap enough to run several times a second |
| QR codes | `qrcode` to draw; native `BarcodeDetector` where available, `zxing-wasm` as fallback | iPhone Safari has no built-in barcode detector |
| Server | Cloudflare Worker + one Durable Object class (`Room`), WebSocket Hibernation API | Free plan; stays idle between messages |
| Notifications | Web Push with VAPID keys, encrypted with the Workers Web Crypto API | No third-party push service or account |
| Connection helper | `stun.cloudflare.com` (free) | Helps phones find a direct path; no relay server |
| Tests | Vitest (unit), Playwright with fake camera (end to end), Impeccable detector (design) | Runs in CI on every change |
| Design | Impeccable skill in Claude Code | See UI and UX |

## Free plan capacity

The Workers free plan supports about 8,000 monitoring sessions a day with a wide safety margin, and the app keeps working even if a limit is reached. The binding limit is Durable Object running time; everything else has far more room.

One session = one baby phone + one parent phone, about 2 hours, with 10 alerts. Estimates are deliberately pessimistic.

| Free plan limit | Free amount per day | Used per session | Sessions per day |
| --- | --- | --- | --- |
| Static files (the app itself) | Unlimited ([source](https://developers.cloudflare.com/workers/static-assets/billing-and-limitations/)) | \~40 files on first load, then cached | Unlimited |
| Worker requests | 100,000 ([source](https://developers.cloudflare.com/workers/platform/limits/)) | \~4 (2 WebSocket connections + 2 reconnects) | \~25,000 |
| Durable Object requests | 100,000 ([source](https://developers.cloudflare.com/durable-objects/platform/pricing/)) | \~5 (4 connections + \~30 incoming messages at 20 to 1) | \~20,000 |
| Durable Object running time | 13,000 GB-s | \~1.5 GB-s (about 12 s awake at 128 MB) | \~8,600 |
| Database rows written | 100,000 | 0 (nothing stored) | Unlimited |
| CPU per request | 10 ms (Worker), 30 s (Durable Object) | Under 2 ms; push encryption runs in the Durable Object | Not a limit |
| STUN | Free and unlimited ([source](https://developers.cloudflare.com/realtime/turn/faq/)) | A few lookups | Unlimited |

**How the design stays within it:**

- Static files are served without running the Worker, so page loads cost nothing.
- WebSockets use the Hibernation API: an idle room costs no running time ([source](https://developers.cloudflare.com/durable-objects/platform/pricing/)).
- Keep-alive pings are answered by Cloudflare’s auto-response, which is free and doesn’t wake the room.
- Phones send connection details in one message each (offer, answer) instead of trickling many small ones.
- Server messages to phones are free; only incoming messages count, at 20 to 1.
- Nothing is written to storage, so the 100,000-row limit never applies.
- Alerts wait 60 s before repeating, which caps notifications per session.

**If a limit is hit:** limits reset at 00:00 UTC (02:00 in Cairo). Phones already connected keep streaming, because video and sound go phone to phone; chimes and spoken alerts keep working inside the stream. Only new connections and notifications pause, and the app says so. A daily scheduled job (Cron Trigger, free) reads the account’s usage from Cloudflare’s analytics API and logs a warning at 70%, so there’s time to move to the $5-a-month paid plan before it matters.

## Architecture

Three pieces, and only the first two ever touch video or sound.

| Piece | Runs | Does | Never does |
| --- | --- | --- | --- |
| Baby phone | React app in the browser | Camera and mic, crying and movement detection, mixes chimes and spoken alerts into the sound it sends, dark screen | Store or upload video |
| Parent phone | React app in the browser (Safari tab or installed app on iPhone) | Plays live video and sound, floating window, event list, notification subscription | Detection |
| Cloudflare Worker | Edge server | Serves the app files; groups phones by network; passes connect requests, codes, offer and answer; sends notifications | See video or sound, store anything |

**A session, step by step:**

1. Both phones open a WebSocket to `/api/ws`. The Worker reads the phone’s public address and sends it to the `Room` object for that network.
2. The room lists every phone in it to every other phone, live.
3. The parent taps Connect; the room creates a 4-digit code and sends it to both phones; the baby phone taps Accept.
4. The phones exchange one offer and one answer through the room, then connect directly over Wi-Fi (WebRTC, encrypted).
5. During the session, the WebSocket stays open but idle. The baby phone sends an `alert` message when it detects something; the room sends a push notification to parents whose app is in the background.
6. Closing either app closes its WebSocket; the room drops it from the list and holds nothing afterwards.

## Backend

One Worker file and one Durable Object class, about 600 lines of TypeScript in total, with no database.

**Worker routes:**

| Route | Does |
| --- | --- |
| `GET /api/ws` | Upgrades to a WebSocket and forwards it to the `Room` for this network |
| `GET /api/ws?qr=<token>` | Same, but to the room named by a QR token (for phones on different public addresses) |
| `POST /api/qr` | Creates a QR token: 128 random bits, valid 5 minutes |
| Everything else | Static app files, served without running the Worker |

**Network key:** the phone’s IPv4 address, or the first 64 bits of its IPv6 address (one home network), from the `CF-Connecting-IP` header. It’s hashed with a secret (HMAC-SHA-256) before use, so room names don’t reveal addresses.

**Room object:** one per network, created on demand. Each WebSocket carries a small attachment (peer id, role, display name, language, push subscription, visible or hidden) that survives hibernation, so the room keeps no other state. Pings use `setWebSocketAutoResponse` so they never wake it.

**Messages** (JSON, phone ↔ room):

| Message | From | Purpose |
| --- | --- | --- |
| `hello` | Phone | Role, name, language, optional push subscription |
| `peers` | Room | Current list of phones in the room, sent on every change |
| `connect` | Parent | Ask to connect to a baby phone |
| `code` | Room | The 4-digit code, sent to both phones |
| `accept` / `decline` | Baby | Answer the request; codes expire after 60 s |
| `offer` / `answer` | Phones | Connection details, one message each, passed through untouched |
| `visibility` | Parent | `visible` or `hidden`, so the room knows who needs a notification |
| `alert` | Baby | Crying, movement, waking or fault; room sends push to hidden parents |
| `bye` | Phone | Leaving |

**Limits enforced by the room:** 30 messages a minute per phone, 5 connect requests a minute, 10 phones per room, 64 KB per message, 1 pending code per baby phone. Anything over is dropped and the phone gets an error message.

**Push:** standard Web Push (RFC 8291 encryption, RFC 8292 VAPID signing) built on the Workers Web Crypto API, about 150 lines; no library needed. Sent with high urgency and a 60 s lifetime, so stale alerts are discarded. The VAPID private key is a Worker secret.

**Config:** `wrangler.jsonc` with the static assets folder, the `Room` binding (SQLite-backed, as the free plan requires), the daily usage cron, and secrets for the HMAC key and VAPID key.

## Frontend

The browser-specific work lives in plain TypeScript modules, kept apart from React, so each can be tested and swapped on its own. React screens only call them.

**Repository layout:**

```
/app            React app (Vite)
  /screens      Welcome, Role, Nearby, Code, Baby, Parent, Settings
  /ui           Shared components, from the design system
  /core         Plain TypeScript, no React
    signaling.ts   WebSocket to the room, reconnects, message types
    peer.ts        WebRTC connection, offer and answer, stats
    media.ts       Camera and mic, constraints, torch, exposure
    wake.ts        Screen-awake hold, re-request, battery checks
    audio.ts       Audio session mode, chime and voice mixing, playback
    detect/        Crying (MediaPipe) and movement workers
    pip.ts         Android floating window, iPhone beta pipeline
    push.ts        Notification permission and subscription
    i18n.ts        ar and en strings, direction, number format
  /sw            Service worker: caching and push
  /public        Voice clips (ar, en), fonts, model files, icons
/worker         Worker and Room object
/shared         Message types used by both sides
```

**How each hard feature is built:**

| Feature | Implementation |
| --- | --- |
| Screen stays on | `navigator.wakeLock.request('screen')`; request again on every `visibilitychange` to visible and on `release`; show a banner if refused |
| Charging check | Battery Status API where available (Android Chrome); otherwise skipped silently |
| iPhone silent switch | Set `navigator.audioSession.type = 'playback'` before any sound; on the baby phone use `'play-and-record'` while the mic is open |
| Chimes and voice into the stream | On the baby phone, Web Audio mixes the mic and the alert clips into one `MediaStreamAudioDestinationNode`, which is the audio track sent to parents. The parent hears alerts even in the floating window, with no parent-side code running |
| Crying detection | Mic audio goes to a Web Worker with the MediaPipe Audio Classifier; it scores the “Baby cry, infant cry” class each second, smoothed over 3 s, against the chosen sensitivity |
| Movement and waking | A Web Worker gets a 64×48 grayscale frame 4 times a second, measures changed pixels, and runs the waking rule (about 20 s of movement after 10 quiet minutes) |
| Android floating window | `video.requestPictureInPicture()` on the live video, from the Float button |
| iPhone floating window beta | Baby phone records 1 s chunks with `MediaRecorder` (fragmented MP4, H.264 and AAC) and sends them over a WebRTC data channel; the parent appends them to a `ManagedMediaSource` with `disableRemotePlayback = true`, then calls `requestPictureInPicture()`. A watchdog flags a frozen window after 5 s |
| Notifications | Service worker `push` handler shows the alert in the parent’s language; tapping it opens or focuses the monitor |
| Dark baby screen | Full-screen black layer with a 6 px dim dot that moves every 2 minutes; tap shows the preview for 10 s |
| Night mode | WebGL canvas over the parent video (`nightVision.ts`): median brightness sets the gain, frames blend except where something moves; `brightness()` filter without WebGL; `exposureCompensation` on the baby phone (Android) |
| Flash | `torch` constraint where `getCapabilities()` reports it; auto-off after 60 s |
| Arabic and English | `<html lang dir>` switched at runtime; all layout in logical CSS properties; IBM Plex Sans Arabic and IBM Plex Sans self-hosted |
| Offline | Service worker precaches the app shell, fonts, voice clips and model; updates install only when no session is running |
| Startup check | Before Start or Listen: wake lock, camera and mic, audio playback (a soft test tone), WebSocket reachable; each failure gets a plain-language fix |

## UI and UX with Impeccable

Impeccable is an open-source design skill for coding agents: named commands that plan, steer and review UI, plus a detector with 63 rules for common generic-AI design mistakes ([source](https://github.com/pbakaus/impeccable)). It runs inside Claude Code while the app is built, and its detector runs in CI.

**Setup, once:**

1. In the repository, run `npx impeccable install`, choose per-project, and accept the design hook, so every UI file edited is checked before the work is reported done.
2. Run `/impeccable init`. It writes `PRODUCT.md`; give it the product context below.
3. After the first screens exist, run `/impeccable document` to record the visual system in `DESIGN.md`, so later screens stay consistent.
4. Add `npx impeccable detect app/` to CI; it exits with code 2 when it finds problems, which fails the build.

**Product context for `PRODUCT.md`:**

- **Users:** parents and carers, often tired, often one-handed, sometimes in a dim room, Arabic-first.
- **Job:** start watching in under 30 seconds and trust that it’s working.
- **Tone:** calm and reassuring. Red only for faults. No cute baby clichés.
- **Constraints:** right to left first; touch targets at least 48 px; dark theme first with a light theme; WCAG AA contrast; readable at arm’s length; works offline.
- **Platform:** mobile web, Android Chrome and iPhone Safari.
- **Avoid:** Inter everywhere, purple-to-blue gradients, cards inside cards, grey text on coloured backgrounds, icon tiles above every heading, and the cream-and-serif “tasteful default” (all named by Impeccable as generic patterns).

**Per screen, in this order:**

1. `/impeccable shape <screen>` plans the flow and states before any code.
2. Build the screen.
3. `/impeccable critique <screen>` for a scored UX review; fix the top items.
4. `/impeccable harden <screen>` for errors, long Arabic and English text, and edge cases.
5. `/impeccable adapt <screen>` for small phones, large phones and landscape.
6. `/impeccable clarify <screen>` to tighten the wording in both languages.

Before launch: `/impeccable onboard` on the first-run flow, `/impeccable audit` on the whole app (accessibility, performance, theming), then `/impeccable polish`. Use `/impeccable live` on the local dev server to try variants of a component in the browser.

**Screens:**

| Screen | What matters most |
| --- | --- |
| Welcome and safety notice | One read, one tap; not a wall of legal text |
| Role: Baby or Parent | Two large choices, recognisable at a glance |
| Nearby devices | Live list, clear empty state (“Open the app on the other phone”), QR option |
| Code and Accept | The 4-digit code huge on both phones; Accept impossible to miss |
| Baby phone running | Black screen, tiny status dot, nothing that glows |
| Parent watching | Video first; status line; sound level; Float button; event list one swipe away |
| Alert | Chime, spoken alert, a calm full-width banner; fault siren with a red banner |
| Settings | Language, sensitivity for crying and movement, theme |
| Errors and fixes | Each startup check failure with one plain fix |

## Phases

Seven phases, each ending in something that runs on real phones.

**0. Foundation**

- [x] Repository, Vite React app, Worker with static assets, `wrangler.jsonc`, CI with lint, Vitest and Impeccable detector (CI workflow written; no remote yet, so not run in CI)
- [x] Impeccable install (global skill and hooks, `impeccable` devDependency for the detector), `/impeccable init`, `PRODUCT.md`
- [x] i18n with ar and en, right-to-left layout, fonts, dark and light themes
- [x] Deploy to a `workers.dev` address (moved to https://nunuapp.amrdarwish.dev in phase 6)

* Done when: the empty app opens in Arabic on an iPhone and an Android phone and works offline after the first visit.

**1. Connecting**

- [x] `Room` object with hibernating WebSockets, auto-response pings, attachments
- [x] Network key from IPv4 or IPv6 /64, HMAC-hashed
- [x] `peers`, `connect`, `code`, `accept`, `offer`, `answer`, `bye`, with limits
- [x] Nearby devices, Code and Accept screens; QR token flow

* Done when: two phones on one Wi-Fi see each other within 2 s and connect after Accept; a third phone on another network never appears.

**2. Live video and sound**

- [x] Camera and mic, WebRTC with local candidates only (no STUN, see DECISIONS.md), Baby and Parent screens
- [x] Wake lock, audio session modes, startup check, reconnect after short drops
- [x] Dark baby screen with moving dot

* Done when: a 2-hour session on Android ↔ iPhone in both directions runs with under 0.5 s delay and no screen turning off.

**3. Safety layer**

- [x] Connection watchdog and fault siren within 10 s
- [x] Camera, mic, wake lock and charging fault detection
- [x] Settings screen (safety notice removed by the owner, see DECISIONS.md)

* Done when: each fault in the test list sounds the siren within 10 s and names itself.

**4. Detection and alerts**

- [ ] Crying worker with MediaPipe; movement and waking worker
- [ ] Chime and voice mixing into the baby’s audio track; voice clips generated in both languages (see Decided)
- [ ] Event list; sensitivity settings; 60 s repeat delay

* Done when: recorded cry samples trigger “Baby is crying” within 5 s at medium sensitivity, and an hour of TV noise in the room triggers no false crying alert.

**5. Away from the app**

- [ ] Push subscription, service worker handler, Web Push sending from the room
- [ ] Android Float button
- [ ] iPhone floating window beta, its watchdog, and the 30-minute keep-or-drop test

* Done when: with the parent in another app, an alert arrives as a notification on both platforms within 5 s, and Android shows live video in the floating window.

**6. Light and polish**

- [ ] Light slider, night-light, flash
- [ ] `/impeccable onboard`, `audit`, `polish`; privacy page in both languages
- [ ] Usage cron, custom domain (done: https://nunuapp.amrdarwish.dev, workers.dev turned off), launch

* Done when: Impeccable audit has no P0 or P1 findings and the testing checklist passes on all test phones.

## Testing

Automated tests catch logic bugs; the device checks catch what only real phones show.

**Automated, in CI:**

- Vitest for message handling, limits, network keys, push encryption (against RFC 8291 test vectors), detection thresholds and i18n.
- Playwright end-to-end with Chrome’s fake camera and mic: two browser windows connect, stream, and receive an alert.
- Impeccable detector on every change.

**Device matrix** (minimum):

| Phone | Browser | Roles to test |
| --- | --- | --- |
| Recent iPhone, iOS 18.4 or later | Safari tab and installed app | Baby (Safari), Parent (both) |
| Older iPhone, iOS 17 | Safari tab | Parent, to check silent switch and the floating window beta |
| Recent Android, Chrome | Chrome tab and installed app | Baby and Parent |
| Low-end Android, Chrome | Chrome tab | Baby, to check detection runs smoothly |

**Device checks before launch:**

- [ ] Each direction (Android ↔ iPhone) connects and runs 2 hours
- [ ] Siren and voice play with the iPhone silent switch on
- [ ] Fault siren within 10 s for: baby app closed, Wi-Fi off, camera blocked, unplugged
- [ ] Notification within 5 s with the parent in another app, on both platforms
- [ ] Android floating window keeps live video and sound for 30 minutes
- [ ] iPhone floating window beta keep-or-drop test
- [ ] Two homes behind one shared public address can’t connect without Accept
- [ ] Arabic and English screens have no clipped or overlapping text

## Risks and decisions

| Risk | Effect | Plan |
| --- | --- | --- |
| Phones on the same Wi-Fi but different address types (one IPv4, one IPv6) | They don’t appear to each other | QR backup; log how often it happens and add dual lookup if needed |
| iPhone floating window beta freezes in the background | No live picture in other apps on iPhone | Keep-or-drop test; notifications remain |
| Crying model gives false alerts from TV or other children | Annoyed parents | Sensitivity setting, 3 s smoothing, tune with real recordings |
| Usage grows past \~8,000 sessions a day | New connections pause until 02:00 Cairo time | Usage warning at 70%; $5-a-month plan |
| Browser changes (Safari, Chrome) | A feature stops working | Startup check hides missing features; device checks each major iOS and Chrome release |

**Decided:**

- **Name:** Nunu (نونو). Ship on the `workers.dev` address first; pick a domain later.
- **Voice clips:** no recording. A build script (`scripts/voices.ts`) generates each alert once with Piper, an open-source offline text-to-speech engine, using one Arabic and one English voice, and saves them as small Opus files in `/public/voices`. Check each voice’s licence before release. If a clip is ever missing, the app falls back to the phone’s built-in speech (`speechSynthesis`).
- **No analytics:** the app collects no usage counts at all. The only monitoring is Cloudflare’s own account usage, read by the daily cron to warn before free-plan limits.

## Sources

- [Cloudflare Workers limits](https://developers.cloudflare.com/workers/platform/limits/)
- [Durable Objects pricing and free plan limits](https://developers.cloudflare.com/durable-objects/platform/pricing/)
- [Durable Objects limits](https://developers.cloudflare.com/durable-objects/platform/limits/)
- [Workers static assets billing](https://developers.cloudflare.com/workers/static-assets/billing-and-limitations/)
- [Cloudflare STUN and TURN FAQ](https://developers.cloudflare.com/realtime/turn/faq/)
- [Impeccable on GitHub](https://github.com/pbakaus/impeccable)
