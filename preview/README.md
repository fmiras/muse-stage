# Muse Stage preview

`index.html` is the source of the interactive Muse Stage preview page:
a working demo at true 480x320 proportions (the Pi's 3.5 inch display)
with 11 switchable content types (image, timer, meeting card, server
status, photo, animated avatar with idle/listening/thinking/speaking
states, split screen, checklist, chart, QR code, big text), the
urgent-interrupt / queue / ambient priority logic, and a tap log that
simulates the Pi's send-user-msg path back to Muse.

QR codes generate entirely inside the page (no external library, works
offline), verified 2026-12-12 with zero external requests.

The demo photos it references (assets/*.webp in the original) are not in
this repo because this snapshot is text-only; image content types fall
back gracefully without them. The Pi's own Stage lives in ../pi and is
the version that actually ships on the device; this preview is the
design target it grows toward.
