# Muse Pi zero-touch setup

Goal: Federico never types on the Pi. The card configures itself on first
boot and shows what it is doing on the 3.5 inch display. The files in this
folder go to the card's boot partition, in `muse-stage/`; mac/flash-musepi.sh
(fresh card) or mac/update-card.sh (flashed, never booted card) puts them
there and merges user-data-snippet.yaml and config-display.txt.

## How it works (Trixie = cloud-init, not firstrun.sh)

Raspberry Pi OS Trixie uses cloud-init: `user-data`, `network-config` and
`meta-data` on the FAT boot partition, `ds=nocloud` on cmdline.txt (the
format Raspberry Pi Imager 2.x writes, init_format cloudinit-rpi).

First boot, in order:

1. **Kernel**: with `MUSE_DISPLAY=mpi3501`, config.txt loads
   `piscreen,drm,rotate=90,invy`, the KMS driver for the 3.5inch RPi
   Display (MPI3501, ILI9486 + XPT2046); see config-display.txt for why.
   With `none`, the Pi uses HDMI as usual.
2. **cloud-init bootcmd** (early, before the desktop): `muse-early.sh`
   installs `muse-screen` and `muse-status` in /usr/local/bin, the
   system-wide autostart entry /etc/xdg/autostart/muse-screen.desktop
   (run through lwrespawn), the touch calibration udev rule, and runs
   `rfkill unblock bluetooth`.
3. **cloud-init users**: renames the first user (uid 1000) to the configured
   user; desktop autologin. The setup uses that account wherever it says
   "the user" below.
4. **Desktop login**: `muse-screen` starts full screen on the 480x320 panel
   and shows the status file, /var/lib/muse-pi/status.json.
5. **cloud-init runcmd** (end of boot, network up): copies `muse-stage/` to
   /opt/muse-pi-setup and runs `setup-muse-pi.sh`, which reports six steps:
   1. Internet: waits for archive.raspberrypi.com, then `muse-wifi-persist`
      saves the card's WiFi as a native NetworkManager profile in
      /etc/NetworkManager/system-connections (survives NetworkManager
      rewriting cloud-init's netplan file, seen 2026-12-12).
   2. System update: apt-get update.
   3. Web browser: installs Chromium (not preinstalled since 2026-11-30).
   4. Muse Gadgets SDK: git, build-essential, python3-dev, then the SDK
      installer with the token from bootfs/muse-token.txt and
      `--run-as <user> --no-pair --yes`. Up to 3 attempts. Deletes the token
      file after a successful install (the SDK keeps it in
      /var/lib/musegadget, root only).
   5. Muse Stage: stage.html at /opt/muse-stage/index.html (owned by the
      user), muse-stage-server.service (python3 http.server on
      127.0.0.1:8080, as the user), display-show as the Gadget command
      display.show.
   6. Pairing: unblocks Bluetooth, installs muse-pair.service, starts it now.
6. **muse-pair-loop**: before each 10 minute window it unblocks Bluetooth
   (rfkill) and checks the adapter. It shows "Pair with your Muse" with the
   exact `MuseGadgetXXXXXX` name and the time left only once BlueZ reports
   an active advertisement. If `musegadget pair` fails, the screen shows
   the real error (and it retries with a growing pause) instead of a
   countdown for a window that is not advertising.
7. **muse-screen**: on "paired", shows it for 4 seconds and becomes the
   Muse Stage (Chromium kiosk). Later boots go straight to the Stage.

Logs: /var/log/muse-pi-setup.log, /var/log/muse-pair.log. Done marker:
/opt/muse-pi-setup/setup-done. The setup is idempotent: re-running it is safe.

## Status file

Root writes /var/lib/muse-pi/status.json through `muse-status key=value ...`
(atomic, 0644). Keys: `phase` (boot, setup, pairing, paired, error), `steps`,
`step`, `step_started`, `detail`, `ble_name`, `window_ends`, `error`,
`updated`. muse-screen only reads it.

## display.show protocol

The SDK calls /usr/local/bin/display-show (as the user) with a JSON object on
stdin:

    {"type": "timer", "text": "Asado", "seconds": 720}

Types: clock, text, image (src = image URL), page (src = page URL), split
(src + text), timer (seconds + text label), avatar (state = idle,
listening, thinking, speaking). It writes /opt/muse-stage/content.json,
which stage.html polls every second. Custom Gadget commands are JSON files
in /etc/musegadget/commands.d/ pointing at an exec array; that is how
display.show was registered, and how more commands get added later.

## Your only actions

1. Fill in muse-pi.conf, run mac/flash-musepi.sh in the Terminal app and
   type your own passwords.
2. Create the SDK token at gadgets.muse.ai (Account > SDK tokens), copy it,
   and run `pbpaste > /Volumes/bootfs/muse-token.txt`. Never through any
   chat.
3. Display onto the Pi, card in, power on (official 5V/2.5A supply).
4. Pair from the Muse app when the screen says so.

## Screen warnings

- "⚠ Low power: use the official 5V 2.5A supply" appears while the Pi
  reports under-voltage (`vcgencmd get_throttled`, bit 0). Under-voltage
  makes the WiFi/Bluetooth chip unreliable.

## Testing

- `muse-screen --window --no-stage --status FILE` shows any status file in
  a normal window.
- 2026-12-12, second round: 28 checks in debian:trixie, including the
  pairing loop with a soft-blocked radio, a BlueZ crash, a closed window and
  a successful pairing (stubs), and muse-wifi-persist with odd SSIDs,
  passwords with quotes and backslashes, and an open network.
- The scripts were exercised in a debian:trixie container (Python 3.13)
  with stubbed apt, network, systemd and SDK on 2026-12-12; the screen was
  rendered at 480x320 with DejaVu Sans for every phase.

## Known limits and open items

- The display profile is only for the MPI3501 family; other SPI screens
  need their own overlay (never the vendors' LCD-show scripts).
- Orientation and touch direction are derived from the vendor's files and a
  real Trixie + Pi 3 report, not yet seen on Federico's unit. Upside down:
  `rotate=270,invx`.
- With vc4-kms-v3d off there is no GPU acceleration; Chromium renders in
  software. Fine for 480x320.
- The Stage is a working local v1 sized for large screens; the richer
  preview in ../preview gets ported into stage.html later, sized for
  480x320.
- Voice (musegadget[voice], PortAudio, `voice-call --live`) and the
  "Hey Muse" wake word are intentionally not installed on day 1.
