# Build decisions

Decisions taken while building, on top of PRD.md (what) and IMPLEMENTATION.md (how). Where this file differs from IMPLEMENTATION.md, this file is current.

## Settled with the owner

- Arabic copy is simple Modern Standard Arabic. Every string exists in `app/locales/ar.json` and `en.json`.
- QR tokens expire after 60 s, like connection codes. The baby phone renews its QR silently while it is shown.
- No STUN at first: `iceServers: []`, local candidates only. If Android and iPhone cannot connect that way on a real Wi-Fi, stop and report options.
- Background fault check every 10 s (constant `BABY_SILENCE_CHECK_MS = 10_000`, fault after 15 s of silence).
- Visual world "Night purple" (owner pick 2026-12-24, replaces Night tiles; approved mockup `.impeccable/mocks/decision/canon-board.html`, contract `.impeccable/surfaces/app.md`). Fonts IBM Plex Sans Arabic / IBM Plex Sans.
- No Accept step and no code check (owner, 2026-12-24): a waiting baby phone accepts a parent's Connect automatically. Video only flows over the local network (no STUN), so only phones on the same Wi-Fi can actually watch; anyone on that same Wi-Fi (guests, shared building Wi-Fi) can connect without a tap. Phones still never reconnect to a new session on their own: the parent taps Connect.
- No safety notice, no "not a medical device" note and no disclaimer notes anywhere (owner, 2026-12-24). Privacy stays reachable from Settings.
- Live view: video always full screen; controls icon-only (names in aria-label), 64 px round on a faint translucent circle, no panel behind them.
- Private GitHub repo `a-ahmed116/nunu`; CI runs there.
- Address: https://nunuapp.amrdarwish.dev (Workers custom domain in `wrangler.jsonc`, owner 2026-12-25). The `workers.dev` address is turned off.

## Server

- One Worker, one Durable Object class `Room` (SQLite-backed, `new_sqlite_classes` migration), WebSocket Hibernation API.
- `run_worker_first: ["/api/*"]`; everything else is static.
- Room name: `net:` + hex(HMAC-SHA-256(ROOM_KEY_SECRET, network key)). Network key: IPv4 as is; IPv6 first 64 bits (first four hextets, expanded). From `CF-Connecting-IP`.
- QR token: `POST /api/qr` with optional `{ "id": "<22-char base64url>" }` returns `{ token, expiresAt }`. Token = `id.expiryEpochSeconds.sig`, sig = base64url(HMAC(ROOM_KEY_SECRET, id + "." + expiry)), 60 s. Same `id` → same room `qr:` + hex(HMAC(secret, id)). `GET /api/ws?qr=<token>` rejects bad or expired tokens with 403. A phone already in the QR room stays after expiry.
- Peer identity: the app creates `clientId = crypto.randomUUID()` once per app launch (kept in `sessionStorage`), sent in `hello`. Reconnecting WebSockets with the same clientId resume the same identity and session. A new app launch is a new identity: nothing reconnects to a new session on its own.
- Socket attachment (serialized, survives hibernation): `{ id, role, name, lang, visible, sessionWith: string[] }`, plus `connectedAt` (ms, set at accept).
- Durable Object storage (SQLite KV) holds only, per live session: `push:<parentId>` → `{ subscription, lang, babyId }`, and `fault-sent:<babyId>`. Deleted on `bye`, on session end, and by a cleanup alarm 4 h after last write. Nothing else is written.
- Pings: client sends text `ping` every 5 s; `setWebSocketAutoResponse(new WebSocketRequestResponsePair("ping", "pong"))`. Free and never wakes the room.
- Ghost phones: a socket with no ping (or, before its first ping, no connect) for 15 s is stale. The room sweeps on every message and on an alarm at most 15 s apart while any phone is connected, treats it like an unclean close and closes it with 4004. The sender of the message being handled is never swept.
- Client watchdog: no `pong` for 12 s, or none within 3 s of becoming visible or back online, closes the socket (4003) and reconnects at once.
- Baby silence check: while a baby is in a session and at least one of its parents is hidden or disconnected, the room keeps an alarm every 10 s. The alarm reads `getWebSocketAutoResponseTimestamp(babySocket)`; older than 15 s (or socket gone) → one fault push `lost`, then stops until the baby is heard again.
- Baby socket closes without `bye` while in a session → immediately: `peer-left {clean:false}` to connected parents and fault push `lost` to hidden or disconnected parents of that session.
- Away baby: a baby that is not visible and in no session is listed with `away: true`, and the list is re-sent when a baby's visibility changes. A `connect` to it is answered at once with `declined {reason: "away"}`; no request is created. The app sends `visibility` on `visibilitychange`, `pagehide` and `pageshow`.
- Limits: 30 messages/min per socket, 5 `connect`/min per parent, 10 sockets per room, 64 KB per message, 1 pending code per baby, 3 parents per baby. Over → message dropped, `error {code}` sent.
- Push: Web Push, RFC 8291 aes128gcm + RFC 8292 VAPID (ES256), Web Crypto only. `VAPID_PRIVATE_JWK` secret, `VAPID_PUBLIC_KEY` var (also exposed to the app as `GET /api/push-key`), `VAPID_SUBJECT` var set to the app's https URL (no email address). TTL 60, Urgency high. Payload `{ kind, title, body, tag }`, text chosen by the room in the parent's language from `shared/alertText.ts`.
- Usage cron (phase 6): daily, reads account analytics with `CF_API_TOKEN` secret if present; logs a warning at 70% of free limits; does nothing without the token.

