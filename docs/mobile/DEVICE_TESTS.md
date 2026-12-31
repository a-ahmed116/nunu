# Tests on real phones

Emulators and simulators cannot prove these. The owner runs them with two phones on the home Wi-Fi: one Android and the iPhone. Write the result next to each line and paste failures into the next Cursor request together with the diagnostics log.

Before starting on the iPhone: SideStore VPN off, silent switch on, Low Power Mode off.

## Gate A, after Phase 1 (floating window over Wi-Fi)

Phase 1 is a plain test screen, not the design. **The iPhone floating window must pass before Phase 3 starts.**

| # | Do | Pass when |
|---|---|---|
| A1 | Android is baby, iPhone is parent. Start both | iPhone lists the Android phone and shows live video with sound |
| A2 | On the iPhone go to the home screen | floating window opens by itself with moving video. There is no button for it, so this must work |
| A3 | Leave it 30 min, using other apps | video still moves, sound still plays |
| A4 | Lock the iPhone for 10 min, unlock | sound played while locked; video returns |
| A5 | Return to Nunu from the window | live view returns without reconnecting |
| A6 | Turn on "cycle rim" on the test screen, then go to the home screen | rim in the window changes colour every 5 s |
| A7 | Swap roles: iPhone is baby, Android is parent. Go home on Android | floating window opens with moving video |
| A8 | Leave Android 30 min, screen off for 10 of them | sound keeps playing |
| A9 | Turn off the router's internet, keep Wi-Fi on. Connect again | works without internet |
| A10 | Turn Wi-Fi off on one phone for 5 s, then on | video returns by itself |

If only A2, A3 or A6 fail on the iPhone: give Cursor prompt 1B from `CURSOR_PROMPTS.md`.

## Gate B, after Phase 3 (everything)

| # | Do | Pass when |
|---|---|---|
| B1 | Choose phone, Settings, Privacy in Arabic, English, dark and light | match the pictures |
| B2 | Connect from the nearby list, then again with the QR code | live in a few seconds both ways |
| B3 | Tap the picture twice | everything hides, then returns |
| B4 | Hide everything, play a baby crying video next to the baby phone | amber rim only, chime, entry in the night sheet |
| B5 | Same with the app in the background | notification and chime |
| B6 | Turn the room light off | night mode turns on by itself, the picture gets clearer |
| B7 | Turn night mode off by hand, wait 2 min in the dark | stays off |
| B8 | Light on, then off | automatic works again |
| B9 | Make the room fully dark | baby phone glows faint red; the baby can still be seen |
| B10 | Flash on, wait | turns off after 60 s |
| B11 | Turn off the baby phone completely | "Connection lost" within about 12 s; in the background a silent notification; no sound, no vibration |
| B12 | Refuse the microphone on the baby phone, then Skip and connect | warning screen first; the parent sees "No sound" with the controls |
| B13 | Lock the iPhone while it is the baby phone | parent sees "Video paused"; no alarm |
| B14 | Leave the baby phone 30 s, tap it | goes black, tap shows the camera |
| B15 | Baby phone on battery, no charger | connects and works, nothing asks for a charger |
| B16 | Second parent phone joins | both watch, baby phone says 2 |
| B17 | Full night, baby on a charger or not, parent beside the bed | no false fault; note battery use, heat and wrong cry alerts |

B4, B6 and B17 decide the detection and night numbers. Note what was wrong and how often; the values are constants made for tuning.
