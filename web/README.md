# Muse Stage, hosted UI (LIVE 2026-12-12)

Deployed: Vercel project `muse-stage` (team fefohq), root `web/`,
auto-deploys on push to main. Renderer live at
https://muse-stage-fefohq.vercel.app/stage.js (SSO protection disabled on
the project; the file is public, it contains no content or secrets).
The Pi runs `pi/shell.html` as its index with that URL baked in and a
local `stage.js` copy as offline fallback; verified on the Pi with the
local copy removed, so the hosted path is proven, and by grim capture
(text fits 480x320 with margins on all sides).

Federico's idea: host the Stage page online at the display's exact
480x320 and update that, instead of pushing files into the Pi for every
UI change. Prepared as a hybrid, which keeps the win and drops the two
cons of fully hosting:

- `web/stage.js` is the renderer, extracted unchanged from the verified
  `pi/stage.html` (landscape 480x320, auto-fit text). Host this file
  (e.g. Vercel from this repo). UI update = redeploy it. The Pi is never
  touched again for UI work.
- `pi/shell.html` is the only page on the Pi: it loads the hosted
  `stage.js` (4 s timeout, falls back to a local copy so the panel
  still works offline) and points it at the Pi's own `content.json`.
- Content stays local and private: `display.show` keeps writing
  `content.json` on the Pi exactly as today. Nothing shown on the
  panel becomes reachable from the internet, and no content endpoint
  or token is needed.
- `web/index.html` previews the same renderer in a browser, cycling
  sample content at native proportions.

## To go live (needs Federico's yes, nothing here is deployed)

1. Deploy `web/` (Vercel project from fmiras/muse-stage, root `web/`).
2. Set `STAGE_JS_URL` in `pi/shell.html` to the deployed `stage.js` URL.
3. One last touch on the Pi: copy `shell.html` + `stage.js` next to the
   current stage, point Chromium's kiosk URL at `shell.html`, verify
   with a grim capture that the Zomboid text still fits, keep
   `stage.html` as the rollback.
4. Push the repo (includes the rfkill setup patch and the landscape
   stage fix, both still unpushed).
