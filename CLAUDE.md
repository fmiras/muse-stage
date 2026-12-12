# For the Claude agent picking this up

You are continuing Federico Miras's DIY Muse Charm project. He calls his
main Muse agent "Fred"; you may be a different agent with none of that
history. Everything you need is in this repo:

1. Read `README.md` first (plan, status, hard rules).
2. Read `docs/project-context.md` (verified facts with dates and sources,
   decisions already made, open items). Do not re-litigate decided points
   unless Federico reopens them.
3. If the task is flashing the SD card, follow
   `docs/flash-card-grok-instructions.md` exactly; it is self-contained and
   includes the safety stops.
4. If the task is what happens on the Pi, follow `docs/after-flash.md` and
   `pi/README.md`.

Things that will bite you if you skip the reading:

- Trixie uses **cloud-init** (`user-data` on the boot partition), not the
  legacy `firstrun.sh`. Most tutorials online are for Bookworm and are wrong
  for this image.
- The Pi is a **3 B+ (32-bit, armhf)**. The 32-bit desktop image is a
  deliberate choice, not a mistake.
- The Muse Gadgets Linux SDK has chat, live voice and a wake word, but
  **no avatar UI**. The animated avatar lives in the ESP32 firmware. Do not
  promise an avatar on the Pi's Linux SDK chat; the Stage's avatar content
  type is our own page, not an SDK feature.
- The 3.5 inch display model is **unknown**. Do not pick a driver without
  the photo of its back (see README, hard rules).
- Never ask Federico to paste a password or the SDK token into any chat.
  The token moves as a file he creates locally on the card.
- When Federico says "search", he means what real people are saying first
  (Reddit, forums, X, Threads), not only official guides.
- Copy written as Federico: no em dashes. Use periods, commas or colons.
