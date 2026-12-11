"""Yozilgan kadrlar, ovoz va subtitrlardan yakuniy MP4 videoni yig'adi.

Ishlatish: python build.py <ish papkasi> <natija.mp4>
"""
import json, re, shutil, subprocess, sys, wave
from pathlib import Path

import numpy as np
import imageio_ffmpeg

FF = imageio_ffmpeg.get_ffmpeg_exe()
ROOT = Path(__file__).resolve().parent.parent
W = Path(sys.argv[1])
OUT = Path(sys.argv[2])
FPS = 30
SR = 48000
FADE = 0.35

S = json.loads((ROOT / 'ssenariy.json').read_text(encoding='utf-8'))
TEXT = {s['id']: s['text'] for s in S['scenes']}
timing = json.loads((W / 'tts/timing.json').read_text(encoding='utf-8'))
cards = json.loads((W / 'cards/cards.json').read_text(encoding='utf-8'))
marks = {m['id']: m for m in json.loads((W / 'demo/marks.json').read_text(encoding='utf-8'))}
SEG = W / 'seg'
SEG.mkdir(exist_ok=True)


def run(args, cwd=None):
    r = subprocess.run([FF, '-y', '-hide_banner', '-loglevel', 'error', *args], cwd=cwd, capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stderr[-3000:])


def segment(frames_dir: Path, total: float, name: str, fade_in=True, fade_out=True):
    vf = [f'fps={FPS}', 'scale=1920:1080:flags=lanczos:in_range=pc:out_range=tv', 'format=yuv420p', f'tpad=stop_mode=clone:stop_duration=30']
    if fade_in:
        vf.append(f'fade=t=in:st=0:d={FADE}')
    if fade_out:
        vf.append(f'fade=t=out:st={total - FADE:.3f}:d={FADE}')
    out = SEG / f'{name}.mp4'
    run(['-f', 'concat', '-safe', '0', '-i', str(frames_dir / 'list.txt'), '-vf', ','.join(vf), '-t', f'{total:.3f}',
         '-c:v', 'libx264', '-preset', 'medium', '-crf', '17', '-r', str(FPS), '-an', str(out)])
    return out


# ---- 1) bo'laklar va vaqt chizig'i ----
order = ['c1', 'c2', 'c3', 'c4', 'c5', 'demo', 'm1', 'a1', 'o1']
timeline = []  # (bo'lak fayli, davomiylik)
voice = []  # (sahna id, global boshlanish vaqti)
t = 0.0
demo_ids = [k for k in TEXT if k.startswith('d') and k in marks]
for name in order:
    if name == 'demo':
        total = max(m['end'] for m in marks.values()) + 0.4
        f = segment(W / 'demo/frames', total, 'demo', fade_in=True, fade_out=True)
        for d in demo_ids:
            voice.append((d, t + marks[d]['start'] + 0.25))
    else:
        c = cards[name]
        total = c['total']
        f = segment(W / f'cards/{name}/frames', total, name)
        voice.append((name, t + c['pre']))
    timeline.append((f, total))
    print(f'{name:5s} {t:7.2f}s + {total:6.2f}s')
    t += total
TOTAL = t
print('jami', round(TOTAL, 1), 's')

# ---- 2) videoni ulash ----
lst = SEG / 'concat.txt'
lst.write_text(''.join(f"file '{f.as_posix()}'\n" for f, _ in timeline), encoding='utf-8')
run(['-f', 'concat', '-safe', '0', '-i', str(lst), '-c', 'copy', str(SEG / 'video.mp4')])

# ---- 3) ovoz: har sahna o'z vaqtiga qo'yiladi ----
mix = np.zeros((int((TOTAL + 1) * SR), 2), dtype=np.float32)
for sid, start in voice:
    with wave.open(str(W / f'tts/{sid}.wav')) as w:
        a = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).reshape(-1, 2).astype(np.float32) / 32768
    i = int(start * SR)
    mix[i:i + len(a)] += a[: len(mix) - i]
