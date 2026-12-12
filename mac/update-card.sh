#!/bin/bash
# Apply this repo's Muse Pi layer to a flashed (not yet booted) Muse Pi card,
# from a Mac. No admin password needed: it only writes the FAT boot partition.
#
#   bash mac/update-card.sh            # card mounted at /Volumes/bootfs
#
# What it does, all on the boot partition:
#   1. muse-stage/  <- pi/ files (setup, screen, pairing loop, Stage, ...)
#   2. user-data    <- merges pi/user-data-snippet.yaml (bootcmd + runcmd),
#                      keeping hostname, user, password hash, SSH, timezone
#   3. config.txt   <- with MUSE_DISPLAY=mpi3501 (muse-pi.conf): the 3.5 inch
#                      display driver (pi/config-display.txt) and
#                      dtoverlay=vc4-kms-v3d commented out. With none: HDMI,
#                      and any earlier display block is taken out again.
# It never opens muse-token.txt (only reports whether it exists, and its size)
# and never prints the password hash or the WiFi password.
#
# It stops if the card already booted: cloud-init has run by then, and these
# files would not be used. A booted Pi is updated over SSH instead.

set -u -o pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BOOT="${MUSE_BOOTFS:-/Volumes/bootfs}"
CONF="${MUSE_CONF:-$REPO/muse-pi.conf}"
ENV_DISPLAY="${MUSE_DISPLAY:-}"
MUSE_DISPLAY=""
# shellcheck disable=SC1090
[ -f "$CONF" ] && . "$CONF"
MUSE_DISPLAY="${ENV_DISPLAY:-${MUSE_DISPLAY:-none}}"
case "$MUSE_DISPLAY" in mpi3501|none) ;; *) echo "STOPPED: MUSE_DISPLAY must be mpi3501 or none" >&2; exit 1;; esac
FILES="setup-muse-pi.sh stage.html display-show muse-screen muse-status muse-early.sh muse-pair-loop muse-wifi-persist"
MARK_BEGIN="# >>> Muse Pi display (mac/update-card.sh)"
MARK_END="# <<< Muse Pi display"

die() { echo "STOPPED: $*" >&2; exit 1; }
say() { echo "$*"; }
sha() { shasum -a 256 | awk '{print $1}'; }

# ---------- checks ----------
[ -d "$BOOT" ] || die "no card mounted at $BOOT"
for f in $FILES user-data-snippet.yaml config-display.txt; do
  [ -f "$REPO/pi/$f" ] || die "missing $REPO/pi/$f"
done
[ -f "$BOOT/cmdline.txt" ] && [ -f "$BOOT/user-data" ] || die "$BOOT is not a Raspberry Pi OS boot partition"
grep -q '^hostname: ' "$BOOT/user-data" && grep -q '^user:' "$BOOT/user-data" \
  || die "user-data on $BOOT has no hostname/user: card not customized (run mac/flash-musepi.sh)"
grep -q 'ds=nocloud' "$BOOT/cmdline.txt" || die "cmdline.txt has no cloud-init datasource: card not customized"

if [ -z "${MUSE_TEST:-}" ]; then
  part="$(diskutil info "$BOOT" | sed -n 's/^ *Device Identifier: *//p')"
  whole="$(diskutil info "$BOOT" | sed -n 's/^ *Part of Whole: *//p')"
  [ -n "$whole" ] || die "cannot tell which disk $BOOT is on"
  proto="$(diskutil info "$whole" | sed -n 's/^ *Protocol: *//p')"
  [ "$proto" = "Secure Digital" ] || die "$whole is not an SD card (protocol '$proto')"
  disk_bytes="$(diskutil info "$whole" | sed -n 's/.*Disk Size:.*(\([0-9]*\) Bytes).*/\1/p')"
  root_bytes="$(diskutil info "${whole}s2" 2>/dev/null | sed -n 's/.*Disk Size:.*(\([0-9]*\) Bytes).*/\1/p')"
  [ -n "$root_bytes" ] || die "no Linux partition ${whole}s2"
  # First boot grows the Linux partition to fill the card.
  if [ "$root_bytes" -gt $(( disk_bytes / 2 )) ]; then
    die "this card has already booted (Linux partition fills the card). Update the Pi over SSH instead."
  fi
  say "Card: $whole ($part at $BOOT), never booted (Linux partition $(( root_bytes / 1000000 )) MB)."
fi

# ---------- 1. muse-stage files ----------
mkdir -p "$BOOT/muse-stage" || die "cannot create muse-stage"
for f in "$BOOT/muse-stage/"*; do
  [ -e "$f" ] || continue
  case " $FILES " in *" $(basename "$f") "*) ;; *) rm -f "$f" && say "  removed old muse-stage/$(basename "$f")";; esac
done
for f in $FILES; do
  cp -X "$REPO/pi/$f" "$BOOT/muse-stage/$f" || die "copy $f"
  [ "$(sha < "$REPO/pi/$f")" = "$(sha < "$BOOT/muse-stage/$f")" ] || die "copy of $f does not match"
  say "  muse-stage/$f: $(stat -f %z "$BOOT/muse-stage/$f") bytes, checksum OK"
done

# ---------- 2. user-data merge ----------
python3 -I - "$BOOT/user-data" "$REPO/pi/user-data-snippet.yaml" <<'PY' || die "user-data merge failed"
import sys, re
ud_path, snip_path = sys.argv[1], sys.argv[2]

