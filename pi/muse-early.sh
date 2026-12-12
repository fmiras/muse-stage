#!/bin/bash
# Muse Pi early first-boot step. Runs as root from cloud-init bootcmd
# (cloud-init-per once), which happens before the desktop starts, so the very
# first login already shows the Muse screen: setup progress, then pairing,
# then the Muse Stage. setup-muse-pi.sh runs it again if anything is missing.
#
# Installs: muse-status and muse-screen (/usr/local/bin), the system-wide
# autostart entry for the screen, and the touch calibration for the
# 3.5inch RPi Display (LCDwiki MPI3501, XPT2046).
set +e
SRC="$(cd "$(dirname "$0")" && pwd)"
exec >>/var/log/muse-pi-setup.log 2>&1
echo "=== muse-pi early step $(date -Is) (from $SRC) ==="

install -d -m 0755 /var/lib/muse-pi /usr/local/bin /etc/xdg/autostart /etc/udev/rules.d
install -m 0755 "$SRC/muse-status" /usr/local/bin/muse-status
install -m 0755 "$SRC/muse-screen" /usr/local/bin/muse-screen

if [ -z "${MUSE_EARLY_KEEP_STATUS:-}" ] && [ ! -f /var/lib/muse-pi/status.json ]; then
  /usr/local/bin/muse-status --reset phase=boot \
    detail="First boot: the Pi is preparing itself."
fi

# Every desktop login starts the Muse screen. labwc runs /etc/xdg/autostart
# entries through lxsession-xdg-autostart (from /etc/xdg/labwc/autostart);
# lwrespawn starts it again if it (or the Stage it becomes) ever exits.
cat > /etc/xdg/autostart/muse-screen.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Muse Screen
Comment=Muse Pi setup progress, pairing and the Muse Stage
Exec=/usr/bin/lwrespawn /usr/local/bin/muse-screen
NoDisplay=true
X-GNOME-Autostart-enabled=true
EOF

# Touch: the axes come from the piscreen overlay in config.txt (swapped x/y
# plus invy at rotate=90). This matrix adds the edge calibration, derived from
# the vendor's rotate=90 values (goodtft LCD-show 99-calibration.conf-35-90:
# x 3936..227, y 268..3880, SwapAxes) mapped onto the kernel's 0..4095 range.
cat > /etc/udev/rules.d/99-muse-touch.rules <<'EOF'
ACTION=="add|change", KERNEL=="event*", ATTRS{name}=="ADS7846 Touchscreen", ENV{LIBINPUT_CALIBRATION_MATRIX}="1.1041 0 -0.0429 0 1.1337 -0.0742"
EOF
udevadm control --reload-rules 2>/dev/null
udevadm trigger --subsystem-match=input --action=change 2>/dev/null

# Pairing needs Bluetooth: on 2026-12-12 it came up rfkill soft-blocked on
# first boot and systemd-rfkill kept it blocked. No-op when it is not.
rfkill unblock bluetooth 2>/dev/null
echo "=== muse-pi early step done ==="
exit 0
