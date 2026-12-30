# Nunu screens: final metrics for the Flutter rebuild

Canvas 390x844 pt, x/y from the physical top-left. Keep 47 top and 34 bottom clear for system areas. Font: Readex Pro 300-700 (bundle it). Line heights are written size/weight/line. Exact HTML values: html/<Screen>.dc.html. Live view: metrics-live.md.
Screens (19): Role, RoleLight, RoleEnglish, Settings, SettingsLight, SettingsEnglish, Privacy, PrivacyLight, PrivacyEnglish, Nearby, NearbyMany, Searching, Unreachable, Scan, BabyWaiting, BabyQr, BabyLive, BabyDim, CameraBlocked.
The charger is optional and never required to connect. There is no server: phones find each other on the Wi-Fi.

## 1. Colour
| Token | Dark | Light |
|---|---|---|
| ground | #070B0A | #F3EFE7 |
| card | #111917 | #FFFFFF |
| ink | #F4EFE6 | #14201C |
| secondary (on cards) | #FFFFFF 64% | #14201C 68% |
| hairline / divider | #FFFFFF 8% | #14201C 8% |
| role card border | #F4EFE6 14% | #14201C 14% |
| segment track | #FFFFFF 7% | #14201C 7% |
| selected segment, switch on, arrow circle: fill / content | #F4EFE6 / #0B1210 | #14201C / #F3EFE7 |
| mint (live, working) | #7FCDB0 | #1F7F63 |
| logo gold (sound arcs) | #E8B84F | #E8B84F |
| amber (attention, fault to fix) | #FFB020 | #A86400 |

Dark only, on connect and baby screens: soft text ink 72%, control outline ink 34%, BabyDim ground #000000. Red #FF5A4F is for live faults (Live view), unused here. Light theme exists for Role, Settings and Privacy only; connect, camera and baby screens are always dark.

## 2. Shared parts
| Part | Metrics |
|---|---|
| Rim (connect and baby screens only) | rounded rect inset 6 (6,6 to 384,838), radius 44, round caps. Never on Role, Settings, Privacy |
| Round back (connect and baby) | 48 circle at x316 y44, 1pt outline ink 34%, arrow 22 pointing right (RTL), no fill. Over camera (Scan): fill black 55%, outline white 30%, white icon |
| App bar (Settings, Privacy) | margins 24, y52, h48: 48 circle back (card fill, 1pt hairline, arrow 22), gap 16, title 28/700/48. RTL: back at right, arrow right. LTR: back at left, arrow left |
| Primary button | x24 y660 342x64, radius 32, fill #F4EFE6, text #0B1210 20/700 |
| Secondary button | x24 y740 342x56, radius 28, 1pt outline ink 34%, text 17/500 ink. Over camera: fill black 55%, outline white 30% |
| Scene picture (connect) | role-baby.png (1026x900) drawn 300x263 at x45 y158 (middle y290), no border; over its top 40pt a fade ground -> transparent. The art's edges equal the ground colour |
| Connect headline | centred; title 30/700/44 in y448-492, one line; sub 16/400/26, soft, from y495 (first line centre y508), max width 310, balanced |
| Icons | 24 grid, stroke 2, round caps and joins; sizes 22 unless stated |

## 3. Role (Role, RoleLight, RoleEnglish)
| Part | Metrics |
|---|---|
| Top bar | margins 24, y56, h56, gap below 8. Nunu baby's face inside a crescent moon with two gold sound arcs at the upper right: 52 high in dark; 56 by 56 tile in light, ground dark fill, radius 16, mark 42 high centred. At end: language pill h48, radius 24, padding 18, 15/500; settings 48 circle (icon 22). Both: card fill, 1pt hairline |
| Title | 28/700/40, start aligned, margins 24, top 120, two lines; max width 290 (English 270) |
| Cards | 342x284, radius 24, x24, y216 (parent) and y516 (baby), fill = ground, 1pt border (ink 14%). Whole card is one tap target |
| Art | 267x234 at card x37.5 y-16 (clipped). Dark: role-parent.png, role-baby.png. Light: role-parent-light.png, role-baby-light.png. No wash over the picture |
| Blend | from card y196: transparent -> ground over 22pt, solid ground below |
| Text block | physical left 16, right 20, bottom 14, items bottom aligned, gap 12: name 22/700/34, line 15/400/22 on one line, both ink |
| Arrow | 44 circle at end, selected fill, chevron 22 pointing forward (left in RTL, right in LTR) |

