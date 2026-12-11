// Qo'llanma uchun belgilangan ekran suratlari (to'q sariq ramka + qadam raqami).
// Ishlatish: node guide-shots.mjs <chiqish papkasi>
import { launch, sleep } from './cdp.mjs';
import { mkdirSync } from 'node:fs';

const OUT = process.argv[2];
mkdirSync(OUT, { recursive: true });

const INIT = `
(() => {
  const fix = (root) => {
    const w = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
    let n; while ((n = w.nextNode())) if (n.nodeValue.includes('Sinov foydalanuvchi')) n.nodeValue = n.nodeValue.replace('Sinov foydalanuvchi', 'Jamshid Akbarov');
    root.querySelectorAll && root.querySelectorAll('.avatar, .avatar-btn').forEach((a) => { if (a.textContent.trim() === 'S') a.textContent = 'J'; else if (a.textContent.trim() === 'SF') a.textContent = 'JA'; });
  };
  const start = () => { fix(document.body); new MutationObserver(() => fix(document.body)).observe(document.body, { childList: true, subtree: true, characterData: true }); };
  if (document.body) start(); else document.addEventListener('DOMContentLoaded', start);
  window.__mk = (r, label, pos) => {
    const pad = 5;
    const box = document.createElement('div');
    box.className = '__mk';
    Object.assign(box.style, { position: 'fixed', left: (r.left - pad) + 'px', top: (r.top - pad) + 'px', width: (r.width + pad * 2) + 'px', height: (r.height + pad * 2) + 'px', border: '3px solid #f08a00', borderRadius: '12px', boxShadow: '0 0 0 5px rgba(240,138,0,.22)', zIndex: 2147483600, pointerEvents: 'none' });
    document.documentElement.appendChild(box);
    if (label) {
      const b = document.createElement('div');
      b.className = '__mk';
      b.textContent = label;
      Object.assign(b.style, { position: 'fixed', left: (pos === 'top' ? r.left - pad - 10 : r.left - pad - 34) + 'px', top: (pos === 'top' ? r.top - pad - 22 : r.top + r.height / 2 - 13) + 'px', minWidth: '26px', height: '26px', padding: '0 7px', borderRadius: '13px', background: '#f08a00', color: '#fff', font: '700 14px/26px Onest, system-ui, sans-serif', textAlign: 'center', zIndex: 2147483601, pointerEvents: 'none', boxShadow: '0 2px 6px rgba(0,0,0,.25)' });
      document.documentElement.appendChild(b);
    }
  };
  window.__clear = () => document.querySelectorAll('.__mk').forEach((e) => e.remove());
})();
`;

const p = await launch({ port: 9380, height: 1010 });
await p.addInit(INIT);
await p.goto((process.env.BASE || 'http://localhost:5191') + '/');
await p.waitFor(`document.querySelector('input')`);
await sleep(600);

/** Element chegarasi (scroll qilmasdan). q: {sel,text,exact,index} yoki {field: 'Yorliq'} */
async function rect(q) {
  return p.eval(`(() => {
    const q = ${JSON.stringify(q)};
    const norm = (s) => (s || '').replace(/\\s+/g, ' ').trim().toLowerCase().replace(/\\s*\\*$/, '');
    const vis = (e) => { const r = e.getBoundingClientRect(); const s = getComputedStyle(e); return r.width > 2 && r.height > 2 && s.visibility !== 'hidden' && s.display !== 'none'; };
    let el = null;
    if (q.field) {
      const t = norm(q.field);
      const labs = [...document.querySelectorAll('label, span, div, b')].filter((e) => e.children.length < 4 && norm(e.innerText) === t && vis(e));
      for (const l of labs) {
        let box = l;
        for (let i = 0; i < 4 && box && !el; i++, box = box.parentElement) el = box.querySelector('input, textarea, .plate, .seg, .segmented');
        if (el) break;
      }
      if (el && q.wrap) el = el.closest('.input-wrap, .money, .plate, .field') || el;
    } else {
      let els = [...document.querySelectorAll(q.sel || 'button, a, [role=button], input, label, .card, li, div, span, b, h3')].filter(vis);
      if (q.text) {
        const t = norm(q.text);
        els = els.filter((e) => q.exact ? norm(e.innerText || e.value) === t : norm(e.innerText || e.value).includes(t));
        els = els.filter((e) => !els.some((o) => o !== e && e.contains(o)));
      }
      el = els[q.index || 0];
      if (el && q.up) for (let i = 0; i < q.up; i++) el = el.parentElement;
    }
    if (!el) return null;
    const r = el.getBoundingClientRect();
    return { left: r.left, top: r.top, width: r.width, height: r.height };
  })()`);
}
async function mark(q, label = '') {
  const r = await rect(q);
  if (!r) { console.warn('  belgilanmadi:', JSON.stringify(q)); return; }
  const pos = q.sel && /button|tab/.test(q.sel) ? 'top' : 'left';
  await p.eval(`__mk(${JSON.stringify(r)}, ${JSON.stringify(label)}, '${pos}')`);
}
async function shot(name) {
  await sleep(350);
  await p.shot(`${OUT}/${name}.png`);
  await p.eval('__clear()');
  console.log('surat:', name);
}
const clickQ = (q, o) => p.click(q, { move: 0, pause: 500, ...o });
async function fill(label, text) {
  await p.eval(`(() => { const r = null; })()`);
  const ok = await p.eval(`(() => {
    const t = ${JSON.stringify(label)}.toLowerCase();
    const labs = [...document.querySelectorAll('label, span, div')].filter((e) => e.children.length < 4 && (e.innerText || '').trim().toLowerCase().replace(/\\s*\\*$/, '') === t);
    for (const l of labs) { let box = l; for (let i = 0; i < 4 && box; i++, box = box.parentElement) { const inp = box.querySelector('input, textarea'); if (inp) { document.querySelectorAll('[data-rec]').forEach((e) => e.removeAttribute('data-rec')); inp.setAttribute('data-rec', '1'); return true; } } }
    return false; })()`);
  if (!ok) throw new Error('maydon yo‘q: ' + label);
  await clickQ({ sel: '[data-rec="1"]' }, { pause: 120 });
  await p.selectAll();
  await p.type(text, { delay: 5 });
}
const go = async (path) => { await p.eval(`history.pushState({}, '', '${path}'); dispatchEvent(new PopStateEvent('popstate'))`); await sleep(1200); };
const top = () => p.eval('scrollTo(0,0); document.querySelector(".content")?.scrollTo?.(0,0); document.querySelector("main")?.scrollTo?.(0,0)');

