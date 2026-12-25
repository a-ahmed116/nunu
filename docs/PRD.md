# Baby monitor PWA plan

Dec 24, 2026 · @Amr

A free, public web app that turns any two phones into a baby monitor while a parent is awake in another room. It opens in the browser, needs no app-store download and no changes to phone settings, and works in Arabic by default with English switchable.

## How it’s used

The baby sleeps with one phone beside the cot; the parent is awake elsewhere, cooking, working or watching TV, and keeps an eye on the baby from their own phone. It is built for active watching, not for a parent who is asleep.

1. Plug in the baby phone, open the app, choose **Baby** and tap **Start**.
2. On the parent phone, open the app and choose **Parent**. Nearby baby phones appear in a list.
3. Tap **Connect**, then **Accept** on the baby phone. Live video and sound start.
4. Watch full-screen, or keep using the phone for other things (see Using other apps).
5. Close the app on either phone to end the session. Nothing connects again until you tap Connect next time.

## Devices and roles

Any iPhone or Android phone can be either the baby phone or the parent phone; the user picks the role each time.

- **Baby phone:** camera, microphone, crying and movement detection, dark screen.
- **Parent phone:** live video and sound, alerts. Up to 3 parent phones per baby phone.

|  | Android (Chrome) | iPhone (Safari, iOS 18.4 or later) |
| --- | --- | --- |
| As baby phone | Works in Chrome; camera access is remembered | Works in a Safari tab; tap Allow for camera each session |
| As parent phone | Works in Chrome or installed; floating window available | Install to the Home Screen to get push alerts; no floating window |
| Siren and voice with the silent switch on | Not affected | Works: the app sets its sound to playback mode |

The app explains these steps itself on first use, so no one needs to read instructions.

## Connecting

Each session, the app lists every phone on the same Wi-Fi that has the monitor open, and the parent taps Connect. Nothing is remembered between sessions and nothing connects on its own.

