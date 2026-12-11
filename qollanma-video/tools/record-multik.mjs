// AvtoHisob "multik" (cartoon) sahnasini CSS animatsiyadan video kadrlariga yozib oladi.
// Ishlatish: node record-multik.mjs <chiqish papkasi>
import { launch, sleep } from './cdp.mjs';

const OUT = process.argv[2];
const url = 'file:///C:/Users/user/Desktop/AvtoHisob/qollanma-video/cards/multik.html';
const TOTAL = 29.0;

const p = await launch({ width: 360, height: 640, scale: 3, port: 9380 });
await p.goto(url);
await p.eval('document.fonts.ready.then(() => true)');
await sleep(500);
await p.startRec(OUT);
await p.eval('go()');
await sleep(TOTAL * 1000 + 300);
const r = await p.stopRec(200);
console.log('kadrlar', r.frames, 'davomiylik', r.dur.toFixed(2));
await p.close();
