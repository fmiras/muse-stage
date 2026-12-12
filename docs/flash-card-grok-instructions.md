# Flashing the Muse Pi SD card

Instructions for preparing Federico's microSD card on his Mac, for any
agent (originally written for "Grok bot") or careful human with access to
the Mac. Since 2026-12-12 the whole procedure is one script in this repo,
mac/flash-musepi.sh, tested and used that day, and usable by anyone with
their own muse-pi.conf. Read this before running it.

## Target

- A Raspberry Pi (built and tested on a Pi 3 B+) and a microSD card of
  8 GB or more, F3 tested if it is not new. Never a card that belongs to
  another device (Federico: not the Flipper Zero's).
- Settings come from `muse-pi.conf` in the repo root (copy
  `muse-pi.conf.example`; git-ignored because this repo is public).
  Federico's file pins his card with CARD_PRODUCT and CARD_BYTES, so the
  script finds it in the reader by itself and refuses any other disk.
  Without those values the script lists only removable SD/USB disks (never
  the Mac's boot disk) and asks which one.
- Image: **Raspberry Pi OS (32-bit) with desktop, Trixie**, current release
  (IMAGE_DATE in muse-pi.conf, 2026-12-12 at the time of writing). Not
  "Legacy", not Bookworm. Downloaded only from downloads.raspberrypi.com and
  checked against the official SHA256 of the .xz and the official
  extract_sha256 of the image.

## Settings the finished card carries

- Hostname, user (password typed at run time, stored only as a SHA-512
  crypt hash), SSH on with password login, WiFi network and country,
  timezone: all from muse-pi.conf, asked for when missing.
- Format: cloud-init exactly as Raspberry Pi Imager 2.x writes it for this
  image (init_format cloudinit-rpi): user-data, network-config, meta-data
  with a fresh instance-id, and `cfg80211.ieee80211_regdom=<country>
  ds=nocloud;i=<id>` appended to cmdline.txt. Trixie uses cloud-init, not
  firstrun.sh: Bookworm-era tutorials are wrong for this image.
- The Muse layer (mac/update-card.sh, run by the flash script at the end):
  muse-stage/ files, the bootcmd + runcmd merge, and with
  `MUSE_DISPLAY=mpi3501` the 3.5 inch display driver in config.txt.

## Procedure

1. Federico opens the **macOS Terminal app** (not `!` inside Claude Code:
   there is no keyboard there and the password prompts cannot work) and
   runs:

       bash mac/flash-musepi.sh      (from the repo folder)

2. The script, in order: reads or asks for the settings; checks and if
   needed downloads the image, verifies checksums, reads the image layout;
   finds or lets you pick the card; asks for the Pi password and the WiFi
   password (each twice, hidden); shows exactly what gets erased and waits
   for `ERASE <disk>`; asks for
   the Mac admin password (sudo); writes with dd; reads the card back
   (partition table region and Linux partition byte for byte, every boot
   file by checksum); writes the settings; adds the Muse layer.
3. On any problem it prints `STOPPED:` with the reason and does nothing
   after that point. Do not retry with a different method or different
   settings on your own; report the exact message.
4. The log has no secrets: ~/Downloads/muse-pi/flash-musepi.log. An agent
   reads it instead of asking Federico to paste output.

## Token, then eject

- Federico creates the SDK token at gadgets.muse.ai (Account > SDK
  tokens), copies it, and runs `pbpaste > /Volumes/bootfs/muse-token.txt`.
  Plain text, no editor (TextEdit can save RTF).
- An agent never creates, opens, reads, prints or copies that file. It
  only confirms the file exists and reports its byte size (an SDK token is
  48 bytes: `mgst_` + 43 characters).
- Eject: `diskutil eject <disk>` (the script prints the exact command).

## Card already flashed, never booted

Run `bash mac/update-card.sh` with the card mounted.
No admin password. It refuses a card that already booted (its Linux
partition has grown to fill the card); a booted Pi is updated over SSH.

## Report back

Image name and checksum results, the card as re-identified, write and
verify results, the settings applied, the muse-stage file sizes, the final
user-data (password hash hidden), token file presence and size, and safe
ejection. Booting the Pi is Federico's part, guided by docs/after-flash.md.
