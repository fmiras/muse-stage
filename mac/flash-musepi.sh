#!/bin/bash
# Muse Pi: erase + flash + customize an SD card from a Mac, then add the Muse
# layer (mac/update-card.sh). Run it yourself in the macOS Terminal app (not
# with ! inside Claude Code, which has no keyboard):
#
#   bash mac/flash-musepi.sh
#
# Settings come from muse-pi.conf (copy muse-pi.conf.example); anything
# missing is asked for. It also asks for: a new Pi password, the WiFi
# password, a typed confirmation, and your Mac admin password (sudo). None of
# these are printed, logged or saved.
# Log (no secrets): ~/Downloads/muse-pi/flash-musepi.log
#
# Image: Raspberry Pi OS (32-bit) with desktop, Trixie (IMAGE_DATE), from
# downloads.raspberrypi.com, checked against the official SHA256 values.
# Settings use the cloud-init format Raspberry Pi Imager 2.x writes for this
# image (init_format cloudinit-rpi).
#
# Disk safety: only a removable SD or USB disk that is not the Mac's boot
# disk, shown to you with its size and name, and only after you type
# ERASE <disk>. With CARD_PRODUCT / CARD_BYTES / CARD_DISK set, anything that
# does not match stops the script.

set -u -o pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONF="${MUSE_CONF:-$REPO/muse-pi.conf}"
PI_HOSTNAME="" PI_USER="" PI_TZ="" WIFI_SSID="" WIFI_COUNTRY="" MUSE_DISPLAY=""
CARD_PRODUCT="" CARD_BYTES="" CARD_DISK="" IMAGE_DATE=""
# shellcheck disable=SC1090
[ -f "$CONF" ] && . "$CONF"
IMAGE_DATE="${MUSE_IMAGE_DATE:-${IMAGE_DATE:-2026-12-12}}"
CARD_DISK="${MUSE_DISK:-$CARD_DISK}"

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
ask() {   # ask VAR "question" "default"
  local reply
  printf '%s%s: ' "$2" "${3:+ [$3]}" > /dev/tty
  IFS= read -r reply < /dev/tty || die "no keyboard input"
  printf -v "$1" '%s' "${reply:-$3}"
}

find_openssl() {
  for o in /opt/homebrew/bin/openssl /opt/homebrew/opt/openssl@3/bin/openssl /usr/local/opt/openssl@3/bin/openssl openssl; do
    if command -v "$o" >/dev/null 2>&1 && printf 'x' | "$o" passwd -6 -stdin >/dev/null 2>&1; then
      echo "$o"; return 0
    fi
  done
  return 1
}

# ---------- 0. settings ----------
settings() {
  log "== 0/6 Settings (${CONF/#$HOME/~}$([ -f "$CONF" ] || echo ': not found, asking'))"
  [ -n "$PI_HOSTNAME" ] || ask PI_HOSTNAME "Pi hostname" "muse-pi"
  [ -n "$PI_USER" ] || ask PI_USER "Pi user name (lowercase)" ""
  [ -n "$WIFI_SSID" ] || ask WIFI_SSID "WiFi network name (SSID)" ""
  [ -n "$WIFI_COUNTRY" ] || ask WIFI_COUNTRY "WiFi country, two letters (US, AR, ES...)" ""
  if [ -z "$PI_TZ" ]; then
    mac_tz="$(readlink /etc/localtime | sed 's|.*/zoneinfo/||')"
    ask PI_TZ "Timezone" "$mac_tz"
  fi
  if [ -z "$MUSE_DISPLAY" ]; then
    echo "Screen: 'mpi3501' for the 3.5\" 3.5inch RPi Display on the GPIO header, 'none' for HDMI." > /dev/tty
    ask MUSE_DISPLAY "Screen" "none"
  fi
  WIFI_COUNTRY="$(printf '%s' "$WIFI_COUNTRY" | tr '[:lower:]' '[:upper:]')"
  printf '%s' "$PI_HOSTNAME" | grep -Eq '^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$' || die "invalid hostname '$PI_HOSTNAME'"
  printf '%s' "$PI_USER" | grep -Eq '^[a-z_][a-z0-9_-]{0,31}$' || die "invalid user name '$PI_USER' (lowercase letters, digits, - _)"
  [ "$PI_USER" != root ] || die "the Pi user cannot be root"
  [ -n "$WIFI_SSID" ] || die "no WiFi name"
  printf '%s' "$WIFI_COUNTRY" | grep -Eq '^[A-Z]{2}$' || die "WiFi country must be two letters"
  [ -f "/usr/share/zoneinfo/$PI_TZ" ] || die "unknown timezone '$PI_TZ'"
  case "$MUSE_DISPLAY" in mpi3501|none) ;; *) die "MUSE_DISPLAY must be mpi3501 or none";; esac
  log "  hostname=$PI_HOSTNAME user=$PI_USER wifi=\"$WIFI_SSID\" ($WIFI_COUNTRY) tz=$PI_TZ screen=$MUSE_DISPLAY"
  if [ ! -f "$CONF" ]; then
    ask save "Save these settings to ${CONF/#$HOME/~} for next time? (y/n)" "y"
    if [ "$save" = y ]; then
      { echo "# written by mac/flash-musepi.sh; see muse-pi.conf.example"
        printf 'PI_HOSTNAME=%q\nPI_USER=%q\nPI_TZ=%q\nWIFI_SSID=%q\nWIFI_COUNTRY=%q\nMUSE_DISPLAY=%q\nIMAGE_DATE=%q\n' \
          "$PI_HOSTNAME" "$PI_USER" "$PI_TZ" "$WIFI_SSID" "$WIFI_COUNTRY" "$MUSE_DISPLAY" "$IMAGE_DATE"
      } > "$CONF" && log "  saved $CONF"
    fi
  fi
}

