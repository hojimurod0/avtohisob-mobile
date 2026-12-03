// Minimal Chrome DevTools Protocol yordamchisi (Node 22: global WebSocket).
// Videoni yozish uchun: Chrome'ni ochadi, sahifani boshqaradi, kadrlarni saqlaydi.
import { spawn } from 'node:child_process';
import { mkdirSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const CHROME = 'C:/Program Files/Google/Chrome/Application/chrome.exe';
export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

export async function launch({ width = 1440, height = 810, scale = 4 / 3, port = 9333, mobile = false, swgl = false, extraArgs = [] } = {}) {
  const profile = join(tmpdir(), `avh-rec-${Date.now()}`);
  const proc = spawn(CHROME, [
    '--headless=new', `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`,
    '--no-first-run', '--no-default-browser-check', '--hide-scrollbars', '--force-color-profile=srgb',
    '--disable-extensions', '--mute-audio', ...(swgl ? ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--enable-webgl'] : []), ...extraArgs, `--window-size=${Math.round(width * scale)},${Math.round(height * scale)}`, 'about:blank',
  ], { stdio: 'ignore' });
  let target;
  for (let i = 0; i < 60; i++) {
    try {
      const list = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
      target = list.find((t) => t.type === 'page');
      if (target) break;
    } catch {}
    await sleep(250);
  }
  if (!target) throw new Error('Chrome ochilmadi');
  const ws = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((r, j) => { ws.onopen = r; ws.onerror = j; });
  const pending = new Map();
  const listeners = new Map();
  let id = 0;
  ws.onmessage = (ev) => {
    const m = JSON.parse(ev.data);
    if (m.id && pending.has(m.id)) {
      const { res, rej } = pending.get(m.id);
      pending.delete(m.id);
      m.error ? rej(new Error(m.error.message)) : res(m.result);
    } else if (m.method && listeners.has(m.method)) {
      for (const f of listeners.get(m.method)) f(m.params);
    }
  };
  const send = (method, params = {}) => new Promise((res, rej) => {
    const i = ++id;
    pending.set(i, { res, rej });
    ws.send(JSON.stringify({ id: i, method, params }));
  });
  const on = (method, f) => { if (!listeners.has(method)) listeners.set(method, []); listeners.get(method).push(f); };

  await send('Page.enable');
  await send('Runtime.enable');
  await send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: scale, mobile, screenWidth: width, screenHeight: height });
  if (mobile) await send('Emulation.setTouchEmulationEnabled', { enabled: false });

  const page = new Page(send, on, { width, height, scale });
  page.close = async () => { try { await send('Browser.close'); } catch {} try { proc.kill(); } catch {} await sleep(500); try { rmSync(profile, { recursive: true, force: true }); } catch {} };
  return page;
}

class Page {
  constructor(send, on, vp) { this.send = send; this.on = on; this.vp = vp; this.mouse = { x: vp.width / 2, y: vp.height / 2 }; }

  async eval(expr) {
    const r = await this.send('Runtime.evaluate', { expression: expr, awaitPromise: true, returnByValue: true });
    if (r.exceptionDetails) throw new Error('eval: ' + (r.exceptionDetails.exception?.description || r.exceptionDetails.text));
    return r.result.value;
  }
  async addInit(src) { await this.send('Page.addScriptToEvaluateOnNewDocument', { source: src }); }
  async goto(url) {
    const done = new Promise((r) => this.on('Page.loadEventFired', r));
    await this.send('Page.navigate', { url });
    await Promise.race([done, sleep(15000)]);
    await sleep(600);
  }
  async waitFor(js, timeout = 10000) {
    const t0 = Date.now();
    while (Date.now() - t0 < timeout) {
      try { if (await this.eval(`!!(${js})`)) return; } catch {}
      await sleep(100);
    }
    throw new Error('waitFor timeout: ' + js);
  }
  async shot(file) {
    const r = await this.send('Page.captureScreenshot', { format: 'png' });
    writeFileSync(file, Buffer.from(r.data, 'base64'));
  }
  async text() { return this.eval('document.body.innerText'); }

