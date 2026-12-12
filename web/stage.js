/* Muse Stage renderer. Hosted copy: deploy this file, the Pi shell loads it.
   Content stays wherever CONTENT_URL points (default: same-origin content.json,
   which on the Pi is written by display.show). UI updates = redeploy this file;
   nothing on the Pi changes. */
(function () {
let CONTENT_URL = 'content.json', CONFIG_URL = 'config.json', BEACON = true;
let frameEl = document.getElementById('frame');
if (!frameEl) {
  frameEl = document.createElement('div'); frameEl.id = 'frame';
  document.body.appendChild(frameEl);
}
const style = document.createElement('style');
style.textContent = 'html, body { margin:0; padding:0; width:100%; height:100%; background:#000;\n    overflow:hidden; font-family: system-ui, sans-serif; }\n  /* Fixed design canvas (size from config.json, default 480x320), scaled by\n     JS to fit the real viewport, anchored top-left. The whole canvas is\n     always inside the layout viewport, and auto-fit text shrinks to fit\n     its box, so content cannot clip. */\n  #frame { position:absolute; left:0; top:0; width:480px; height:320px;\n    transform-origin:top left; background:#05070a; color:#fff; overflow:hidden; }\n  .fill { position:absolute; inset:0; display:flex; flex-direction:column;\n    align-items:center; justify-content:center; text-align:center;\n    padding:16px 20px; box-sizing:border-box; }\n  .big { font-weight:700; line-height:1.12; white-space:pre-line;\n    word-break:break-word; max-width:100%; }\n  .clock { font-weight:700; line-height:1; letter-spacing:-2px; }\n  .date { opacity:.65; margin-top:10px; text-transform:capitalize; }\n  .timer { font-weight:700; line-height:1; }\n  .label { opacity:.7; margin-top:12px; white-space:pre-line; }\n  img.full { position:absolute; inset:0; width:100%; height:100%; object-fit:cover; }\n  iframe.full { position:absolute; inset:0; width:100%; height:100%; border:0; background:#fff; }\n  .splitwrap { position:absolute; inset:0; display:flex; }\n  .splitwrap img { width:55%; height:100%; object-fit:cover; }\n  .splitwrap .side { flex:1; display:flex; align-items:center; justify-content:center;\n    font-weight:600; padding:14px; text-align:center; white-space:pre-line; }\n  .face { border-radius:50%; background:#ffd94d; position:relative; flex:none;\n    animation:breathe 3.2s ease-in-out infinite; }\n  .eye { position:absolute; top:38%; border-radius:50%; background:#1a1a1a; }\n  .mouth { position:absolute; left:50%; transform:translateX(-50%);\n    border-bottom-style:solid; border-color:#1a1a1a; }\n  .face.listening { animation:pulse 1s ease-in-out infinite; }\n  .face.thinking .eye { height:4% !important; top:44%; }\n  .face.speaking .mouth { border-style:solid; border-radius:50%; }\n  .state { margin-top:5%; opacity:.75; text-transform:capitalize; }\n  @keyframes breathe { 0%,100%{transform:scale(1)} 50%{transform:scale(1.035)} }\n  @keyframes pulse { 0%,100%{transform:scale(1)} 50%{transform:scale(1.09)} }';
document.head.appendChild(style);
const frame = frameEl;
let W = 480, H = 320;
function fit() {
  // Chromium on this panel sometimes reports a bogus innerHeight at load
  // (seen: 500x92 on a 480x320 output). Cross-check with screen.* and keep
  // re-fitting on an interval so a bad first measurement self-heals.
  const vw = Math.max(window.innerWidth, screen.width || 0);
  const vh = Math.max(window.innerHeight, screen.height || 0);
  const s = Math.min(vw / W, vh / H);
  frame.style.transform = `scale(${s})`;
}
window.addEventListener('resize', fit);
setInterval(fit, 1000);

let current = '', timerEnd = 0, timerLabel = '';
function esc(s){ const d = document.createElement('div'); d.textContent = s ?? ''; return d.innerHTML; }
function fitText(el, start) {
  // Fit against the FRAME, not the element: the element grows with its
  // content, so element-only checks miss vertical overflow. And use a 2px
  // tolerance: line-height rounding (1.12 x size x lines) otherwise leaves
  // scrollHeight permanently 1px over and shrinks the text to the floor.
  // Both failure modes verified on the Pi, 2026-12-12.
  let size = start;
  el.style.fontSize = size + 'px';
  const maxW = W - 40 + 2, maxH = H - 32 + 2;
  while ((el.scrollWidth > maxW || el.scrollHeight > maxH) && size > 13) {
    size -= 2; el.style.fontSize = size + 'px';
  }
}
function wrapText(t) {
  if (t.includes('\n')) return t;
  const maxChars = Math.max(10, Math.round(16 * W / H * 0.66));
  const words = t.split(/\s+/); const lines = []; let line = '';
  for (const w of words) {
    if ((line + ' ' + w).trim().length > maxChars && line) { lines.push(line); line = w; }
    else line = (line + ' ' + w).trim();
  }
  if (line) lines.push(line);
  return lines.join('\n');
}
function bigText(text) {
  frame.innerHTML = `<div class="fill"><div class="big">${esc(wrapText(text))}</div></div>`;
  fitText(frame.querySelector('.big'), Math.round(H * 0.30));
}
function renderClock() {
  const now = new Date();
  const hh = String(now.getHours()).padStart(2, '0'), mm = String(now.getMinutes()).padStart(2, '0');
  frame.innerHTML = `<div class="fill"><div class="clock" style="font-size:${Math.round(H*0.37)}px">${hh}:${mm}</div>` +
    `<div class="date" style="font-size:${Math.round(H*0.085)}px">${now.toLocaleDateString('es-AR', {weekday:'long', day:'numeric', month:'long'})}</div></div>`;
}
const WX_LABELS = {0:'Despejado',1:'Casi despejado',2:'Parc. nublado',3:'Nublado',45:'Niebla',48:'Niebla',
  51:'Llovizna',53:'Llovizna',55:'Llovizna',61:'Lluvia',63:'Lluvia',65:'Lluvia',66:'Lluvia helada',67:'Lluvia helada',
  71:'Nieve',73:'Nieve',75:'Nieve',77:'Nieve',80:'Chaparrones',81:'Chaparrones',82:'Chaparrones',
  95:'Tormenta',96:'Tormenta',99:'Tormenta'};
const dashData = { btc: '--', eth: '--', wxT: '--', wxL: '' };
let dashTimer = null;
function fmtUSD(v) { return '$' + Math.round(v).toLocaleString('en-US'); }
async function dashFetch() {
  try {
    const r = await (await fetch('https://api.kraken.com/0/public/Ticker?pair=XBTUSD,ETHUSD')).json();
    dashData.btc = fmtUSD(parseFloat(r.result.XXBTZUSD.c[0]));
    dashData.eth = fmtUSD(parseFloat(r.result.XETHZUSD.c[0]));
  } catch (e) { /* keep last values */ }
  try {
    const w = await (await fetch('https://api.open-meteo.com/v1/forecast?latitude=-34.53&longitude=-58.47&current=temperature_2m,weather_code')).json();
    dashData.wxT = Math.round(w.current.temperature_2m) + '°';
    dashData.wxL = WX_LABELS[w.current.weather_code] || '';
  } catch (e) { /* keep last values */ }
  const b = document.getElementById('d-btc'), e2 = document.getElementById('d-eth'),
        t = document.getElementById('d-wx'), l = document.getElementById('d-wxl');
  if (b) { b.textContent = dashData.btc; e2.textContent = dashData.eth; t.textContent = dashData.wxT; l.textContent = dashData.wxL; }
}
function renderDash(c) {
  if (!document.getElementById('dash-style')) {
    const st = document.createElement('style'); st.id = 'dash-style';
    st.textContent = '.stats{display:flex;gap:14px;width:100%;margin-top:16px}' +
      '.stat{flex:1;background:#10151d;border:1px solid #1e2836;border-radius:14px;padding:12px 6px 10px}' +
      '.stat .lab{font-size:15px;letter-spacing:2px;opacity:.55;font-weight:600}' +
      '.stat .val{font-size:33px;font-weight:700;margin-top:5px}' +
      '.stat .sub{font-size:14px;opacity:.55;margin-top:2px;min-height:17px}';
    document.head.appendChild(st);
  }
  const now = new Date();
  const hh = String(now.getHours()).padStart(2, '0'), mm = String(now.getMinutes()).padStart(2, '0');
  frame.innerHTML = `<div class="fill">` +
    `<div class="clock" style="font-size:${Math.round(H*0.30)}px">${hh}:${mm}</div>` +
    `<div class="date" style="font-size:${Math.round(H*0.075)}px;margin-top:2px">${now.toLocaleDateString('es-AR', {weekday:'long', day:'numeric', month:'long'})}</div>` +
    (c.text ? `<div class="label" style="font-size:${Math.round(H*0.07)}px">${esc(c.text)}</div>` : '') +
    `<div class="stats">` +
    `<div class="stat"><div class="lab">BTC</div><div class="val" id="d-btc">${dashData.btc}</div><div class="sub">USD</div></div>` +
    `<div class="stat"><div class="lab">ETH</div><div class="val" id="d-eth">${dashData.eth}</div><div class="sub">USD</div></div>` +
    `<div class="stat"><div class="lab">CLIMA</div><div class="val" id="d-wx">${dashData.wxT}</div><div class="sub" id="d-wxl">${dashData.wxL}</div></div>` +
    `</div></div>`;
  if (!dashTimer) { dashFetch(); dashTimer = setInterval(dashFetch, 60000); }
}
function render(c) {
  if (c.type === 'clock') { renderClock(); return; }
  if (c.type === 'dash') { renderDash(c); return; }
  if (c.type === 'text') { bigText(c.text || ''); return; }
  if (c.type === 'image') { frame.innerHTML = `<img class="full" src="${esc(c.src)}" alt="">`; return; }
  if (c.type === 'page') { frame.innerHTML = `<iframe class="full" src="${esc(c.src)}"></iframe>`; return; }
  if (c.type === 'split') {
    frame.innerHTML = `<div class="splitwrap"><img src="${esc(c.src)}" alt=""><div class="side" style="font-size:${Math.round(H*0.09)}px">${esc(c.text)}</div></div>`; return;
  }
  if (c.type === 'avatar') {
    const state = c.state || c.text || 'idle';
    const d = Math.round(H * 0.52), ew = Math.round(d * 0.13), eh = Math.round(d * 0.18),
          mw = Math.round(d * 0.38), mh = Math.round(d * 0.2), bw = Math.max(3, Math.round(d * 0.035));
    frame.innerHTML = `<div class="fill"><div class="face ${esc(state)}" style="width:${d}px;height:${d}px">` +
      `<div class="eye l" style="width:${ew}px;height:${eh}px;left:29%"></div>` +
      `<div class="eye r" style="width:${ew}px;height:${eh}px;right:29%"></div>` +
      `<div class="mouth" style="width:${mw}px;height:${mh}px;bottom:23%;border-bottom-width:${bw}px;border-radius:0 0 ${mw}px ${mw}px"></div></div>` +
      `<div class="state" style="font-size:${Math.round(H*0.08)}px">${esc(state)}</div></div>`; return;
  }
  if (c.type === 'timer') {
    const left = Math.max(0, Math.round((timerEnd - Date.now()) / 1000));
    const m = Math.floor(left / 60), s = String(left % 60).padStart(2, '0');
    frame.innerHTML = `<div class="fill"><div class="timer" style="font-size:${Math.round(H*0.37)}px">${m}:${s}</div>` +
      `<div class="label" style="font-size:${Math.round(H*0.09)}px">${esc(timerLabel)}</div></div>`; return;
  }
  renderClock();
}
async function poll() {
  try {
    const res = await fetch(CONTENT_URL + (CONTENT_URL.includes('?')?'&':'?') + 't=' + Date.now());
    const c = await res.json();
    const key = JSON.stringify(c);
    if (key !== current) {
      current = key;
      if (c.type === 'timer') { timerEnd = Date.now() + (c.seconds || 60) * 1000; timerLabel = c.text || ''; }
      render(c);
    } else if (c.type === 'timer' || c.type === 'clock' || c.type === 'dash') {
      render(c);
    }
  } catch (e) { /* server not up yet */ }
}
async function boot() {
  // Keep Chromium's translate bubble off the panel (the stage mixes Spanish
  // labels into an English-locale browser) and date strings in es-AR.
  document.documentElement.lang = 'es';
  if (!document.querySelector('meta[name="google"][content="notranslate"]')) {
    const m = document.createElement('meta');
    m.name = 'google'; m.content = 'notranslate';
    document.head.appendChild(m);
  }
  document.body.classList.add('notranslate');
  try {
    const cfg = CONFIG_URL ? await (await fetch(CONFIG_URL + (CONFIG_URL.includes('?')?'&':'?') + 't=' + Date.now())).json() : {};
    if (cfg.canvas) { W = cfg.canvas[0]; H = cfg.canvas[1]; }
  } catch (e) { /* defaults stay */ }
  frame.style.width = W + 'px'; frame.style.height = H + 'px';
  fit();
  if (BEACON) fetch('beacon?iw=' + window.innerWidth + '&ih=' + window.innerHeight +
        '&sw=' + screen.width + '&sh=' + screen.height +
        '&cw=' + W + '&ch=' + H).catch(() => {});
  setInterval(poll, 1000);
  poll();
}

window.MuseStage = {
  start(opts) {
    opts = opts || {};
    if (opts.contentUrl) CONTENT_URL = opts.contentUrl;
    if ('configUrl' in opts) CONFIG_URL = opts.configUrl;
    if ('beacon' in opts) BEACON = !!opts.beacon;
    boot();
  },
  render
};
})();