peak = np.abs(mix).max() or 1
mix = mix / peak * 0.89
with wave.open(str(SEG / 'voice.wav'), 'wb') as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((mix * 32767).astype(np.int16).tobytes())

# ---- 4) subtitrlar (ASS) ----
def sentences(sid):
    """Asl matnni gaplarga bo'lib, TTS gap vaqtlariga moslaydi."""
    tm = timing[sid]['sentences']
    orig = [x for x in re.split(r'(?<=[.!?])\s+', TEXT[sid].strip()) if x]
    if len(orig) != len(tm):
        # vaqtlar soni mos kelmasa — butun matn bitta blok
        return [(tm[0]['start'] if tm else 0, tm[-1]['end'] if tm else timing[sid]['dur'], TEXT[sid])]
    return [(x['start'], x['end'], o) for x, o in zip(tm, orig)]


def chunks(text, limit=74):
    """Uzun gapni ekranga sig'adigan bo'laklarga (vergul/tire bo'yicha) ajratadi."""
    if len(text) <= limit:
        return [text]
    parts = re.split(r'(?<=[,—:;])\s+', text)
    out, cur = [], ''
    for p in parts:
        if cur and len(cur) + 1 + len(p) > limit:
            out.append(cur); cur = p
        else:
            cur = f'{cur} {p}'.strip()
    if cur:
        out.append(cur)
    # hali ham uzun bo'laklarni so'z bo'yicha bo'lamiz
    res = []
    for c in out:
        while len(c) > limit + 12:
            cut = c.rfind(' ', 0, limit)
            res.append(c[:cut]); c = c[cut + 1:]
        res.append(c)
    return res


def ts(x):
    h = int(x // 3600); m = int(x % 3600 // 60); s = x % 60
    return f'{h}:{m:02d}:{s:05.2f}'


events = []
for sid, start in voice:
    for a, b, text in sentences(sid):
        parts = chunks(text)
        n = sum(len(p) for p in parts)
        cur = a
        for p in parts:
            d = (b - a) * len(p) / n
            events.append((start + cur, start + cur + d + 0.12, p))
            cur += d
# bir-birini qoplamasin
events.sort()
for i in range(len(events) - 1):
    if events[i][1] > events[i + 1][0]:
        events[i] = (events[i][0], events[i + 1][0] - 0.02, events[i][2])

ass = """[Script Info]
ScriptType: v4.00+
PlayResX: 1920
PlayResY: 1080
WrapStyle: 0
ScaledBorderAndShadow: yes

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Sub,Onest SemiBold,44,&H00FFFFFF,&H00FFFFFF,&H5A1A120F,&H5A1A120F,0,0,0,0,100,100,0,0,3,14,0,2,260,260,46,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
"""
for a, b, text in events:
    ass += f'Dialogue: 0,{ts(a)},{ts(b)},Sub,,0,0,0,,{{\\fad(120,120)}}{text}\n'
(SEG / 'subs.ass').write_text(ass, encoding='utf-8-sig')

fonts = SEG / 'fonts'
fonts.mkdir(exist_ok=True)
for f in (ROOT.parent / 'frontend/public/fonts').glob('*.ttf'):
    shutil.copy(f, fonts / f.name)

# ---- 5) yakuniy: subtitr + ovoz ----
OUT.parent.mkdir(parents=True, exist_ok=True)
run(['-i', 'video.mp4', '-i', 'voice.wav',
     '-vf', 'subtitles=subs.ass:fontsdir=fonts,format=yuv420p', '-color_range', 'tv', '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709',
     '-af', 'loudnorm=I=-16:TP=-1.5:LRA=11',
     '-map', '0:v', '-map', '1:a', '-c:v', 'libx264', '-preset', 'slow', '-crf', '18', '-pix_fmt', 'yuv420p',
     '-c:a', 'aac', '-b:a', '192k', '-ar', '48000', '-movflags', '+faststart', '-shortest', str(OUT.resolve())], cwd=SEG)
print('tayyor:', OUT)
