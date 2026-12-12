# After the flash: from card to paired Pi

Assumes docs/flash-card-grok-instructions.md completed, including the
zero-touch additions and Federico's muse-token.txt on the card.

## 1. First boot (Federico, physical)

- Card into the Pi. The 3.5 inch SPI display stays OFF the Pi: its driver
  does not exist yet and first boots are on HDMI.
- HDMI to a monitor or TV, official 5V/2.5A power supply, power on.
- The Pi boots to the desktop, joins `Fefo & Nella`, and cloud-init runs
  the zero-touch setup (several minutes; log at /var/log/muse-pi-setup.log
  if anyone ever needs it). It may reboot once. The Stage kiosk comes up
  fullscreen in Chromium.
- The pairing service opens a 10 minute pairing window on this boot.

## 2. Pairing (Federico, phone)

- First, sanity check: in the Muse app, look for Settings > Devices.
  Muse Gadgets has not officially launched in Latin America; if that
  menu does not exist, stop and report it. Nothing else proceeds.
- Settings > Devices > turn on Developer mode > Add Device > select
  `MuseGadgetXXXXXX` > accept the community device warning.
- If the window expired (10 minutes), power the Pi off and on. The
  pairing service opens a fresh window on every boot until paired.

## 3. Verification (the agent, from chat)

Once paired, Federico's Muse can reach the Pi as a gadget. Verify both
directions before declaring success:

- Muse to Pi: run the built-in health check (uptime, load, memory,
  disk, temperature), read a file, run a harmless command.
- Pi to Muse: on the Pi, `musegadget chat` (fullscreen terminal chat)
  and `musegadget send-user-msg "hello"` both reach Muse with no
  credentials of their own. If Federico has to type these once for the
  test, that is a test, not part of the routine: day to day he should
  not need the Pi's terminal at all.
- Stage: ask Muse to push content with display.show (a big text, then
  a timer) and confirm it appears on the HDMI screen.

## 4. The 3.5 inch display (blocked on identification)

- Needed first: a photo of the back of Federico's display. The exact
  model decides the driver; the wrong driver kills video output, so this
  step never gets guessed.
- With the model identified from its official source: install the driver
  (remotely, via the gadget connection or SSH), reboot and confirm the
  desktop on HDMI still works, then power off, attach the display, power
  on, and confirm the Stage shows on the 3.5 inch screen. The Stage is
  already a kiosk, so nothing else changes.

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
