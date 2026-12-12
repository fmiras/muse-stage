# Project context: history, verified facts, decisions

Everything an agent needs that is not in the README. Facts carry the date
they were verified and, where it matters, the source. Prices are dated
observations, never current quotes.

## Origin

- 2026-10-02: Meta announced Muse Gadgets, an open program for building
  devices that talk to a user's Muse. SDK repo:
  github.com/facebookincubator/muse-gadget-sdk (Apache 2.0), with an
  ESP32 SDK and a Linux SDK. Pairing is through the Muse app
  (Settings > Devices, Developer mode), device names start with
  `MuseGadget`, and SDK tokens are created at gadgets.muse.ai.
- 2026-12-08: Federico closed the idea of buying the official Muse
  Charm after verifying its eSIM is a soldered Verizon line: US only, no
  roaming, no way to load a separate eSIM. In Argentina it would be a
  WiFi/Bluetooth accessory only.
- 2026-12-11: Federico reopened the topic as a DIY build, because he owns
  a Raspberry Pi 3 B+ with a 3.5 inch display. The hybrid plan in the
  README (Pi = brain, ESP32 = face) was agreed the same day.

## Muse Gadgets Linux SDK: verified capabilities (read from the SDK
README on GitHub, 2026-12-11)

- Supported hardware includes "a Raspberry Pi with Bluetooth: a 3B+, 4,
  5 or Zero 2 W". Requires Raspberry Pi OS Bullseye or later, Python
  3.9+, a sudo account, an SDK token, and the Muse app for pairing.
- `musegadget chat`: interactive fullscreen terminal text conversation.
- Live voice: install the `musegadget[voice]` extra plus PortAudio, then
  `musegadget voice-call --vm-id YOUR_VM_ID --live`. WAV file mode also
  exists. An optional `--wake-word` ("Hey Muse") exists, is off by
  default, and the normal service never opens the mic.
- Video calls: `--video-player` (mpv or ffplay) receives Muse's H.264
  video at about 1 Mbit/s. That is a call stream, not an idle avatar.
- `musegadget send-user-msg`: programs on the Pi can message Muse with
  no credentials of their own; `--wait SECONDS` prints Muse's reply and
  `--image` attaches a picture. This is how Stage taps can talk back.
- Built-in commands Muse can run on the Pi once paired: `system.run`,
  `file.read`, `file.write`, `device.health` (uptime, load, memory,
  disk, temperature).
- Custom commands: JSON files in /etc/musegadget/commands.d/ with a
  description, an exec array, required/optional typed params and a
  timeout. The musegadget service must be restarted after adding one.
  Our display.show (pi/) is built exactly on this.
- Pairing opens a 10 minute window; `sudo musegadget pair` reopens it.
  Pairing state lives in /var/lib/musegadget (identity.json,
  pairing.json); the SDK token also lives there after install.
- Read from the SDK source on 2026-12-12 (linux/install.sh, pair.py,
  identity.py, cli.py, docs/raspberry-pi-2-headless.md):
  - The BLE name is `MuseGadget` + the last 6 hex digits of the MAC stored
    in identity.json, uppercase. `musegadget info` prints it as
    `BLE name:  MuseGadgetXXXXXX`.
  - Run as root with no sudo user (cloud-init), install.sh refuses to
    guess the account and stops: "choose the account your Muse's commands
    run as with --run-as USER". So the setup passes `--run-as fefo`.
    Muse's commands (display.show included) then run as fefo.
  - SDK tokens match `mgst_` + 43 characters: 48 bytes.
  - The installer installs and starts musegadget.service, then runs
    `musegadget pair`: pairing while the service runs is the SDK's flow.
  - App flow per the SDK notes: Settings > Devices > Developer mode (allow
    community devices) > Add Device > MuseGadgetXXXXXX > accept the
    community device warning > pick the WiFi network when asked.
  - The SDK's own Trixie armhf notes add git, build-essential and
    python3-dev (websockets may have no wheel for armhf).