## Messages (`shared/protocol.ts`, JSON, field `t`)

Phone → room: `hello {role, name, lang, visible}`, `connect {to}`, `accept {from}`, `decline {from}`, `cancel {to}`, `offer {to, sdp, restart?}`, `answer {to, sdp}`, `visibility {visible}`, `push {subscription|null}`, `alert {kind, fault?}`, `end {with}`, `bye`.
Room → phone: `welcome {id, room: "net"|"qr"}`, `peers {list: [{id, role, name, busy, away}]}`, `code {code, with, role, expiresAt}`, `accepted {with}`, `declined {with, reason?: "away"}`, `expired {with}`, `cancelled {with}`, `offer {from, sdp, restart?}`, `answer {from, sdp}`, `peer-left {id, clean}`, `alert {from, kind, fault?, at}`, `error {code}`.
Codes: 4 digits from `crypto.getRandomValues`, always shown with Western digits (0–9) in both languages so both screens match exactly.

## Phone to phone

- WebRTC with no library, `iceServers: []`. Non-trickle: wait for ICE gathering to complete (max 3 s) and send one `offer`/`answer`.
- Baby keeps one `RTCPeerConnection` per parent (max 3). Tracks: camera video + one mixed audio track (Web Audio: mic + chimes + voice clips → `MediaStreamAudioDestinationNode`).
- Video starts high on a LAN: local SDP carries `x-google-start-bitrate=1500`, min 500, max 4000 (Chrome only); the video sender is capped at 4 Mbps with `maintain-resolution`; capture asks for 1280×720 at 24 fps, max 30.
- Battery (owner, 2026-12-25): no charger asks or charger faults. The parent always shows the baby battery percent and, while not charging, alerts once at 20%, 10% and 5% (soft two-note chime and an amber card for 15 s, never the siren); a threshold re-arms 5 points above it or when charging starts. Baby phones without the Battery API (iPhone) send null and show nothing.
- Data channel `ctl` (ordered, reliable): baby → parent `status {battery, charging, wake, camera, mic, light, torch}` (`battery` 0..1 or null, `charging` boolean or null) every 2 s (doubles as heartbeat), `event {kind, at}`, `fault {kind}`; parent → baby `settings {cry, move}`, `light {level}`, `torch {on}`. Channel `clip` (iPhone floating beta, binary fMP4 chunks).
- Short drops: on `disconnected`/`failed` the baby sends an ICE-restart `offer {restart:true}` through the room; if media is not back within 10 s the parent sounds the fault siren.
- Parent watchdog: no `status` for 10 s, or connection not `connected` for 10 s → siren + red banner naming the fault.

## Detection and alerts

- Crying: MediaPipe Audio Classifier, YAMNet model shipped in `app/public/models/`, in a Web Worker, fed 16 kHz mono 975 ms frames. Score of "Baby cry, infant cry", mean of last 3 s ≥ threshold (low 0.55, medium 0.4, high 0.25).
- Movement: 64×48 grayscale frames 4×/s in a Web Worker; changed-pixel fraction (|Δ| > 24) ≥ threshold (low 0.08, medium 0.04, high 0.02) on 2 consecutive frames.
- Waking: quiet (no movement) ≥ 10 min, then movement in ≥ 60% of seconds over a 20 s window.
- Same alert waits 60 s before repeating. Faults are never rate limited for the siren, but push faults are sent once per cause.
- Chime: synthesized on the baby phone with Web Audio (two soft sine notes), then the voice clip, mixed into the stream. Voice clips: Piper, `app/public/voices/{ar,en}/{cry,move,wake}.ogg`, generated by `scripts/voices.ts`; fallback `speechSynthesis` on the baby phone into the mix is not possible, so fallback plays chime only and the parent's banner carries the text.
- Spoken alert language: the parent's language (sent in `settings`); the baby mixes that language's clip. Several parents with different languages: Arabic clip if any parent is Arabic, otherwise English.
- Fault siren: synthesized on the parent phone (Web Audio square sweep), loud, until tapped.

## Screens (structure decided by the planner; implementers do not change it)

All screens: Night purple world (see `.impeccable/surfaces/app.md`). Ground #1B1030 with a soft radial vignette to #2A1A4A; surface cards #2A1A4A at 20 px radius with a 1 px #3A2A5E border; peach #F4A77F is the one accent (primary pill buttons, chevrons, on-state rings, badges); text #FFFFFF, secondary #CFC6E6; green #3DDC97 only for live/OK; amber #F2B84B only for attention alerts; red #E0483A only for faults. Pill buttons 56 px tall, full radius. Top bar 56 px: round 44 px icon buttons (back / close / settings) on #2A1A4A, language pill "English" / "العربية". Touch targets ≥ 48 px, logical CSS only. Light theme: ground #F6F1FB, surface #FFFFFF, text #1B1030, secondary #5A4D78, peach darkened to #C46A3F for text contrast. No disclaimer notes anywhere.

