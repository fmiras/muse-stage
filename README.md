# Muse Stage / DIY Muse Charm on a Raspberry Pi

A DIY replacement for the Muse Charm, built by Federico Miras with his
Muse agent ("Fred"). Start here: this README is written so an agent (or a
human) with zero prior context can pick the project up and continue it.

## Why this exists

The official Muse Charm does not work as a standalone cellular device in
Argentina: its eSIM is a soldered Verizon line, US only, no roaming, and a
separate eSIM cannot be loaded. Outside the US it only works on WiFi or
Bluetooth tethered to a phone. Federico decided on 2026-12-08 not to buy it,
and on 2026-12-11 to build his own equivalent from parts he already owns.

## The plan (hybrid, two devices)

1. **Raspberry Pi 3 B+ (owned) = the brain at home.** It runs the official
   Muse Gadgets Linux SDK, so Federico's own Muse can run commands, read
   and write files, chat and (optionally, later) do live voice calls on it.
   Attached to the Pi is a 3.5 inch SPI display that runs **Muse Stage**: a
   fullscreen kiosk page that Muse can push any dynamic content to.
2. **Waveshare ESP32-S3-Touch-AMOLED-1.75C (not bought yet) = the face.**
   A round 466x466 AMOLED board with dual mic array and speaker. The Muse
   Gadgets ESP32 firmware already implements the Charm-like loop on it:
   animated Muse avatar, push-to-talk, settings, battery. It gets flashed
   with the Muse Gadget Web Flasher, no compiling. See
   docs/project-context.md for the buy link, price history and warnings.

Neither device gives cellular by itself. Standalone cellular in Argentina
would need a 4G modem/HAT with a local SIM added to the Pi. Not planned now.

## Repository layout

- `pi/` : everything that goes on the Pi's SD card.
  - `setup-muse-pi.sh` : zero-touch first-boot installer (SDK, Stage, kiosk,
    pairing service, display.show command). See pi/README.md.
  - `stage.html` : the working local Stage v1 that runs on the Pi
    (clock, text, image, web page, split, timer, animated avatar; fully
    offline, no external requests).
  - `display-show` : the display.show command implementation (Python).
  - `user-data-snippet.yaml` : the cloud-init runcmd block appended to the
    card's user-data so the setup runs on first boot.
- `preview/index.html` : the richer Muse Stage preview (11 content types,
  priority/interrupt logic, tap log). It was built as an interactive demo
  page and is the design target the Pi version grows toward. Its demo photo
  assets are not in this repo (binary files); the page falls back gracefully.
- `docs/project-context.md` : full history, every verified fact, decisions
  and open items. Read this before proposing changes.
- `docs/flash-card-grok-instructions.md` : the complete, self-contained
  instructions for flashing the SD card on Federico's Mac (written for the
  "Grok bot" that can operate his Mac, usable by any agent or human).
- `docs/after-flash.md` : what happens after the card is written, step by
  step, and who does each step.

## Current status (2026-12-12)

- SD card: a new 64 GB microSD, F3 tested OK by Federico. In his Mac's SD
  reader it is `disk39`, SanDisk SDSN64G, 63.9 GB, exFAT volume `MUSEPI`.
  This is the confirmed target disk for the flash. No other external disk
  was connected when it was identified.
- OS decision: Raspberry Pi OS **32-bit with desktop, Trixie** (current).
  Not Legacy, not Bookworm. The Muse Gadgets Linux SDK requires Bullseye
  or later, and a Trixie (Debian 13, armhf, Python 3.13) deployment is
  documented in the SDK's own community notes.
- Flash method: one Terminal command prepared for Federico to paste on his
  Mac (he types his own admin password). Raspberry Pi Imager cannot be
  clicked by the Mac-controlling bot, which is why the command route exists.
- Zero-touch setup: prepared and syntax-checked (this repo, pi/). It is NOT
  yet on a card: the flash itself has not been confirmed done.
- Muse Stage preview: built, verified, QR codes generate fully offline.
- **Blocked: the 3.5 inch display driver.** These GPIO/SPI displays have
  model-specific drivers and the wrong one kills video output. Nobody has
  identified Federico's exact display yet. A photo of the back of the
  display is required before any driver is chosen. Do not guess this.
- ESP32 board: not bought. Before buying, Federico must confirm that
  Settings > Devices exists in his Muse app (Muse Gadgets has not
  officially launched in Latin America; without that menu nothing pairs).

## Hard rules for any agent continuing this

1. **Never trial-and-error on Federico.** Verify the complete procedure in
   the official source before giving him a first step, and give one
   complete, ordered plan. If the official source says there is no other
   variant, say so instead of inventing one.
2. **Secrets never travel through chat or this repo.** The WiFi password,
   Federico's Mac admin password, his Pi user password and the Muse
   Gadgets SDK token are entered by Federico locally, every time. The SDK
   token reaches the Pi only as the file `muse-token.txt` that he creates
   himself on the card's boot partition; the setup script deletes it after
   installing. See docs/flash-card-grok-instructions.md.
3. **Disk safety:** the only disk that may ever be erased is the confirmed
   SD card (disk39 at identification time; re-confirm before writing, disk
   numbers can change). Stop and report if anything does not match.
4. **Local prices and availability** are only asserted with the exact
   listing open in the same session. Prices in the docs are dated
   observations, not current quotes.
5. Federico's standing decisions: no reflash to Legacy/Bookworm for the
   display (reflashing later is cheap if ever needed); voice and the wake
   word come last, after the Stage works; the display attaches only after
   its driver is installed (first boots are on HDMI).

## The 30 second version of what remains

1. Flash the card (docs/flash-card-grok-instructions.md), including the
   zero-touch files, then eject.
2. Federico creates `muse-token.txt` on the card, puts the card in the Pi,
   powers it on HDMI. The Pi sets itself up and opens a pairing window.
3. Federico taps Add Device in the Muse app. Done: his Muse can then
   work on the Pi remotely, install the display driver (once the display
   is identified), and push content to the Stage.