- The Linux SDK has NO avatar UI. The word "avatar" does not appear in
  its README; its chat is text lines. The animated avatar is an ESP32
  firmware feature (LVGL full UI: animated avatar, push-to-talk chat,
  settings, battery status), and the ESP32 SDK can redraw a user's own
  Muse avatar for a board's screen (tools/muse/avatar.py).

## Hardware facts

- Pi 3 B+: Bluetooth 4.2 + BLE, dual-band WiFi, 1 GB RAM (official
  Raspberry Pi product page). BLE is what Gadget pairing uses. Bluetooth
  headphones work for normal audio; caveats: one shared radio (prefer
  5 GHz WiFi), and using a headset mic drops to low-quality HSP/HFP.
- Federico's Pi power concern: use the official 5V/2.5A supply; a 3.5
  inch display raises undervoltage risk.
- The 3.5 inch display: identified 2026-12-12, see its own section below.
- No finished, packaged Pi-only Charm-like device was found in community
  searches on 2026-12-11. All polished examples (for example MuseBoard)
  are ESP32. The Pi pieces exist but are unpackaged, which is what this
  repo packages.

## The 3.5 inch display (identified 2026-12-12)

- Photo of the back (2026-12-12): "3.5inch RPi Display", "480X320 Pixel",
  "XPT2046 Touch Controller", CE/RoHS, 26-pin header, four logic chips.
- Official page: lcdwiki.com/3.5inch_RPi_Display, model **MPI3501**:
  driver IC ILI9486, touch XPT2046 (resistive), SPI (max 32 MHz), 320x480.
  Pins: TP_IRQ pin 11 (GPIO17), LCD_RS pin 18 (GPIO24), RST pin 22
  (GPIO25), LCD_CS pin 24 (CE0), TP_CS pin 26 (CE1), SPI0. The vendor's only
  install method is goodtft LCD-show (`LCD35-show`, X11 + fbtft, overlay
  `tft35a:rotate=90`). Not usable on Trixie's Wayland desktop.
- Driver chosen: the kernel's own `piscreen` overlay (shipped in the image;
  source raspberrypi/linux rpi-6.18.y, piscreen-overlay.dts). Same pins:
  ILI9486 on CE0, DC GPIO24, reset GPIO25, ADS7846-compatible touch on CE1
  with IRQ GPIO17 (it also drives GPIO22 for a backlight this board does
  not wire; harmless). Its `drm` parameter switches the panel to the KMS
  ili9486 driver with `compatible = "waveshare,rpi-lcd-35"`, the Waveshare
  3.5 (A) design this board copies.
- config.txt (pi/config-display.txt): `dtoverlay=piscreen,drm,rotate=90,invy`
  under [all], and `dtoverlay=vc4-kms-v3d` commented out.
  - Real-world report: forum-raspberrypi.de thread 55290 (May 2026),
    Raspberry Pi OS Trixie on a Pi 3: with `dtoverlay=piscreen,drm` (and
    vc4-kms-v3d commented out) the desktop shows at the right size on the
    Wayland session; no mouse cursor there (irrelevant for a touch kiosk).
    At the default rotate=270 touch needed `invx`.
  - rotate=90 is the vendor default orientation. Touch for it derived from
    the vendor's own files: tft35a overlay sets no touch axis properties,
    and LCD-show's 99-calibration.conf-35-90 is SwapAxes 1 with x
    3936..227, y 268..3880. In kernel terms: swapped x/y (the piscreen
    default) + inverted raw y = `invy`. The same math for 270 gives `invx`,
    matching the forum report. Edge calibration goes in a libinput matrix
    (udev rule from pi/muse-early.sh): 1.1041 0 -0.0429 0 1.1337 -0.0742.
  - The KMS ili9486 driver and the old fbtft fb_ili9486 use the same panel
    address modes for 90 and 270, so the vendor orientation carries over.
  - Not yet confirmed on Federico's hardware: orientation and touch
    direction. If upside down: `rotate=270,invx`.
