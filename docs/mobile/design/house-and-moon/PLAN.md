# House and moon: build plan

The approved look for every screen of the Flutter app. It replaces the near-black design. Behaviour does not change except where this file says so. `PRODUCT.md` stays the behaviour reference.

## Sources

- `screens/*.png`: approved pictures, 390x844 at 2x. They are the target. Match layout, colour, size and order.
- `html/*.dc.html`: exact values. Every number, colour and svg path is there. `house.py` and `gen.py` hold the drawing functions (`house`, `cot`, `parent`, `baby`, `crib`, `phone`, `moon`, `mface`, `snd`, `hills`, `hill`, `stars`) and the colour sets `day` and `ngt`. Port their coordinates; do not redraw by eye.
- The baby photo in the pictures stands for the live video. The QR in the pictures is a stand-in; use the real one.

## The idea

- The house shows the connection. Baby room upstairs, parent room downstairs.
- The moon shows how the baby is, and opens the night log on the live view.

## Foundation

1. Fonts: `assets/fonts/BalooBhaijaan2-Variable.ttf` (family `BalooBhaijaan2`, weight 700) for titles, room names, status words. `ReadexPro` for everything else.
2. `AppColors`: replace the old palette by semantic tokens from `day`, `ngt` and the live colours (panel `#1F2C4C`, control `#2C3B62`, cream `#FFF6E3`, amber `#FFC857`, fault `#FF8A73`, quiet moon `#E3B04B`, waiting moon `#C9B98F`, lost moon `#8791A8`, secondary live text `#D5DCEC`). Delete tokens that end unused.
3. Shared drawing in `lib/core/widgets/house/`: small `CustomPainter`s on a 390-wide design space scaled to the box: `HouseScene` (theme, baby room lit or not, link none / ok / broken, mirrored for LTR), `HillsBackground`, `MoonFace` (asleep, awake, sad, crying, waiting, lost, plus sleep mask and earmuffs props), `SoundArcs` (0 to 4 pairs), `HillPanel` (the curved bottom panel, optional edge colour). One painter file per thing. No image assets for these drawings.
4. Buttons: `PrimaryButton`, `SecondaryButton`, `RoundIconButton`, `SegmentedControl`, `NunuSwitch` take the new colours: 56 high, radius 28. Extend the existing widgets; do not add parallel ones.
5. Remove what ends unused: `edge_rim*`, scene photos in `assets/images/role-*.png`, `scene_headline`, scrims, `fault_badge`, `nunu_mark` only if nothing uses it. The app icon and splash stay.

## Theme rule

Day and night follow the theme setting on: choose phone, settings, privacy, finding pages, unreachable, blocked, no microphone, baby QR. Live view, scan, baby waiting, baby live and dim always use the night colours.

## Screens

Order, texts and states are in the pictures. Extra rules:

| Screen | Rules |
|---|---|
| Choose phone | `roleTitle` becomes "Where will this phone be?" / "أين سيكون هذا الهاتف؟". Each room is one button covering the whole room, label "name. line". English mirrors the scene. |
| Searching | Baby room grey and empty. Arcs beside the moon move slowly; still with reduced motion. |
| Nearby | Both rooms lit, dotted line whole. Pressing Connect keeps the scene, button text "Connecting", disabled. Busy: as PRODUCT.md. |
| Several phones | List scrolls between title and QR button when longer than the room. |
| Unreachable | Line broken with the red cross. |
| Network access off | Moon with sleep mask layout, wifi-off badge, texts as now. |
| No microphone | Sad moon with earmuffs and mic badge. Try again / Skip; refused: Open settings / Skip. |
| Camera off | Moon with sleep mask and camera badge. |
| Scan | Camera picture behind, frame corners amber, hill panel with moon and title. |
| Live | Hill panel, moon on its crest, three controls (sound, flash, night from the start edge), one status row. On = amber ring and icon, off = plain. The moon is the button that opens the night log (label `nightLog`), replacing the handle; swipe up keeps working. Unseen events: amber 10 px dot at the moon's upper end side. Quiet: arcs follow the loudness from 0 to 1 pair. Crying: crying moon, arcs 1 to 4 by loudness, amber panel edge, status amber. |
| Live, tapped clean | Only the picture. Crying shows only the small crying moon with arcs at the bottom, no panel. A new fault brings everything back, as now. |
| Flash on | Swipe bar 56 high above the moon, as in the picture. |
| No sound | Waiting moon, amber status. |
| Reconnecting | Picture dimmed 45%, waiting moon, controls dimmed. |
| Lost, camera stopped | Picture dimmed 68%, grey moon, coral panel edge and status, two centred lines with last picture time and what to check. |
| Video paused | Waiting moon, status "Video paused", picture dimmed 45%. |
| Night log | Hill sheet with the moon on top, title `nightLog`, ribbon, events, Settings row. Empty night: ribbon and Settings row only. |
| End question | Hill sheet. Primary is `keepWatching`, secondary is `end`. Same for the baby phone with `babyEndBody`. |
| Floating window | Video, 3 px quiet or 5 px amber / coral border, small moon at the bottom, arcs only while crying. No text. |
| Baby waiting, baby live | Full camera picture, hill panel, sleeping moon. |
| Baby dim | True black, moon outline, title and line, centred, the existing slow shift. |
| Settings | As the pictures. The body lines under the two switches are removed, with their l10n keys. |
| Privacy | House with the link, statement, one white card with the four points. |

Safe areas: tops in the pictures assume a 47 px status bar; use the real inset plus the same gap. Bottom panels extend under the home indicator. At 320 wide or large text nothing may overflow; pages other than the live view scroll when they do not fit.

Motion: the moon changes face with a 250 ms cross fade, arcs ease 200 ms, page elements do not animate in. Everything still when reduced motion is on.

Accessibility: touch targets 48 or more, drawings hidden from screen readers, every button labelled, text contrast 4.5:1.

## Code rules

No comments. No new packages. Reuse blocs, events and repositories as they are; this is a view change. Directional padding only. Views stay thin; painters hold the drawing. Keep each file under about 250 lines. If a painter needs clever code, simplify the drawing instead.

## Tests

Update the existing widget tests that name removed widgets or texts. Add one widget test per new behaviour only: the moon opens the night log, `keepWatching` is the primary button, rooms open the right route. Write the pictures test `test/screens/house_pictures_test.dart` that renders every screen in this plan at 390x844 with real fonts to `build/house/*.png` for comparison (not a golden assertion).

    flutter analyze
    flutter test <changed test files>
    flutter test test/screens/house_pictures_test.dart

Run nothing else.
