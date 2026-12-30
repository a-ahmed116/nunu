# Nunu mobile

Everything needed to build the Flutter app for Android and iPhone.

| File | Content |
|---|---|
| [PRODUCT.md](PRODUCT.md) | what the app does, all owner decisions |
| [ARCHITECTURE.md](ARCHITECTURE.md) | connection, protocol, night mode, detection, floating window, native API, security |
| [PLATFORM.md](PLATFORM.md) | Android and iPhone configuration, versions, known traps |
| [DESIGN.md](DESIGN.md) | tokens, widgets, motion, copy, screenshot check |
| [PLAN.md](PLAN.md) | phases with steps, done-when and tests |
| [CURSOR_PROMPTS.md](CURSOR_PROMPTS.md) | prompts to paste |
| [DEVICE_TESTS.md](DEVICE_TESTS.md) | what to test on real phones, Gate A and Gate B |
| [IOS_BUILD.md](IOS_BUILD.md) | iPhone builds without a Mac, SideStore |
| `config/` | configuration files to copy |
| `design/` | approved pictures, measurements, exact HTML values, images, font, sounds, cry model |
| `tools/compare_screens.py` | design against app, side by side |
| `../../mobile/AGENTS.md` | rules Cursor reads first |

## Order

1. These documents, both mobile workflow files and the `paths-ignore` change in `ci.yml` are on `master`. GitHub can only start a workflow by hand when its file is there.
2. Prompt 1. Then Gate A on your phones. Prompts 2A, 2B and 2C can run meanwhile.
3. If the iPhone window failed at Gate A: prompt 1B, then test again.
4. Prompt 3. Then Gate B.
5. Prompt 4.

Six requests when all goes well, seven with 1B.

## Biggest risks

| Risk | When it is known | If it goes wrong |
|---|---|---|
| iPhone floating window with live video | Gate A | six documented ways to fix it, prompt 1B |
| iPhone code is written without a Mac | every workflow run | errors come from the run log; run limits per phase |
| Night picture quality without infrared | Gate B | tuning constants; the red glow is the last step |
| Wrong or missed cry alerts | Gate B, full night | thresholds per system |

## Font, sound and model sources

Readex Pro: SIL Open Font License, text beside the font. `yamnet.tflite`: Google MediaPipe model storage, SHA-256 `4d8b4a53282dc83ef04e3e7dbc4fbc98082e34e44ed798e16c3a0cdd4c584faf`. Sounds were generated for this project.
