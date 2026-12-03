// Mobil (Flutter) ilovani telefon o'lchamida ochib, surat va konsol xabarlarini oladi.
import { launch, sleep } from './cdp.mjs';
const OUT = process.argv[2];
const URL = process.argv[3] || 'http://127.0.0.1:5301/';
const m = await launch({ width: 390, height: 844, scale: 2, mobile: true, port: 9341, swgl: true });
const logs = [];
m.on('Runtime.consoleAPICalled', (p) => logs.push(p.type + ': ' + p.args.map((a) => a.value || a.description).join(' ').slice(0, 400)));
m.on('Runtime.exceptionThrown', (p) => logs.push('EXC: ' + (p.exceptionDetails.exception?.description || p.exceptionDetails.text).slice(0, 600)));
await m.goto(URL);
await sleep(15000);
await m.shot(`${OUT}/flutter_0.png`);
console.log('LOGS:');
console.log(logs.slice(-30).join('\n'));
await m.close();