# ---------- 1. image + card (no admin rights) ----------
image_checks() {
  log "== 1/6 Image $NAME"
  [ -f "$REPO/mac/update-card.sh" ] || die "missing $REPO/mac/update-card.sh"
  OPENSSL="$(find_openssl)" || die "no openssl with 'passwd -6' (brew install openssl)"
  mkdir -p "$WORK"
  log "Fetching the official checksums..."
  XZ_SHA="$(curl -fsSL "$BASE/$NAME.img.xz.sha256" | awk '{print $1}')"
  OSJSON="$(curl -fsSL "$BASE/$NAME.os.json")" || die "cannot fetch $BASE/$NAME.os.json"
  IMG_SHA="$(printf '%s' "$OSJSON" | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["extract_sha256"])')"
  IMG_BYTES="$(printf '%s' "$OSJSON" | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["extract_size"])')"
  [ ${#XZ_SHA} -eq 64 ] && [ ${#IMG_SHA} -eq 64 ] || die "could not read the official checksums"
  if [ ! -f "$IMG_XZ" ] || [ "$(sha < "$IMG_XZ")" != "$XZ_SHA" ]; then
    log "Downloading $NAME.img.xz (about 1.2 GB)..."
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
}

disk_field() { diskutil info "$1" 2>/dev/null | sed -n "s/^ *$2: *//p" | head -n 1; }
disk_bytes() { diskutil info "$1" 2>/dev/null | sed -n 's/.*Disk Size:.*(\([0-9]*\) Bytes).*/\1/p'; }
reader_product() {   # product name of the card in the Mac's SD reader with BSD name $1
  system_profiler SPCardReaderDataType 2>/dev/null | awk -v d="$1" '
    /Product Name:/ {p=$3} /BSD Name:/ && $3==d {print p; exit}'
}
candidate_disks() {   # whole, removable or external, SD/USB, not the boot disk
  local boot d
  boot="$(disk_field / 'Part of Whole')"
  for d in $(diskutil list | awk '/^\/dev\/disk[0-9]+ /{sub("/dev/","",$1); print $1}'); do
    [ "$d" = "$boot" ] && continue
    case "$(disk_field "$d" Protocol)" in "Secure Digital"|USB) ;; *) continue;; esac
    [ "$(disk_field "$d" 'Removable Media')" = Removable ] || [ "$(disk_field "$d" 'Device Location')" = External ] || continue
    echo "$d"
  done
}

choose_card() {
  log "== Choosing the SD card"
  DISK="$CARD_DISK"
  if [ -z "$DISK" ] && [ -n "$CARD_PRODUCT" ]; then
    for d in $(candidate_disks); do
      [ "$(reader_product "$d")" = "$CARD_PRODUCT" ] && { DISK="$d"; break; }
    done
    [ -n "$DISK" ] || die "no SD card with product name $CARD_PRODUCT in the reader"
  fi
  if [ -z "$DISK" ]; then
    list="$(candidate_disks)"
    [ -n "$list" ] || die "no removable SD or USB disk found. Insert the card and run again."
    echo "Removable disks:" > /dev/tty
    for d in $list; do
      printf '  %-8s %6s GB  %-14s %s %s\n' "$d" "$(( $(disk_bytes "$d") / 1000000000 ))" \
        "$(disk_field "$d" Protocol)" "$(disk_field "$d" 'Device / Media Name')" "$(reader_product "$d")" > /dev/tty
    done
    ask DISK "Which disk is the Pi's SD card? (type its name, e.g. disk4)" ""
    case " $(echo $list) " in *" $DISK "*) ;; *) die "'$DISK' is not one of the listed removable disks";; esac
  fi
  bytes="$(disk_bytes "$DISK")"; proto="$(disk_field "$DISK" Protocol)"
  whole="$(disk_field "$DISK" 'Part of Whole')"; product="$(reader_product "$DISK")"
  log "  $DISK: ${product:-?} $bytes bytes, $proto"
  [ "$whole" = "$DISK" ] || die "$DISK is not a whole disk"
  case " $(candidate_disks | tr '\n' ' ') " in *" $DISK "*) ;; *) die "$DISK is not a removable SD/USB disk";; esac
  [ -z "$CARD_BYTES" ] || [ "$bytes" = "$CARD_BYTES" ] || die "$DISK size is $bytes, expected $CARD_BYTES"
  [ -z "$CARD_PRODUCT" ] || [ "$product" = "$CARD_PRODUCT" ] || die "$DISK product is '$product', expected $CARD_PRODUCT"
  [ "$bytes" -ge "$IMG_BYTES" ] || die "$DISK is smaller than the image"
  CARD_DESC="${product:+$product, }$(( bytes / 1000000000 )) GB, $proto"
}