- Waveshare's own "3.5inch RPi LCD (A) Manual Configuration" page is an X11
  + fbdev recipe with a downloaded waveshare35a.dtbo: not used.

## First boot on Trixie: verified from the 2026-12-12 image

Read from the image's root filesystem (debugfs) on 2026-12-12:

- cloud-init's early stage (bootcmd, write_files, users_groups) runs in
  cloud-init-network.service, ordered Before=systemd-user-sessions.service.
  lightdm starts After=systemd-user-sessions.service. cloud-final (runcmd)
  runs After=multi-user.target, so the desktop is already up when runcmd
  starts. Anything that must appear on the first login goes in bootcmd.
- lightdm autologins `rpi-first-boot-wizard` in the image. cloud-init's
  raspberry-pi-os distro renames that first user through
  /usr/lib/userconf-pi/userconf, whose cancel-rename sets desktop
  autologin (B4) because /var/lib/userconf-pi/autologin exists. So the
  first login is fefo, automatically.
- /etc/xdg/labwc/autostart runs lxsession-xdg-autostart, so a system-wide
  /etc/xdg/autostart entry starts on login. /usr/bin/lwrespawn re-runs a
  command whenever it exits, while labwc lives.
- Chromium and Firefox are not preinstalled (release notes 2026-11-30). The
  image does ship python3-gi + GTK 3, labwc, lightdm, cloud-init, zenity.
