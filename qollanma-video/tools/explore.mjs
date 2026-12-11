// Har bir sahifani suratga oladi va matnini yozadi (ssenariy uchun o'rganish).
import { launch, CURSOR_JS, sleep } from './cdp.mjs';
import { writeFileSync, mkdirSync } from 'node:fs';

const OUT = process.argv[2];
const mobile = process.argv[3] === 'mobile';
mkdirSync(OUT, { recursive: true });
const p = await launch(mobile ? { width: 390, height: 844, scale: 2, mobile: true, port: 9334 } : {});
await p.addInit(CURSOR_JS);
await p.goto((process.env.BASE || 'http://localhost:5191') + '/');
await p.waitFor(`document.querySelector('input')`);
await p.shot(`${OUT}/00-login.png`);
await p.click({ sel: 'input', index: 0 });
await p.type('901234567', { delay: 10 });
await p.click({ sel: 'input', index: 1 });
await p.type('1234', { delay: 10 });
await p.click({ text: 'Kirish', sel: 'button' });
await sleep(1500);
const routes = ['/cars', '/cars/new', '/sell', '/clients', '/hisobot', '/nasiya', '/naqd', '/foyda', '/legacy', '/saqlash', '/notifications', '/settings'];
let txt = '';
for (const r of routes) {
  await p.eval(`history.pushState({}, '', '${r}'); dispatchEvent(new PopStateEvent('popstate'))`);
  await sleep(1300);
  const name = r.replace(/\//g, '_');
  await p.shot(`${OUT}/${name}.png`);
  txt += `\n\n===== ${r}\n` + (await p.text());
}
// birinchi mashina va birinchi mijoz tafsiloti
await p.eval(`history.pushState({}, '', '/cars'); dispatchEvent(new PopStateEvent('popstate'))`);
await sleep(1000);
const links = await p.eval(`[...document.querySelectorAll('a')].map(a=>a.getAttribute('href')).filter(Boolean)`);
txt += `\n\n===== LINKS /cars\n` + links.join('\n');
await p.eval(`history.pushState({}, '', '/clients'); dispatchEvent(new PopStateEvent('popstate'))`);
await sleep(1000);
const links2 = await p.eval(`[...document.querySelectorAll('a')].map(a=>a.getAttribute('href')).filter(Boolean)`);
txt += `\n\n===== LINKS /clients\n` + links2.join('\n');
const car = links.find((h) => /^\/cars\/c/.test(h));
if (car) { await p.eval(`history.pushState({}, '', '${car}'); dispatchEvent(new PopStateEvent('popstate'))`); await sleep(1200); await p.shot(`${OUT}/_car_detail.png`); txt += `\n\n===== ${car}\n` + (await p.text()); }
const cl = links2.find((h) => /^\/clients\/s/.test(h));
if (cl) { await p.eval(`history.pushState({}, '', '${cl}'); dispatchEvent(new PopStateEvent('popstate'))`); await sleep(1200); await p.shot(`${OUT}/_client_detail.png`); txt += `\n\n===== ${cl}\n` + (await p.text()); }
writeFileSync(`${OUT}/pages.txt`, txt);
await p.close();
console.log('ok');
