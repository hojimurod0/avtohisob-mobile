// Veb-ilova namoyishini yozadi: har sahna ovoz davomiyligiga moslanadi.
// Ishlatish: node record-demo.mjs <ish papkasi> [faqat-tekshirish]
import { launch, CURSOR_JS, sleep } from './cdp.mjs';
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';

const W = process.argv[2];
const DRY = process.argv[3] === 'dry';
const timing = JSON.parse(readFileSync(`${W}/tts/timing.json`, 'utf8'));
const GAP = 0.7; // har sahnadan keyin nafas olish uchun pauza (s)

// Videoda "Sinov foydalanuvchi" o'rniga oddiy ism; qadam nomi uchun yorliq.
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
      Object.assign(el.style, { position: 'fixed', left: '14px', top: '492px', maxWidth: '222px', transform: 'translateX(-260px)', zIndex: 2147483640, background: 'rgba(18,26,43,.92)', color: '#fff', font: '600 13.5px Onest, system-ui, sans-serif', padding: '8px 14px 8px 8px', lineHeight: '1.25', borderRadius: '999px', display: 'flex', alignItems: 'center', gap: '10px', boxShadow: '0 10px 30px -10px rgba(0,0,0,.5)', transition: 'transform .5s cubic-bezier(.2,.8,.2,1)', pointerEvents: 'none', letterSpacing: '.01em' });
      document.documentElement.appendChild(el);
    }
    if (!t) { el.style.transform = 'translateX(-260px)'; return; }
    const m = t.match(/^(\\d+)\\.\\s*(.*)$/);
    el.innerHTML = m ? '<span style="background:#2f6be6;border-radius:999px;min-width:24px;height:24px;flex:none;display:grid;place-items:center;font-weight:700">' + m[1] + '</span>' + m[2] : '<span style="background:#2f6be6;border-radius:999px;width:24px;height:24px;flex:none;display:grid;place-items:center">✓</span>' + t;
    el.style.transform = 'translateX(-260px)'; setTimeout(() => (el.style.transform = 'translateX(0)'), 60);
  };
})();
`;

const p = await launch({ port: 9350 });
await p.addInit(CURSOR_JS);
await p.addInit(EXTRA_JS);
await p.goto('http://localhost:5190/');
await p.waitFor(`document.querySelector('input')`);
await sleep(800);

/** Yorliq matni bo'yicha input topib, data-rec belgisini qo'yadi. */
async function field(label, idx = 0) {
  const ok = await p.eval(`(() => {
    const t = ${JSON.stringify(label)}.toLowerCase();
    const labs = [...document.querySelectorAll('label, .field-label, span, div')].filter((e) => e.children.length < 4 && (e.innerText || '').trim().toLowerCase().replace(/\\s*\\*$/, '') === t);
    for (const l of labs) {
      let box = l;
      for (let i = 0; i < 4 && box; i++, box = box.parentElement) {
        const inp = box.querySelector('input, textarea');
        if (inp) { document.querySelectorAll('[data-rec]').forEach((e) => e.removeAttribute('data-rec')); inp.setAttribute('data-rec', '1'); return true; }
      }
    }
    return false;
  })()`);
  if (!ok) throw new Error('maydon topilmadi: ' + label);
  return { sel: '[data-rec="1"]' };
}
async function fill(label, text, delay = 55) {
  await p.click(await field(label), { pause: 150, move: 500 });
  await p.type(text, { delay });
  await sleep(250);
}
const side = (t) => p.click({ sel: '.sidebar .side-link', text: t }, { pause: 700 });
const hover = async (q, ms = 500) => { let r = await p.locate(q); if (r && r.scrolled) { await sleep(700); r = await p.locate(q); } if (r) await p.moveTo(r.x, r.y, ms); };

const scenes = {
  async d1() {
    await sleep(300);
    await p.click({ sel: 'input', index: 0 }, { pause: 100, move: 500 });
    await p.type('901234567', { delay: 45 });
    await p.click({ sel: 'input', index: 1 }, { pause: 100, move: 400 });
    await p.type('1234', { delay: 110 });
    await p.click({ sel: 'button', text: 'Kirish', exact: true }, { pause: 700, move: 450 });
  },
  async d2() {
    await p.eval(`__step('1. Mashinalar')`);
    await sleep(600);
    await hover({ sel: '.card', text: 'Labo' }, 700);
    await sleep(700);
    await p.click({ sel: 'button', text: 'Sotilgan (' }, { pause: 1500 });
    await p.click({ sel: 'button', text: 'Omborda (' }, { pause: 1300 });
    await p.click({ sel: 'button', text: 'Mashina olish' }, { pause: 300 });
  },
  async d3() {
    await p.eval(`__step('1. Mashina qo‘shish')`);
    await sleep(500);
    await p.click({ sel: 'input[placeholder="01 A 123 BC"]' }, { pause: 150 });
    await p.type('01A777BA', { delay: 75 });
    await fill('Mashina nomi', 'Malibu');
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
    await p.eval(`__step('2. Mashina sotish')`);
    await side('Sotish');
    await p.click({ text: 'Ombordan mashina tanlash' }, { pause: 700 });
    await p.click({ sel: '.pick-list li, .pick-list button', text: 'Malibu' }, { pause: 700 });
    await hover({ sel: 'button', text: 'Nasiya' }, 500);
    await p.click({ sel: 'button', text: 'Nasiya' }, { pause: 400 });
    await fill('Boshlang‘ich to‘lov', '6500', 90);
    await fill('Muddat (oy)', '12', 120);
    await hover({ text: 'Har oy' }, 600);
    await sleep(500);
    await fill('Xaridor ismi', 'Aziz Rahimov', 60);
    await fill('Telefon raqami', '935551122', 60);
  },
  async d5() {
    await p.eval(`__step('2. Tekshirish va tasdiqlash')`);
    await p.click({ sel: 'button', text: 'Davom etish' }, { pause: 1000 });
    await hover({ sel: '.doc-card' }, 500);
    await p.scroll(700, 24, 2400);
    await sleep(600);
    await hover({ sel: 'button', text: 'Chop etish' }, 700);
    await sleep(700);
    await p.click({ sel: 'button', text: 'Sotuvni tasdiqlash' }, { pause: 1500 });
  },
  async d6() {
    await p.eval(`__step('3. Mijozlar')`);
    await side('Mijozlar');
    await hover({ text: 'Qolgan qarz' }, 600);
    await sleep(900);
    await hover({ text: 'Kechikkanlar —' }, 600);
    await sleep(600);
    await hover({ text: 'kun kechikdi' }, 600);
    await sleep(800);
    await hover({ text: 'Abror Toshmatov' }, 600);
  },
  async d7() {
    await p.click({ text: 'Abror Toshmatov' }, { pause: 900, move: 300 });
    await p.eval(`__step('3. To‘lov qabul qilish')`);
    await sleep(300);
    await p.click({ sel: 'button', text: 'To‘lovni qabul qilish' }, { pause: 900 });
    await p.click({ sel: '.chip', text: 'Kechikkan:' }, { pause: 900 });
    await hover({ text: 'Pul shunday taqsimlanadi' }, 600);
    await sleep(1800);
    await p.click({ sel: 'button', text: 'Qabul qilish', exact: true }, { pause: 2200 });
    await p.click({ sel: 'button', text: 'Tayyor' }, { pause: 1200 }).catch(() => {});
    await hover({ text: 'To‘lovlar tarixi' }, 700);
  },
  async d8() {
    await p.eval(`__step('4. Hisobot')`);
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
  async d9() {
    await p.eval(`__step('5. Foyda va xarajat')`);
    await side('Foyda va xarajat');
    for (const t of ['1. Olingan narxi', '2. Qilingan xarajatlar', '3. Sotilgan narxi', '4. Foyda']) { await hover({ text: t }, 600); await sleep(800); }
    await p.scroll(650, 22, 2000);
    await sleep(800);
    await hover({ sel: 'button', text: 'Xarajat qo‘shish' }, 600);
  },
  async d10() {
    await p.eval(`__step('6. Qo‘shimcha imkoniyatlar')`);
    await side('Ma‘lumotlarni saqlash');
    await hover({ sel: 'button', text: 'Word faylga saqlash' }, 600);
    await sleep(700);
    await hover({ sel: 'button', text: 'PDF / Chop etish' }, 500);
    await sleep(500);
    await hover({ sel: '.sidebar .side-link', text: 'Bildirishnomalar' }, 600);
    await sleep(1400);
    await p.click({ sel: '.sidebar .side-link', text: 'Qorong‘i rejim' }, { pause: 2400 });
    await p.click({ sel: '.sidebar .side-link', text: 'Yorug‘ rejim' }, { pause: 800 });
    await p.eval(`__step('')`);
  },
};

const OUT = `${W}/demo`;
mkdirSync(OUT, { recursive: true });
if (!DRY) await p.startRec(`${OUT}/frames`);
const t0 = Date.now();
const marks = [];
for (const id of Object.keys(scenes)) {
  const s = (Date.now() - t0) / 1000;
  await scenes[id]();
  const target = s + timing[id].dur + GAP;
  let now = (Date.now() - t0) / 1000;
  if (now < target) await sleep((target - now) * 1000);
  now = (Date.now() - t0) / 1000;
  marks.push({ id, start: s, end: now, over: Math.max(0, now - target) });
  console.log(id, s.toFixed(1), '→', now.toFixed(1), now - s > timing[id].dur + GAP + 0.05 ? `(ovozdan ${(now - s - timing[id].dur).toFixed(1)}s uzun)` : '');
  if (DRY) await p.shot(`${OUT}/dry_${id}.png`);
}
if (!DRY) {
  const r = await p.stopRec(400);
  console.log('kadrlar', r.frames, 'davomiylik', r.dur.toFixed(1));
}
writeFileSync(`${OUT}/marks.json`, JSON.stringify(marks, null, 1));
await p.close();