# ---------- 2. secrets, typed by you, never printed ----------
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

  ERASE: /dev/$DISK  ($CARD_DESC; everything on it is lost)
  WRITE: $NAME.img  (Raspberry Pi OS 32-bit desktop, Trixie)
  THEN:  hostname $PI_HOSTNAME, user $PI_USER, SSH on (password), WiFi "$WIFI_SSID" ($WIFI_COUNTRY),
         timezone $PI_TZ, screen $MUSE_DISPLAY, Muse screen + zero-touch setup.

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
  BOOT="$(disk_field "${DISK}s1" 'Mount Point')"
  [ -n "$BOOT" ] && [ -f "$BOOT/cmdline.txt" ] || die "bootfs did not mount properly"
  ( cd "$BOOT" && shasum -a 256 -c --quiet "$MANIFEST" ) >>"$LOG" 2>&1 \
    || die "verify failed: boot files differ from the image (see log)"
  log "    boot partition ($(wc -l < "$MANIFEST" | tr -d ' ') files, each checksummed): OK"
  log "  Write verified."
}

# ---------- 5. settings: cloud-init in Imager 2.x's cloudinit-rpi format ----------
yq() { local v=${1//\\/\\\\}; printf '%s' "${v//\"/\\\"}"; }   # YAML double-quoted escaping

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
    printf 'hostname: "%s"\n' "$(yq "$PI_HOSTNAME")"
    printf '%s\n' 'manage_etc_hosts: true' 'packages:' '- avahi-daemon' \
      'apt:' '  preserve_sources_list: true' '  conf: |' '    Acquire {' \
      '      Check-Date "false";' '    };' ''
    printf 'timezone: "%s"\n' "$(yq "$PI_TZ")"
    printf '%s\n' '' 'user:'
    printf '  name: "%s"\n' "$(yq "$PI_USER")"
    printf '%s\n' '  shell: /bin/bash' '  lock_passwd: false'
    printf '  passwd: "%s"\n' "$PI_HASH"
    printf '%s\n' '  sudo: null' '' 'ssh_pwauth: true' '' 'runcmd:' \
      '  - [ systemctl, enable, --now, ssh ]'
  } > "$BOOT/user-data" || die "write user-data"
  {
    printf '%s\n' 'network:' '  version: 2' '  ethernets:' '    eth0:' '      dhcp4: true' \
      '      dhcp6: true' '      optional: true' '  wifis:' '    wlan0:' '      dhcp4: true'
    printf '      regulatory-domain: "%s"\n' "$WIFI_COUNTRY"
    printf '%s\n' '      access-points:'
    printf '        "%s":\n' "$(yq "$WIFI_SSID")"
    printf '          password: "%s"\n' "$(yq "$WIFI_PASS")"
    printf '%s\n' '      optional: true'
  } > "$BOOT/network-config" || die "write network-config"
  WIFI_PASS=""
  ruby -ryaml -e '
    n = YAML.load_file(ARGV[0]); ap = n["network"]["wifis"]["wlan0"]["access-points"]
    u = YAML.load_file(ARGV[2])
    ok = ap.keys == [ARGV[1]] && ap[ARGV[1]]["password"].to_s.length >= 8 &&
         u["hostname"] == ARGV[3] && u["user"]["name"] == ARGV[4] && u["timezone"] == ARGV[5]
    exit(ok ? 0 : 1)' \
    "$BOOT/network-config" "$WIFI_SSID" "$BOOT/user-data" "$PI_HOSTNAME" "$PI_USER" "$PI_TZ" \
    || die "settings failed validation"
  log "  user-data, network-config, meta-data, cmdline.txt written."
  log "  Adding the Muse layer (mac/update-card.sh)..."
  MUSE_BOOTFS="$BOOT" MUSE_DISPLAY="$MUSE_DISPLAY" MUSE_CONF="$CONF" bash "$REPO/mac/update-card.sh" | tee -a "$LOG"
  [ "${PIPESTATUS[0]}" -eq 0 ] || die "update-card.sh failed"
}

main() {
  mkdir -p "$(dirname "$LOG")"; : > "$LOG"
  if ! { : < /dev/tty; } 2>/dev/null; then
    die "no keyboard here. Run this in the macOS Terminal app (not with ! inside Claude Code)."
  fi
  settings
  image_checks
  choose_card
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
