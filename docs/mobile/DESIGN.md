# Nunu mobile: design specification

The approved design is called Edge: the rim of the phone is the monitor. The owner approved the pictures in `design/screens/`. They are the target, not inspiration.

- Pictures: `design/screens/<Name>.png`, 390×844 points at 2x.
- Measurements: `design/metrics-live.md` and `design/metrics-screens.md`.
- Exact values when a measurement is missing: the CSS in `design/html/<Name>.dc.html`.

**Build natively in Flutter. Never convert or embed the HTML.** When two sources disagree: picture first, then metrics, then HTML.

## 1. Tokens

`lib/core/theme/app_colors.dart`

| Token | Dark | Light |
|---|---|---|
| ground | #070B0A | #F3EFE7 |
| card | #111917 | #FFFFFF |
| sheet | #0E1513 | - |
| ink | #F4EFE6 | #14201C |
| onSelected | #0B1210 | #F3EFE7 |
| selected | #F4EFE6 | #14201C |
| secondary | white 64% | ink 68% |
| hairline | white 8% | ink 8% |
| track | white 7% | ink 7% |
| mint | #7FCDB0 | #1F7F63 |
| amber | #FFB020 | #A86400 |
| red | #FF5A4F | #C4362C |
| movement | #BDB7AC | - |
| glow | #5A0A00 | - |

Light exists only for Choose phone, Settings and Privacy.

Text: Readex Pro variable font, bundled. Set weight with both `fontWeight` and `fontVariations: [FontVariation('wght', …)]`. Sizes in use: 30, 28, 22, 20, 18, 17, 16, 15, 14. Numbers that change (timer, battery, axis) use `FontFeature.tabularFigures()` and are always left to right.

Spacing: 4, 8, 12, 16, 24. Radii: 44 rim, 24 cards, 28 sheet, full for pills.

Text scaling: follow the system up to 1.3. Live view row up to 1.15.

## 2. Layout on other phone sizes

The design is 390×844. Rules for the rest:

- Rim: always 6 from the screen edges. Radius 44 on phones with rounded corners, 12 when the top inset is under 30.
- Live row: status, timer and battery sit at the bottom, centred, 32 high, above `liveBottomPad`, with a 12 gap under the three controls. The close button stays at the top. Controls move up with the row and never sit under the system bar.
- Connect screens: scene and headline keep their share of the height; buttons stay 48 above the bottom.
- Choose phone: the two cards share the height that is left, equally. Below 700 points of height the picture shrinks, never the text.
- Settings and Privacy scroll.
- Test sizes: 360×640, 390×844, 430×932.

## 3. Direction

Arabic is right to left. Use `EdgeInsetsDirectional`, `AlignmentDirectional`, `PositionedDirectional`. In the metrics x values are physical positions in the Arabic pictures; English mirrors them (LiveEnglish, RoleEnglish, SettingsEnglish, PrivacyEnglish show this). The video, the rim and the QR code never mirror. The night ribbon runs from newest at the start of reading: left in Arabic pictures, right in English.

Device names, times and digits are isolated left to right inside Arabic text.

## 4. Shared widgets (`lib/core/widgets/`)

| Widget | Purpose |
|---|---|
| `EdgeRim` | the rim in all states; see section 5 |
| `RoundIconButton` | 44, 48 or 60 circle; styles outline, card, glass, filled |
| `PrimaryButton`, `SecondaryButton` | 64 and 56 high pills, normal and over camera |
| `NunuIcon` | icons drawn from path data, 24 grid, stroke 2, round caps. One file `nunu_icons.dart` holds all paths, copied from the SVG paths in `design/html/`. No icon package |
| `NunuCard`, `CardDivider` | settings, privacy and nearby cards |
| `SegmentedControl<T>` | 44 high, two or three items |
| `NunuSwitch` | 48×30; off state: track colour with an ink knob at the start |
| `SceneHeadline` | picture, title, sub line of the connect screens |
| `NunuSheet` | bottom sheet frame of LiveSheet and LiveEnd |

Every control has a semantic label from the `.arb` files and a touch area of at least 48×48. Labels are in the `aria-label` values of the HTML.

## 5. Rim and motion

`EdgeRim` is one `CustomPainter` driven by a state and a `ValueListenable<double>` sound level, wrapped in a `RepaintBoundary`. It must not rebuild widgets on each frame.

| State | Painting | Motion |
|---|---|---|
| quiet | line 3 mint, 15 bars at the bottom centre | bars follow the real level, eased 200 ms; the 4 s loop is the resting movement |
| crying | line 6 amber, bars climbing both sides | 6 frame pulse from the metrics, 1.6 s |
| reconnecting | cream line, 120 segment | one lap in 2.4 s |
| lost | solid 6 red with a 96 gap | none |
| waiting | cream 24% | opacity 1 to 0.4 to 1 in 6 s |
| found | faint line with a mint crown | none |
| attention | amber 4, gap at the top | none |

- State changes cross-fade in 300 ms. Hiding and showing the live controls: 180 ms fade. Sheet: 280 ms, `Curves.easeOutCubic`.
- Reduced motion (`MediaQuery.disableAnimations`): first frame only, no loops, fades at 0 ms.
- No blur, no shader, no Lottie, no Rive.
- Animations stop when the app is not visible.
- Budget: 8 ms for build and raster together in profile mode on a mid-range Android phone with video playing.

**Changing text over video**: keep the scrims from the metrics so white text stays readable on a bright picture.