1. **Role** (`/`, first screen, no welcome screen): top bar with language pill at inline-start and settings button at inline-end; heading "What is this phone for?"; two tall stacked cards, each = inline-SVG illustration (about 180 px, filling the card width, clipped to the card's inner radius) + title + one line + chevron. Baby phone: phone on a stand beside a cot rail with a warm lamp. Parent phone: hand holding a phone showing the live view, sofa behind. No footer.
2. **Baby** (`/baby`):
   - No Ready/checklist screen (owner, 2026-12-24): tapping Baby phone on Role goes straight to Waiting.
   - Waiting: back button in the top bar (ends waiting, returns to Role); centred slow peach pulse ring around the same peach baby-phone icon used on Parent searching (no camera preview); "Waiting for a parent phone"; this phone's name in secondary; an amber line when the screen may turn off; secondary outline pill "Show QR code" (QR on a white rounded card, renews every 50 s). Camera and microphone are OFF while waiting.
   - Connect (no screen): a parent request is accepted automatically while waiting; camera and microphone turn on then. On failure the parent gets a decline and the baby phone shows the one plain fix with "Try again" back to Waiting. Media stays on through drops and resumes, and turns off when no parent remains.
   - Running (owner, 2026-12-25): starts awake with the full-screen camera preview, the green "Connected to N parent phones" pill, floating chips (battery; amber "Screen may turn off") and the End pill at the bottom. After 30 s without a touch it turns pure black (plus night-light) with a small dim group that moves every 2 min: connected line and "Tap to show the camera"; a tap wakes it.
3. **Parent** (`/parent`):
   - Nearby: back button; heading "Baby phones nearby"; rows as surface cards (icon tile, name, status line in green "Ready", secondary "Busy", or secondary "Nunu is not open on this phone" with no Connect pill); empty state: slow peach pulse ring + "Searching…" + "Open Nunu on the baby phone and choose Baby phone"; outline pill "Use QR code" at the bottom.
   - Connecting: after Connect, a short "Connecting…" state, then Watching. After 15 s without a live link: "Can't reach the baby phone. Make sure both phones are on the same Wi-Fi." with Try again.
   - Watching: video full screen edge to edge (object-fit cover), very light top fade and bottom fade to rgba(27,16,48,0.7), no panels. Top: close (End confirm) round button at inline-start, centred status pill (green "Live" with dot / amber "Reconnecting…" / red fault name), settings at inline-end. Under the status pill: a thin sound-level bar (peach fill) and a battery chip (icon and percent, bolt while charging, amber at 20% or less when not charging; hidden when unknown). Bottom: one row of icon-only round 64 px controls on rgba(27,16,48,0.45), 30 px icons 2 px stroke, names in aria-label and title: Night mode (moon, on/off, automatic; replaces the Light slider), Flash (camera torch, or a full-white baby screen without one), Events (peach count badge), Float (when supported), Sound (mute). On-state = 2 px peach ring. Below: peach "End" pill about 60% width, centred. Alert banner: amber full-width rounded card at the top with text and time, collapses into the events count after 15 s. Fault: red full-width card, siren, "Stop siren" white pill.
   - Events sheet: bottom sheet on #2A1A4A, time and event, newest first, cleared at session end.
   - Away choice (iPhone only): Safari tab → "Floating window (beta)"; installed app → notifications; tab users wanting notifications get the Add to Home Screen steps.
4. **Settings** (`/settings`): back button; grouped surface cards: Language, Theme, Crying sensitivity, Movement sensitivity (Low/Medium/High segmented controls, selected segment peach), and a Privacy row with chevron.
5. **Privacy** (`/privacy`): static bilingual text.

Routes are constants in `app/core/routes.ts`. State: small hooks/Zustand stores in `app/core`; browser APIs only in `app/core/*.ts` modules.

## Measured usage (gap 3)

Measured 2026-12-24 with Cloudflare analytics on a 30-minute live session (one baby, one parent on screen, production):

- Durable Object requests: about 17 per session, independent of its length (connect, code, offer/answer, hello; pings are free auto-responses).
- Durable Object duration: 0.006 GB-s per session (hibernation works; the plan's 1.5 GB-s estimate was far too high). Not a limit.
- Worker requests: about 3 per session.
- Free plan capacity with parents on screen: about 100,000 / 17 ≈ 5,800 sessions a day, bound by DO requests.
- Background silence check (10 s alarm while a parent is hidden) adds 6 requests a minute: a 2-hour all-background session costs about 720 requests, so about 140 such sessions a day. Re-measure after phase 5.
- Stale sweep alarm: up to 4 requests/min per room while phones are connected. Each one also writes the next alarm, so the "independent of its length" figure above no longer holds: a 2-hour session adds up to about 480 requests.
