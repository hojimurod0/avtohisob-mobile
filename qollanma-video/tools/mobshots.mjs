// Mobil ilova ekranlaridan suratlar (mobil slayd uchun).
import { launch, sleep } from './cdp.mjs';
const OUT = process.argv[2];
const m = await launch({ width: 390, height: 844, scale: 2, mobile: true, port: 9342, swgl: true });
const tap = async (x, y) => {
  await m.send('Input.dispatchMouseEvent', { type: 'mouseMoved', x, y });
  await m.send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', clickCount: 1 });
  await sleep(80);
  await m.send('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y, button: 'left', clickCount: 1 });
};
await m.goto('http://127.0.0.1:5302/');
await sleep(14000);
await m.shot(`${OUT}/mob_cars.png`);
for (const [name, x] of [['clients', 195], ['report', 266], ['profit', 337], ['sell', 124]]) {
  await tap(x, 790);
  await sleep(2500);
  await m.shot(`${OUT}/mob_${name}.png`);
}
await m.close();
console.log('ok');