BabyWaiting shows the camera full screen with the BabyLive scrims and a 320 bottom scrim, and Ready with the waiting line sits 24 px above the QR button.

Searching uses the waiting rim, the baby phone picture at full opacity, and no search arcs. Title, sub line, QR button and back button stay as they are.

## 6. Screenshot harness

`test/screens/screens_test.dart` renders each picture in `design/screens/` with the real widgets and writes `mobile/build/screens/<Name>.png`. It works without a device.

- Surface 390×844, pixel ratio 2, `textScaler` 1.0, insets top 47 and bottom 34, animations at frame 0.
- Load the real font with `FontLoader` before the first test. Precache images inside `tester.runAsync`.
- Video, camera preview and QR scanner come through a small `VideoSurface` widget; the harness replaces it with `design/assets/feed.png` or `scan.png`, `BoxFit.cover`.
- Sample data: device "iPhone 13" and "Galaxy A54", timer 1:24:07, battery 78%, 14% in LiveBattery, session 20:14 to 21:38, events 20:21 movement, 20:39 crying 2 min, 20:56 movement.
- LiveNightOff: draw black 72% over the feed. That is a stand-in for a dark room, part of the harness and not of the app.
- LivePip and LivePipCrying show the phone's home screen, which is not ours. Compare only the window: rim, radius and crop. Render the window content at 132×234 into the same position on a neutral ground.
- Two extra renders without a design picture, for reading only: every connect and baby screen in English, and every screen at 360×640. Names end in `-en` and `-small`.

Compare:

```bash
cd mobile && flutter test test/screens/screens_test.dart
python3 ../docs/mobile/tools/compare_screens.py
```

The script writes design, app and difference side by side to `mobile/build/compare/`. **Open every sheet and look at it.** The number is only for finding the worst ones; font drawing differs a little between a browser and Flutter. Fix until position, size, colour, weight, line breaks and icons match. Allowed differences: glyph edges and the QR content.

## 7. Copy

Arabic text for each screen is in the metrics files. English for the screens that were drawn only in Arabic:

| Key | Arabic | English |
|---|---|---|
| searchingTitle | نبحث عن هاتف الطفل | Looking for the baby phone |
| searchingBody | افتح نونو على هاتف الطفل واختر «هاتف الطفل» | Open Nunu on the baby phone and choose "Baby phone" |
| nearbyReady | جاهز على نفس الشبكة | Ready on the same network |
| nearbyManyTitle | هواتف قريبة | Phones nearby |
| ready | جاهز | Ready |
| busy | مشغول | Busy |
| connect | اتصال | Connect |
| connecting | جارٍ الاتصال | Connecting |
| qrCode | رمز QR | QR code |
| hideQr | إخفاء الرمز | Hide code |
| unreachableTitle | تعذّر الوصول | Can't reach the phone |
| unreachableBody | تأكّد أن الهاتفين على شبكة Wi-Fi نفسها | Make sure both phones are on the same Wi-Fi |
| tryAgain | حاول مرة أخرى | Try again |
| scanTitle | وجّه الكاميرا نحو الرمز على هاتف الطفل | Point the camera at the code on the baby phone |
| scanInvalid | هذا ليس رمز نونو | This is not a Nunu code |
| babyWaitingBody | بانتظار هاتف الوالدين | Waiting for the parent phone |
| babyQrTitle | امسح الرمز بهاتف الوالدين | Scan the code with the parent phone |
| connected | متصل | Connected |
| screenOffHint | تنطفئ الشاشة بعد 30 ثانية | The screen goes dark after 30 seconds |
| end | إنهاء | End |
| dimHint | المس الشاشة لإظهار الكاميرا | Tap to show the camera |
| cameraBlockedTitle | الكاميرا مغلقة | The camera is off |
| openSettings | فتح الإعدادات | Open settings |
| quiet | هادئ | Quiet |
| crying | بكاء | Crying |
| movement | حركة | Movement |
| mayBeAwake | قد يكون مستيقظًا | May be awake |
| reconnecting | إعادة الاتصال | Reconnecting |
| lost | انقطع الاتصال | Connection lost |
| lastPicture | آخر صورة {time} · تحقّق من شبكة Wi-Fi | Last picture {time} · Check the Wi-Fi |
| checkBabyPhone | تحقّق من هاتف الطفل | Check the baby phone |
| noBabySound | بلا صوت | No sound |
| micNotWorkingTitle | الميكروفون لا يعمل | The microphone isn't working |
| micOffTitle | الميكروفون مغلق | The microphone is off |
| micNotWorkingBody | سترى طفلك، لكن لن تسمعه. | You will see your baby, but not hear them. |
| micOffBody | اسمح لنونو باستخدام الميكروفون لتسمع طفلك. | Allow Nunu to use the microphone to hear your baby. |
| skip | تخطّي | Skip |
| endTitle | إنهاء المراقبة؟ | End monitoring? |
| endBody | سيتوقف الصوت والصورة على هذا الهاتف | Sound and picture will stop on this phone |
| keepWatching | متابعة المراقبة | Keep watching |
| serviceTitleParent | نونو يراقب الآن | Nunu is monitoring |
| serviceTitleBaby | هاتف الطفل يعمل | The baby phone is on |
| notifyBattery | بطارية هاتف الطفل {percent}% | Baby phone battery {percent}% |

Event lengths use plural forms: "دقيقة", "دقيقتان", "{n} دقائق", "{n} دقيقة"; "1 min", "{n} min". Under a minute: no length.

No other user-facing text is added without asking the owner. No text about safety, medical use or the charger.
