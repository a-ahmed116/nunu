# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

Parents and carers watching a sleeping baby from another room while they are awake: cooking, working, watching TV. Often tired, often one-handed, sometimes in a dim room. Arabic-first, with English as a one-tap switch. Two people may each hold a role: whoever sets the baby phone beside the cot, and whoever watches on the parent phone (up to 3 parent phones per baby phone).

## Product Purpose

Nunu (نونو, "little baby" in everyday Arabic) turns any two phones into a baby monitor, in the browser, with no app-store download, no account and no changes to phone settings. The job: start watching in under 30 seconds and trust that it is working. Success means a parent never misses a cry or a fault, and never wonders whether the monitor silently stopped.

## Positioning

Free and public, and private by construction: video and sound travel directly between the two phones over the home Wi-Fi and never pass through a server. The server only introduces phones on the same network and sends notifications. No accounts, no analytics, no recordings, no database.

## Operating Context

- Baby phone: plugged in beside the cot, screen kept black so it does not light the room; it runs crying and movement detection locally.
- Parent phone: held or lying nearby while the parent does other things; watched full-screen, in a floating window (Android), or via notifications (iPhone installed app).
- Each session: parent taps Connect, both phones show the same 4-digit code, the baby phone taps Accept. Nothing is remembered and nothing reconnects on its own.
- Devices: Android Chrome and iPhone Safari (iOS 18.4+), tab or installed to the Home Screen.

## Capabilities and Constraints

- Same Wi-Fi only; QR code backup when a phone is not listed. QR tokens and connection codes expire after 60 s (the baby phone's QR renews itself while shown).
- Alerts: gentle chime and spoken alert for crying, movement and waking; a loud siren and red only for faults (connection lost, camera/mic stopped, unplugged, screen off).
- Works offline after the first visit for opening the app; connecting needs internet.
- Must stay within the Cloudflare Workers free plan.
- Never asks users to change phone settings.
- Terminology: "baby phone", "parent phone", Connect, Accept, Float.

## Brand Commitments

- Name: Nunu / نونو.
- Voice: calm and reassuring. No cute baby clichés.
- Arabic copy is simple Modern Standard Arabic that reads naturally across the Arab world; all copy is written in both languages, never machine-translated at runtime.
- Avoid: Inter everywhere, purple-to-blue gradients, cards inside cards, grey text on coloured backgrounds, icon tiles above every heading, the cream-and-serif "tasteful default".

## Evidence on Hand

No testimonials, usage numbers, press or reviews exist. Do not fabricate any.

## Product Principles

1. Safety before features: a monitor that fails silently is worse than one with fewer features. Every fault is loud and named.
2. Trust is visible: the parent can always see that the monitor is working.
3. Nothing leaves the home: no recordings, no media on a server, nothing stored after the session.
4. No setup burden: the app explains itself on first use; no instructions to read, no settings to change.
5. Explicit consent per session: phones connect only after Connect and Accept.

## Accessibility & Inclusion

WCAG AA contrast; touch targets at least 48 px; readable at arm's length; right-to-left first; dark theme first with a light theme. A safety notice on first use states this is not a medical device, does not monitor breathing, and does not replace safe-sleep practice.
