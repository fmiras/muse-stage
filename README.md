# Muse Stage / DIY Muse Charm on a Raspberry Pi

A DIY replacement for the Muse Charm, built by Federico Miras with his
Muse agent ("Fred"). Start here: this README is written so an agent (or a
human) with zero prior context can pick the project up and continue it.

## Build your own Muse Pi

Anyone with a Muse account can set this up. What you need:

- A Raspberry Pi with Bluetooth (built and tested on a **Pi 3 B+**), its
  official power supply (5V 2.5A, or 3A), and a microSD card of 8 GB or more.
- Optional: the 3.5" "3.5inch RPi Display" for the GPIO header (LCDwiki
  MPI3501, ILI9486 + XPT2046; the back of the board says "3.5inch RPi
  Display, 480X320 Pixel, XPT2046 Touch Controller"). Without it, use any
  HDMI monitor.
- A Mac (the flashing scripts use diskutil), with Homebrew `openssl` and `xz`.
- The Muse app with **Settings > Devices** (Muse Gadgets is not available
  in every country), and an SDK token from gadgets.muse.ai (Account > SDK
  tokens).

Steps:

1. `git clone https://github.com/fmiras/muse-stage && cd muse-stage`
2. `cp muse-pi.conf.example muse-pi.conf` and fill it in: hostname, Pi user,
   WiFi name and country, timezone, and `MUSE_DISPLAY=mpi3501` if you have
   that 3.5" screen (`none` for HDMI). This file stays on your Mac
   (git-ignored). Passwords never go in it.
3. Card in the Mac's reader. In the **Terminal app**:
   `bash mac/flash-musepi.sh`. It downloads and verifies Raspberry Pi OS,
   lets you pick the card, asks for the Pi and WiFi passwords and your Mac
   admin password (typed only by you), writes and verifies the card, and
   adds the Muse layer.
4. Copy your SDK token, then `pbpaste > /Volumes/bootfs/muse-token.txt`,
   and `diskutil eject <disk>`.
5. Screen on the Pi (if you have the 3.5"), card in, power on. The screen
   shows the setup progress, then "Pair with your Muse" with the exact
   device name: in the Muse app, Settings > Devices > Developer mode (allow
   community devices) > Add Device > that name > accept > pick your WiFi.
   It shows "Paired", then the Muse Stage.

Details: docs/after-flash.md (what happens on the Pi, troubleshooting) and
pi/README.md (how the zero-touch setup works).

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
  - `muse-wifi-persist` : saves the card's WiFi as a native NetworkManager
    profile, so it survives NetworkManager rewriting netplan.
  - `user-data-snippet.yaml` : the cloud-init bootcmd + runcmd merged into
    the card's user-data.
  - `config-display.txt` : the 3.5 inch display driver line for config.txt
    (only with `MUSE_DISPLAY=mpi3501`).
- `muse-pi.conf.example` : your settings template (copy to the git-ignored
  `muse-pi.conf`).
- `mac/` : run on Federico's Mac.
  - `flash-musepi.sh` : erase, write, verify and customize a fresh card in
    one command (run it in Terminal; you type your own passwords), then
    applies the Muse layer.
  - `update-card.sh` : applies the current `pi/` layer, user-data merge and
    display setting to an already flashed, never booted card. No admin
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

## Current status (2026-12-12, Federico's Pi)

- Card flashed and verified with Raspberry Pi OS 32-bit desktop, Trixie,
  2026-12-12 release. 3.5 inch display identified (LCDwiki MPI3501) and
  driven by `dtoverlay=piscreen,drm,rotate=90,invy`.
- First real boot worked: setup progress on the 3.5 inch screen, Chromium,
  SDK and Stage installed. Then two field problems, diagnosed over SSH
  and fixed on the Pi the same day (details in docs/project-context.md):
  - Bluetooth came up rfkill soft-blocked, so `musegadget pair` crashed
    before advertising while the screen still said "Pairing open".
  - After a reboot the WiFi profile was gone: NetworkManager (netplan
    build) had replaced cloud-init's netplan file with empty files.
  The repo now prevents both (muse-pair-loop unblocks Bluetooth and only
  shows "Pairing open" once BlueZ is advertising; muse-wifi-persist keeps a
  native NetworkManager WiFi profile).
- The Pi was also under-voltage (`throttled=0x50005`): needs the official
  supply. The screen now warns about it.
- Pending: pairing from the Muse app, then a reboot test; orientation and
  touch direction on the real panel.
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
   the setup script deletes it after the SDK installs. Personal settings
   (WiFi name, user, card) live in the git-ignored muse-pi.conf: this repo
   is public.
3. **Disk safety:** only the confirmed SD card is ever erased. Federico's
   card is pinned in his local muse-pi.conf (CARD_PRODUCT, CARD_BYTES);
   mac/flash-musepi.sh refuses anything that does not match, and for
   anyone without those values it only offers removable SD/USB disks and
   requires typing ERASE <disk>.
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

1. Federico: pair from the Muse app while the screen shows the name.
2. Agent: deploy the fixed pair loop and WiFi helper to the Pi, remove the
   temporary sudo rule, reboot test, verify both directions
   (docs/after-flash.md), confirm orientation and touch.
3. Then grow the Stage (port the preview's content types).
