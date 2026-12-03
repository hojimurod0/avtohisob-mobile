import { launch, CURSOR_JS, sleep } from './cdp.mjs';
for (const cfg of [{ scale: 4/3, gpu: true }, { scale: 1 }]) {
  const p = await launch({ port: 9360, scale: cfg.scale });
  await p.addInit(CURSOR_JS);
  await p.goto('http://localhost:5190/');
  await sleep(1500);
  await p.startRec(`D:/AvtoHisob-video-ish/fps_${cfg.scale}`);
  for (let i = 0; i < 6; i++) { await p.moveTo(200 + i * 150, 200 + (i % 2) * 300, 700); }
  const r = await p.stopRec(100);
  console.log('scale', cfg.scale, 'frames', r.frames, 'dur', r.dur.toFixed(1), 'fps', (r.frames / r.dur).toFixed(1));
  await p.close();
}
