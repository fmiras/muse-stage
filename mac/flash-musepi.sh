#!/bin/bash
# Muse Pi: erase + flash + customize the SD card from a Mac, then add the
# Muse layer (mac/update-card.sh). Federico runs it himself in the macOS
# Terminal app (not with ! inside Claude Code, which has no keyboard):
#
#   bash ~/projects/muse-stage/mac/flash-musepi.sh
#
# It asks for: a new Pi password for user fefo, the WiFi password, a typed
# confirmation, and the Mac admin password (sudo). None of these are printed
# or logged. Log (no secrets): ~/Downloads/muse-pi/flash-musepi.log
#
# Image: Raspberry Pi OS (32-bit) with desktop, Trixie, IMAGE_DATE below,
# from downloads.raspberrypi.com, checked against the official SHA256 values.
# Settings use the same cloud-init format Raspberry Pi Imager 2.x writes for
# this image (init_format cloudinit-rpi).
#
# Disk safety: it only touches MUSE_DISK, and only if it is still an SD card
# with the expected product name and exact size. Anything else: stop.
# Last used 2026-12-12 on disk39 (SanDisk SDSN64G, 63,864,569,856 bytes).

set -u -o pipefail

IMAGE_DATE="${MUSE_IMAGE_DATE:-2026-12-12}"
DISK="${MUSE_DISK:-disk39}"
DISK_BYTES="${MUSE_DISK_BYTES:-63864569856}"
CARD_PRODUCT="${MUSE_CARD_PRODUCT:-SDSN64G}"
PI_HOSTNAME="muse-pi"
PI_USER="fefo"
WIFI_SSID="Fefo & Nella"
WIFI_COUNTRY="AR"
PI_TZ="America/Argentina/Buenos_Aires"

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$HOME/Downloads/muse-pi/$IMAGE_DATE"
NAME="$IMAGE_DATE-raspios-trixie-armhf"
BASE="https://downloads.raspberrypi.com/raspios_armhf/images/raspios_armhf-$IMAGE_DATE"
IMG_XZ="$WORK/$NAME.img.xz"
IMG="$WORK/$NAME.img"
LOG="$HOME/Downloads/muse-pi/flash-musepi.log"
BS=4194304   # 4 MiB, the dd block size for writing and verifying

log() { printf '%s\n' "$*" | tee -a "$LOG"; }
die() { log ""; log "STOPPED: $*"; log "Nothing after this point was done."; exit 1; }
sha() { shasum -a 256 | awk '{print $1}'; }

find_openssl() {
  for o in /opt/homebrew/bin/openssl /opt/homebrew/opt/openssl@3/bin/openssl /usr/local/opt/openssl@3/bin/openssl openssl; do
    if command -v "$o" >/dev/null 2>&1 && printf 'x' | "$o" passwd -6 -stdin >/dev/null 2>&1; then
      echo "$o"; return 0
    fi
  done
  return 1
}

