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
   Attached to the Pi is a 3.5 inch SPI display (LCDwiki MPI3501) that runs
   **Muse Stage**: a fullscreen kiosk page that Muse can push any dynamic
   content to.
2. **Waveshare ESP32-S3-Touch-AMOLED-1.75C (not bought yet) = the face.**
   A round 466x466 AMOLED board with dual mic array and speaker. The Muse
   Gadgets ESP32 firmware already implements the Charm-like loop on it:
   animated Muse avatar, push-to-talk, settings, battery. It gets flashed
   with the Muse Gadget Web Flasher, no compiling. See
   docs/project-context.md for the buy link, price history and warnings.

Neither device gives cellular by itself. Standalone cellular in Argentina
would need a 4G modem/HAT with a local SIM added to the Pi. Not planned now.

## Repository layout

- `pi/` : everything that goes on the Pi's SD card (copied to the boot
  partition's `muse-stage/` folder). See pi/README.md.
  - `muse-early.sh` : first-boot early step (cloud-init bootcmd, before the
    desktop starts). Installs the Muse screen, its autostart entry and the
    touch calibration, so the very first login already shows progress.
  - `muse-screen` : the full-screen GTK program on the 3.5 inch display:
    setup progress, then pairing instructions with the exact device name,
    then it hands over to the Muse Stage (Chromium kiosk).
  - `muse-status` : tiny helper root uses to tell the screen what to show
    (/var/lib/muse-pi/status.json).
  - `setup-muse-pi.sh` : zero-touch first-boot installer (Chromium, SDK,
    Stage, display.show command, pairing loop), reporting each step.
  - `muse-pair-loop` : opens the Muse Gadgets pairing window again and
    again until paired (muse-pair.service), and shows it on the screen.
  - `stage.html` : the working local Stage v1 (clock, text, image, web page,
    split, timer, animated avatar; fully offline).
  - `display-show` : the display.show command implementation (Python).
  - `user-data-snippet.yaml` : the cloud-init bootcmd + runcmd merged into
    the card's user-data.
  - `config-display.txt` : the 3.5 inch display driver line for config.txt.
- `mac/` : run on Federico's Mac.
  - `flash-musepi.sh` : erase, write, verify and customize a fresh card in
    one command (Federico runs it in Terminal and types his own passwords),
    then applies the Muse layer.
  - `update-card.sh` : applies the current `pi/` layer, user-data merge and
    display driver to an already flashed, never booted card. No admin
    password needed.
- `preview/index.html` : the richer Muse Stage preview (11 content types,
  priority/interrupt logic, tap log). The design target the Pi version
  grows toward. Its demo photo assets are not in this repo.
- `docs/project-context.md` : full history, every verified fact, decisions
  and open items. Read this before proposing changes.
- `docs/flash-card-grok-instructions.md` : how the card is flashed and the
  safety stops (now: run mac/flash-musepi.sh).
- `docs/after-flash.md` : what happens after the card is written, step by
  step, and who does each step.

## Current status (2026-12-12)

- **Card flashed, verified and ready**: SanDisk SDSN64G 64 GB (`disk39` in
  the Mac's reader) with Raspberry Pi OS 32-bit desktop, Trixie,
  **2026-12-12** release (official SHA256 checked, read back byte for byte).
  Settings in cloud-init (Imager 2.x format): hostname `muse-pi`, user
  `fefo`, SSH, WiFi `Fefo & Nella` (AR), timezone Buenos Aires. Federico's
  `muse-token.txt` is on the card (48 bytes, the exact length of an SDK
  token; never opened by an agent).
- **3.5 inch display identified** from the photo of its back: "3.5inch RPi
  Display, 480X320 Pixel, XPT2046 Touch Controller" = LCDwiki **MPI3501**
  (ILI9486 + XPT2046, SPI). Driver: `dtoverlay=piscreen,drm,rotate=90,invy`
  with `vc4-kms-v3d` off, already in the card's config.txt. Details and
  sources in docs/project-context.md.
- **Display first, no HDMI needed**: the first boot shows setup progress and
  then the pairing instructions on the 3.5 inch display itself.
- Not yet confirmed on the real hardware: panel orientation and touch
  direction (both are one-word changes in config.txt if wrong), and the
  whole first boot. Next step is Federico powering the Pi on.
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
   himself on the card's boot partition (`pbpaste > /Volumes/bootfs/muse-token.txt`);
   the setup script deletes it after the SDK installs.
3. **Disk safety:** the only disk that may ever be erased is the confirmed
   SD card (disk39, SDSN64G, 63,864,569,856 bytes; re-confirm before
   writing, disk numbers can change). mac/flash-musepi.sh enforces this and
   stops on any mismatch.
4. **Local prices and availability** are only asserted with the exact
   listing open in the same session. Prices in the docs are dated
   observations, not current quotes.
5. Federico's standing decisions: no reflash to Legacy/Bookworm for the
   display; voice and the wake word come last, after the Stage works; the
   display driver goes in before the display is used (now done: it is in
   config.txt from the first boot, so the display can be attached for it).
6. **Do not use the display vendor's LCD-show scripts** (goodtft or
   Waveshare). They rewrite config.txt for X11 and break Trixie's Wayland
   desktop. The kernel's piscreen overlay is the driver.
7. Scripts that ask for passwords run in Federico's own Terminal app, not
   with `!` inside Claude Code (no keyboard there).

## The 30 second version of what remains

1. Federico: display on the Pi, card in, power on (official 5V/2.5A supply).
   The 3.5 inch screen shows the setup progress, then the pairing screen.
2. Federico: Muse app > Settings > Devices > Developer mode (allow community
   devices) > Add Device > the `MuseGadgetXXXXXX` name on screen > accept >
   pick the WiFi. The screen shows "Paired", then the Stage.
3. Agent: verify both directions (docs/after-flash.md), confirm orientation
   and touch, then grow the Stage (port the preview's content types).
