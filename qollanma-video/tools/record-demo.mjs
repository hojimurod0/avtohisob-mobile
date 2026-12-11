// Veb-ilova namoyishini yozadi: har sahna ovoz davomiyligiga moslanadi.
// Ishlatish: node record-demo.mjs <ish papkasi> [dry]
// Veb: frontend `npm run dev:mock` (backendsiz sinov rejimi). Manzil: BASE (standart http://localhost:5191).
import { launch, CURSOR_JS, sleep } from './cdp.mjs';
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';

const W = process.argv[2];
const DRY = process.argv[3] === 'dry';
const ONLY = process.argv[4] ? process.argv[4].split(',') : null; // dry: faqat shu sahnalardan keyin surat
const BASE = process.env.BASE || 'http://localhost:5191';
const timing = JSON.parse(readFileSync(`${W}/tts/timing.json`, 'utf8'));
const GAP = 0.7; // har sahnadan keyin nafas olish uchun pauza (s)

// Videoda "Sinov foydalanuvchi" o'rniga oddiy ism; qadam nomi uchun yorliq; mijoz telefoni ramkasi.
const EXTRA_JS = `
(() => {
  const fix = (root) => {
    const w = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
    let n; while ((n = w.nextNode())) if (n.nodeValue.includes('Sinov foydalanuvchi')) n.nodeValue = n.nodeValue.replace('Sinov foydalanuvchi', 'Jamshid Akbarov');
    root.querySelectorAll && root.querySelectorAll('.avatar, .avatar-btn').forEach((a) => { if (a.textContent.trim() === 'S') a.textContent = 'J'; else if (a.textContent.trim() === 'SF') a.textContent = 'JA'; });
  };
  const start = () => { fix(document.body); new MutationObserver(() => fix(document.body)).observe(document.body, { childList: true, subtree: true, characterData: true }); };
  if (document.body) start(); else document.addEventListener('DOMContentLoaded', start);
  window.__step = (t) => {
    let el = document.getElementById('__step');
    if (!el) {
      el = document.createElement('div'); el.id = '__step';
      Object.assign(el.style, { position: 'fixed', left: '14px', top: '330px', maxWidth: '222px', transform: 'translateX(-260px)', zIndex: 2147483640, background: 'rgba(18,26,43,.92)', color: '#fff', font: '600 13.5px Onest, system-ui, sans-serif', padding: '8px 14px 8px 8px', lineHeight: '1.25', borderRadius: '999px', display: 'flex', alignItems: 'center', gap: '10px', boxShadow: '0 10px 30px -10px rgba(0,0,0,.5)', transition: 'transform .5s cubic-bezier(.2,.8,.2,1)', pointerEvents: 'none', letterSpacing: '.01em' });
      document.documentElement.appendChild(el);
    }
    // yon menyu ostiga joylaymiz (kirish sahifasida — chap pastda)
    const nav = document.querySelector('.side-nav');
    el.style.top = nav ? Math.round(nav.getBoundingClientRect().bottom + 18) + 'px' : (innerHeight - 64) + 'px';
    if (!t) { el.style.transform = 'translateX(-260px)'; return; }
    const m = t.match(/^(\\d+)\\.\\s*(.*)$/);
    el.innerHTML = m ? '<span style="background:#0B4FD6;border-radius:999px;min-width:24px;height:24px;flex:none;display:grid;place-items:center;font-weight:700">' + m[1] + '</span>' + m[2] : '<span style="background:#0B4FD6;border-radius:999px;width:24px;height:24px;flex:none;display:grid;place-items:center">✓</span>' + t;
    el.style.transform = 'translateX(-260px)'; setTimeout(() => (el.style.transform = 'translateX(0)'), 60);
  };
  // Mijoz telefoni: /q/<token> sahifasini telefon ramkasida ko'rsatadi
  window.__phone = (url) => {
    let ov = document.getElementById('__phone');
    if (!url) { if (ov) { ov.style.opacity = 0; setTimeout(() => ov.remove(), 500); } return; }
    ov = document.createElement('div'); ov.id = '__phone';
    Object.assign(ov.style, { position: 'fixed', inset: 0, zIndex: 2147483500, background: 'rgba(12,18,32,.55)', backdropFilter: 'blur(3px)', display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '56px', opacity: 0, transition: 'opacity .5s ease' });
    ov.innerHTML = '<div style="color:#fff;font:600 26px/1.3 Onest,system-ui,sans-serif;max-width:340px">Mijoz telefonida<div style="font-weight:500;font-size:17px;color:#c9d3e6;margin-top:10px">Havolani ochadi — login va parolsiz. Faqat to‘lov jadvali va qolgan qarz.</div></div>'
      + '<div style="width:356px;height:730px;border-radius:48px;background:#0d1320;padding:12px;box-shadow:0 40px 80px -30px rgba(0,0,0,.7), inset 0 0 0 2px #2a3550;position:relative;transform:translateY(30px);transition:transform .7s cubic-bezier(.2,.8,.2,1)" id="__phonebody">'
      + '<div style="position:absolute;top:12px;left:50%;transform:translateX(-50%);width:96px;height:24px;border-radius:14px;background:#0d1320;z-index:2"></div>'
      + '<iframe id="__phoneframe" src="' + url + '" style="width:100%;height:100%;border:0;border-radius:37px;background:#fff"></iframe></div>';
    document.documentElement.appendChild(ov);
    setTimeout(() => { ov.style.opacity = 1; document.getElementById('__phonebody').style.transform = 'none'; }, 60);
  };
})();
`;