- **Finding phones:** browsers can’t scan a home network, so the app uses Snapdrop’s method: phones on one Wi-Fi share the router’s public address, and a small server groups phones by that address and lists them to each other ([source](https://snap-drop.net/how-it-works)). The server only introduces phones; video and sound go directly between them over the Wi-Fi.
- **Confirming:** after Connect, both screens show the same 4-digit code and the baby phone asks to Accept. Neighbours sharing a public address, as in some apartment buildings, appear in the list but can’t connect without that tap.
- **QR backup:** if a phone isn’t listed (guest Wi-Fi, VPN, iCloud Private Relay), tap **Use QR code** and scan it inside the app.
- **Short drops:** if Wi-Fi blips during a session, the same connection resumes without a tap. If it can’t within 10 s, the fault siren sounds.

Connecting needs internet, because the server does the introductions.

## Using other apps while watching

On Android the parent keeps watching in a floating window while using other apps. On iPhone, notifications are the dependable path, and an experimental floating window is offered on top; it stays in the app only if it proves reliable.

|  | Android | iPhone |
| --- | --- | --- |
| Floating window | Yes: tap **Float**, then switch apps. Chrome supports it for live camera streams ([source](https://developer.chrome.com/blog/watch-video-using-picture-in-picture)) | Beta, Safari tab only (see below). The normal route is refused for live streams ([source](https://bugs.webkit.org/show_bug.cgi?id=262479)) and in installed apps ([source](https://bugs.webkit.org/show_bug.cgi?id=303885)) |
| Live sound in another app | Yes, through the floating window | Only through the beta floating window, if it keeps playing |
| Alerts in another app | Heard in the floating window, plus a notification | Notification with the phone’s alert tone; tap to open the monitor |

To make this work, detection runs on the **baby phone**, not the parent phone. When it hears crying or sees waking, it does two things at once: it plays the chime and spoken alert into the live sound stream, and it asks the server to send a notification to every connected parent. So an alert reaches the parent whether the monitor is full-screen, floating or in the background.

Notifications need internet and can’t use a custom sound, so on iPhone they say “Baby is crying” in text with the standard alert tone.

### iPhone floating window (beta)

Safari won’t float a live camera stream, but it will float an ordinary video ([source](https://bugs.webkit.org/show_bug.cgi?id=303885)). The beta turns the live picture into an ordinary video:

1. The baby phone cuts its video and sound into short chunks of about 1 second.
2. It sends the chunks to the parent phone over the same direct Wi-Fi connection, so nothing passes through a server.
3. The parent phone feeds them into Safari’s normal video player, which iPhones support from iOS 17.1 ([source](https://developer.mozilla.org/en-US/docs/Web/API/ManagedMediaSource)), and that player can float.

What to expect:

- **Delay:** 1–3 s behind live, compared with under half a second normally.
- **Safari tab only:** it doesn’t work in the Home Screen app, and the Safari tab gets no notifications. So the parent picks one per session: **Floating window (beta)** in Safari, or **Notifications** in the installed app.
- **Main risk:** Safari may pause the page in the background and stop feeding the player, which would freeze the window. The app watches for this: if the picture stops updating for 5 s, it shows “Floating window paused, tap to return” and the baby phone keeps logging events for when the parent comes back.

**Keep or drop:** the beta stays in the public app only if, in our own testing on recent iPhones, the window keeps playing for a 30-minute session while other apps are used. If it doesn’t, the button is removed and iPhone parents use notifications.

## Detection and alerts

The baby phone listens for crying and watches for movement and waking; the parent gets a gentle chime and a spoken alert. The loud siren is kept for faults only, when the monitor itself stops working.

**What it detects** (all on the baby phone, nothing sent to a server):

- **Crying:** a small sound-recognition model stored in the app, trained on everyday sounds including a baby crying. It runs offline.
- **Movement:** compares camera frames a few times a second and measures how much of the picture changed.
- **Waking:** steady movement for about 20 s after a quiet stretch of at least 10 minutes triggers “Baby may be awake”.

The parent sets sensitivity (low, medium, high) for each. After an alert, the same alert waits 60 s before repeating.

| Event | Sound on the parent phone | Spoken alert |
| --- | --- | --- |
| Crying | Gentle chime | “Baby is crying” |
| Movement | Gentle chime | “Baby is moving” |
| Waking | Gentle chime | “Baby may be awake” |
| Fault: connection lost, camera or mic stopped, baby phone unplugged or screen turned off | Loud siren | Names the fault |

The parent screen shows a short event list for the session (time and what happened), so a missed alert is still visible. It is cleared when the session ends.

## Baby phone screen and light

The baby phone’s screen goes dark during a session so it doesn’t light the room or catch the baby’s eye. It stays on underneath, because the camera stops if the screen turns off.

- **Dark screen:** pure black with one tiny dim dot that shows it’s running; a tap shows the preview for 10 s. On OLED screens black gives off no light; on LCD screens a faint glow remains.
- **Burn-in guard:** the dot moves a little every 2 minutes.
- **Seeing in the dark:** the parent’s Night mode button measures the picture and brightens it by itself, lifting dark areas without washing out bright ones and blending frames to reduce grain. It also raises camera exposure where the baby phone allows it (Android only), and says so when the room is too dark for the camera.
- **Flash:** a separate button that turns off after 60 s. Where the browser can’t use the camera flash (iOS 15, for example), the baby phone’s screen turns full white instead; a tap on it turns it off. Point the phone so it lights a wall, never the baby.

The screen-awake hold is automatic; the app warns if the phone refuses it, for example in battery saver.

## Language

The app opens in Arabic, laid out right to left, with a one-tap switch to English. Each phone remembers its own choice.

- All screens, buttons and messages are written in both languages, not machine-translated on the fly.
- Spoken alerts are pre-generated text-to-speech clips in both languages, so they sound the same on every phone and work offline.
- Arabic and English fonts are stored in the app, so text looks right on every phone.
- Notifications use the language chosen on the parent phone.

## Public release: privacy and safety

Because anyone can use it, the app collects nothing it doesn’t need: no accounts, no recordings, and no video or sound on any server.

- **No sign-up:** open the link and start. Nothing about the user is stored beyond the live session.
- **Device to device:** video and sound travel directly between the phones over the home Wi-Fi, encrypted, as every browser does for live calls. The server only sees which phones are online and passes the connection request and notifications.
- **Same Wi-Fi only:** phones on different networks can’t connect, so no one can watch from outside the home, and no video relay server is needed.
- ~~Strangers can’t connect: Accept on the baby phone~~: Accept and the code check removed by the owner on 2026-12-24. Only phones on the same local Wi-Fi can receive video.
- ~~Safety notice on first use~~: removed by the owner on 2026-12-24. No disclaimer notes or safety notice screens anywhere in the app.
- **Privacy page** in Arabic and English, linked from the app.
- **Running costs** stay low, because the server only makes introductions and sends notifications; it never carries video.

## Feature check

Every feature was checked against iPhone (Safari, iOS 18.4 or later) and Android (Chrome) with default settings. The app checks what each phone supports when it starts and hides what’s missing.

| Feature | iPhone | Android | Decision |
| --- | --- | --- | --- |
| Screen stays on | Works, including the installed app since iOS 18.4 ([source](https://progressier.com/pwa-capabilities/screen-wake-lock)) | Works | Keep; the phone can refuse it in battery saver ([source](https://developer.mozilla.org/docs/Web/API/Screen_Wake_Lock_API)), so the app warns |
| Sound with the silent switch on | Works once the app uses playback mode, iOS 17+ ([source](https://bugs.webkit.org/show_bug.cgi?id=251532)) | Not affected | Keep |
| Camera and mic on the baby phone | Asks each time the page loads ([source](https://lists.webkit.org/pipermail/webkit-unassigned/2024-September/1183538.html)) | Remembered | Keep; one Allow tap per session on iPhone |
| Finding nearby phones | Works | Works | Keep, by shared public address |
| Floating window | Beta, Safari tab only; normal route refused | Works | Keep on Android; iPhone beta kept only if it proves reliable |
| Live sound in another app | Not reliable | Works in the floating window | Android only; iPhone gets notifications |
| Notifications | Installed app only | Works | Keep for alerts and faults |
| Crying and movement detection | Works | Works | Keep, on the baby phone |
| Flash | Recent iOS versions ([source](https://bugs.webkit.org/show_bug.cgi?id=262131)) | Most phones | Keep where supported |
| Camera exposure | Not available | Many phones | Android only |
| Connecting with no internet | Unreliable ([source](https://groups.google.com/g/discuss-webrtc/c/6stQXi72BEU)) | Unreliable | Cut |
| Sound on a locked phone | Not possible | Not reliable | Cut |

## Build order

Safety comes before tracking: a monitor that fails silently is worse than one with fewer features.

1. **Core:** roles, nearby-devices list with Connect and Accept, QR backup, live video and sound, Arabic and English.
2. **Safety layer:** fault siren, connection watchdog, screen-awake and charging checks, safety notice.
3. **Detection:** crying, movement and waking, with chime and spoken alerts mixed into the live sound.
4. **Away from the app:** floating window on Android, notifications on both, then the iPhone floating window beta and its keep-or-drop test.
5. **Light:** dark baby screen, light slider, night-light and flash.
6. **Public launch:** privacy page, rate limits, hosting on a public web address.

## Sources

- [How Snapdrop finds devices on the same network](https://snap-drop.net/how-it-works)
- [Chrome: picture-in-picture for live camera streams](https://developer.chrome.com/blog/watch-video-using-picture-in-picture)
- [WebKit bug: picture-in-picture fails for live streams](https://bugs.webkit.org/show_bug.cgi?id=262479)
- [WebKit bug: no picture-in-picture in installed iPhone apps](https://bugs.webkit.org/show_bug.cgi?id=303885)
- [Apple forums: Safari pauses live audio in the background](https://developer.apple.com/forums/thread/774239)
- [Screen Wake Lock in installed iPhone apps since iOS 18.4](https://progressier.com/pwa-capabilities/screen-wake-lock)
- [Screen Wake Lock API: when phones refuse it](https://developer.mozilla.org/docs/Web/API/Screen_Wake_Lock_API)
- [WebKit bug: sound muted by the silent switch](https://bugs.webkit.org/show_bug.cgi?id=251532)
- [WebKit bug: camera permission not kept on iPhone](https://lists.webkit.org/pipermail/webkit-unassigned/2024-September/1183538.html)
- [WebKit bug: flash (torch) support](https://bugs.webkit.org/show_bug.cgi?id=262131)
- [WebRTC local addresses and mDNS](https://groups.google.com/g/discuss-webrtc/c/6stQXi72BEU)
- [ManagedMediaSource: Safari’s video player for app-fed video](https://developer.mozilla.org/en-US/docs/Web/API/ManagedMediaSource)
