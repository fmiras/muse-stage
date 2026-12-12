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
- The 3.5 inch display: model UNKNOWN. Drivers for these GPIO/SPI panels
  are model-specific. Waiting on a photo of its back since 2026-12-11.
- No finished, packaged Pi-only Charm-like device was found in community
  searches on 2026-12-11. All polished examples (for example MuseBoard)
  are ESP32. The Pi pieces exist but are unpackaged, which is what this
  repo packages.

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
- Voice and wake word last. Display driver only after identification.
- The official Muse Charm stays not bought (closed 2026-12-08) unless
  Federico reopens it.

## Open items

1. Flash the card per docs/flash-card-grok-instructions.md (not yet
   confirmed done as of 2026-12-12).
2. Photo of the back of the 3.5 inch display (blocking the driver).
3. Settings > Devices check in Federico's Muse app (blocking pairing
   and, practically, the ESP32 purchase).
4. ESP32 purchase decision (TiendaMia vs Mercado Libre).
5. Port the preview Stage's remaining content types (QR, checklist,
   chart, meeting card, interrupt logic) into pi/stage.html.
6. Optional later: voice extra and wake word; 4G modem/HAT.
