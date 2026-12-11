// Kirish, mobil va yakuniy slaydlarni ovoz davomiyligiga moslab yozadi.
// Ishlatish: node record-cards.mjs <ish papkasi>
import { launch, sleep } from './cdp.mjs';
import { readFileSync, writeFileSync } from 'node:fs';

const W = process.argv[2];
const timing = JSON.parse(readFileSync(`${W}/tts/timing.json`, 'utf8'));
const base = 'file:///C:/Users/user/Desktop/AvtoHisob/qollanma-video/cards/cards.html';
const mob = (n) => `file:///${W}/mob/mob_${n}.png`;
// Har slayd: ovozdan oldin va keyin qancha jim turadi (s)
const SCENES = [
  { id: 'c1', pre: 0.5, post: 0.9 },
  { id: 'c2', pre: 0.3, post: 0.9 },
  { id: 'c3', pre: 0.3, post: 0.9 },
  { id: 'c4', pre: 0.3, post: 0.9 },
  { id: 'c5', pre: 0.3, post: 1.0 },
  { id: 'm1', pre: 0.4, post: 1.0, extra: `&ph1=${mob('cars')},${mob('report')},${mob('profit')}&ph2=${mob('clients')},${mob('contract')}` },
  { id: 'a1', pre: 0.3, post: 1.0 },
  { id: 'o1', pre: 0.3, post: 2.8 },
];

const p = await launch({ port: 9370 });
const out = {};
for (const s of SCENES) {
  const t = timing[s.id];
  // gap boshlanish vaqtlari (animatsiyalar shu vaqtlarga bog'langan), pre bilan siljitiladi
  const starts = [];
  let last = -1;
  for (const x of t.sentences) if (x.start > last + 0.3) { starts.push(+(x.start + s.pre).toFixed(2)); last = x.start; }
  if (!starts.length) starts.push(s.pre);
  starts[0] = Math.min(starts[0], s.pre);
  await p.goto(`${base}?s=${s.id}&wait=1&ts=${starts.join(',')}${s.extra || ''}`);
  await p.eval('document.fonts.ready.then(() => true)');
  await sleep(600);
  await p.startRec(`${W}/cards/${s.id}/frames`);
  await p.eval('go()');
  const total = s.pre + t.dur + s.post;
  await sleep(total * 1000);
  const r = await p.stopRec(50);
  out[s.id] = { pre: s.pre, total, rec: r.dur, frames: r.frames };
  console.log(s.id, 'ovoz', t.dur.toFixed(1), 'video', r.dur.toFixed(1), 'kadr', r.frames);
}
writeFileSync(`${W}/cards/cards.json`, JSON.stringify(out, null, 1));
await p.close();