Copy: Arabic "نونو", "English", "كيف ستستخدم هذا الهاتف؟", "هاتف الوالدين" / "شاهد واسمع طفلك", "هاتف الطفل" / "ضعه بجانب السرير". English "Nunu", "العربية", "How will you use this phone?", "Parent phone" / "See and hear your baby", "Baby phone" / "Put it by the cot". RoleEnglish is the LTR mirror (dark).

## 4. Settings (Settings, SettingsLight, SettingsEnglish)
Group labels 15/500/22 secondary, inset 40. Cards x24, width 342, radius 24, card fill. Fits 844 exactly; make it scroll on shorter phones.

| Block | y | h | Content |
|---|---|---|---|
| label عام / General | 114 | 22 | |
| General card | 142 | 120 | two rows of 60, divider at 60 (inset 16) |
| label التنبيهات / Alerts | 278 | 22 | |
| Alerts card | 306 | 216 | two rows of 108, divider at 108 |
| label المراقبة / Monitoring | 538 | 22 | |
| Monitoring card | 566 | 152 | two switch rows of 76, divider at 76 |
| Privacy card | 734 | 60 | shield icon, label 18, chevron 22 forward (secondary), inset 16, gap 12 |

| Row type | Metrics |
|---|---|
| Inline (language, theme) | inset 16, gap 10: icon 22 secondary, label 18/400/28, segmented 184x44 at end |
| Stacked (sensitivity) | inset 16: icon + label line at y14 (h28, gap 12); segmented full width (310) at y50 |
| Switch | physical left 16, right 14, gap 10: icon 22, label 18/28 over sub-line 15/22 secondary (both one line), switch at end |
| Segmented | h44, padding 3, radius 22, track fill; items equal width, h38, radius 19, 15; selected = selected colours, 600; others ink 400 |
| Switch control | 48x30, radius 15, padding 3, knob 24; on = selected fill, knob at the END side; touch area 48x48. Off state not drawn: use track colour with ink knob at start |

Icons: language globe, theme half-filled circle, crying sound bars, movement pulse line, night mode crescent (same as the Live view button), floating window picture-in-picture, privacy shield.

| Item | Arabic | English | Shown value |
|---|---|---|---|
| title | الإعدادات | Settings | |
| language | اللغة: العربية, English | Language: العربية, English | the screen's language |
| theme | المظهر: تلقائي, داكن, فاتح | Theme: Auto, Dark, Light | Dark (Light on SettingsLight) |
| cry | حساسية البكاء: منخفضة, متوسطة, عالية | Crying sensitivity: Low, Medium, High | Medium |
| movement | حساسية الحركة | Movement sensitivity | Low |
| night | الوضع الليلي التلقائي / يعمل وحده عندما تظلم الغرفة | Automatic night mode / Turns on in a dark room | on |
| floating window | النافذة العائمة عند الخروج / تظهر عندما تنتقل إلى تطبيق آخر | Floating window on exit / Appears when you switch apps | on |
| privacy | الخصوصية | Privacy | |

## 5. Privacy (Privacy, PrivacyLight, PrivacyEnglish)
| Part | Metrics |
|---|---|
| Hero card | x24 y116 342x272, radius 24, card fill |
| Drawing | 240x132, centred, card y24. Stroke 2 ink, round: house walls (22,58)-(218,128), corner radius 8, and roof (8,64)-(120,4)-(232,64), both at 55%; phones 36x62 radius 8 at x52 and x152, y54; camera circle r3.5 at (70,66); speaker line (165-175,60); detail strokes at 55%; link mint 3 from (96,85) to (144,85) with r4 dots |
| Statement | 28/700/42, centred, inset 24, card y172, two lines, balanced |
| Rows card | x24 y404 w342, radius 24, padding 4 vertical / 18 horizontal, height from content |
| Row | padding 12 vertical, gap 14: icon 22 secondary (3pt top offset), title 18/600/28, body 15/400/23 secondary, balanced; 1pt hairline between rows |

Icons in order: two linked phones, person, bin, eye.

| Row | Arabic title / body | English title / body |
|---|---|---|
| statement | الصورة والصوت لا يغادران بيتك | Video and sound stay at home |
| 1 | بث مباشر بين الهاتفين / عبر Wi-Fi منزلك، مشفّر، ولا يخرج إلى الإنترنت. | Live between the two phones / Over your home Wi-Fi, encrypted, never out to the internet. |
| 2 | لا حساب ولا تسجيل / بلا إعلانات ولا تتبّع. | No account, no sign-up / No ads and no tracking. |
| 3 | لا خادم ولا تخزين / يجد الهاتفان بعضهما على شبكتك مباشرة، ولا يُسجَّل أي شيء. | No server, no storage / The phones find each other on your network, and nothing is recorded. |
| 4 | من يستطيع المشاهدة / أي هاتف على شبكة Wi-Fi نفسها يتصل دون إذن. استخدم شبكة تثق بها. | Who can watch / Any phone on the same Wi-Fi can connect without asking. Use a network you trust. |

