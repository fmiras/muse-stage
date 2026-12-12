# Flashing the Muse Pi SD card: complete instructions

Self-contained instructions for preparing Federico's microSD card on his
Mac. They were written for "Grok bot", an agent that can operate apps and
run commands on Federico's Mac, and they work for any agent or careful
human with the same access. Read all of it before starting: there are
safety stops in the middle on purpose.

## Situation and target

- Federico has a Raspberry Pi 3 B+ and a new 64 GB microSD card, already
  F3 tested OK (real capacity verified). This card is for the Pi only. Do
  not touch any card in his Flipper Zero.
- The card was identified in the Mac's SD reader as: **disk39, SanDisk
  SDSN64G, 63.9 GB (63,864,569,856 bytes), exFAT volume named MUSEPI.**
  It was the only external disk connected. Disk numbers can change between
  sessions: re-identify the card by model, size and volume name before
  writing, and stop if the identification does not match.
- Goal image: **Raspberry Pi OS (32-bit) with desktop, Trixie** (the
  current release). Not "Legacy", not Bookworm. The Muse Gadgets Linux
  SDK requires Raspberry Pi OS Bullseye or later.
- Download the image only from raspberrypi.com / downloads.raspberrypi.com
  and verify it against the published SHA256 checksum before writing.

## Settings the finished card must carry

- Hostname: `muse-pi`
- Username: `fefo` (password: Federico sets it himself; never ask him to
  send it in a chat, and never type it for him anywhere except where he
  is present and asked)
- WiFi: SSID `Fefo & Nella`, 5 GHz, country AR (password: Federico's,
  entered by him or by the tool he authorizes; never via chat)
- SSH: enabled, password authentication
- Timezone: America/Argentina/Buenos_Aires
- Locale/keyboard: leave at Federico's usual Mac-side defaults if the
  tool asks; do not invent settings not listed here.

## Method: one Terminal command (preferred)

Grok bot cannot click Raspberry Pi Imager on the Mac and cannot type
Federico's admin password. So:

1. Prepare ONE Terminal command that: verifies the image checksum,
   writes the image to /dev/disk39 only (after unmounting it properly),
   verifies the write, applies the settings above, and ejects safely.
   With Trixie, settings are applied as cloud-init files on the boot
   partition (user-data and network-config on bootfs); the command may
   generate them directly.
2. Before Federico runs anything, show him the full command and a plain
   language explanation: which image file, which disk gets erased, which
   settings get applied. Then wait.
3. Federico pastes the command into Terminal himself and types his own
   admin password when prompted.
4. Federico pastes the Terminal output back. Verify success or failure
   from the output. On any error, stop and report the exact error; do not
   retry with a different method or different settings on your own.

Fallback only if the command method is impossible: install Raspberry Pi
Imager (latest official, 2.0.12 at the time of writing) and walk Federico
through clicking it himself, with the OS and settings above. Note that in
Imager's current list, "Raspberry Pi OS (32-bit)" with desktop IS Trixie;
the Bookworm build only exists under "Raspberry Pi OS (Legacy, 32-bit)".
Do not select Legacy.

## After the write verifies: zero-touch additions (do not eject yet)

Trixie uses cloud-init, not firstrun.sh. The boot partition (bootfs, on
macOS /Volumes/bootfs) already holds user-data, network-config and
meta-data from the customisation step.

1. On bootfs, create a folder named exactly: `muse-stage`
2. Copy these three files from this repo's `pi/` folder into
   bootfs/muse-stage/ with these exact names: `setup-muse-pi.sh`,
   `stage.html`, `display-show`. Verify each file's size after copying
   and report the sizes.
3. Open bootfs/user-data. Keep its first line (#cloud-config) and
   everything already in it. APPEND the exact block from
   pi/user-data-snippet.yaml to the end. If user-data already has a
   top-level `runcmd:` key, merge the snippet's list items into that list
   instead of creating a second key. Show Federico the full resulting
   user-data before ejecting.
4. Federico will personally create one more file on bootfs:
   `muse-token.txt`, containing only his Muse Gadgets SDK token (he
   creates it at gadgets.muse.ai, Account > SDK tokens). Never ask him
   to send the token in a chat. Do not create, open, read, print or copy
   that file. Only confirm it exists and report its byte size.
5. Eject the card safely only after steps 2 to 4 verify.

What this buys: on first boot the Pi updates itself, installs the Muse
Gadgets SDK (and deletes the token file), installs the Muse Stage kiosk,
and opens a pairing window by itself on every boot until paired. Federico
never types on the Pi. Details: ../pi/README.md.

## Report back

Report: image file name and checksum result, target disk as re-identified,
write and verify result, which settings were applied (and explicitly any
that could not be applied and how Federico sets them on first boot), the
three copied file sizes, the final user-data contents, token file presence
and size, and safe ejection. Nothing else. Do not proceed to booting the
Pi; that part is Federico's, guided by docs/after-flash.md.
