"""Ssenariydagi har bir sahna uchun ovoz (edge-tts, o'zbekcha neyron ovoz) va gap vaqtlari.
Natija: <out>/<id>.wav (48 kHz) va <out>/timing.json.
"""
import asyncio, json, re, subprocess, sys
from pathlib import Path
import edge_tts, imageio_ffmpeg

FF = imageio_ffmpeg.get_ffmpeg_exe()
ROOT = Path(__file__).resolve().parent.parent
OUT = Path(sys.argv[1]); OUT.mkdir(parents=True, exist_ok=True)
S = json.loads((ROOT / 'ssenariy.json').read_text(encoding='utf-8'))
voice = sys.argv[2] if len(sys.argv) > 2 else S['voice']
SAY = {'Excel': 'Eksel', 'PDF': 'pe-de-ef', 'Word': 'Vord'}

def say(t):
    for k, v in SAY.items(): t = t.replace(k, v)
    return t

def duration(p):
    r = subprocess.run([FF, '-i', str(p)], capture_output=True, text=True)
    m = re.search(r'Duration: (\d+):(\d+):([\d.]+)', r.stderr)
    return int(m[1]) * 3600 + int(m[2]) * 60 + float(m[3])

async def one(sc):
    mp3 = OUT / f"{sc['id']}.mp3"
    com = edge_tts.Communicate(say(sc['text']), voice, rate=S.get('rate', '+0%'), boundary='SentenceBoundary')
    sents = []
    with open(mp3, 'wb') as f:
        async for ch in com.stream():
            if ch['type'] == 'audio': f.write(ch['data'])
            elif 'Boundary' in ch['type']:
                sents.append({'start': ch['offset'] / 1e7, 'end': (ch['offset'] + ch['duration']) / 1e7, 'text': ch['text']})
    wav = OUT / f"{sc['id']}.wav"
    subprocess.run([FF, '-y', '-loglevel', 'error', '-i', str(mp3), '-ar', '48000', '-ac', '2', str(wav)], check=True)
    return sc['id'], {'dur': duration(wav), 'sentences': sents}

async def main():
    res = {}
    for sc in S['scenes']:
        k, v = await one(sc); res[k] = v
        print(k, round(v['dur'], 2), len(v['sentences']))
    (OUT / 'timing.json').write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding='utf-8')
    print('jami', round(sum(v['dur'] for v in res.values()), 1), 's')

asyncio.run(main())
