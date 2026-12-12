#!/bin/bash
# Muse Pi zero-touch setup. Runs on the Pi as root, once, from cloud-init runcmd
# (cloud-init's final stage, after the network is up and after the desktop has
# started). Idempotent: safe to run again. Log: /var/log/muse-pi-setup.log
#
# Progress goes to /var/lib/muse-pi/status.json through muse-status, and
# muse-screen (installed earlier by muse-early.sh) shows it full screen on the
# 3.5 inch display while this runs, then the pairing instructions.
set +e
exec >>/var/log/muse-pi-setup.log 2>&1
echo "=== muse-pi setup $(date -Is) ==="

BOOTDIR=/boot/firmware
[ -d "$BOOTDIR" ] || BOOTDIR=/boot
SETUP_DIR="$(cd "$(dirname "$0")" && pwd)"   # /opt/muse-pi-setup (copied from the card)
STAGE_DIR=/opt/muse-stage
# The account from user-data (cloud-init renames the first user, uid 1000).
# Muse's commands run as this user.
PIUSER="${MUSE_PI_USER:-$(getent passwd 1000 | cut -d: -f1)}"
[ -n "$PIUSER" ] || PIUSER=pi
SDK_INSTALLER=https://raw.githubusercontent.com/facebookincubator/muse-gadget-sdk/main/linux/install.sh
STEPS='["Internet","System update","Web browser","Muse Gadgets SDK","Muse Stage","Pairing"]'
APT="apt-get -o DPkg::Lock::Timeout=600"
export DEBIAN_FRONTEND=noninteractive
mkdir -p "$STAGE_DIR"

# The screen and its status helper normally arrive earlier (bootcmd).
if [ ! -x /usr/local/bin/muse-status ] || [ ! -x /usr/local/bin/muse-screen ]; then
  MUSE_EARLY_KEEP_STATUS=1 bash "$SETUP_DIR/muse-early.sh"
fi
step() {   # step NUMBER "what is happening"
  echo "--- step $1: $2"
  /usr/local/bin/muse-status phase=setup steps="$STEPS" step="$1" \
    step_started="$(date +%s)" detail="$2" error=null
}
detail() { echo "    $1"; /usr/local/bin/muse-status detail="$1"; }

# ---------- 1. Internet ----------
step 1 "Waiting for the internet connection"
for i in $(seq 1 120); do
  curl -fsS --max-time 8 -o /dev/null https://archive.raspberrypi.com/ && break
  [ "$i" -eq 6 ] && detail "Still waiting for the internet. Check the WiFi name and password."
  sleep 5
done
# Keep the card's WiFi as a native NetworkManager profile, so it survives
# NetworkManager rewriting cloud-init's netplan config (seen 2026-12-12).
python3 "$SETUP_DIR/muse-wifi-persist"

# ---------- 2. System update ----------
step 2 "Refreshing the package lists"
$APT update || { sleep 20; $APT update; }

# ---------- 3. Web browser for the Stage ----------
# Chromium is no longer preinstalled on Raspberry Pi OS (2026-11-30 release).
step 3 "Installing Chromium for the Muse Stage (the longest step)"
$APT install -y chromium python3 curl ca-certificates || { sleep 20; $APT install -y chromium; }

# ---------- 4. Muse Gadgets Linux SDK ----------
step 4 "Installing the Muse Gadgets SDK"
# The SDK's own Trixie armhf notes: git, and a compiler in case websockets has
# no wheel for this platform.
$APT install -y git build-essential python3-dev
TOKEN_FILE="$BOOTDIR/muse-token.txt"
SDK_ERROR=""
if command -v musegadget >/dev/null 2>&1; then
  echo "musegadget already installed, skipping SDK install"
elif [ -f "$TOKEN_FILE" ]; then
  TOKEN="$(tr -d ' \r\n' < "$TOKEN_FILE")"
  if [ -z "$TOKEN" ]; then
    SDK_ERROR="muse-token.txt on the card is empty, so the Muse Gadgets SDK was not installed."
  else
    for attempt in 1 2 3; do
      if curl -fsSL "$SDK_INSTALLER" -o /tmp/musegadget-install.sh; then
        # --run-as: cloud-init runs this as root with no sudo user, and the
        #   installer refuses to guess the account Muse's commands run as.
        # --no-pair: pairing is opened by muse-pair-loop, shown on the screen.
        # --yes: non-interactive; this zero-touch setup is the human's consent.
        bash /tmp/musegadget-install.sh --sdk-token "$TOKEN" --run-as "$PIUSER" --no-pair --yes
      fi
      command -v musegadget >/dev/null 2>&1 && break
      detail "Muse Gadgets SDK install attempt $attempt failed, retrying"
      sleep 30
    done
    rm -f /tmp/musegadget-install.sh
    if command -v musegadget >/dev/null 2>&1; then
      # The installer keeps the token in /var/lib/musegadget (root only).
      # It never stays on the card.
      rm -f "$TOKEN_FILE"
    else
      SDK_ERROR="The Muse Gadgets SDK did not install (details in /var/log/muse-pi-setup.log)."
    fi
  fi
  TOKEN=""