def blocks(lines):
    """Split top-level YAML into [(key or None, [lines])]."""
    out, key, cur = [], None, []
    for line in lines:
        m = re.match(r"^([A-Za-z_][\w-]*):", line)
        if m:
            out.append((key, cur))
            key, cur = m.group(1), []
        cur.append(line)
    out.append((key, cur))
    return out

def items(block_lines):
    return [l for l in block_lines[1:] if l.startswith("  - ")]

snip = blocks(open(snip_path, encoding="utf-8").read().splitlines())
s_boot = next(items(b) for k, b in snip if k == "bootcmd")
s_run = next(items(b) for k, b in snip if k == "runcmd")
muse = re.compile(r"muse-stage|muse-pi-setup|muse-early|Muse Pi zero-touch")

ud = blocks(open(ud_path, encoding="utf-8").read().splitlines())
new, had_run = [], False
for key, b in ud:
    if key == "bootcmd":
        kept = [l for l in items(b) if not muse.search(l)]
        if kept:
            new.append(["bootcmd:"] + kept)
        continue
    if key == "runcmd":
        had_run = True
        kept = [l for l in b[1:] if l.strip() and not muse.search(l)]
        new.append(["bootcmd:"] + s_boot)
        new.append(["runcmd:"] + kept + ["  # Muse Pi zero-touch (pi/user-data-snippet.yaml)"] + s_run)
        continue
    new.append(b)
if not had_run:
    new.append(["bootcmd:"] + s_boot)
    new.append(["runcmd:", "  # Muse Pi zero-touch (pi/user-data-snippet.yaml)"] + s_run)
text = "\n".join(l for b in new for l in b).rstrip("\n") + "\n"
open(ud_path, "w", encoding="utf-8").write(text)
PY
ruby -ryaml -e '
  u = YAML.load_file(ARGV[0])
  ok = u["hostname"].to_s != "" && u["user"].is_a?(Hash) && u["user"]["name"].to_s != "" &&
       u["user"]["passwd"].to_s.start_with?("$6$") && u["ssh_pwauth"] == true &&
       u["bootcmd"].is_a?(Array) && u["bootcmd"].flatten.include?("/boot/firmware/muse-stage/muse-early.sh") &&
       u["runcmd"].is_a?(Array) && u["runcmd"].include?(["systemctl", "enable", "--now", "ssh"]) &&
       u["runcmd"].last == "bash /opt/muse-pi-setup/setup-muse-pi.sh" &&
       u["runcmd"].count { |c| c.to_s.include?("setup-muse-pi.sh") } == 1
  exit(ok ? 0 : 1)' "$BOOT/user-data" || die "merged user-data failed validation"
say "  user-data: merged (bootcmd + runcmd) and validated"

# ---------- 3. config.txt: display driver ----------
python3 -I - "$BOOT/config.txt" "$REPO/pi/config-display.txt" "$MARK_BEGIN" "$MARK_END" "$MUSE_DISPLAY" <<'PY' || die "config.txt edit failed"
import sys, re
cfg_path, disp_path, begin, end, display = sys.argv[1:6]
OFF = "   # Muse Pi: off, the SPI display drives the desktop"
lines = open(cfg_path, encoding="utf-8").read().splitlines()
out, skipping = [], False
for line in lines:                       # drop an earlier Muse block (idempotent)
    if line == begin: skipping = True; continue
    if line == end: skipping = False; continue
    if not skipping: out.append(line)
if display == "mpi3501":
    out = [("#" + l + OFF) if re.match(r"^\s*dtoverlay=vc4-kms-v3d\b", l) else l for l in out]
    while out and not out[-1].strip(): out.pop()
    block = open(disp_path, encoding="utf-8").read().rstrip("\n").splitlines()
    out += ["", begin, "[all]"] + block + [end]
else:   # HDMI: undo what an earlier mpi3501 run changed
    out = [l[1:-len(OFF)] if l.startswith("#dtoverlay=vc4-kms-v3d") and l.endswith(OFF) else l for l in out]
    while out and not out[-1].strip(): out.pop()
open(cfg_path, "w", encoding="utf-8").write("\n".join(out) + "\n")
PY
if [ "$MUSE_DISPLAY" = mpi3501 ]; then
  grep -q '^dtoverlay=piscreen,drm' "$BOOT/config.txt" || die "display overlay missing after edit"
  grep -q '^dtoverlay=vc4-kms-v3d' "$BOOT/config.txt" && die "vc4-kms-v3d still enabled after edit"
  say "  config.txt: $(grep '^dtoverlay=piscreen' "$BOOT/config.txt"), vc4-kms-v3d commented out"
else
  grep -q '^dtoverlay=piscreen' "$BOOT/config.txt" && die "display overlay still present"
  grep -q '^dtoverlay=vc4-kms-v3d' "$BOOT/config.txt" || die "vc4-kms-v3d not enabled"
  say "  config.txt: HDMI (no SPI display overlay), vc4-kms-v3d on"
fi

dot_clean -m "$BOOT" 2>/dev/null
sync

# ---------- report ----------
say ""
say "--- user-data now (password hash hidden):"
sed -E 's/^(  passwd: ).*/\1"<hidden hash>"/' "$BOOT/user-data"
say "--- config.txt, active lines:"
grep -v -E '^\s*(#|$)' "$BOOT/config.txt"
if [ -f "$BOOT/muse-token.txt" ]; then
  say "--- muse-token.txt: present, $(stat -f %z "$BOOT/muse-token.txt") bytes (not opened)"
else
  say "--- muse-token.txt: MISSING. Create it before booting: pbpaste > $BOOT/muse-token.txt"
fi
say ""
say "DONE. Card still mounted at $BOOT. Eject it before moving it to the Pi."
