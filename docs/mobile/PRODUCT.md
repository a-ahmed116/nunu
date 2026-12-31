# Nunu mobile: product requirements

Nunu (نونو) turns two phones into a baby monitor. One phone stays by the cot (baby phone), the other stays with the parent (parent phone). Native Android and iPhone app built with Flutter, replacing the web app as the main product. The web app in the repository root stays untouched and keeps working.

Owner decisions are marked **[owner]**. They are fixed. Do not reopen them, soften them or add around them.

## Rules that apply everywhere

1. **[owner]** Video and sound travel only over the local Wi-Fi, directly between the phones.
2. **[owner]** Picture in picture works on Android and on iPhone.
3. **[owner]** The charger is never required. No text asks for it, nothing is blocked without it.
4. **[owner]** No accept step and no code check. Any phone on the same Wi-Fi can connect. The Privacy screen says so.
5. **[owner]** No disclaimers, no safety notices, no "not a medical device" text anywhere.
6. No accounts, no analytics, no crash reporting service, no server, no recording. Nothing about a session is kept after it ends.
7. Arabic (right to left) and English (left to right) are both complete. First launch follows the phone language; anything other than English opens in Arabic. Digits are always Western (0-9).
8. Every fault is named on the screen. **[owner]** There is no siren.
9. Red is only for faults. Amber is for attention. Mint is for live and working.

## Roles

| Role | Phone | Count |
|---|---|---|
| Baby phone | sends camera and microphone, runs detection | 1 per session |
| Parent phone | shows video, plays sound, raises alerts | up to 3 per baby phone |

## Screens

Pictures are in `design/screens/`. Every name below is a file there.

| Route | Screen | Pictures |
|---|---|---|
| `/` | Choose phone | Role, RoleLight, RoleEnglish |
| `/settings` | Settings | Settings, SettingsLight, SettingsEnglish |
| `/privacy` | Privacy | Privacy, PrivacyLight, PrivacyEnglish |
| `/parent` | Find the baby phone | Searching, Nearby, NearbyMany, Unreachable |
| `/parent/scan` | Scan QR | Scan |
| `/parent/live` | Live view | Live, LiveNightOff, LiveCrying, LiveClean, LiveCleanCrying, LiveBattery, LiveReconnecting, LiveLost, LiveSheet, LiveEnd, LiveEnglish, LivePip, LivePipCrying |
| `/baby` | Baby phone | BabyWaiting, BabyQr, BabyLive, BabyDim, CameraBlocked |

### Choose phone

- Tapping "Parent phone" opens `/parent`. Tapping "Baby phone" opens `/baby`.
- Language pill switches language at once. Settings circle opens Settings.
- The role is not remembered. The app always opens here.

### Find the baby phone

- Searching starts at once. One found phone shows Nearby, two or more show NearbyMany, none shows Searching. The screen changes live as phones come and go.
- A baby phone with 3 parents is listed as busy ("مشغول" / "Busy") and cannot be tapped. If it is the only one, Nearby shows it with the sub line "مشغول" and the primary button at 40% opacity, disabled.
- Connect shows a spinner-free pending state: primary button text becomes "جارٍ الاتصال" / "Connecting" and is disabled. Live opens on the first decoded video frame. No live link after 15 s shows Unreachable.
- "Try again" on Unreachable retries the same phone; if it is gone, returns to Searching.
- "QR code" opens Scan.
- If iPhone local network access is off (discovery reports a policy denial), show the CameraBlocked layout with the wifi-off icon, title "الوصول إلى الشبكة مغلق" / "Network access is off", sub "اسمح لنونو بالوصول إلى الشبكة المحلية" / "Allow Nunu to use the local network", primary opens system settings, secondary tries again.

### Scan QR

- Camera permission is asked when the screen opens. Refused shows CameraBlocked with sub "اسمح لنونو باستخدام الكاميرا" / "Allow Nunu to use the camera".
- A valid code connects straight away. A code that is not from Nunu keeps scanning and replaces the title for 3 s with "هذا ليس رمز نونو" / "This is not a Nunu code".

### Live view (parent)

**[owner]** Text on the live view is only: status, timer of the whole connection, baby phone battery percent. No phone name. Small text; the picture comes first. The status, timer and battery sit centred at the bottom and hide with the other controls.

| Status | Arabic | English | Rim |
|---|---|---|---|
| Quiet | هادئ | Quiet | mint sound bars |
| Crying | بكاء | Crying | amber, bars climbing both sides |
| Reconnecting | إعادة الاتصال | Reconnecting | travelling cream segment |
| Lost | انقطع الاتصال | Connection lost | solid red with a gap |
| Camera stopped | توقفت الكاميرا | Camera stopped | as lost |
| No sound from the baby phone | بلا صوت | No sound | quiet, amber word. Not a fault |