else
  SDK_ERROR="No muse-token.txt on the card, so the Muse Gadgets SDK was not installed."
fi
[ -n "$SDK_ERROR" ] && echo "SDK: $SDK_ERROR"

# ---------- 5. Muse Stage ----------
step 5 "Installing the Muse Stage"
cp "$SETUP_DIR/stage.html" "$STAGE_DIR/index.html"
install -m 0755 "$SETUP_DIR/display-show" /usr/local/bin/display-show
[ -f "$STAGE_DIR/content.json" ] || echo '{"type":"clock"}' > "$STAGE_DIR/content.json"
# display.show runs as $PIUSER (the SDK's --run-as account) and rewrites content.json.
chown -R "$PIUSER:$PIUSER" "$STAGE_DIR"
chmod -R a+rX "$STAGE_DIR"

cat > /etc/systemd/system/muse-stage-server.service <<EOS
[Unit]
Description=Muse Stage local server
After=network.target

[Service]
User=$PIUSER
WorkingDirectory=$STAGE_DIR
ExecStart=/usr/bin/python3 -m http.server 8080 --bind 127.0.0.1
Restart=always
RestartSec=2

[Install]
WantedBy=multi-user.target
EOS
systemctl daemon-reload
systemctl enable muse-stage-server.service
systemctl restart muse-stage-server.service

# Older versions of this setup started the kiosk from per-user autostart
# files; muse-screen (system-wide autostart) does it now.
USERHOME="$(getent passwd "$PIUSER" | cut -d: -f6)"
if [ -n "$USERHOME" ]; then
  grep -qs "chromium --kiosk" "$USERHOME/.config/labwc/autostart" && rm -f "$USERHOME/.config/labwc/autostart"
  rm -f "$USERHOME/.config/autostart/muse-stage.desktop"
fi

if [ -x /usr/local/bin/display-show ]; then
  mkdir -p /etc/musegadget/commands.d
  cat > /etc/musegadget/commands.d/display.show.json <<'EOS'
{
  "description": "Show content on this Pi's Muse Stage screen. type is one of clock, text, image, timer, avatar, page, split. Give text for text/timer/avatar/page content, src for an image URL or page URL, seconds for a timer.",
  "exec": ["/usr/local/bin/display-show"],
  "required": {"type": {"type": "string", "description": "Content type to show."}},
  "optional": {
    "text": {"type": "string", "description": "Text, caption, label or avatar state."},
    "src": {"type": "string", "description": "Image URL or page URL."},
    "seconds": {"type": "integer", "description": "Timer length in seconds."}
  },
  "timeout_ms": 10000
}
EOS
  systemctl restart musegadget 2>/dev/null || true
fi

# ---------- 6. Pairing ----------
step 6 "Opening Bluetooth pairing"
# Bluetooth can come up rfkill soft-blocked on first boot (seen 2026-12-12);
# systemd-rfkill then keeps it blocked on every boot. Pairing needs it on.
rfkill unblock bluetooth 2>/dev/null
install -m 0755 "$SETUP_DIR/muse-pair-loop" /usr/local/bin/muse-pair-loop
install -m 0755 "$SETUP_DIR/muse-wifi-persist" /usr/local/bin/muse-wifi-persist
rm -f /usr/local/bin/muse-pair-on-boot.sh   # replaced by muse-pair-loop
cat > /etc/systemd/system/muse-pair.service <<'EOS'
[Unit]
Description=Open Muse Gadget pairing until paired (shown on the Muse screen)
After=network-online.target bluetooth.target musegadget.service
Wants=network-online.target

[Service]
Type=simple
ExecStart=/usr/local/bin/muse-pair-loop
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOS
systemctl daemon-reload
systemctl enable muse-pair.service
if [ -n "$SDK_ERROR" ]; then
  /usr/local/bin/muse-status phase=error error="$SDK_ERROR"
else
  # Start now, not only on the next boot: the screen switches to pairing.
  systemctl restart --no-block muse-pair.service
fi

touch "$SETUP_DIR/setup-done"
echo "=== muse-pi setup finished $(date -Is) ==="