const p = await launch({ port: 9350 });
// Sinov rejimida PIN bloki yo'q: faqat shu yozuv uchun "0000" PIN server javobidagi kabi 429 bloki qaytaradi.
await p.send('Fetch.enable', { patterns: [{ urlPattern: '*/src/api/mock.ts*', requestStage: 'Response' }] });
p.on('Fetch.requestPaused', async (e) => {
  try {
    const b = await p.send('Fetch.getResponseBody', { requestId: e.requestId });
    let body = b.base64Encoded ? Buffer.from(b.body, 'base64').toString('utf8') : b.body;
    const before = body;
    body = body.replace(/async login\(phone, password\) \{/, `async login(phone, password) { if (password === '0000') { await new Promise((r) => setTimeout(r, 350)); throw new AppError('Juda koʻp xato urinishlar. Telefon raqami 15 daqiqaga bloklandi', 429, [], 'TOO_MANY_ATTEMPTS', 900); }`);
    if (body === before) console.warn('OGOHLANTIRISH: mock.ts login topilmadi');
    await p.send('Fetch.fulfillRequest', { requestId: e.requestId, responseCode: e.responseStatusCode || 200, responseHeaders: e.responseHeaders, body: Buffer.from(body, 'utf8').toString('base64') });
  } catch (err) {
    console.warn('fetch patch:', err.message);
    await p.send('Fetch.continueRequest', { requestId: e.requestId }).catch(() => {});
  }
});
await p.addInit(CURSOR_JS);
await p.addInit(EXTRA_JS);
await p.goto(`${BASE}/`);
await p.waitFor(`document.querySelector('input')`);
await sleep(800);

/** Yorliq matni bo'yicha input topib, data-rec belgisini qo'yadi. */
async function field(label, idx = 0) {
  const ok = await p.eval(`(() => {
    const t = ${JSON.stringify(label)}.toLowerCase();
    const vis = (e) => { const r = e.getBoundingClientRect(); return r.width > 2 && r.height > 2; };
    const labs = [...document.querySelectorAll('label, .field-label, span, div')].filter((e) => e.children.length < 4 && vis(e) && (e.innerText || '').trim().toLowerCase().replace(/\\s*\\*$/, '') === t);
    const found = [];
    for (const l of labs) {
      let box = l;
      for (let i = 0; i < 4 && box; i++, box = box.parentElement) {
        const inp = box.querySelector('input, textarea');
        if (inp) { if (!found.includes(inp)) found.push(inp); break; }
      }
    }
    const inp = found[${idx}];
    if (!inp) return false;
    document.querySelectorAll('[data-rec]').forEach((e) => e.removeAttribute('data-rec'));
    inp.setAttribute('data-rec', '1');
    return true;
  })()`);
  if (!ok) throw new Error('maydon topilmadi: ' + label);
  return { sel: '[data-rec="1"]' };
}
async function fill(label, text, delay = 55, { clear = false, move = 500 } = {}) {
  await p.click(await field(label), { pause: 150, move });
  if (clear) { await p.selectAll(); await p.key('Backspace', 'Backspace', 8); }
  await p.type(text, { delay });
  await sleep(250);
}
const side = (t) => p.click({ sel: '.sidebar .side-link', text: t }, { pause: 700 });
const hover = async (q, ms = 500) => { let r = await p.locate(q); if (r && r.scrolled) { await sleep(700); r = await p.locate(q); } if (r) await p.moveTo(r.x, r.y, ms); };
const step = (t) => p.eval(`__step(${JSON.stringify(t)})`);
const toTop = () => p.eval(`(document.querySelector('.main, main') || document.scrollingElement).scrollTo({ top: 0, behavior: 'smooth' }); window.scrollTo({ top: 0, behavior: 'smooth' })`);

async function login(phone, pin) {
  await p.click({ sel: 'input', index: 0 }, { pause: 100, move: 500 });
  await p.selectAll(); await p.key('Backspace', 'Backspace', 8);
  await p.type(phone, { delay: 45 });
  await p.click({ sel: 'input', index: 1 }, { pause: 100, move: 400 });
  await p.type(pin, { delay: 110 });
  await p.click({ sel: 'button[type=submit]' }, { pause: 700, move: 450 });
}
async function logout() {
  await p.click({ sel: '.sidebar a[href="/settings"]' }, { pause: 700 });
  await p.click({ sel: 'button', text: 'Tizimdan chiqish' }, { pause: 500 });
  await p.click({ sel: 'button', text: 'Chiqish', exact: true }, { pause: 900 });
}

let saleUrl = null; // Abror Toshmatov shartnomasi
const scenes = {
  async d1() {
    await sleep(300);
    await login('901234567', '1234');
  },
  async d2() {
    await step('1. Mashinalar');
    await sleep(600);
    await hover({ sel: '.card', text: 'Labo' }, 700);
    await sleep(700);
    await p.click({ sel: 'button', text: 'Sotilgan (' }, { pause: 1500 });
    await p.click({ sel: 'button', text: 'Omborda (' }, { pause: 1300 });
    await p.click({ sel: 'button', text: 'Mashina olish' }, { pause: 300 });
  },
  async d3() {
    await step('1. Mashina qo‘shish');
    await sleep(500);
    await p.click({ sel: 'input[placeholder="01 A 123 BC"]' }, { pause: 150 });
    await p.type('01A777BA', { delay: 75 });
    await fill('Mashina nomi', 'Malibu');
    await p.key('Escape', 'Escape', 27);
    await fill('Kimdan olindi (ism)', 'Bekzod');
    await fill('Yili', '2021', 80);
    await fill('Olingan narxi', '21000', 80);
    await fill('Sotish narxi', '24500', 80);
    await hover({ text: 'Kutilgan foyda' }, 600);
    await sleep(900);
    await p.click({ sel: 'button', text: 'Omborga qo‘shish' }, { pause: 1200 });
    await hover({ sel: '.card', text: 'Malibu' }, 600);
  },
  async d4() {
    await step('1. Avvalgi mashinalar');
    await p.click({ sel: 'button, a', text: 'Avvalgi mashinalar' }, { pause: 900 });
    await p.click({ sel: 'button', text: 'Avvalgi mashina qo‘shish' }, { pause: 700 });
    await fill('Oluvchining ismi', 'Rustam Qodirov', 17, { move: 330 });
    await p.click({ sel: 'input[placeholder="01 A 123 BC"]' }, { pause: 120, move: 400 });
    await p.type('30B555CA', { delay: 45 });
    await fill('Rusumi (nomi)', 'Nexia 3', 22, { move: 330 });
    await fill('Yili', '2019', 25, { move: 330 });
    await fill('Sotilgan sana', '10.06.2026', 40, { clear: true, move: 330 });
    await fill('Kelishilgan summa (jami)', '9000', 25, { move: 330 });
    await fill('Boshlang‘ich to‘lov', '3000', 25, { move: 330 });
    await fill('Muddat (necha oy)', '12', 35, { move: 330 });
    await sleep(300);
    await hover({ text: '4. Oylik reja' }, 500);
    for (let i = 0; i < 4; i++) await p.click({ sel: 'label.switch', index: i }, { pause: 200, move: 330 });
    await hover({ text: 'Hozirgi qarz' }, 500);
    await sleep(300);
    await p.click({ sel: 'button[type=submit]', text: 'Saqlash' }, { pause: 1300 });
    await hover({ text: 'Rustam Qodirov' }, 600);
  },
  async d5() {
    await step('2. Mashina sotish');
    await side('Mashinalar');
    await sleep(400);
    // Malibu kartasidagi "Sotish" tugmasi
    await p.eval(`(() => { const c = [...document.querySelectorAll('.card')].find((e) => /Malibu/.test(e.innerText)); const b = c && [...c.querySelectorAll('button, a')].find((x) => x.innerText.trim() === 'Sotish'); if (b) b.setAttribute('data-rec', 'sell'); })()`);
    await p.click({ sel: '[data-rec="sell"]' }, { pause: 900 });
    await hover({ sel: 'button', text: 'Nasiya' }, 500);
    await p.click({ sel: 'button', text: 'Nasiya', exact: true }, { pause: 400 });
    await fill('Boshlang‘ich to‘lov', '6500', 90);
    await fill('Muddat (oy)', '12', 120);
    await hover({ text: 'Har oy' }, 600);
    await sleep(500);
    await fill('Xaridor ismi', 'Aziz Rahimov', 60);
    await fill('Telefon raqami', '935551122', 60);
  },
  async d6() {
    await step('2. Tekshirish va tasdiqlash');
    await p.click({ sel: 'button', text: 'Davom etish' }, { pause: 1000 });
    await hover({ sel: '.doc-card' }, 500);
    await p.scroll(700, 24, 2400);
    await sleep(600);
    await hover({ sel: 'button', text: 'Chop etish' }, 700);
    await sleep(700);
    await p.click({ sel: 'button', text: 'Sotuvni tasdiqlash' }, { pause: 1500 });
  },
  async d7() {
    await step('3. Mijozlar');
    await side('Mijozlar');
    await hover({ text: 'Qolgan qarz' }, 600);
    await sleep(900);
    await hover({ text: 'Kechikkanlar —' }, 600);
    await sleep(600);
    await hover({ text: 'kun kechikdi' }, 600);
    await sleep(800);
    await hover({ text: 'Abror Toshmatov' }, 600);
  },
  async d8() {
    await p.click({ text: 'Abror Toshmatov' }, { pause: 900, move: 300 });
    saleUrl = await p.eval('location.pathname');
    await step('3. To‘lov qabul qilish');
    await sleep(300);
    await p.click({ sel: 'button', text: 'To‘lovni qabul qilish' }, { pause: 900 });
    await p.click({ sel: '.chip', text: 'Kechikkan:' }, { pause: 900 });
    await hover({ text: 'Pul shunday taqsimlanadi' }, 600);
    await sleep(1800);
    await p.click({ sel: 'button', text: 'Qabul qilish', exact: true }, { pause: 2200 });
    await p.click({ sel: 'button', text: 'Tayyor' }, { pause: 1200 }).catch(() => {});
    await hover({ text: 'Oyma-oy to‘lovlar' }, 700);
  },
  async d9() {
    await step('3. Qarzdorga eslatma');
    await p.click({ sel: 'button', text: 'Eslatma yuborish' }, { pause: 1100 });
    await hover({ sel: 'textarea' }, 700);
    await sleep(1600);
    await hover({ sel: 'button', text: 'SMS yuborish' }, 600);
    await sleep(900);
    await hover({ sel: 'button', text: 'Telegram' }, 600);
    await sleep(900);
    await hover({ sel: 'button', text: 'Nusxa olish' }, 600);
    await sleep(1200);
    await p.key('Escape', 'Escape', 27);
    await sleep(500);
  },
  async d10() {
    await step('3. Mijozga qarz havolasi');
    await hover({ text: 'Qarz havolasi' }, 600);
    await sleep(500);
    await p.click({ sel: 'button', text: 'Havola yaratish' }, { pause: 1300 });
    const url = await p.eval(`(document.querySelector('input[value*="/q/"]') || {}).value || ''`);
    await hover({ sel: 'input[value*="/q/"]' }, 500);
    await sleep(900);
    if (url) {
      await p.eval(`__phone(${JSON.stringify(url)})`);
      await sleep(2600);
      // telefon ichida pastga aylantiramiz
      await p.eval(`(() => { const f = document.getElementById('__phoneframe'); f && f.contentWindow.scrollTo({ top: 520, behavior: 'smooth' }); })()`);
      await sleep(2400);
      await p.eval(`(() => { const f = document.getElementById('__phoneframe'); f && f.contentWindow.scrollTo({ top: 0, behavior: 'smooth' }); })()`);
      await sleep(1800);
    }
  },
  async d11() {
    await p.eval(`__phone('')`);
    await sleep(400);
    await step('4. Hisobot');
    await side('Hisobot');
    await hover({ text: 'Jami tushgan pul' }, 600);
    await sleep(800);
    await hover({ text: 'Ko‘chadagi pul' }, 600);
    await sleep(800);
    await hover({ text: 'Kechikkan', exact: true }, 600);
    await sleep(600);
    await p.click({ sel: 'button, a', text: 'Nasiya', exact: true }, { pause: 1300 });
    await p.scroll(500, 18, 1500);
  },
  async d12() {
    await step('5. Foyda va xarajat');
    await side('Foyda va xarajat');
    for (const t of ['1. Olingan narxi', '2. Qilingan xarajatlar', '3. Sotilgan narxi', '4. Foyda']) { await hover({ text: t }, 600); await sleep(800); }
    await p.scroll(650, 22, 2000);
    await sleep(800);
    await hover({ sel: 'button', text: 'Xarajat qo‘shish', index: 1 }, 600);
  },
  async d13() {
    await step('6. Qo‘shimcha imkoniyatlar');
    await side('Ma’lumotlarni saqlash');
    await hover({ sel: 'button', text: 'Word' }, 600);
    await sleep(700);
    await hover({ sel: 'button', text: 'PDF faylga saqlash' }, 500);
    await sleep(500);
    await hover({ sel: '.sidebar .side-link', text: 'Bildirishnomalar' }, 600);
    await sleep(1000);
    await p.click({ sel: '.sidebar .side-link', text: 'Qorong‘i rejim' }, { pause: 2200 });
    await p.click({ sel: '.sidebar .side-link', text: 'Yorug‘ rejim' }, { pause: 700 });
  },
  async d14() {
    await step('7. Xodimlar');
    await p.click({ sel: '.sidebar a[href="/settings"]' }, { pause: 900 });
    await hover({ text: 'Menejer va sotuvchilar' }, 500);
    await sleep(400);
    await p.click({ sel: 'button', text: 'Menejer va sotuvchilar' }, { pause: 1000 });
    await hover({ text: 'Jasur Karimov' }, 500);
    await p.click({ sel: 'button', text: 'Xodim qo‘shish' }, { pause: 700 });
    await fill('Ism, familiya', 'Bobur Aliyev', 50);
    await fill('Telefon (login)', '934445566', 55);
    await fill('PIN (4 xonali)', '2580', 120);
    await fill('Lavozim (ixtiyoriy)', 'Sotuvchi', 60);
    await sleep(300);
    await p.click({ sel: 'button', text: 'Saqlash', exact: true, index: 0 }, { pause: 1300 });
    await hover({ text: 'Bobur Aliyev' }, 600);
    await sleep(500);
    for (const t of ['PIN', 'Bloklash']) await hover({ sel: 'button[aria-label*="' + t + '"], button[title*="' + t + '"]' }, 500);
  },
  async d15() {
    await step('7. Xodim nimani ko‘radi');
    await logout();
    await login('934445566', '2580');
    await sleep(900);
    await hover({ sel: '.sidebar .side-link', text: 'Mashinalar' }, 600);
    await sleep(500);
    await hover({ sel: '.sidebar .side-link', text: 'Mijozlar' }, 600);
    await sleep(900);
    await hover({ sel: '.sidebar a[href="/settings"]' }, 600);
    await sleep(600);
    await side('Mijozlar');
  },
  async d16() {
    await step('8. Xavfsiz kirish');
    await logout();
    await step('8. Xavfsiz kirish');
    await login('934445566', '0000');
    await sleep(700);
    await hover({ sel: 'button[type=submit]' }, 700);
    await sleep(1200);
    await hover({ text: 'Xavfsizlik uchun' }, 700);
  },
};

const OUT = `${W}/demo`;
mkdirSync(OUT, { recursive: true });
if (!DRY) await p.startRec(`${OUT}/frames`);
const t0 = Date.now();
const marks = [];
for (const id of Object.keys(scenes)) {
  const s = (Date.now() - t0) / 1000;
  try {
    await scenes[id]();
  } catch (e) {
    console.error(id, 'XATO:', e.message);
    await p.shot(`${OUT}/err_${id}.png`);
    if (DRY) { await p.close(); process.exit(1); }
    throw e;
  }
  const target = s + timing[id].dur + GAP;
  let now = (Date.now() - t0) / 1000;
  if (!DRY && now < target) await sleep((target - now) * 1000);
  now = (Date.now() - t0) / 1000;
  marks.push({ id, start: s, end: now, over: Math.max(0, now - target) });
  console.log(id, s.toFixed(1), '→', now.toFixed(1), now - s > timing[id].dur + GAP + 0.05 ? `(ovozdan ${(now - s - timing[id].dur).toFixed(1)}s uzun)` : '');
  if (DRY && (!ONLY || ONLY.includes(id))) await p.shot(`${OUT}/dry_${id}.png`);
}
if (!DRY) {
  await p.eval(`__step('')`);
  const r = await p.stopRec(1200);
  console.log('kadrlar', r.frames, 'davomiylik', r.dur.toFixed(1));
}
writeFileSync(`${OUT}/marks.json`, JSON.stringify(marks, null, 1));
await p.close();
