// Mobil ilova ekranlaridan suratlar (mobil slayd uchun).
// Ishlatish: node mobshots.mjs <chiqish papkasi> [peek]
// Ilova: flutter build web -t test/preview/app_preview.dart (serversiz namuna), http://127.0.0.1:5302/ da.
import { launch, sleep } from './cdp.mjs';
const OUT = process.argv[2];
const PEEK = process.argv[3] === 'peek';
const m = await launch({ width: 390, height: 844, scale: 2, mobile: true, port: 9342, swgl: true });
const tap = async (x, y, wait = 2500) => {
  await m.send('Input.dispatchMouseEvent', { type: 'mouseMoved', x, y });
  await m.send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', clickCount: 1 });
  await sleep(80);
  await m.send('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y, button: 'left', clickCount: 1 });
  await sleep(wait);
};
await m.goto('http://127.0.0.1:5302/');
await sleep(14000);
await m.shot(`${OUT}/mob_cars.png`);
if (PEEK) { await m.close(); process.exit(0); }
const NAV_Y = Number(process.env.NAV_Y || 790);
const NAV_X = (process.env.NAV_X || '58,146,244,332').split(',').map(Number);
for (const [name, i] of [['clients', 1], ['report', 2], ['profit', 3]]) {
  await tap(NAV_X[i], NAV_Y);
  await m.shot(`${OUT}/mob_${name}.png`);
}
// mijoz shartnomasi (birinchi qator)
await tap(NAV_X[1], NAV_Y);
const [cx, cy] = (process.env.CLIENT || '195,420').split(',').map(Number);
await tap(cx, cy, 3000);
await m.shot(`${OUT}/mob_contract.png`);
// sotish: mashina kartasidagi "Sotish"
await tap(NAV_X[0], NAV_Y);
const [sx, sy] = (process.env.SELL || '0,0').split(',').map(Number);
if (sx) {
  await tap(sx, sy, 3000);
  await m.shot(`${OUT}/mob_sell.png`);
}
await m.close();
console.log('ok');
