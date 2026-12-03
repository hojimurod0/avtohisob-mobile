import { launch, sleep } from './cdp.mjs';
const OUT = process.argv[2];
const p = await launch({ port: 9340 });
const base = 'file:///C:/Users/user/Desktop/AvtoHisob/qollanma-video/cards/cards.html';
for (const s of ['c1','c2','c3','c4','c5','m1','o1']) {
  await p.goto(`${base}?s=${s}&ts=0,0.5,1`);
  await sleep(s === 'c1' ? 2500 : 6500);
  await p.shot(`${OUT}/card_${s}.png`);
}
await p.close();
console.log('ok');