  /** Element markazini topadi. `q` — {sel, text, index} */
  async locate(q) {
    const js = `(() => {
      const q = ${JSON.stringify(q)};
      let els = [...document.querySelectorAll(q.sel || 'button, a, [role=button], input, select, textarea, label, .card, li, tr, [class*=row], [class*=item], div, span')];
      const vis = (e) => { const r = e.getBoundingClientRect(); const s = getComputedStyle(e); return r.width > 2 && r.height > 2 && s.visibility !== 'hidden' && s.display !== 'none' && s.opacity !== '0'; };
      if (q.text) {
        const norm = (s) => (s || '').replace(/\\s+/g, ' ').trim().toLowerCase();
        const t = norm(q.text);
        let m = els.filter((e) => vis(e) && (q.exact ? norm(e.innerText || e.value || e.placeholder || e.getAttribute('aria-label')) === t : norm(e.innerText || e.value || e.placeholder || e.getAttribute('aria-label')).includes(t)));
        // eng ichki (kichik) elementni tanlaymiz
        m = m.filter((e) => !m.some((o) => o !== e && e.contains(o)));
        els = m;
      } else els = els.filter(vis);
      const e = els[q.index || 0];
      if (!e) return null;
      let r = e.getBoundingClientRect();
      if (r.top < 70 || r.bottom > innerHeight - 20) { e.scrollIntoView({ block: 'center', behavior: 'smooth' }); r = e.getBoundingClientRect(); return { x: r.left + r.width / 2, y: r.top + r.height / 2, w: r.width, h: r.height, tag: e.tagName, scrolled: true }; }
      return { x: r.left + r.width / 2, y: r.top + r.height / 2, w: r.width, h: r.height, tag: e.tagName };
    })()`;
    return this.eval(js);
  }

  /** Soxta kursorni silliq harakatlantiradi (videoda ko'rinadi). */
  async moveTo(x, y, ms = 650) {
    await this.eval(`window.__cur && window.__cur.move(${x}, ${y}, ${ms})`);
    await sleep(ms + 40);
    this.mouse = { x, y };
  }
  async click(q, { pause = 350, move = 650 } = {}) {
    let p = null;
    for (let i = 0; i < 40 && !p; i++) { p = await this.locate(q); if (!p) await sleep(150); }
    if (!p) throw new Error('topilmadi: ' + JSON.stringify(q));
    if (p.scrolled) await sleep(700); else await sleep(80);
    p = (await this.locate(q)) || p;
    await this.moveTo(p.x, p.y, move);
    await this.eval(`window.__cur && window.__cur.click()`);
    await this.send('Input.dispatchMouseEvent', { type: 'mouseMoved', x: p.x, y: p.y });
    await this.send('Input.dispatchMouseEvent', { type: 'mousePressed', x: p.x, y: p.y, button: 'left', clickCount: 1 });
    await sleep(60);
    await this.send('Input.dispatchMouseEvent', { type: 'mouseReleased', x: p.x, y: p.y, button: 'left', clickCount: 1 });
    await sleep(pause);
    return p;
  }
  /** Odam kabi harfma-harf yozadi. */
  async type(text, { delay = 70 } = {}) {
    for (const ch of text) {
      await this.send('Input.insertText', { text: ch });
      await sleep(delay + Math.random() * 40);
    }
  }
  async key(key, code = key, keyCode = 0) {
    await this.send('Input.dispatchKeyEvent', { type: 'keyDown', key, code, windowsVirtualKeyCode: keyCode });
    await this.send('Input.dispatchKeyEvent', { type: 'keyUp', key, code, windowsVirtualKeyCode: keyCode });
  }
  async selectAll() {
    await this.send('Input.dispatchKeyEvent', { type: 'keyDown', key: 'a', code: 'KeyA', windowsVirtualKeyCode: 65, modifiers: 2, commands: ['selectAll'] });
    await this.send('Input.dispatchKeyEvent', { type: 'keyUp', key: 'a', code: 'KeyA', windowsVirtualKeyCode: 65, modifiers: 2 });
  }
  async scroll(dy, steps = 18, ms = 900) {
    for (let i = 0; i < steps; i++) {
      await this.send('Input.dispatchMouseEvent', { type: 'mouseWheel', x: this.mouse.x, y: this.mouse.y, deltaX: 0, deltaY: dy / steps });
      await sleep(ms / steps);
    }
    await sleep(250);
  }