// 01 — kirish
await clickQ({ sel: 'input', index: 0 });
await p.type('901234567', { delay: 5 });
await clickQ({ sel: 'input', index: 1 });
await p.type('1234', { delay: 5 });
await mark({ field: 'Telefon raqami' }, '2');
await mark({ field: 'Parol (PIN)' }, '3');
await mark({ sel: 'button', text: 'Kirish', exact: true }, '4');
await shot('01-kirish');
await clickQ({ sel: 'button', text: 'Kirish', exact: true }, { pause: 1500 });

// 02 — mashina olish
await clickQ({ sel: 'button', text: 'Mashina olish' }, { pause: 900 });
await clickQ({ sel: 'input[placeholder="01 A 123 BC"]' });
await p.type('01A777BA', { delay: 5 });
await fill('Mashina nomi', 'Malibu');
await fill('Kimdan olindi (ism)', 'Bekzod');
await fill('Uning telefon raqami', '901112233');
await fill('Yili', '2021');
await fill('Olingan narxi', '21000');
await fill('Sotish narxi', '24500');
await p.eval('document.activeElement.blur()');
await top();
await sleep(400);
await mark({ sel: 'input[placeholder="01 A 123 BC"]' }, '2');
await mark({ sel: 'button', text: 'Raqamsiz', exact: true });
await mark({ field: 'Mashina nomi' }, '3');
await mark({ field: 'Kimdan olindi (ism)' }, '4');
await mark({ field: 'Uning telefon raqami' });
await mark({ field: 'Yili' }, '5');
await mark({ field: 'Olingan narxi' }, '6');
await mark({ field: 'Sotish narxi' }, '7');
await mark({ text: 'Kutilgan foyda', up: 1 });
await mark({ sel: 'button', text: 'Omborga qo‘shish' }, '8');
await shot('02-mashina-olish');
await clickQ({ sel: 'button', text: 'Omborga qo‘shish' }, { pause: 1300 });

// 03 — xarajat
await clickQ({ sel: '.car-card-main', text: 'Malibu' }, { pause: 1200 });
await clickQ({ sel: 'button', text: 'Xarajat qo‘shish' }, { pause: 800 });
await clickQ({ sel: '.chip', text: 'Ta’mir' }, { pause: 300 });
await fill('Summa', '300');
await p.eval('document.activeElement.blur()');
await mark({ sel: '.preset-chips' }, '3');
await mark({ field: 'Summa' }, '4');
await mark({ field: 'Sana' });
await mark({ sel: '.modal button, [role=dialog] button', text: 'Qo‘shish', exact: true }, '5');
await shot('03-xarajat');
await clickQ({ sel: '.modal button, [role=dialog] button', text: 'Qo‘shish', exact: true }, { pause: 1200 });

