# After the flash: from card to paired Pi

Assumes the card was written with mac/flash-musepi.sh (or updated with
mac/update-card.sh) and your muse-token.txt is on it. With
MUSE_DISPLAY=mpi3501 the 3.5 inch display driver is already in config.txt,
so the display is used from the very first boot and HDMI is not needed.
With `none`, everything below shows on the HDMI monitor instead.

## 1. First boot (Federico, physical)

- Pi powered off: plug the 3.5 inch display (LCDwiki MPI3501) onto the GPIO
  header. Card in. Official 5V/2.5A supply (the display adds load; a weak
  supply makes WiFi and Bluetooth unreliable and the screen shows a red
  "Low power" warning), power on.
- Early in the boot, cloud-init's bootcmd runs pi/muse-early.sh, which
  installs the Muse screen. The desktop logs in as fefo by itself and the
  screen shows **"Setting up your Muse Pi"** with six steps:
  Internet, System update, Web browser, Muse Gadgets SDK, Muse Stage,
  Pairing. The footer shows the step time and the Pi's IP address.
- Web browser (Chromium) is the long step on a Pi 3 B+. Nothing to touch.
- If it stays on "Internet" and says to check the WiFi: the WiFi name or
  password is wrong, or the network is out of reach. An Ethernet cable to
  the router also works (the card configures eth0 too).
- Logs, if anyone needs them: /var/log/muse-pi-setup.log,
  /var/log/muse-pair.log, status in /var/lib/muse-pi/status.json.

## 2. Pairing (Federico, phone)

- The screen switches to **"Pair with your Muse"** with the exact device
  name, `MuseGadgetXXXXXX`, and the time left in the pairing window.
- In the Muse app: Settings > Devices. If that menu does not exist (Muse
  Gadgets has not officially launched in Latin America), stop and report
  it. Nothing else proceeds.
- Settings > Devices > Developer mode: allow community devices > Add
  Device > choose the name on the screen > accept the community device
  warning > pick the WiFi network when asked.
- Windows reopen by themselves every 10 minutes until paired
  (muse-pair-loop). No power cycling needed. "Pairing open" only shows
  while the Pi is really advertising: if nRF Connect (or the Muse app)
  still does not see the name, the problem is on the phone side.
- The screen shows **"Paired with your Muse"**, then the Muse Stage (the
  clock) takes over. On every later boot the Pi goes straight to the Stage.

## 3. Verification (the agent, from chat)

Once paired, Federico's Muse can reach the Pi as a gadget. Verify both
directions before declaring success:

- Muse to Pi: run the built-in health check (uptime, load, memory,
  disk, temperature), read a file, run a harmless command (`hostname`
  must return muse-pi).
- Pi to Muse: `musegadget send-user-msg "hello"` reaches Muse with no
  credentials of its own. If Federico has to type it once for the test,
  that is a test, not part of the routine.
- Stage: ask Muse to push content with display.show (a big text, then a
  timer) and confirm it appears on the 3.5 inch display.
- Display: confirm the picture is the right way up and that a tap lands
  where the finger is. Wrong way up: in /boot/firmware/config.txt change
  `rotate=90,invy` to `rotate=270,invx` and reboot. Touch mirrored on one
  axis only: toggle `invy` (or `invx`). Done remotely over SSH.

## 4. If something is off

- **"Setup needs a hand: Bluetooth pairing failed ..."** or **"Bluetooth is
  hard-blocked"**: the pairing loop already tried `rfkill unblock
  bluetooth`. Check `rfkill list`, `bluetoothctl show`, power supply.
- **WiFi gone after a reboot** (screen footer says "no network yet"):
  plug in Ethernet, SSH in, and run `sudo muse-wifi-persist`; it recreates
  the WiFi profile from the card's network-config. On 2026-12-12 the cause
  was NetworkManager replacing cloud-init's netplan file with empty
  `/etc/netplan/90-NM-*.yaml` files; cards set up with the current repo
  already have the native profile.

- Screen white or black, but the Pi is on the network (`muse-pi.local`
  answers): the setup still runs and pairing still works (the name also
  appears in the Muse app's Add Device list). Fix the display remotely.
- Back to an HDMI desktop for debugging: delete the `dtoverlay=piscreen`
  line in config.txt and uncomment `dtoverlay=vc4-kms-v3d`.
- "Setup needs a hand" on the screen: the message says what failed (no
  token, token rejected, SDK install failed). The Pi stays reachable over
  SSH, so it gets fixed remotely; Federico does not type on the Pi.

## 5. Later, optional, in this order

- Voice: install the musegadget[voice] extra plus PortAudio, test
  `musegadget voice-call --live` with headphones (Pi 3 B+ has Bluetooth
  4.2/BLE; use 5 GHz WiFi to avoid 2.4 GHz interference, and note a
  headset mic drops call quality to HSP/HFP levels), then the
  `--wake-word` "Hey Muse" option if the live call works.
- The ESP32 face: when the Waveshare 1.75C arrives, flash it with the
  Muse Gadget Web Flasher (no compile), pair it the same way, and it
  shows the animated avatar with push-to-talk. See project-context.md.
- A 4G modem/HAT with an Argentine SIM if standalone cellular is ever
  wanted. Muse Gadgets itself provides no cellular.
