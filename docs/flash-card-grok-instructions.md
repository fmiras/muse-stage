# Flashing the Muse Pi SD card

Instructions for preparing Federico's microSD card on his Mac, for any
agent (originally written for "Grok bot") or careful human with access to
the Mac. Since 2026-12-12 the whole procedure is one script in this repo,
mac/flash-musepi.sh, tested and used that day. Read this before running it.

## Target

- Raspberry Pi 3 B+ and a 64 GB microSD card, F3 tested OK. This card is
  for the Pi only. Do not touch any card in Federico's Flipper Zero.
- The card: **disk39, SanDisk SDSN64G, 63,864,569,856 bytes**, Secure
  Digital, removable. Disk numbers can change between sessions; the script
  re-identifies the card by product name, exact size and protocol and stops
  on any mismatch. Override with MUSE_DISK etc. only after re-identifying
  the card yourself.
- Image: **Raspberry Pi OS (32-bit) with desktop, Trixie**, current release
  (IMAGE_DATE in the script, 2026-12-12 at the time of writing). Not
  "Legacy", not Bookworm. Downloaded only from downloads.raspberrypi.com and
  checked against the official SHA256 of the .xz and the official
  extract_sha256 of the image.

## Settings the finished card carries

- Hostname `muse-pi`, user `fefo` (password typed by Federico, stored only
  as a SHA-512 crypt hash), SSH on with password login, WiFi `Fefo & Nella`
  (country AR), timezone America/Argentina/Buenos_Aires. Keyboard and
  locale are left at image defaults.
- Format: cloud-init exactly as Raspberry Pi Imager 2.x writes it for this
  image (init_format cloudinit-rpi): user-data, network-config, meta-data
  with a fresh instance-id, and `cfg80211.ieee80211_regdom=AR
  ds=nocloud;i=<id>` appended to cmdline.txt. Trixie uses cloud-init, not
  firstrun.sh: Bookworm-era tutorials are wrong for this image.
- The Muse layer (mac/update-card.sh, run by the flash script at the end):
  muse-stage/ files, the bootcmd + runcmd merge, and the 3.5 inch display
  driver in config.txt.

## Procedure

1. Federico opens the **macOS Terminal app** (not `!` inside Claude Code:
   there is no keyboard there and the password prompts cannot work) and
   runs:

       bash ~/projects/muse-stage/mac/flash-musepi.sh

2. The script, in order: checks and if needed downloads the image,
   verifies checksums, reads the image layout, re-identifies the card;
   asks for the Pi password and the WiFi password (each twice, hidden);
   shows exactly what gets erased and waits for `ERASE disk39`; asks for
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
- Eject: `diskutil eject disk39`.

## Card already flashed, never booted

Run `bash ~/projects/muse-stage/mac/update-card.sh` with the card mounted.
No admin password. It refuses a card that already booted (its Linux
partition has grown to fill the card); a booted Pi is updated over SSH.

## Report back

Image name and checksum results, the card as re-identified, write and
verify results, the settings applied, the muse-stage file sizes, the final
user-data (password hash hidden), token file presence and size, and safe
ejection. Booting the Pi is Federico's part, guided by docs/after-flash.md.