- Raspberry Pi Imager's OS list gives this image `init_format:
  cloudinit-rpi`; Imager writes user-data, network-config, meta-data
  (`instance-id`) and appends `cfg80211.ieee80211_regdom=XX ds=nocloud;i=ID`
  to cmdline.txt (rpi-imager src/customization_generator.cpp,
  downloadthread.cpp). mac/flash-musepi.sh writes exactly that.

## Field diagnosis of the first real boot (2026-12-12)

Federico's Pi ran the zero-touch setup from the card (screen showed the
progress, Chromium + SDK + Stage installed). Then: the screen said
"Pairing open", but nRF Connect never saw MuseGadget2E3BB6, and after a
reboot the Pi had no network. Diagnosed over SSH through an Ethernet cable
(the Pi's eth0 is configured by the card), with Federico's own SSH key and
a temporary passwordless-sudo rule he installed himself:

- **Bluetooth**: `rfkill` soft block on hci0 (`PowerState: off-blocked`).
  `musegadget pair` prints "Setup open ..." from its on_open callback and
  only then powers the adapter, which BlueZ refused
  (`org.bluez.Error.Failed`), so it crashed every time. The old pair loop
  retried every 3 s and reset the screen's countdown each time. The block
  was saved by systemd-rfkill
  (`/var/lib/systemd/rfkill/platform-soc-amba-3f201000.serial:bluetooth`
  = 1, written during the first boot; the image itself ships no state for
  that path), so every boot restored it. What set it is not proven (the
  first boot's journal was not kept); `/usr/bin/piwiz` is the only binary
  on the image with an rfkill block. Fix: `rfkill unblock bluetooth`
  (state file then 0). Prevention: muse-early.sh, setup step 6 and
  muse-pair-loop unblock it; the loop shows "Pairing open" only once
  `bluetoothctl show` reports `ActiveInstances` above 0, and shows the real
  error otherwise.
- **WiFi**: `/etc/netplan/50-cloud-init.yaml` was gone; only two empty
  `/etc/netplan/90-NM-<uuid>.yaml` files, created at the second boot.
  NetworkManager 1.52.1+rpt4 is linked against libnetplan and stores
  profiles as `90-NM-<uuid>.yaml`, so the most likely mechanism is
  NetworkManager rewriting cloud-init's two profiles as empty files (not
  proven). Fix: native keyfile in /etc/NetworkManager/system-connections
  from the card's network-config (muse-wifi-persist; password never
  printed); empty files kept in /root/muse-fix-backup. Prevention: setup
  step 1 runs muse-wifi-persist on every new card.
- **Power**: `vcgencmd get_throttled` = 0x50005 (under-voltage now and
  throttled) with the 3.5 inch display attached. Needs the official
  supply; muse-screen now shows a red warning while it happens.
- The SDK is not involved in either problem: it only reads network state
  (network.py), and it never got as far as advertising.
- Afterwards the loop's own window advertised (`ActiveInstances: 0x01`)
  and the Pi was back on WiFi at 192.168.68.50.

## Muse Stage: what it is and why

Federico's requirement (2026-12-11): one versatile screen for any dynamic
content, not one app per purpose. So the Stage is a single fullscreen
page with content types and a priority model:

- Content types (preview): fullscreen image, countdown timer, meeting
  card, server status, photo, animated avatar (idle/listening/thinking/
  speaking states), split screen, checklist, chart, QR code, big text.
- Priority: urgent content interrupts, normal content queues, ambient
  content (clock, photos, status) fills the gaps.
- Taps on the screen go back to Muse via send-user-msg, making it two
  way.
- Use cases it absorbs: delivery and important-mail board, next meeting
  and TODOs, Bambu Lab A1 mini printer progress and finished/error
  alerts, Godot build screenshots and playtest QRs, Project Zomboid
  server status, kitchen/asado timers, photo frame, a shared note board
  with his girlfriend Anto.
- 2026-12-12: QR generation in the preview was rebuilt to run fully
  inside the page. Verified: zero external requests, no console errors,
  a real scannable QR. The Pi stage.html in this repo is likewise fully
  self-contained (it has no QR type yet; the preview's implementation is
  the one to port).

## The ESP32 face: shopping status (dated, recheck before acting)

- Target, decided: Waveshare ESP32-S3-Touch-AMOLED-1.75 or 1.75C, round
  466x466 AMOLED, dual mic array, speaker, full Muse UI. AMOLED matters
  here: per-pixel light, true black, ideal for the avatar on a black
  background. Do not substitute other sizes; the 1.64 inch model is not
  a supported full-UI board and the listing checked had no mic, speaker
  or enclosure.
- Mercado Libre Argentina: Muse's browser is blocked by Mercado Libre
  ("access restricted for automated queries by an unauthorized AI
  agent"). Do not claim ML prices or stock from search snippets. The
  only fully verified ML listing (2026-12-11) was the wrong 1.64 inch
  model at AR$141.998 from dellingtradingsrl. Federico can paste ML
  links for evaluation, or take over the browser himself past the block.
- TiendaMia Argentina, verified 2026-12-11 18:49: the exact 1.75C in
  stock at AR$98.984, Amazon US import, seller Kctozo, NO returns,
  delivery more than 31 business days. A second Waveshare listing was
  AR$117.774 with 20 to 30 business days. TiendaMia reprices constantly
  (the same page showed AR$92.889 in a 2026-11-28 crawl). Buy link used:
  https://tiendamia.com.ar/p/amz/b0f7xtj7jw/waveshare-esp32-s3-1-75inch-amoled-round-touch-display-development-board-32-bit
- Nothing has been bought. Federico's decision between TiendaMia and
  continuing to hunt on Mercado Libre is open, and the Settings > Devices
  check comes first either way.
- The cased 1.75C has room for a 3.7 V Li battery, sold separately. Only
  needed if he wants it portable.

## Flash history (why the instructions look the way they do)

- First instructions sent to Grok bot said Bookworm. Grok stopped safely
  (nothing erased) and reported the contradiction: in Imager's current
  list, 32-bit desktop is Trixie, and Bookworm 32-bit desktop only exists
  as Legacy. Decision, verified against the SDK requirement (Bullseye or
  later) and the SDK's own Trixie deployment notes: **Trixie, current,
  not Legacy.** The flash instructions in this repo already contain this
  correction; the Bookworm wording is obsolete and must not be reused.
- Grok also reported it cannot click Imager and cannot type the admin
  password, and offered the single Terminal command method. That method
  was accepted and is what the instructions specify.
- Raspberry Pi OS Trixie replaced firstrun.sh with cloud-init
  (user-data, network-config, meta-data on bootfs; Imager 2.x generates
  them and they can be edited on the boot partition after writing).
  Source: Raspberry Pi's own cloud-init announcement. The zero-touch
  setup depends on this; on Bookworm images it would not work as written.
- 2026-12-12 (Claude Code on Federico's Mac): the card turned out to be
  already written with the 2026-12-11 image but never customized (stock
  cloud-init templates, no muse-stage folder, never booted). Federico asked
  for a clean reflash. The 2026-12-12 release ("routine package updates")
  had just replaced it as raspios_armhf_latest, so that is what was
  written: official SHA256 of the .xz and of the extracted image checked,
  written with dd, read back (partition table region and Linux partition
  byte for byte, all 450 boot files by checksum), settings applied in
  Imager's cloudinit-rpi format. Federico typed the Pi and WiFi passwords
  and his admin password himself; the token file he created with pbpaste.
  Gotcha: a script with password prompts run via `!` inside Claude Code
  has no keyboard (/dev/tty) and loops; run it in the Terminal app.
- 2026-12-12, same day, before the first boot: display identified, and the
  card updated with mac/update-card.sh (display driver, Muse screen,
  bootcmd, fixed setup). Bugs found and fixed in the original setup:
  missing `--run-as` (the SDK would not have installed and the token
  would have been deleted anyway), pairing service only enabled for the
  next boot, kiosk autostart written after the desktop had started, and
  content.json owned by root while display.show runs as fefo.

## Decisions already made (do not reopen silently)

- Hybrid split: ESP32 is the face, Pi is the brain. The ESP32 is
  "better" as a Charm clone not because it is stronger (it is far
  weaker) but because its firmware already implements the whole
  user-facing loop.
- OS: Trixie 32-bit desktop. Hostname muse-pi, user fefo, SSH on,
  timezone America/Argentina/Buenos_Aires, WiFi `Fefo & Nella` (5 GHz).
- The Stage is one versatile stage, never a collection of single-purpose
  apps.
- Zero-touch over manual: Federico does token file, card in, power, and
  one pairing tap. Everything else is automated or done by an agent
  remotely.
- Voice and wake word last. Display driver only after identification
  (done 2026-12-12: MPI3501, piscreen drm overlay).
- Display first: the first boot runs with the 3.5 inch display attached and
  shows setup progress and pairing there. HDMI is not needed (Federico,
  2026-12-12).
- Never the vendor's LCD-show scripts on this Pi.
- The repo is for anyone, not only Federico (Federico, 2026-12-12): personal
  settings live in the git-ignored muse-pi.conf (template
  muse-pi.conf.example); the setup takes the user from uid 1000; the 3.5
  inch display profile is opt-in (MUSE_DISPLAY=mpi3501, default none).
- The official Muse Charm stays not bought (closed 2026-12-08) unless
  Federico reopens it.

## Open items

1. First boot on the real hardware: watch progress and pairing on the 3.5
   inch display; then confirm orientation and touch direction (fixes are
   one-word config.txt changes, done remotely).
2. Settings > Devices check in Federico's Muse app (blocking pairing
   and, practically, the ESP32 purchase).
3. After pairing: verify both directions (docs/after-flash.md).
4. ESP32 purchase decision (TiendaMia vs Mercado Libre).
5. Port the preview Stage's remaining content types (QR, checklist,
   chart, meeting card, interrupt logic) into pi/stage.html, sized for
   480x320.
6. Optional later: voice extra and wake word; 4G modem/HAT.
