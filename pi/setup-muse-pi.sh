#!/bin/bash
# Muse Pi zero-touch setup. Runs on the Pi as root, once, from cloud-init runcmd.
# Idempotent: safe to run again. Logs to /var/log/muse-pi-setup.log
set +e
exec >>/var/log/muse-pi-setup.log 2>&1
echo "=== muse-pi setup $(date -Is) ==="

BOOTDIR=/boot/firmware
[ -d "$BOOTDIR" ] || BOOTDIR=/boot
STAGE_DIR=/opt/muse-stage
SETUP_DIR=/opt/muse-pi-setup
mkdir -p "$STAGE_DIR" "$SETUP_DIR"

# ---------- 1. System packages ----------
export DEBIAN_FRONTEND=noninteractive
apt-get update
# chromium is the browser package on Raspberry Pi OS Trixie; x11-utils not needed.
apt-get install -y chromium python3 curl ca-certificates

# ---------- 2. Muse Gadgets Linux SDK ----------
TOKEN_FILE="$BOOTDIR/muse-token.txt"
if command -v musegadget >/dev/null 2>&1; then
  echo "musegadget already installed, skipping SDK install"
elif [ -f "$TOKEN_FILE" ]; then
  TOKEN="$(tr -d ' \r\n' < "$TOKEN_FILE")"
  if [ -n "$TOKEN" ]; then
    echo "Installing Muse Gadgets Linux SDK"
    curl -fsSL https://raw.githubusercontent.com/facebookincubator/muse-gadget-sdk/main/linux/install.sh -o /tmp/musegadget-install.sh
    # --no-pair: pairing is opened separately by muse-pair.service on boot.
    # --yes: non-interactive, this script is the human's consent.
    bash /tmp/musegadget-install.sh --sdk-token "$TOKEN" --no-pair --yes
    if ! command -v musegadget >/dev/null 2>&1; then
      echo "SDK install with --no-pair --yes did not land, retrying plain"
      bash /tmp/musegadget-install.sh --sdk-token "$TOKEN" --yes
    fi
    rm -f /tmp/musegadget-install.sh
  else
    echo "Token file present but empty, skipping SDK install"
  fi
  # The token never stays on the card after this run.
  rm -f "$TOKEN_FILE"
else
  echo "No token file at $TOKEN_FILE, skipping SDK install (add it and re-run this script)"
fi

# ---------- 3. Pairing on boot, until paired ----------
cat > /usr/local/bin/muse-pair-on-boot.sh <<'EOS'
#!/bin/bash
# Opens the Muse Gadgets pairing window on boot if this Pi is not paired yet.
# Pairing state lives in /var/lib/musegadget (identity.json / pairing.json).
set +e
if [ -f /var/lib/musegadget/pairing.json ]; then
  echo "$(date -Is) already paired, nothing to do"
  exit 0
fi
if command -v musegadget >/dev/null 2>&1; then
  echo "$(date -Is) opening pairing window (10 min)"
  timeout 660 musegadget pair >>/var/log/muse-pair.log 2>&1
fi
exit 0
EOS
chmod +x /usr/local/bin/muse-pair-on-boot.sh
cat > /etc/systemd/system/muse-pair.service <<'EOS'
[Unit]
Description=Open Muse Gadget pairing window until paired
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/muse-pair-on-boot.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOS
systemctl enable muse-pair.service

# ---------- 4. Muse Stage ----------
# Files stage.html and display-show are copied next to this script on the card
# and, if present there, installed now. If they arrive later, re-running
# this script installs them.
for src in "$BOOTDIR/muse-stage/stage.html" "$SETUP_DIR/stage.html"; do
  [ -f "$src" ] && cp "$src" "$STAGE_DIR/index.html" && break
done
for src in "$BOOTDIR/muse-stage/display-show" "$SETUP_DIR/display-show"; do
  [ -f "$src" ] && cp "$src" /usr/local/bin/display-show && chmod +x /usr/local/bin/display-show && break
done
if [ ! -f "$STAGE_DIR/content.json" ]; then
  echo '{"type":"clock"}' > "$STAGE_DIR/content.json"
fi
chmod -R a+rX "$STAGE_DIR"

cat > /etc/systemd/system/muse-stage-server.service <<'EOS'
[Unit]
Description=Muse Stage local server
After=network.target

[Service]
WorkingDirectory=/opt/muse-stage
ExecStart=/usr/bin/python3 -m http.server 8080 --bind 127.0.0.1
Restart=always
RestartSec=2

[Install]
WantedBy=multi-user.target
EOS
systemctl enable --now muse-stage-server.service

# Kiosk autostart for the desktop user (Wayland/labwc on Trixie, X11 fallback).
PIUSER="${SUDO_USER:-fefo}"
USERHOME="$(getent passwd "$PIUSER" | cut -d: -f6)"
if [ -n "$USERHOME" ] && [ -d "$USERHOME" ]; then
  mkdir -p "$USERHOME/.config/labwc" "$USERHOME/.config/autostart"
  echo "chromium --kiosk --noerrdialogs --disable-infobars --incognito http://127.0.0.1:8080/ &" > "$USERHOME/.config/labwc/autostart"
  cat > "$USERHOME/.config/autostart/muse-stage.desktop" <<'EOS'
[Desktop Entry]
Type=Application
Name=Muse Stage
Exec=chromium --kiosk --noerrdialogs --disable-infobars --incognito http://127.0.0.1:8080/
X-GNOME-Autostart-enabled=true
EOS
  chown -R "$PIUSER":"$PIUSER" "$USERHOME/.config"
fi

# ---------- 5. display.show as a Muse Gadget command ----------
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

touch "$SETUP_DIR/setup-done"
echo "=== muse-pi setup finished $(date -Is) ==="