Titles: الخصوصية / Privacy.

## 6. Connect and baby screens (Arabic, dark)
English versions are not designed; mirror the layout.

| Screen | Rim | Content, top to bottom | Buttons |
|---|---|---|---|
| Nearby | ink 30% 1.5 + mint 5 crown: 230pt each way from top centre, alpha (1-t)^1.4 | back; scene 100%; "iPhone 13" (the found device's name, LTR); "جاهز على نفس الشبكة" | primary اتصال; secondary رمز QR |
| NearbyMany | same | back; "هواتف قريبة" 30/700/56, start aligned, margins 24, top 128; one card x24 y208 342x160 radius 24, two rows of 80, divider inset 16. Row: padding 16, gap 14: phone icon 22 (white 64%), name 18/600/28 over state 15/23 (white 64%), and for a ready phone a pill h40, radius 20, padding 20, cream, "اتصال" 15/700. Rows: "iPhone 13" جاهز; "Galaxy A54" مشغول, name white 64%, no pill, disabled. Whole row is the tap target | secondary رمز QR |
| Searching | ink 16% 1.5 | back; scene 45%; three side-arc pairs centred (191,276), radii 100/135/170, each +-38 degrees, cream 1.5 round at 50/30/15%, static; "نبحث عن هاتف الطفل"; "افتح نونو على هاتف الطفل واختر «هاتف الطفل»" | secondary رمز QR |
| Unreachable | amber 4 with a 96pt gap at top centre | back; scene 35%; 72 circle at x155 y240 (ground fill, 2pt amber border) with 34 amber wifi-off icon; "تعذّر الوصول"; "تأكّد أن الهاتفين على شبكة Wi-Fi نفسها" | primary حاول مرة أخرى; secondary رمز QR |
| CameraBlocked | same as Unreachable | same layout with camera-off icon; "الكاميرا مغلقة"; "اسمح لنونو باستخدام الكاميرا والميكروفون" | primary فتح الإعدادات (OS settings); secondary حاول مرة أخرى |
| Scan | rim becomes the frame: 260 square at x65 y292, radius 36, mint 4 | full-screen camera; outside the frame black 55%; back over camera; "وجّه الكاميرا نحو الرمز على هاتف الطفل" 30/700/48, centred, margins 40, top 592, two lines (scan.png is a mock camera frame) | none |
| BabyWaiting | cream 24% 2, breathing opacity 1 to 0.4 to 1 in 6s ease-in-out (static if reduced motion) | back; scene 100%; "جاهز"; "بانتظار هاتف الوالدين". No device name | secondary رمز QR |
| BabyQr | same as BabyWaiting | back; cream 280 square, radius 32, at x55 y188; QR modules #0B1210, level M (mock: version 3, 29 modules of 8 = 232, padding 24; content is the web URL, the app encodes its own LAN pairing payload); "امسح الرمز بهاتف الوالدين" 30/700/48, centred, margins 48, top 508 | secondary إخفاء الرمز |
| BabyLive | mint 3 + sound bars: width 3, pitch 8, round caps, inward, mirrored from bottom centre, 17 per side, length 3-12 | camera full screen; top scrim 150 (black 78% -> 55% at 60% -> 0); bottom scrim 220 (82% -> 60% at 55% -> 0); top row x28-362, y56, h32, gap 12: "متصل" 20/600 then timer "1:24:07" 16 tabular LTR at start, "هاتف واحد يشاهد" 16 white 86% at end; hint "تنطفئ الشاشة بعد 30 ثانية" 16/26 white 82%, centred, top 694 | secondary إنهاء (over camera) |
| BabyDim | white 12% 1 | #000. One column centred horizontally and vertically: 80 circle, 1.5 border mint 45%, video camera icon 36 mint 85%; 24 below, "متصل" 26/600/38 white 72%; 4 below, "المس الشاشة لإظهار الكاميرا" 17/400/28 white 55%. Whole screen is the tap target | none |

## 7. Contrast
Soft text on ground 9.0, primary button 17.3, secondary on cards about 7 (both themes), BabyDim title about 10, sub line about 6. Role card text sits on solid ground colour.
