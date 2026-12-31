# Nunu mobile: design specification

The approved design is House and moon: the house shows the connection, and the moon shows how the baby is. The owner approved the pictures in `design/house-and-moon/screens/`. They are the target, not inspiration.

- Pictures: `design/house-and-moon/screens/<Name>.png`, 390×844 points at 2x.
- Exact values: the CSS and SVG in `design/house-and-moon/html/<Name>.dc.html`.
- Drawing functions and colour sets: `design/house-and-moon/gen.py` and `house.py`.

**Build natively in Flutter. Never convert or embed the HTML.** When two sources disagree: picture first, then HTML.

The approved pictures differ from the home screen only in the logo: the header shows `logo_day.png` in the light theme and `logo_night.png` in the dark theme instead of the app name text.

## 1. Tokens

`lib/core/theme/app_colors.dart`

| Token | Day | Night |
|---|---|---|
| sky | #BFE4F3 | #1B2748 |
| ink | #24324F | #FFF6E3 |
| sub | #3A4A6B | #C9D3EA |
| pill | #FFFFFF | #31416A |
| card | #FFFFFF | #283760 |
| primary | #24324F | #FFC857 |
| onPrimary | #FFF6E3 | #24324F |
| ground | #7CC29A | #2F5A56 |
| groundFront | #5FAE83 | #264A49 |

Shared live colours: panel `#1F2C4C`, control `#2C3B62`, cream `#FFF6E3`, amber `#FFC857`, fault `#FF8A73`, quiet moon `#E3B04B`, waiting moon `#C9B98F`, lost moon `#8791A8`, live secondary text `#D5DCEC`.

Text: `BalooBhaijaan2` weight 700 for titles, room names and status words. `ReadexPro` for everything else. Set weight with both `fontWeight` and `fontVariations: [FontVariation('wght', …)]`. Numbers that change (timer, battery, axis) use `FontFeature.tabularFigures()` and are always left to right.

Spacing: 8, 12, 16, 24. Buttons are 56 high with radius 28. Touch targets are at least 48×48.

Text scaling: follow the system. Display titles use the system scale up to 1.4. Above 1.3 the role rooms become a stacked list and pages other than the live view scroll.

## 2. Theme

Day and night follow the theme setting on: choose phone, settings, privacy, finding pages, unreachable, blocked, no microphone, baby QR.

Live view, scan, baby waiting, baby live and dim always use the night colours.

Safe areas: tops in the pictures assume a 47 px status bar; use the real inset plus the same gap. Bottom panels extend under the home indicator. At 320 wide or large text nothing may overflow.

## 3. Direction

Arabic is right to left. Use `EdgeInsetsDirectional`, `AlignmentDirectional`, `PositionedDirectional`. English mirrors the house scene (`RoleEnglish` shows this). The video and the QR code never mirror.

Device names, times and digits are isolated left to right inside Arabic text.

## 4. Shared widgets (`lib/core/widgets/`)

| Widget | Purpose |
|---|---|
| `HouseScene` | house drawing: theme, baby room lit or not, link none / ok / broken, mirrored for LTR |
| `HillsBackground`, `HillPanel`, `HillSheet` | ground hills and the curved bottom panel or sheet |
| `MoonFace` | asleep, awake, sad, crying, waiting, lost; sleep mask and earmuffs props |
| `SoundArcs` | 0 to 4 pairs beside the moon |
| `RoundIconButton` | 44 or 48 circle; styles pill, panel, control, controlOn |
| `PrimaryButton`, `SecondaryButton` | 56 high pills |
| `NunuIcon` | icons drawn from path data, 24 grid, stroke 2, round caps. One file `nunu_icons.dart`. No icon package |
| `NunuCard` | settings, privacy and nearby cards |
| `SegmentedControl<T>` | two or three items |
| `NunuSwitch` | 56×32 track, 48 high touch area |
| `EndSheet` | hill sheet of the end question; primary is keep watching |

Every control has a semantic label from the `.arb` files. Drawings are hidden from screen readers.

## 5. Moon and motion

The moon face cross-fades in 250 ms. Sound arcs ease in 200 ms. Page elements do not animate in.

- Reduced motion (`MediaQuery.disableAnimations`): first frame only, no loops, fades at 0 ms.
- No blur, no shader, no Lottie, no Rive.
- Animations stop when the app is not visible.

On the live view the moon sits on the hill panel and opens the night log. Quiet: arcs follow the loudness from 0 to 1 pair. Crying: crying moon, arcs 1 to 4 by loudness, amber panel edge. Lost and camera stopped: grey moon and coral panel edge.

A tap that hides the live controls leaves only the picture. Crying then shows only the small crying moon with arcs at the bottom.

## 6. Screenshot harness

`test/screens/house_pictures_test.dart` renders each picture in `design/house-and-moon/screens/` that belongs to the day screens, with the real widgets, and writes `mobile/build/house/<Name>.png`. It works without a device.

- Surface 390×844, pixel ratio 2, `textScaler` 1.0, insets top 47 and bottom 34, animations at frame 0.
- Load `ReadexPro` and `BalooBhaijaan2` with `FontLoader` before the first test.
- Scan uses `design/house-and-moon/html/feed.jpg` as the camera picture in the test only.
- Sample data: device "iPhone 13" and "Galaxy A54". The QR on BabyQr is the real code.
- Also render RoleEnglish, SettingsEnglish, RoleNight and SettingsNight.
- Every rendered screen is also pumped at 320×568 and must not overflow.

```bash
cd mobile && flutter test test/screens/house_pictures_test.dart
```

Open every picture beside the approved one. Font drawing differs a little between a browser and Flutter. Fix until position, size, colour, weight, line breaks and icons match. Allowed differences: glyph edges, the QR content, and the scan camera picture.

## 7. Copy

Arabic and English text for each screen is in `lib/l10n/app_ar.arb` and `lib/l10n/app_en.arb`.

| Key | Arabic | English |
|---|---|---|
| roleTitle | أين سيكون هذا الهاتف؟ | Where will this phone be? |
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
| lastPicture | آخر صورة {time} | Last picture {time} |
| checkWifi | تحقّق من شبكة Wi-Fi | Check the Wi-Fi |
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
| nightLog | سجل الليلة | Night log |
| serviceTitleParent | نونو يراقب الآن | Nunu is monitoring |
| serviceTitleBaby | هاتف الطفل يعمل | The baby phone is on |
| notifyBattery | بطارية هاتف الطفل {percent}% | Baby phone battery {percent}% |

Event lengths use plural forms: "دقيقة", "دقيقتان", "{n} دقائق", "{n} دقيقة"; "1 min", "{n} min". Under a minute: no length.

No other user-facing text is added without asking the owner. No text about safety, medical use or the charger.
