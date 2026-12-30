# Live view metrics (390x844 pt)

## Colours
| Token | Value |
|---|---|
| mint (quiet rim, ribbon) | #7FCDB0 |
| amber (cry, low battery) | #FFB020 |
| red (fault) | #FF5A4F |
| cream (text, filled buttons) | #F4EFE6 |
| ink (on cream) | #0B1210 |
| sheet fill | #0E1513 |
| movement mark | #BDB7AC |
| glass button | #0B1210 @70%, border 1.5 white @35% |

## Type: Readex Pro 400/600/700
| Use | Size/weight, colour |
|---|---|
| status word | 20/600 cream; amber crying; red lost |
| connection timer | 16/400 tabular, white 82%, H:MM:SS |
| battery | icon 18 + 16/400, white 82%; low: amber, non-charging icon |
| lost message | 17/400 cream, one line, centred, box top 688 line 28 |
| row text shadow | y1 blur4 black 70% |

## Status row (only text on the live view)
Start edge inset 26 (RTL right edge x364, LTR x26), box top 52 height 32 (centre y68), gap 12, order: word, timer, battery. No name, no dot, no headline. Lost: timer frozen, no battery. Reconnecting: no battery.

## Picture overlays (black)
| Layer | Value |
|---|---|
| top scrim | height 130: 34% at 0, 28% at y84, 0 at y130 |
| bottom scrim | height 170: 30% -> 20% at 55% -> 0 |
| full dim | lost 75%, reconnecting 45%, end confirm 50% (below sheet) |
| night mode off (mock of a dark room) | 72% |
| clean view | no scrims |

## Rim (outer rect inset 6, radius 44, drawn above everything)
| State | Value |
|---|---|
| meter bars | width 3, round caps, pitch 8 along path from bottom centre, mirrored, along inward normal; length = visible length past base; line runs base-1 to base+len-1.5 |
| quiet | base 3, mint, group opacity 85%; 15 bars, lengths from centre out 6, 5, 5.6, 4.6, 5.4, 4.4, 4.8, 4; loop 4 s |
| crying | base 6, amber; bar k (u=8k) while u <= 778 (reaches y=230): 24 * (1-u/778)^0.75 * (0.74+0.17cos1.25k+0.09cos2.9k) * (1-0.45exp(-((u-179.6)/34)^2)); loop 1.6 s |
| animation | 6 frames: PULSE[(f + k//4) % 6] * (1 - 0.14*((5k+3f) % 4)/3), PULSE = 1, .8, .92, .72, .96, .84; frame 0 = full |
| lost | solid 6 red, centreline inset 9, radius 41, visible gap 96 at bottom centre, round caps |
| reconnecting | 6 cream 50% full loop + 120 white segment, starts 118 along the path from top centre clockwise (wraps top-right corner), one lap 2.4 s |
| reduced motion | static frame 0 |

## Chrome
| Element | Value |
|---|---|
| close | 44 circle, centre (50,68) (English (340,68)), black 40%, border 1 white 18%, X icon 20 white 82%; give it a 48 hit area |
| handle | 36x4 white 55%, centre y708, hit 96x48 |
| unseen dot | 7 amber, centre x about 169, y708 (LTR mirrored) |
| controls | 3 x 60 round, centre y762, centres x 291 sound, 195 flash, 99 night (English mirrored), icon 28 |
| on | fill cream, icon ink |
| off | fill #0B1210 62%, border 1.5 white 35%, icon white |
| default | sound on, flash off, night on |
| sound muted | off style with muted-speaker icon |
| reconnecting | whole control layer 40%, disabled |
| stop alarm pill | left 28, top 730, 334x64, r32, cream, 20/700 ink |
| clean view | tap picture toggles; hides row, close, handle, controls, scrims; quiet hides rim; crying keeps amber rim and bars |
| icons | 24 grid, stroke 2, round caps and joins |

## Sheets
| Element | Value |
|---|---|
| frame | left/right 17, bottom y827, radius top 28 / bottom 33, fill #0E1513, border 1 white 10% |
| content | x 41..349 (width 308) |
| night sheet top | 455; handle 36x4 centre y475 |
| ribbon | baseline 543; 84 bars pitch 3.65, newest at left; quiet 2.2 wide mint 55% h4..12; event 2.5; now 3 cream h38 + dot r3.5 at h48 |
| event heights by minute | m7 30, m8 22 movement; m25 48, m26 40 cry; m42 32, m43 24 movement |
| axis | 14 white 68%, box top 551, tabular |
| rows | top 579, 56 each, divider 1 white 9%, gap 16; time 17 white 72% w48; marker 3x18; kind 18; duration 14 white 65% |
| settings row | top 747 h56; icon 24, label 18, chevron 20 white 65% pointing forward |
| end sheet | top 567; title 22/700 line 34 at y591; body 16/26 white 82%, gap 4 |
| end buttons | 308x56 r28 18/600: "إنهاء" cream y679; "متابعة المراقبة" y747 border 1.5 cream 55% |

## Picture in picture
| Element | Value |
|---|---|
| window | 132x234, radius 16, left 16, top 560, shadow y8 blur24 black 35% |
| crop of 390x844 frame | x 80, y 170, width 230, height about 408 |
| rim | 3 mint quiet, 5 amber crying, inside the window; no bars, text or buttons |
