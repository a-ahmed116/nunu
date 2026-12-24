# Build decisions

Decisions taken while building, on top of PRD.md (what) and IMPLEMENTATION.md (how). Where this file differs from IMPLEMENTATION.md, this file is current.

## Settled with the owner

- Arabic copy is simple Modern Standard Arabic. Every string exists in `app/locales/ar.json` and `en.json`.
- QR tokens expire after 60 s, like connection codes. The baby phone renews its QR silently while it is shown.
- No STUN at first: `iceServers: []`, local candidates only. If Android and iPhone cannot connect that way on a real Wi-Fi, stop and report options.
- Background fault check every 10 s (constant `BABY_SILENCE_CHECK_MS = 10_000`, fault after 15 s of silence).
- Visual world "Night tiles" (see `.impeccable/surfaces/app.md` and PRODUCT.md). Fonts IBM Plex Sans Arabic / IBM Plex Sans.
- Private GitHub repo `a-ahmed116/nunu`; CI runs there.

## Server

- One Worker, one Durable Object class `Room` (SQLite-backed, `new_sqlite_classes` migration), WebSocket Hibernation API.
- `run_worker_first: ["/api/*"]`; everything else is static.
- Room name: `net:` + hex(HMAC-SHA-256(ROOM_KEY_SECRET, network key)). Network key: IPv4 as is; IPv6 first 64 bits (first four hextets, expanded). From `CF-Connecting-IP`.
- QR token: `POST /api/qr` with optional `{ "id": "<22-char base64url>" }` returns `{ token, expiresAt }`. Token = `id.expiryEpochSeconds.sig`, sig = base64url(HMAC(ROOM_KEY_SECRET, id + "." + expiry)), 60 s. Same `id` → same room `qr:` + hex(HMAC(secret, id)). `GET /api/ws?qr=<token>` rejects bad or expired tokens with 403. A phone already in the QR room stays after expiry.
- Peer identity: the app creates `clientId = crypto.randomUUID()` once per app launch (kept in `sessionStorage`), sent in `hello`. Reconnecting WebSockets with the same clientId resume the same identity and session. A new app launch is a new identity: nothing reconnects to a new session on its own.
- Socket attachment (serialized, survives hibernation): `{ id, role, name, lang, visible, sessionWith: string[] }`.
- Durable Object storage (SQLite KV) holds only, per live session: `push:<parentId>` → `{ subscription, lang, babyId }`, and `fault-sent:<babyId>`. Deleted on `bye`, on session end, and by a cleanup alarm 4 h after last write. Nothing else is written.
- Pings: client sends text `ping` every 5 s; `setWebSocketAutoResponse(new WebSocketRequestResponsePair("ping", "pong"))`. Free and never wakes the room.
- Baby silence check: while a baby is in a session and at least one of its parents is hidden or disconnected, the room keeps an alarm every 10 s. The alarm reads `getWebSocketAutoResponseTimestamp(babySocket)`; older than 15 s (or socket gone) → one fault push `lost`, then stops until the baby is heard again.
- Baby socket closes without `bye` while in a session → immediately: `peer-left {clean:false}` to connected parents and fault push `lost` to hidden or disconnected parents of that session.
- Limits: 30 messages/min per socket, 5 `connect`/min per parent, 10 sockets per room, 64 KB per message, 1 pending code per baby, 3 parents per baby. Over → message dropped, `error {code}` sent.
- Push: Web Push, RFC 8291 aes128gcm + RFC 8292 VAPID (ES256), Web Crypto only. `VAPID_PRIVATE_JWK` secret, `VAPID_PUBLIC_KEY` var (also exposed to the app as `GET /api/push-key`), `VAPID_SUBJECT` var set to the app's https URL (no email address). TTL 60, Urgency high. Payload `{ kind, title, body, tag }`, text chosen by the room in the parent's language from `shared/alertText.ts`.
- Usage cron (phase 6): daily, reads account analytics with `CF_API_TOKEN` secret if present; logs a warning at 70% of free limits; does nothing without the token.

## Messages (`shared/protocol.ts`, JSON, field `t`)

Phone → room: `hello {role, name, lang, visible}`, `connect {to}`, `accept {from}`, `decline {from}`, `cancel {to}`, `offer {to, sdp, restart?}`, `answer {to, sdp}`, `visibility {visible}`, `push {subscription|null}`, `alert {kind, fault?}`, `end {with}`, `bye`.
Room → phone: `welcome {id, room: "net"|"qr"}`, `peers {list: [{id, role, name, busy}]}`, `code {code, with, role, expiresAt}`, `accepted {with}`, `declined {with}`, `expired {with}`, `cancelled {with}`, `offer {from, sdp, restart?}`, `answer {from, sdp}`, `peer-left {id, clean}`, `alert {from, kind, fault?, at}`, `error {code}`.
Codes: 4 digits from `crypto.getRandomValues`, always shown with Western digits (0–9) in both languages so both screens match exactly.