  // ---------- yozib olish ----------
  async startRec(dir) {
    mkdirSync(dir, { recursive: true });
    this.rec = { dir, frames: [], n: 0, t0: null };
    this._frameHandler = this._frameHandler || ((p) => {
      const r = this.rec;
      this.send('Page.screencastFrameAck', { sessionId: p.sessionId }).catch(() => {});
      if (!r || r.stopped) return;
      const ts = p.metadata.timestamp;
      if (r.t0 === null) r.t0 = ts;
      const f = join(r.dir, `f${String(r.n++).padStart(6, '0')}.jpg`);
      writeFileSync(f, Buffer.from(p.data, 'base64'));
      r.frames.push({ f, t: ts - r.t0 });
    });
    if (!this._hooked) { this.on('Page.screencastFrame', this._frameHandler); this._hooked = true; }
    await this.send('Page.startScreencast', { format: 'jpeg', quality: 92, maxWidth: Math.round(this.vp.width * this.vp.scale), maxHeight: Math.round(this.vp.height * this.vp.scale), everyNthFrame: 1 });
    // birinchi kadr kelishi uchun kursorni biroz qimirlatamiz
    await this.eval('window.__cur && window.__cur.nudge()');
    await sleep(200);
  }
  /** Yozuvni to'xtatadi va ffmpeg concat ro'yxatini yozadi. Qaytaradi: davomiylik (s). */
  async stopRec(tailMs = 300) {
    await sleep(tailMs);
    await this.eval('window.__cur && window.__cur.nudge()');
    await sleep(150);
    await this.send('Page.stopScreencast');
    const r = this.rec; r.stopped = true;
    const fr = r.frames;
    let list = '';
    for (let i = 0; i < fr.length; i++) {
      const d = i + 1 < fr.length ? fr[i + 1].t - fr[i].t : 0.1;
      list += `file '${fr[i].f.replace(/\\/g, '/')}'\nduration ${Math.max(d, 0.001).toFixed(4)}\n`;
    }
    if (fr.length) list += `file '${fr[fr.length - 1].f.replace(/\\/g, '/')}'\n`;
    writeFileSync(join(r.dir, 'list.txt'), list);
    const dur = fr.length ? fr[fr.length - 1].t + 0.1 : 0;
    return { frames: fr.length, dur };
  }
}

/** Videoda ko'rinadigan soxta kursor va bosish to'lqini. */
export const CURSOR_JS = `
(() => {
  if (window.__curInit) return; window.__curInit = 1;
  const mk = () => {
    if (document.getElementById('__cur')) return;
    const c = document.createElement('div');
    c.id = '__cur';
    c.innerHTML = '<svg width="30" height="30" viewBox="0 0 24 24"><path d="M4 2 L4 19 L8.5 14.8 L11.6 21.6 L14.4 20.4 L11.3 13.7 L17.5 13.7 Z" fill="#111" stroke="#fff" stroke-width="1.6" stroke-linejoin="round"/></svg>';
    Object.assign(c.style, { position: 'fixed', left: '0', top: '0', zIndex: 2147483647, pointerEvents: 'none', transform: 'translate(720px,405px)', transition: 'transform 0.6s cubic-bezier(.45,.05,.25,1)', filter: 'drop-shadow(0 2px 3px rgba(0,0,0,.35))' });
    document.documentElement.appendChild(c);
    const st = document.createElement('style');
    st.textContent = '@keyframes __rip{from{transform:translate(-50%,-50%) scale(.2);opacity:.55}to{transform:translate(-50%,-50%) scale(1);opacity:0}} .__rip{position:fixed;width:56px;height:56px;border-radius:50%;background:rgba(37,99,235,.45);border:2px solid rgba(37,99,235,.8);pointer-events:none;z-index:2147483646;animation:__rip .55s ease-out forwards} @keyframes __hl{0%,100%{box-shadow:0 0 0 0 rgba(245,158,11,0)}50%{box-shadow:0 0 0 6px rgba(245,158,11,.55)}}';
    document.documentElement.appendChild(st);
  };
  let x = 720, y = 405;
  window.__cur = {
    move(nx, ny, ms) { mk(); const c = document.getElementById('__cur'); c.style.transition = 'transform ' + (ms / 1000) + 's cubic-bezier(.45,.05,.25,1)'; c.style.transform = 'translate(' + (nx - 3) + 'px,' + (ny - 2) + 'px)'; x = nx; y = ny; },
    click() { mk(); const r = document.createElement('div'); r.className = '__rip'; r.style.left = x + 'px'; r.style.top = y + 'px'; document.documentElement.appendChild(r); setTimeout(() => r.remove(), 700); const c = document.getElementById('__cur'); c.animate([{ scale: 1 }, { scale: 0.82 }, { scale: 1 }], { duration: 220 }); },
    nudge() { mk(); const c = document.getElementById('__cur'); c.animate([{ opacity: 1 }, { opacity: 0.99 }, { opacity: 1 }], { duration: 120 }); },
    hide() { const c = document.getElementById('__cur'); if (c) c.style.opacity = 0; },
    show() { mk(); const c = document.getElementById('__cur'); c.style.opacity = 1; },
  };
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', mk); else mk();
})();
`;