# ---------- 1. image + card checks (no admin rights) ----------
preflight() {
  log "== 1/6 Preflight $(date '+%Y-%m-%d %H:%M:%S')"
  [ -f "$REPO/mac/update-card.sh" ] || die "missing $REPO/mac/update-card.sh"
  OPENSSL="$(find_openssl)" || die "no openssl with 'passwd -6' (brew install openssl)"
  mkdir -p "$WORK"

  log "Fetching the official checksums for $NAME..."
  XZ_SHA="$(curl -fsSL "$BASE/$NAME.img.xz.sha256" | awk '{print $1}')"
  OSJSON="$(curl -fsSL "$BASE/$NAME.os.json")" || die "cannot fetch $BASE/$NAME.os.json"
  IMG_SHA="$(printf '%s' "$OSJSON" | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["extract_sha256"])')"
  IMG_BYTES="$(printf '%s' "$OSJSON" | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["extract_size"])')"
  [ ${#XZ_SHA} -eq 64 ] && [ ${#IMG_SHA} -eq 64 ] || die "could not read the official checksums"

  if [ ! -f "$IMG_XZ" ] || [ "$(sha < "$IMG_XZ")" != "$XZ_SHA" ]; then
    log "Downloading $NAME.img.xz..."
    curl -fL --retry 3 -o "$IMG_XZ" "$BASE/$NAME.img.xz" || die "download failed"
  fi
  [ "$(sha < "$IMG_XZ")" = "$XZ_SHA" ] || die "image .xz checksum mismatch"
  log "  $NAME.img.xz: SHA256 OK"
  if [ ! -f "$IMG" ] || [ "$(stat -f %z "$IMG")" != "$IMG_BYTES" ]; then
    log "Decompressing..."
    xz -dc -T0 "$IMG_XZ" > "$IMG" || die "decompression failed"
  fi
  [ "$(sha < "$IMG")" = "$IMG_SHA" ] || die "decompressed image checksum mismatch"
  log "  $NAME.img: SHA256 OK (official extract_sha256)"

  log "Reading the image layout for the write verification..."
  set -- $(python3 -I -c '
import struct, sys
b = open(sys.argv[1], "rb").read(512)
p = [struct.unpack("<II", b[446+16*i+8:446+16*i+16]) for i in range(2)]
print(p[0][0]*512, p[0][1]*512, p[1][0]*512, p[1][1]*512)' "$IMG")
  P1_START=$1 P1_SIZE=$2 P2_START=$3 P2_SIZE=$4
  for v in "$P1_START" "$P1_SIZE" "$P2_START" "$P2_SIZE"; do
    [ $(( v % BS )) -eq 0 ] || die "image partitions are not 4 MiB aligned"
  done
  [ $(( P2_START + P2_SIZE )) -eq "$IMG_BYTES" ] || die "unexpected image layout"
  PRE_BLOCKS=$(( P1_START / BS )); ROOT_SKIP=$(( P2_START / BS )); ROOT_BLOCKS=$(( P2_SIZE / BS ))
  PRE_SHA="$(dd if="$IMG" bs=4m count=$PRE_BLOCKS 2>/dev/null | sha)"
  ROOT_SHA="$(dd if="$IMG" bs=4m skip=$ROOT_SKIP count=$ROOT_BLOCKS 2>/dev/null | sha)"
  REF="$(mktemp -d)"; MANIFEST="$REF/bootfs.manifest"
  dev="$(hdiutil attach -readonly -nomount -imagekey diskimage-class=CRawDiskImage "$IMG" 2>/dev/null | awk 'NR==1{print $1}')"
  [ -n "$dev" ] || die "cannot attach the image to read its boot partition"
  mkdir -p "$REF/mnt"
  diskutil mount readOnly -mountPoint "$REF/mnt" "${dev}s1" >/dev/null || { hdiutil detach "$dev" >/dev/null; die "cannot mount the image boot partition"; }
  ( cd "$REF/mnt" && find . -type f ! -path './.fseventsd/*' ! -path './.Spotlight-V100/*' ! -name '._*' -print0 \
      | sort -z | xargs -0 shasum -a 256 ) > "$MANIFEST"
  diskutil unmount "$REF/mnt" >/dev/null; hdiutil detach "$dev" >/dev/null 2>&1
  [ -s "$MANIFEST" ] || die "empty boot partition manifest"
  log "  layout OK, $(wc -l < "$MANIFEST" | tr -d ' ') boot files listed"

  log "Re-identifying the SD card..."
  info="$(diskutil info "$DISK" 2>/dev/null)" || die "$DISK not found. Is the card in the reader?"
  bytes="$(printf '%s\n' "$info" | sed -n 's/.*Disk Size:.*(\([0-9]*\) Bytes).*/\1/p')"
  proto="$(printf '%s\n' "$info" | sed -n 's/^ *Protocol: *//p')"
  remov="$(printf '%s\n' "$info" | sed -n 's/^ *Removable Media: *//p')"
  whole="$(printf '%s\n' "$info" | sed -n 's/^ *Part of Whole: *//p')"
  product="$(system_profiler SPCardReaderDataType 2>/dev/null | awk -v d="$DISK" '
      /Product Name:/ {p=$3} /BSD Name:/ && $3==d {print p; exit}')"
  bootdisk="$(diskutil info / | sed -n 's/^ *Part of Whole: *//p')"
  log "  $DISK: product=$product bytes=$bytes protocol=$proto removable=$remov"
  [ "$whole" = "$DISK" ] || die "$DISK is not a whole disk"
  [ "$bytes" = "$DISK_BYTES" ] || die "$DISK size is $bytes, expected $DISK_BYTES"
  [ "$product" = "$CARD_PRODUCT" ] || die "$DISK product is '$product', expected $CARD_PRODUCT"
  [ "$proto" = "Secure Digital" ] || die "$DISK protocol is '$proto', expected Secure Digital"
  [ "$remov" = "Removable" ] || die "$DISK is not removable media"
  [ "$bootdisk" != "$DISK" ] || die "$DISK is the Mac's boot disk"
  log "  Identity OK: this is the Muse Pi card."
}

# ---------- 2. secrets, typed by Federico, never printed ----------
ask_secret() {   # $1 prompt; result in REPLY_SECRET
  local a b
  while true; do
    printf '%s: ' "$1" > /dev/tty; IFS= read -r -s a < /dev/tty || die "no keyboard input"; printf '\n' > /dev/tty
    printf 'Type it again: ' > /dev/tty; IFS= read -r -s b < /dev/tty || die "no keyboard input"; printf '\n' > /dev/tty
    if [ -z "$a" ]; then echo "Empty, try again." > /dev/tty; continue; fi
    if [ "$a" != "$b" ]; then echo "They do not match, try again." > /dev/tty; continue; fi
    REPLY_SECRET="$a"; return 0
  done
}

collect_secrets() {
  log "== 2/6 Passwords (typed by you, hidden, not logged)"
  ask_secret "New password for Pi user '$PI_USER'"
  PI_HASH="$(printf '%s' "$REPLY_SECRET" | "$OPENSSL" passwd -6 -stdin)"
  REPLY_SECRET=""
  case "$PI_HASH" in '$6$'*) ;; *) die "could not hash the Pi password";; esac
  while true; do
    ask_secret "WiFi password for '$WIFI_SSID'"
    n=${#REPLY_SECRET}
    if [ "$n" -ge 8 ] && [ "$n" -le 63 ]; then break; fi
    if [ "$n" -eq 64 ] && printf '%s' "$REPLY_SECRET" | grep -Eq '^[0-9A-Fa-f]{64}$'; then break; fi
    echo "A WPA password is 8 to 63 characters. Try again." > /dev/tty
  done
  WIFI_PASS="$REPLY_SECRET"; REPLY_SECRET=""
  log "  Pi password hashed (SHA-512 crypt). WiFi password captured."
}

confirm() {
  log "== 3/6 Confirmation"
  cat <<EOF | tee -a "$LOG"

  ERASE: /dev/$DISK  ($CARD_PRODUCT SD card, everything on it is lost)
  WRITE: $NAME.img  (Raspberry Pi OS 32-bit desktop, Trixie)
  THEN:  hostname $PI_HOSTNAME, user $PI_USER, SSH on (password), WiFi "$WIFI_SSID" ($WIFI_COUNTRY),
         timezone $PI_TZ, 3.5 inch display driver, Muse screen + zero-touch setup.

EOF
  printf 'Type  ERASE %s  to continue (anything else stops): ' "$DISK" > /dev/tty
  IFS= read -r ans < /dev/tty
  [ "$ans" = "ERASE $DISK" ] || die "not confirmed"
  log "  Confirmed."
}

# ---------- 4. write + verify (admin rights) ----------
write_and_verify() {
  log "== 4/6 Writing the card (sudo asks for your Mac admin password once)"
  sudo -v || die "sudo was not authorized"
  ( while kill -0 $$ 2>/dev/null; do sudo -n true 2>/dev/null; sleep 30; done ) &
  caffeinate -i -w $$ &
  diskutil unmountDisk "/dev/$DISK" | tee -a "$LOG" || die "could not unmount $DISK"
  log "  Writing $IMG_BYTES bytes to /dev/r$DISK (progress below)..."
  t0=$(date +%s)
  sudo dd if="$IMG" of="/dev/r$DISK" bs=4m status=progress || die "dd write failed"
  sync
  log "  Write finished in $(( $(date +%s) - t0 )) s."
  sleep 3   # macOS may auto-mount bootfs right after the write
  diskutil unmountDisk force "/dev/$DISK" >/dev/null 2>&1
  log "  Verifying: reading the card back and comparing with the image..."
  [ "$(sudo dd if="/dev/r$DISK" bs=4m count=$PRE_BLOCKS 2>/dev/null | sha)" = "$PRE_SHA" ] \
    || die "verify failed: partition table region differs"
  log "    partition table region: OK"
  [ "$(sudo dd if="/dev/r$DISK" bs=4m skip=$ROOT_SKIP count=$ROOT_BLOCKS 2>/dev/null | sha)" = "$ROOT_SHA" ] \
    || die "verify failed: Linux partition differs"
  log "    Linux partition (byte for byte): OK"
  diskutil mount "${DISK}s1" | tee -a "$LOG" || die "could not mount bootfs"
  BOOT="$(diskutil info "${DISK}s1" | sed -n 's/^ *Mount Point: *//p')"
  [ -n "$BOOT" ] && [ -f "$BOOT/cmdline.txt" ] || die "bootfs did not mount properly"
  ( cd "$BOOT" && shasum -a 256 -c --quiet "$MANIFEST" ) >>"$LOG" 2>&1 \
    || die "verify failed: boot files differ from the image (see log)"
  log "    boot partition ($(wc -l < "$MANIFEST" | tr -d ' ') files, each checksummed): OK"
  log "  Write verified."
}

# ---------- 5. settings: cloud-init in Imager 2.x's cloudinit-rpi format ----------
customize() {   # uses $BOOT
  log "== 5/6 Settings on $BOOT"
  grep -q 'ds=nocloud' "$BOOT/cmdline.txt" && die "cmdline.txt already customized"
  ID="muse-pi-$(date +%s)"
  printf 'instance-id: %s\n' "$ID" > "$BOOT/meta-data" || die "write meta-data"
  cmd="$(tr -d '\r\n' < "$BOOT/cmdline.txt" | sed 's/[[:space:]]*$//')"
  printf '%s' "$cmd cfg80211.ieee80211_regdom=$WIFI_COUNTRY ds=nocloud;i=$ID" > "$BOOT/cmdline.txt" \
    || die "write cmdline.txt"
  {
    printf '%s\n' '#cloud-config' 'manage_resolv_conf: false' ''
    printf 'hostname: "%s"\n' "$PI_HOSTNAME"
    printf '%s\n' 'manage_etc_hosts: true' 'packages:' '- avahi-daemon' \
      'apt:' '  preserve_sources_list: true' '  conf: |' '    Acquire {' \
      '      Check-Date "false";' '    };' ''
    printf 'timezone: "%s"\n' "$PI_TZ"
    printf '%s\n' '' 'user:'
    printf '  name: "%s"\n' "$PI_USER"
    printf '%s\n' '  shell: /bin/bash' '  lock_passwd: false'
    printf '  passwd: "%s"\n' "$PI_HASH"
    printf '%s\n' '  sudo: null' '' 'ssh_pwauth: true' '' 'runcmd:' \
      '  - [ systemctl, enable, --now, ssh ]'
  } > "$BOOT/user-data" || die "write user-data"
  esc=${WIFI_PASS//\\/\\\\}; esc=${esc//\"/\\\"}
  {
    printf '%s\n' 'network:' '  version: 2' '  ethernets:' '    eth0:' '      dhcp4: true' \
      '      dhcp6: true' '      optional: true' '  wifis:' '    wlan0:' '      dhcp4: true'
    printf '      regulatory-domain: "%s"\n' "$WIFI_COUNTRY"
    printf '%s\n' '      access-points:'
    printf '        "%s":\n' "$WIFI_SSID"
    printf '          password: "%s"\n' "$esc"
    printf '%s\n' '      optional: true'
  } > "$BOOT/network-config" || die "write network-config"
  esc=""; WIFI_PASS=""
  ruby -ryaml -e '
    n = YAML.load_file(ARGV[0]); ap = n["network"]["wifis"]["wlan0"]["access-points"]
    exit(ap.keys == [ARGV[1]] && ap[ARGV[1]]["password"].to_s.length >= 8 ? 0 : 1)' \
    "$BOOT/network-config" "$WIFI_SSID" || die "network-config failed validation"
  log "  user-data, network-config, meta-data, cmdline.txt written."
  log "  Adding the Muse layer (mac/update-card.sh)..."
  MUSE_BOOTFS="$BOOT" bash "$REPO/mac/update-card.sh" | tee -a "$LOG"
  [ "${PIPESTATUS[0]}" -eq 0 ] || die "update-card.sh failed"
}

main() {
  mkdir -p "$(dirname "$LOG")"; : > "$LOG"
  if ! { : < /dev/tty; } 2>/dev/null; then
    die "no keyboard here. Run this in the macOS Terminal app (not with ! inside Claude Code)."
  fi
  preflight
  collect_secrets
  confirm
  write_and_verify
  customize
  log "== 6/6 Done: written, verified, customized. Card still mounted at $BOOT."
  log "Next: copy your SDK token at gadgets.muse.ai (Account > SDK tokens), then run"
  log "    pbpaste > $BOOT/muse-token.txt"
  log "and eject:  diskutil eject $DISK"
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then main; fi