## Phone to phone

- WebRTC with no library, `iceServers: []`. Non-trickle: wait for ICE gathering to complete (max 3 s) and send one `offer`/`answer`.
- Baby keeps one `RTCPeerConnection` per parent (max 3). Tracks: camera video + one mixed audio track (Web Audio: mic + chimes + voice clips → `MediaStreamAudioDestinationNode`).
- Data channel `ctl` (ordered, reliable): baby → parent `status {charging, wake, camera, mic, light, torch}` every 2 s (doubles as heartbeat), `event {kind, at}`, `fault {kind}`; parent → baby `settings {cry, move}`, `light {level}`, `torch {on}`. Channel `clip` (iPhone floating beta, binary fMP4 chunks).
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

All screens: Night tiles world, top bar 56 px (wordmark + status tile at inline-start; actions at inline-end), whole tiles with 2 px grout, one dominant field, touch targets ≥ 48 px, logical CSS only.

1. **Welcome** (first run only, flag `nunu.welcomed`): wordmark; title "Two phones, one baby monitor"; three short lines (how: one phone by the cot, one with you; same Wi-Fi; nothing recorded); the safety notice tile (not a medical device; does not monitor breathing; does not replace safe sleep or checking in person); primary button "I understand, start". Language switch in top bar.
2. **Role** (`/`): heading "What is this phone for?", two whole tiles Baby phone / Parent phone (as the approved sketch), footer links Privacy · Not a medical device (opens the safety notice sheet). Settings button in top bar.
3. **Baby** (`/baby`):
   - Ready state: three check rows in one tile (Charging, Camera and microphone, Screen stays on) each with a state glaze; primary "Start". Start asks camera/mic and wake lock, runs the startup check; a failed row shows its one plain fix.
   - Waiting: dominant tile "Waiting for a parent phone", this phone's name, secondary "Show QR code" (QR full tile, renews every 50 s).
   - Request: Code screen: "A parent phone wants to connect", the 4-digit code at display size, primary "Accept" filling the width, "Decline" small and isolated.
   - Running: pure black, 6 px dim dot moving every 2 min; tap shows camera preview + status line (parents connected, charging, light) for 10 s, with "End" isolated at the bottom.
4. **Parent** (`/parent`):
   - Nearby: heading "Baby phones nearby", list of whole-tile rows (name, busy note) each with Connect; empty state "Open Nunu on the baby phone and tap Start" with a live searching tile; secondary "Use QR code" (scanner).
   - Code: "Check that the baby phone shows the same code", code at display size, waiting line, "Cancel". Expiry message after 60 s with "Try again".
   - Watching: the live video always takes the full screen, edge to edge (owner's rule; never an inset card or framed window); status and controls float over it on soft scrims; top status line (status tile + "Live" / "Reconnecting…" / fault name) and sound-level bar; bottom bar: Float (when supported), Light, Flash (when baby supports torch), Events (count badge), End (isolated). Alert banner: full-width ochre tile with text and time, auto-collapses to the event list after 15 s. Fault: red full-width tile, siren, "Stop siren" button.
   - Events sheet: time and event, newest first, cleared at session end.
   - Away choice (iPhone only): Safari tab → "Floating window (beta)"; installed app → notifications; tab users wanting notifications get the Add to Home Screen steps.
5. **Settings** (`/settings`): Language, Theme, Crying sensitivity, Movement sensitivity (Low/Medium/High segmented controls), link to Privacy.
6. **Privacy** (`/privacy`): static bilingual text.

Routes are constants in `app/core/routes.ts`. State: small hooks/Zustand stores in `app/core`; browser APIs only in `app/core/*.ts` modules.

## Measured usage (gap 3)

Measured 2026-12-24 with Cloudflare analytics on a 30-minute live session (one baby, one parent on screen, production):

- Durable Object requests: about 17 per session, independent of its length (connect, code, offer/answer, hello; pings are free auto-responses).
- Durable Object duration: 0.006 GB-s per session (hibernation works; the plan's 1.5 GB-s estimate was far too high). Not a limit.
- Worker requests: about 3 per session.
- Free plan capacity with parents on screen: about 100,000 / 17 ≈ 5,800 sessions a day, bound by DO requests.
- Background silence check (10 s alarm while a parent is hidden) adds 6 requests a minute: a 2-hour all-background session costs about 720 requests, so about 140 such sessions a day. Re-measure after phase 5.
