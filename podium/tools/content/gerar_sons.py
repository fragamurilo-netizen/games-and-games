#!/usr/bin/env python3
"""Sintetiza todos os sons e músicas do Podium (nada de gravação de terceiros).
Uso: python3 tools/content/gerar_sons.py  (precisa de numpy e ffmpeg)"""
import numpy as np, subprocess, os, sys, wave
from concurrent.futures import ThreadPoolExecutor
SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/sons')
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(4)
def T(d): return np.arange(int(SR * d)) / SR
def noise(d): return rng.standard_normal(int(SR * d))
def band(x, lo, hi, soft=0.3):
    F = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR) + 1e-9
    g = 1 / (1 + (lo / f) ** (2 / soft)) * 1 / (1 + (f / hi) ** (2 / soft))
    return np.fft.irfft(F * g, len(x))
def env(d, a, r, p=1.0):
    t = T(d); e = np.minimum(1, t / max(a, 1e-4)) * np.exp(-np.maximum(0, t - a) / r) ** p
    return e
def norm(x, v=0.9): return x / (np.abs(x).max() + 1e-9) * v
def loopfade(x, d):
    n = int(SR * d); y = x[:-n].copy(); w = np.linspace(0, 1, n)
    y[:n] = y[:n] * np.sqrt(w) + x[-n:] * np.sqrt(1 - w); return y