// 04, 05 — naqd sotuv (Labo)
await go('/sell');
await clickQ({ text: 'Ombordan mashina tanlash' }, { pause: 700 });
await clickQ({ sel: '.pick-list li, .pick-list button', text: 'Labo' }, { pause: 700 });
await clickQ({ sel: 'button', text: 'Naqd', exact: true }, { pause: 400 });
await fill('Narxi', '7500');
await fill('Xaridor ismi', 'Bobur Aliyev');
await fill('Telefon raqami', '997001122');
await p.eval('document.activeElement.blur()');
await top();
await sleep(300);
await mark({ sel: '.card', text: 'Tanlangan mashina' }, '2');
await mark({ sel: 'button', text: 'Naqd', exact: true }, '3');
await mark({ field: 'Narxi' }, '4');
await mark({ field: 'Sotuv sanasi' }, '5');
await mark({ field: 'Xaridor ismi' }, '6');
await mark({ field: 'Telefon raqami' });
await mark({ sel: 'button', text: 'Davom etish' }, '8');
await shot('04-naqd-sotish');
await clickQ({ sel: 'button', text: 'Davom etish' }, { pause: 1000 });
await clickQ({ sel: 'button', text: 'Sotuvni tasdiqlash' }, { pause: 1600 });
await mark({ sel: 'button', text: 'Xaridorga SMS' });
await mark({ sel: 'button', text: 'Hisobchiga yuborish' });
await mark({ sel: 'button', text: 'Mijoz sahifasi' });
await mark({ sel: 'button', text: 'Tayyor', exact: true });
await shot('05-sotildi');

// 06 — nasiya (Malibu)
await go('/sell');
await clickQ({ text: 'Ombordan mashina tanlash' }, { pause: 700 });
await clickQ({ sel: '.pick-list li, .pick-list button', text: 'Malibu' }, { pause: 700 });
await clickQ({ sel: 'button', text: 'Nasiya', exact: true }, { pause: 400 });
await fill('Boshlang‘ich to‘lov', '6500');
await fill('Muddat (oy)', '12');
await fill('Xaridor ismi', 'Aziz Rahimov');
await fill('Telefon raqami', '935551122');
await p.eval('document.activeElement.blur()');
await p.eval(`document.querySelector('.plan-hero, [class*=hero]')?.scrollIntoView({block:'center'})`);
await sleep(600);
await mark({ field: 'Boshlang‘ich to‘lov' }, '4');
await mark({ field: 'Muddat (oy)' }, '5');
await mark({ field: 'Birinchi to‘lov kuni' }, '6');
await mark({ text: 'Har oy to‘laydi', up: 1 }, '7');
await mark({ sel: '.doc-card table' }, '9');
await shot('06-nasiya');
await clickQ({ sel: 'button', text: 'Davom etish' }, { pause: 1000 });
await clickQ({ sel: 'button', text: 'Sotuvni tasdiqlash' }, { pause: 1600 });

// 08 — mijozlar ro'yxati
await go('/clients');
await top();
await mark({ sel: '.type-tab', text: 'Nasiya' });
await mark({ sel: '.type-tab', text: 'Naqd' });
await mark({ sel: '.type-tab', text: 'Qarzdorlar' });
await mark({ sel: '.client-row', text: 'Abror Toshmatov' });
await shot('08-mijozlar');

// 09 — mijoz sahifasi, 07 — to'lov qabul qilish
await clickQ({ sel: '.client-row', text: 'Abror Toshmatov' }, { pause: 1300 });
await top();
await mark({ sel: 'button', text: 'To‘lovni qabul qilish' }, '2');
await mark({ text: 'Oyma-oy to‘lovlar', exact: true });
await mark({ sel: '.action-list' });
await shot('09-mijoz-sahifasi');
await clickQ({ sel: 'button', text: 'To‘lovni qabul qilish' }, { pause: 900 });
await clickQ({ sel: '.chip', text: 'Kechikkan:' }, { pause: 700 });
await mark({ field: 'Summa' }, '3');
await mark({ sel: '.modal .chips, [role=dialog] .chips' });
await mark({ sel: '.distribution' }, '4');
await mark({ field: 'To‘lov usuli' }, '5');
await mark({ sel: '.modal button, [role=dialog] button', text: 'Qabul qilish', exact: true }, '7');
await shot('07-tolov-qabul');
await clickQ({ sel: '.modal button, [role=dialog] button', text: 'Qabul qilish', exact: true }, { pause: 1600 });
await clickQ({ sel: 'button', text: 'Tayyor', exact: true }, { pause: 800 }).catch(() => {});

// 10 — hisobot
await go('/hisobot');
await top();
await mark({ sel: 'button, a', text: 'Hammasi', exact: true });
await mark({ sel: 'button, a', text: 'Nasiya', exact: true });
await mark({ sel: 'button, a', text: 'Naqd', exact: true });
await mark({ text: 'Ko‘chadagi pul', up: 1 });
await shot('10-hisobot');

// 11 — foyda
await go('/foyda');
await top();
for (const t of ['1. Olingan narxi', '2. Qilingan xarajatlar', '3. Sotilgan narxi', '4. Foyda']) await mark({ text: t, up: 1 });
await mark({ sel: 'button', text: 'Xarajat qo‘shish' });
await shot('11-foyda');

// 12 — saqlash
await go('/saqlash');
await top();
await mark({ sel: 'button', text: 'Oylik', exact: true }, '2');
await mark({ sel: 'button', text: 'Word faylga saqlash' }, '4');
await mark({ sel: 'button', text: 'PDF / Chop etish' }, '4');
await shot('12-saqlash');

await p.close();
console.log('tayyor');
