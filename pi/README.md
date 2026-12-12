# Muse Pi zero-touch setup

Goal: Federico never types on the Pi. The card configures itself on first
boot. The files in this folder are copied onto the card by the flashing
process; see ../docs/flash-card-grok-instructions.md for that part.

## How it works (Trixie = cloud-init, not firstrun.sh)

Raspberry Pi OS Trixie replaced the legacy firstrun.sh first-boot system
with cloud-init: Imager 2.x writes `user-data`, `network-config` and
`meta-data` on the FAT boot partition (bootfs). We append a `runcmd` block
to `user-data` (user-data-snippet.yaml) that copies the `muse-stage/`
folder from bootfs to /opt/muse-pi-setup and runs setup-muse-pi.sh as root
on first boot.

setup-muse-pi.sh then, in order:

1. apt update; installs chromium, python3, curl.
2. Installs the Muse Gadgets Linux SDK with the token from
   bootfs/muse-token.txt (flags --no-pair --yes; retries plain --yes),
   then DELETES the token file.
3. Installs muse-pair.service: on every boot, if
   /var/lib/musegadget/pairing.json does not exist, it runs
   `musegadget pair` (10 minute window) so Federico only has to tap
   Add Device in the Muse app. It stops opening windows once paired.
4. Installs the Muse Stage: stage.html at /opt/muse-stage/index.html,
   served by muse-stage-server.service (python3 http.server on
   127.0.0.1:8080), Chromium kiosk autostart for user fefo
   (labwc autostart plus XDG autostart).
5. Installs display-show as /usr/local/bin/display-show and registers it
   as the Gadget command display.show in /etc/musegadget/commands.d/,
   then restarts the musegadget service.

Log: /var/log/muse-pi-setup.log. Done marker: /opt/muse-pi-setup/setup-done.
The script is idempotent: re-running it is safe.

## display.show protocol

The SDK calls /usr/local/bin/display-show with a JSON object on stdin:

    {"type": "timer", "text": "Asado", "seconds": 720}

Types: clock, text, image (src = image URL), page (src = page URL), split
(src + text), timer (seconds + text label), avatar (state = idle,
listening, thinking, speaking). It writes /opt/muse-stage/content.json,
which stage.html polls every second. Custom Gadget commands are JSON files
in /etc/musegadget/commands.d/ pointing at an exec array; that is how
display.show was registered, and how more commands get added later.

## Federico's only actions

1. Create the SDK token at gadgets.muse.ai (Account > SDK tokens) and
   save it, alone, in a plain text file named muse-token.txt on the root
   of the card's boot partition (macOS: /Volumes/bootfs). Never through
   any chat.
2. Put the card in the Pi, connect HDMI for the first boot, power on.
   Use the official 5V/2.5A supply: a 3.5 inch display on top raises
   undervoltage risk.
3. When the Muse app shows the pairing request (or Settings > Devices >
   Add Device finds MuseGadgetXXXXXX), tap to pair. If the window
   expired, power the Pi off and on: the next boot opens a fresh one.

## Known limits and open items

- Display driver for the 3.5 inch SPI display: needs the photo of its
  back. Deliberately not in this setup; installed later, remotely, once
  identified. First boots are on HDMI with the SPI display detached.
- The Stage here is a working local v1. The richer preview in ../preview
  gets ported into stage.html later without changing this setup.
- SDK installer flags: --no-pair and --yes come from the SDK's own
  Raspberry Pi notes for headless installs. If both install attempts fail,
  the log says so and everything else (Stage, kiosk) still lands; the SDK
  install can then be re-run remotely over SSH.
- Voice (musegadget[voice], PortAudio, `voice-call --live`) and the
  "Hey Muse" wake word are intentionally not installed on day 1.