- Timer starts at the first live frame, keeps running through reconnecting, freezes while lost, and continues when the link returns. It resets only when the session ends.
- **[owner]** One tap on the picture hides all controls and all text and leaves only the video. A second tap brings them back. They do not hide by themselves.
- Hidden state: the quiet rim hides too. If crying starts, only the amber rim returns. If a fault starts, everything returns once.
- Controls, from the start edge: sound, flash, night mode. **[owner]** There is no floating window button; the window opens by itself.
  - Sound: mutes and unmutes the baby. Alerts still sound while muted.
  - **[owner]** Flash is a main button. It turns the baby phone's light on or off and switches itself off after 60 s. The first use is 0.1. While the light is on, a swipe bar above the buttons sets the strength from weak to full; the last strength is remembered until the session ends. A phone that cannot change the flash strength uses the screen as a warm lamp below 0.8 and the full flash from 0.8. A phone without a flash uses the screen for the whole bar. An older baby phone that sends no strength shows no bar.
  - **[owner]** Night mode is one toggle. No brightness control exists anywhere. See Night mode.
- The handle (tap or swipe up) opens the night sheet: loudness ribbon, events with time, kind and length, and a Settings row. An amber dot sits by the handle while there are events the parent has not seen.
- Close asks for confirmation (LiveEnd). Android back does the same. "End" ends the session on this phone and returns to `/`.
- The screen stays on while Live is open.

### Picture in picture

- Opens when the parent leaves the app during a live session (setting "Floating window on exit", on by default). This is the only way in.
- The window shows only video and the coloured rim: mint 3 quiet, amber 5 crying, red 5 fault. No text, no buttons of ours.
- Returning opens the live view as it was.
- With the setting off, sound and alerts keep working in the background without the window.

### Night mode

- **[owner]** Improves the picture by itself, with no manual level. Turns on automatically when the room gets dark and off when it gets light. The button overrides by hand.
- A manual choice holds until the room changes between dark and light; then automatic takes over again. With "Automatic night mode" off in Settings only the button changes it.
- When it is on, the picture becomes black and white, brighter and with less grain.
- In near total darkness the baby phone screen glows a faint red as the last step. Phone cameras cannot see infrared, so some light is needed. This happens only while night mode is on.

### Baby phone

- Opening `/baby` asks for camera and microphone, then shows BabyWaiting with the camera picture. A refused camera shows CameraBlocked. A refused or silent microphone (tested for up to 4 s before a parent connects) shows a warning with "Skip" / "تخطّي"; a connecting parent sees "No sound".
- "QR code" shows BabyQr; "Hide code" returns.
- A parent connecting is accepted automatically and opens BabyLive. "متصل" / "Connected", timer, and the number of phones watching.
- After 30 s without a touch: BabyDim, true black, minimum brightness, with an icon, a title and a sub line centred on the screen. A tap brings BabyLive back.
- The centred group on BabyDim moves by at most 4 points every 2 min to protect the screen. It must always look centred.
- "End" ends the session for all parents and returns to BabyWaiting. Back from BabyWaiting returns to `/`.
- When the last parent leaves cleanly the phone returns to BabyWaiting. When a parent drops, the baby phone keeps the session open for 10 min so that phone can return, then goes to BabyWaiting.
- Screen stays on for as long as `/baby` is open.
- Watching phones text: "هاتف واحد يشاهد" / "1 phone watching", "هاتفان يشاهدان" / "2 phones watching", "3 هواتف تشاهد" / "3 phones watching".

### Settings

Language, theme (auto, dark, light), crying sensitivity (default medium), movement sensitivity (default low), automatic night mode (default on), floating window on exit (default on), privacy. Changes apply at once, including to a running session. Theme affects only Choose phone, Settings and Privacy; all other screens are always dark.

## Alerts

| Kind | Trigger | Parent phone | Repeats |
|---|---|---|---|
| Crying | detector on the baby phone | chime, amber rim, status "Crying", log entry, notification when the app is not in front | same kind at most once per 60 s |
| Movement | detector | chime, log entry, notification when not in front | same |
| Waking | quiet for 10 min, then movement in at least 60% of seconds over 20 s | as movement, kind "قد يكون مستيقظًا" / "May be awake" | same |
| Battery low | baby battery crosses 20, 10, 5% while not charging | battery chime, amber battery reading for 15 s, notification when not in front | once per level; re-arms 5 points above it or when charging starts |
| Fault | connection lost 10 s, camera stopped | red rim, named status, a silent notification when not in front | notified once when each fault appears |

- A missing microphone is not a fault: no red, no notification. The status reads "بلا صوت" / "No sound".
- Notification tap opens the live view.
- Notifications are asked for once, after the first live picture. Refusal changes nothing else.

## Known limits, stated plainly

- iPhone baby phone: when the app leaves the screen or the phone is locked, the video pauses. Sound, crying alerts, battery and the connection keep working. This is not a fault: no red. The parent sees "الصورة متوقفة مؤقتًا" / "Video paused". The app keeps the screen on by itself while it is in front.
- Both phones must be on the same network, and the router must let devices see each other. Guest networks often do not.
- The mobile app and the web app do not connect to each other.
- There is no push service. If the system kills the parent app, there is no alert. The app stays alive with a foreground service (Android) and background audio (iPhone) during a session.