def save(name, x, q=4):
    x = np.clip(x, -1, 1); st = x.ndim == 2
    p = f'/tmp/_{name}.wav'
    with wave.open(p, 'wb') as w:
        w.setnchannels(2 if st else 1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', p, '-c:a', 'libvorbis', '-q:a', str(q), f'{OUT}/{name}.ogg'], check=True)
    os.remove(p)

# ---------------------------------------------------------------- vozes de multidão
def voice(d, f0, vow, glide=0.0, vib=5.0):
    t = T(d); f = f0 * (1 + glide * t / d) * (1 + 0.02 * np.sin(2 * np.pi * vib * t + rng.random() * 6))
    ph = 2 * np.pi * np.cumsum(f) / SR; x = np.zeros_like(t)
    for h in range(1, 16):
        fh = f0 * h
        g = sum(a * np.exp(-((fh - c) / w) ** 2) for c, w, a in vow)
        x += g * np.sin(ph * h + rng.random() * 6)
    return x
AH = [(750, 170, 1), (1200, 220, .7), (2600, 400, .25)]
OO = [(380, 120, 1), (850, 160, .45), (2300, 300, .08)]
EH = [(520, 140, 1), (1800, 300, .5), (2500, 400, .2)]
def crowd(d, n, vow, lo=110, hi=330, spread=0.7, glide=0.0, dur=(0.5, 1.6)):
    x = np.zeros(int(SR * (d + 2)))
    for _ in range(n):
        vd = rng.uniform(*dur); v = voice(vd, np.exp(rng.uniform(np.log(lo), np.log(hi))), vow[rng.integers(len(vow))], glide + rng.uniform(-.1, .1), rng.uniform(4, 7))
        v *= np.sin(np.pi * np.linspace(0, 1, len(v))) ** 0.6 * rng.uniform(.2, 1)
        s = int(SR * rng.uniform(0, max(0.05, d * spread))); x[s:s + len(v)] += v
    return x[:int(SR * d)]
def stereo(f, *a, **k): return np.stack([f(*a, **k), f(*a, **k)], 1)

def torcida():
    def ch():
        x = norm(crowd(13, 900, [AH, OO, EH], 100, 300, 0.92, dur=(.3, 1.2))) * .7 + norm(band(noise(13), 250, 1600)) * .45
        t = T(13); return loopfade(x * (1 + .12 * np.sin(2 * np.pi * t / 6.5)), 1.5)
    save('torcida', norm(np.stack([ch(), ch()], 1), .7))
def vibra():
    def ch():
        x = norm(crowd(4.2, 420, [AH, EH], 170, 520, .45, .12, (.8, 2.2))) + norm(band(noise(4.2), 900, 5000)) * .35
        return x * env(4.2, .18, 1.6)
    save('vibra', norm(np.stack([ch(), ch()], 1), .92))
def lamento():
    def ch(): return norm(crowd(2.4, 260, [OO], 130, 330, .12, -.28, (1.1, 1.8))) * env(2.4, .12, .9)
    save('lamento', norm(np.stack([ch(), ch()], 1), .8))
def palmas():
    def ch():
        x = np.zeros(int(SR * 4)); c = norm(band(noise(.03), 900, 4200) * env(.03, .001, .008))
        for _ in range(1500):
            s = int(SR * 3.7 * rng.random() ** 1.3); x[s:s + len(c)] += c * rng.uniform(.1, 1) * rng.choice([-1, 1])
        return x * env(4, .1, 1.7)
    save('palmas', norm(np.stack([ch(), ch()], 1), .8))
def ritmo():  # palmas ritmadas da torcida
    x = np.zeros((int(SR * 4), 2)); 
    for b in range(8):
        for _ in range(90):
            c = band(noise(.03), 900, 4000) * env(.03, .001, .008); s = int(SR * (b * .5 + abs(rng.normal(0, .02)))); 
            e = min(len(x), s + len(c)); x[s:e, rng.integers(2)] += c[:e - s] * rng.uniform(.3, 1)
    save('palmas_ritmo', norm(x, .8))

# ---------------------------------------------------------------- efeitos
def fx():
    J = {}
    t = T(.7); f = 2350 + 60 * np.sign(np.sin(2 * np.pi * 34 * t)); J['apito'] = (np.sin(2 * np.pi * np.cumsum(f) / SR) + .5 * band(noise(.7), 2000, 4500)) * np.minimum(1, t / .01) * np.minimum(1, (0.7 - t) / .04)
    J['tiro'] = (noise(.9) * env(.9, .0005, .03) * 1.4 + band(noise(.9), 60, 900) * env(.9, .001, .18) * 3)
    J['pistola'] = (noise(.35) * env(.35, .0005, .012) + band(noise(.35), 200, 1800) * env(.35, .001, .05) * 1.6)
    J['espingarda'] = (noise(1.2) * env(1.2, .0005, .03) + band(noise(1.2), 40, 700) * env(1.2, .001, .28) * 4)
    t = T(1.6); J['sino'] = sum(a * np.sin(2 * np.pi * 880 * r * t) * np.exp(-t / d) for r, a, d in [(1, 1, .7), (2.76, .6, .4), (5.4, .35, .2), (.5, .4, .9)])
    J['mergulho'] = band(noise(1.4), 180, 3500) * env(1.4, .02, .28) + band(noise(1.4), 60, 400) * env(1.4, .03, .16) * 2 + band(noise(1.4), 2500, 9000) * env(1.4, .12, .3) * .5
    J['mergulho_limpo'] = band(noise(.9), 120, 1200) * env(.9, .01, .09) * 1.4 + band(noise(.9), 1500, 6000) * env(.9, .03, .1) * .35
    J['bracada'] = band(noise(.5), 300, 3800) * env(.5, .05, .11)
    J['remada'] = band(noise(.7), 150, 1700) * env(.7, .06, .16) + np.sin(2 * np.pi * 95 * T(.7)) * env(.7, .004, .05) * .15
    J['passo'] = band(noise(.12), 120, 1500) * env(.12, .002, .02)
    J['chute'] = np.sin(2 * np.pi * np.cumsum(150 * np.exp(-T(.25) / .05) + 60) / SR) * env(.25, .001, .06) + band(noise(.25), 500, 3000) * env(.25, .0005, .012) * .8
    J['quique'] = np.sin(2 * np.pi * np.cumsum(120 * np.exp(-T(.3) / .04) + 85) / SR) * env(.3, .001, .07) + band(noise(.3), 300, 1500) * env(.3, .001, .015) * .5
    J['raquete'] = np.sin(2 * np.pi * 520 * T(.2)) * env(.2, .0005, .02) * .5 + band(noise(.2), 400, 2600) * env(.2, .0005, .018) + np.sin(2 * np.pi * 210 * T(.2)) * env(.2, .001, .04) * .7
    J['mesa'] = np.sin(2 * np.pi * 1250 * T(.09)) * env(.09, .0003, .012) + band(noise(.09), 1500, 5000) * env(.09, .0003, .004) * .5
    J['mesa2'] = np.sin(2 * np.pi * 980 * T(.09)) * env(.09, .0003, .013) + band(noise(.09), 1000, 4000) * env(.09, .0003, .004) * .5
    J['peteca'] = band(noise(.16), 900, 5000) * env(.16, .0005, .014) + np.sin(2 * np.pi * 330 * T(.16)) * env(.16, .001, .02) * .6
    J['soco'] = np.sin(2 * np.pi * np.cumsum(110 * np.exp(-T(.25) / .03) + 55) / SR) * env(.25, .001, .05) + band(noise(.25), 200, 1800) * env(.25, .0005, .022) * 1.1
    J['queda'] = np.sin(2 * np.pi * np.cumsum(70 * np.exp(-T(.6) / .05) + 42) / SR) * env(.6, .002, .13) * 1.2 + band(noise(.6), 90, 1100) * env(.6, .001, .06)
    J['arco'] = np.sin(2 * np.pi * np.cumsum(190 * np.exp(-T(.5) / .3)) / SR) * env(.5, .001, .1) + band(noise(.5), 700, 4500) * env(.5, .001, .05) * .7
    J['alvo'] = band(noise(.25), 150, 1300) * env(.25, .0005, .03) + np.sin(2 * np.pi * 130 * T(.25)) * env(.25, .001, .05)
    J['prato'] = band(noise(.4), 1800, 8000) * env(.4, .001, .06) * (1 + .6 * np.sign(np.sin(2 * np.pi * 57 * T(.4))))
    J['taco'] = np.sin(2 * np.pi * 780 * T(.3)) * env(.3, .0004, .03) + np.sin(2 * np.pi * 1640 * T(.3)) * env(.3, .0004, .018) * .6 + band(noise(.3), 600, 5000) * env(.3, .0004, .01)
    J['golfe'] = np.sin(2 * np.pi * 2100 * T(.4)) * env(.4, .0003, .05) * .5 + band(noise(.4), 1200, 7000) * env(.4, .0003, .012)
    t = T(1.1); J['ferro'] = sum(a * np.sin(2 * np.pi * fr * t) * np.exp(-t / d) for fr, a, d in [(210, .7, .15), (533, .6, .25), (1187, .4, .2), (1890, .25, .14), (2977, .15, .1)]) + np.sin(2 * np.pi * 52 * t) * np.exp(-t / .12) * 1.2 + band(noise(1.1), 100, 1500) * env(1.1, .001, .05)
    J['barra'] = sum(a * np.sin(2 * np.pi * fr * T(.5)) * np.exp(-T(.5) / d) for fr, a, d in [(140, 1, .12), (410, .5, .09), (930, .3, .05)])
    J['esgrima'] = sum(a * np.sin(2 * np.pi * fr * T(.5)) * np.exp(-T(.5) / d) for fr, a, d in [(2350, .7, .12), (3710, .6, .09), (5230, .4, .06), (1480, .3, .1)]) + noise(.5) * env(.5, .0003, .003)
    J['galope'] = sum(np.roll(np.pad(band(noise(.12), 70, 700) * env(.12, .002, .025), (0, int(SR * .4))), int(SR * s)) * a for s, a in [(0, .7), (.11, .8), (.22, 1)])
    J['rede'] = band(noise(.4), 1200, 6000) * env(.4, .04, .08)
    J['trave'] = sum(a * np.sin(2 * np.pi * fr * T(.8)) * np.exp(-T(.8) / d) for fr, a, d in [(310, 1, .2), (822, .6, .15), (1540, .3, .1)])
    J['trampolim'] = np.sin(2 * np.pi * np.cumsum(95 + 70 * np.sin(2 * np.pi * 9 * T(.6))) / SR) * env(.6, .003, .14) + band(noise(.6), 300, 1500) * env(.6, .002, .05) * .4
    J['skate_bate'] = band(noise(.25), 400, 4000) * env(.25, .0005, .025) + np.sin(2 * np.pi * 190 * T(.25)) * env(.25, .001, .035)
    J['corrimao'] = band(noise(.8), 1500, 7000) * np.minimum(1, T(.8) / .02) * np.minimum(1, (.8 - T(.8)) / .1) * .5 + np.sin(2 * np.pi * 1330 * T(.8)) * .12
    J['vento_passa'] = band(noise(.6), 300, 2400) * np.sin(np.pi * T(.6) / .6) ** 2
    J['bipe'] = np.sin(2 * np.pi * 880 * T(.14)) * np.minimum(1, (.14 - T(.14)) / .02)
    J['bipe_fino'] = np.sin(2 * np.pi * 1760 * T(.45)) * np.minimum(1, (.45 - T(.45)) / .05)
    J['buzina'] = sum(np.sign(np.sin(2 * np.pi * f * T(1.0))) for f in (233, 294, 349)) * np.minimum(1, T(1.0) / .02) * np.minimum(1, (1 - T(1.0)) / .1)
    J['buzina'] = band(J['buzina'], 150, 2500)
    def seq(ns, dn, tm=.09, w=.25):
        x = np.zeros(int(SR * (len(ns) * dn + w)))
        for i, n in enumerate(ns):
            tt = T(w); s = int(SR * i * dn); fq = 440 * 2 ** ((n - 69) / 12)
            x[s:s + len(tt)] += (np.sin(2 * np.pi * fq * tt) + .3 * np.sin(4 * np.pi * fq * tt) + .12 * np.sin(6 * np.pi * fq * tt)) * np.exp(-tt / tm) * np.minimum(1, tt / .003)
        return x
    J['ok'] = seq([76, 83], .055); J['perfeito'] = seq([76, 83, 88], .05, .12, .35); J['erro'] = seq([55, 50], .09, .08)
    J['ui_move'] = seq([81], .05, .025, .09) * .6; J['ui_ok'] = seq([74, 81], .05, .07); J['ui_volta'] = seq([74, 67], .05, .06)
    J['recorde'] = seq([72, 76, 79, 84, 88], .09, .3, .8)
    for k, v in J.items(): save(k, norm(v, .85))
    save('rola_skate', norm(loopfade(band(noise(3.4), 250, 3000) * (1 + .3 * np.sin(2 * np.pi * 23 * T(3.4))), .4), .6))
    save('vento', norm(loopfade(band(noise(7), 120, 900) * (1 + .4 * np.sin(2 * np.pi * T(7) / 3.5)), 1), .6))
    save('mar', norm(loopfade(band(noise(9), 90, 1600) * (.55 + .45 * np.sin(2 * np.pi * T(9) / 4.0) ** 2), 1), .6))
    save('corredeira', norm(loopfade(band(noise(6), 200, 4200), 1), .6))
    save('roda', norm(loopfade(band(noise(3.4), 400, 2500) * (.6 + .4 * np.sign(np.sin(2 * np.pi * 31 * T(3.4)))), .4), .5))

# ---------------------------------------------------------------- música
def freq(n): return 440 * 2 ** ((n - 69) / 12)
def lp(x, c): return band(x, 5, c, .6)
class Mix:
    def __init__(s, bars, bpm, beats=4): s.b = 60 / bpm; s.L = int(SR * bars * beats * s.b); s.x = np.zeros((s.L + SR * 4, 2)); s.beats = beats
    def add(s, beat, y, pan=0., g=1.):
        i = int(SR * beat * s.b); j = min(len(s.x), i + len(y)); y = y[:j - i]
        s.x[i:j, 0] += y * g * np.sqrt(.5 - pan / 2); s.x[i:j, 1] += y * g * np.sqrt(.5 + pan / 2)
    def done(s, wrap=True):
        y = s.x[:s.L].copy()
        if wrap: t = s.x[s.L:]; n = min(len(t), s.L); y[:n] += t[:n]
        else: y = s.x
        # sala: ecos curtos espalhados
        w = y.copy()
        for d, g in [(.031, .22), (.053, .18), (.089, .14), (.137, .1), (.211, .07)]:
            w += np.roll(y[:, ::-1], int(SR * d), 0) * g
        return norm(np.tanh(norm(w, 1.0) * 1.7), .86)
def brass(n, d, v=1.):
    dd = d + .15; t = T(dd); f = freq(n) * (1 + .004 * np.sin(2 * np.pi * 5.2 * t) * np.minimum(1, t / .4)); ph = 2 * np.pi * np.cumsum(f) / SR
    br = np.minimum(1, t / .07) * (0.6 + .4 * np.exp(-t / .5)); x = np.zeros_like(t)
    for h in range(1, 13): x += np.sin(ph * h) / h * np.exp(-h * (1.25 - br) * .42)
    return x * np.minimum(1, t / .025) * np.where(t < d, 1, np.exp(-(t - d) / .04)) * v * .5
def strings(n, d, v=1.):
    dd = d + .5; t = T(dd); x = np.zeros_like(t)
    for k in range(4):
        f = freq(n) * (1 + rng.uniform(-.003, .003) + .003 * np.sin(2 * np.pi * rng.uniform(4.6, 5.8) * t + rng.random() * 6)); ph = 2 * np.pi * np.cumsum(f) / SR + rng.random() * 6
        for h in range(1, 9): x += np.sin(ph * h) / h ** 1.35
    return x * np.minimum(1, t / .12) * np.where(t < d, 1, np.exp(-(t - d) / .16)) * v * .12
def bass(n, d, v=1.):
    t = T(d + .1); x = sum(np.sin(2 * np.pi * freq(n) * h * t) / h for h in (1, 2, 3, 4)); return x * np.minimum(1, t / .006) * np.exp(-t / (d * 1.1)) * np.where(t < d, 1, np.exp(-(t - d) / .02)) * v * .55
def pluck(n, d, v=1.):
    t = T(d + .5); x = sum(np.sin(2 * np.pi * freq(n) * h * t) * np.exp(-t * (3 + h * 2.2)) / h for h in range(1, 7)); return x * np.minimum(1, t / .003) * v * .5
def bell(n, d, v=1.):
    t = T(d + .8); f = freq(n); return (np.sin(2 * np.pi * f * t + 1.6 * np.exp(-t / .2) * np.sin(2 * np.pi * f * 3.5 * t)) * np.exp(-t / .5)) * v * .4
def kick(v=1.): t = T(.32); return np.sin(2 * np.pi * np.cumsum(115 * np.exp(-t / .035) + 46) / SR) * np.exp(-t / .11) * v
def timp(n, v=1.): t = T(1.4); f = freq(n); return (np.sin(2 * np.pi * np.cumsum(f * (1 + .06 * np.exp(-t / .05))) / SR) + .4 * np.sin(2 * np.pi * f * 1.5 * t) * np.exp(-t / .3)) * np.exp(-t / .5) * v + lp(noise(1.4), 600) * np.exp(-t / .03) * v * .8
def snare(v=1.): t = T(.24); return (band(noise(.24), 900, 7500) * np.exp(-t / .055) + np.sin(2 * np.pi * 190 * t) * np.exp(-t / .04) * .5) * v * .7
def hat(v=1., d=.03): return band(noise(.12), 6500, 14000) * np.exp(-T(.12) / d) * v * .55
def clap(v=1.): t = T(.25); return band(noise(.25), 900, 4500) * (np.exp(-t / .07) + 1.2 * np.exp(-np.abs(t - .012) / .003)) * v * .5
def crash(v=1.): return band(noise(2.6), 3000, 12000) * np.exp(-T(2.6) / .7) * v * .5
def shaker(v=1.): return band(noise(.09), 4500, 11000) * np.sin(np.pi * np.linspace(0, 1, int(SR * .09))) * v * .4
def surdo(v=1., hi=False): t = T(.55); b = 88 if hi else 62; return np.sin(2 * np.pi * np.cumsum(b * (1 + .5 * np.exp(-t / .03))) / SR) * np.exp(-t / .17) * v
def chord(m, beat, d, ns, fn, g, pans=(-.4, -.1, .2, .45)):
    for i, n in enumerate(ns): m.add(beat, fn(n, d * m.b), pans[i % 4], g)

def tema():
    # tema do menu: sinfônico com batida, melodia original em Ré maior
    m = Mix(24, 116)
    prog = [[50, 57, 62, 66], [47, 54, 62, 66], [43, 55, 59, 62], [45, 57, 61, 64], [50, 57, 62, 66], [42, 54, 57, 61], [43, 55, 59, 62], [45, 57, 61, 64]]
    mel = [[(0, 1.5, 74), (1.5, .5, 73), (2, 1, 74), (3, 1, 78)], [(0, 2, 76), (2, 1, 74), (3, 1, 71)], [(0, 1.5, 71), (1.5, .5, 74), (2, 1, 79), (3, 1, 78)], [(0, 3, 76), (3, .5, 73), (3.5, .5, 74)],
           [(0, 1.5, 78), (1.5, .5, 76), (2, 1, 78), (3, 1, 81)], [(0, 2, 81), (2, 1, 78), (3, 1, 73)], [(0, 1.5, 74), (1.5, .5, 76), (2, 1, 78), (3, 1, 79)], [(0, 2, 76), (2, 2, 81)]]
    for bar in range(24):
        c = prog[bar % 8]; b0 = bar * 4; sec = bar // 8
        chord(m, b0, 4, [n + 12 for n in c], strings, .5)
        for k in range(8): m.add(b0 + k * .5, bass(c[0] - 12, .5 * m.b, .9 if k % 2 == 0 else .55), 0, .8)
        for k in range(16): m.add(b0 + k * .25, pluck(c[(k * 3) % 4] + (24 if k % 4 else 12), .2, .5 if k % 2 else .8), .5 * np.sin(k), .22 if sec != 1 else .35)
        if sec != 1:
            for s, d, n in mel[bar % 8]:
                m.add(b0 + s, brass(n, d * m.b * .95), -.15, .55); m.add(b0 + s, brass(n - 12, d * m.b * .95), .2, .3)
                if sec == 2: m.add(b0 + s, bell(n + 12, d * m.b), .4, .25)
        else:
            for s, d, n in mel[bar % 8]: m.add(b0 + s, strings(n, d * m.b), .1, 1.0)
            if bar % 2 == 1: m.add(b0 + 3, timp(38, .5), 0, .6)
        for q in range(4):
            if sec != 1 or bar >= 12: m.add(b0 + q, kick(.95), 0, .8)
            if q in (1, 3): m.add(b0 + q, clap(1.), 0, .55); m.add(b0 + q, snare(.7), 0, .4)
            for e in range(4): m.add(b0 + q + e * .25, shaker(.9 if e == 2 else .45), .3, .5)
        if bar % 8 == 0: m.add(b0, crash(), -.2, .5); m.add(b0, timp(38), 0, .8)
        if bar % 8 == 7:
            for k in range(8): m.add(b0 + 2 + k * .25, snare(.3 + k * .09), 0, .6)
    save('tema', m.done(), 5)
def fanfarra():
    m = Mix(6, 96)
    L = [(0, .75, 67), (.75, .25, 67), (1, 1, 72), (2, 1, 76), (3, 1.5, 79), (4.5, .5, 76), (5, 3, 79), (8, .75, 77), (8.75, .25, 77), (9, 1, 81), (10, 1, 79), (11, 1, 76), (12, 1.5, 74), (13.5, .5, 76), (14, 2, 79), (16, 6, 84)]
    H = [(0, 4, [48, 55, 64]), (4, 4, [48, 60, 64]), (8, 4, [53, 57, 65]), (12, 4, [43, 59, 67]), (16, 6, [48, 60, 67, 76])]
    for s, d, n in L: m.add(s, brass(n, d * m.b * .92, 1.), 0, .7); m.add(s, brass(n - 12, d * m.b * .92), .3, .4)
    for s, d, c in H: chord(m, s, d, c, brass, .3); chord(m, s, d, [n + 12 for n in c], strings, .5)
    for s in (0, 1, 3, 4, 5, 8, 9, 12, 14, 15, 15.5, 16): m.add(s, timp(36 if s < 12 else 43, .9), 0, .6)
    for k in range(16): m.add(12 + k * .25, snare(.15 + k * .045), 0, .5)
    m.add(16, crash(1.), 0, .8); m.add(4.99, crash(.7), 0, .5)
    save('fanfarra', m.done(False)[:int(SR * 16)], 5)
def tensao():
    m = Mix(8, 126)
    for bar in range(8):
        r = [38, 38, 41, 36][bar // 2]; b = bar * 4
        for k in range(16): m.add(b + k * .25, bass(r - (0 if k % 4 else 12) , .22 * m.b, .9 if k % 4 == 0 else .45), 0, .7)
        chord(m, b, 4, [r + 12, r + 19, r + 24, r + 27], strings, .45)
        for q in range(4):
            m.add(b + q, kick(), 0, .9)
            for e in (1, 2, 3): m.add(b + q + e * .25, hat(.6 if e != 2 else 1.), .25, .4)
        m.add(b + 1, snare(), 0, .5); m.add(b + 3, snare(), 0, .5)
        for k, n in enumerate([r + 36, r + 39, r + 43, r + 39] * 2): m.add(b + k * .5 + .25, pluck(n, .2, .8), -.4 + .1 * k, .35)
        if bar in (0, 4): m.add(b, timp(38), 0, .8)
    save('tensao', m.done(), 4)
def samba():
    # batucada para esportes de praia e skate
    m = Mix(8, 104); tam = [1, 0, 1, 0, 1, 1, 0, 1, 0, 1, 1, 0, 1, 0, 1, 0]
    P = [[45, 60, 64, 67, 71], [38, 57, 60, 65, 69], [43, 59, 62, 65, 69], [48, 59, 64, 67, 71]]
    ML = [[(0, .75, 76), (1, .5, 79), (1.75, .75, 78), (2.75, 1, 76)], [(0, .75, 74), (1, .5, 77), (1.75, 2, 76)], [(0, .75, 74), (1, .5, 71), (1.75, .75, 74), (2.75, 1, 77)], [(0, 2.5, 76), (3, .5, 74), (3.5, .5, 72)]]
    for bar in range(8):
        b = bar * 4; c = P[bar % 4]
        for q in range(4): m.add(b + q, surdo(1. if q % 2 else .5, q % 2 == 0), 0, 1.)
        for k in range(16):
            m.add(b + k * .25, shaker(.9 if k % 4 in (0, 3) else .4), .4, .8)
            if tam[k]: m.add(b + k * .25, band(noise(.05), 1800, 6000) * np.exp(-T(.05) / .008), -.4, .5)
            if tam[(k + 3) % 16]: chord(m, b + k * .25, .2, c[1:], pluck, .3)
        for k in (0, 1.5, 2, 3.5): m.add(b + k, bass(c[0] - 12 if k in (0, 1.5) else c[0] - 5, .5 * m.b), 0, .8)
        for s, d, n in ML[bar % 4]: m.add(b + s, bell(n + (12 if bar > 3 else 0), d * m.b), .2, .6)
    save('samba', m.done(), 4)
def valsa():
    # música das apresentações (ginástica, nado artístico)
    m = Mix(24, 138, 3); P = [[45, 57, 60, 64], [41, 57, 60, 65], [48, 55, 60, 64], [43, 55, 59, 62], [50, 57, 62, 65], [45, 57, 60, 64], [40, 56, 59, 64], [45, 57, 60, 64]]
    ML = [[(0, 2, 76), (2, 1, 72)], [(0, 1, 69), (1, 1, 72), (2, 1, 77)], [(0, 2, 76), (2, 1, 79)], [(0, 3, 74)], [(0, 1, 77), (1, 1, 76), (2, 1, 74)], [(0, 2, 72), (2, 1, 76)], [(0, 1, 74), (1, 1, 71), (2, 1, 68)], [(0, 3, 69)]]
    for bar in range(24):
        b = bar * 3; c = P[bar % 8]; m.add(b, bass(c[0] - 12, m.b), 0, .7)
        for q in (1, 2): chord(m, b + q, .5, c[1:], pluck, .4)
        chord(m, b, 3, [n + 12 for n in c[1:]], strings, .35 + .2 * (bar // 8))
        for s, d, n in ML[bar % 8]:
            m.add(b + s, strings(n + (12 if bar >= 16 else 0), d * m.b), -.1, 1.2)
            if bar >= 8: m.add(b + s, bell(n + 12, d * m.b), .3, .4)
        if bar >= 8: m.add(b, kick(.6), 0, .6); [m.add(b + q, hat(.7), .2, .4) for q in (1, 2)]
        if bar % 8 == 0: m.add(b, timp(33 + 12, .7), 0, .6)
    save('valsa', m.done(), 4)
if __name__ == '__main__':
    only = sys.argv[1:]
    J = [torcida, vibra, lamento, palmas, ritmo, fx, tema, fanfarra, tensao, samba, valsa]
    for f in J:
        if not only or f.__name__ in only: f(); print(f.__name__, flush=True)
