#!/usr/bin/env python3
"""Efeitos sonoros do jogo, todos sintetizados aqui (mar, tubo, prancha, chuva, torcida, interface).
Uso: efeitos.py SAIDA [nome ...]   Precisa de numpy, scipy e ffmpeg com libvorbis."""
import sys, os, subprocess, numpy as np
from scipy.signal import butter, sosfilt, sosfiltfilt, fftconvolve, lfilter
R = 44100; rng = np.random.default_rng(7)
def n(s): return int(s * R)
def ruido(s, cor=0.0, ch=2):
    m = n(s); X = np.fft.rfft(rng.normal(size=(ch, m)), axis=1); f = np.fft.rfftfreq(m, 1 / R); f[0] = f[1]
    y = np.fft.irfft(X * f ** (-cor / 2), m, axis=1); return y / (np.abs(y).max(1, keepdims=True) + 1e-9)
def bp(x, a, b, o=2): return sosfilt(butter(o, [a, min(b, R * .49)], 'band', fs=R, output='sos'), x)
def lp(x, a, o=2): return sosfilt(butter(o, a, 'low', fs=R, output='sos'), x)
def hp(x, a, o=2): return sosfilt(butter(o, a, 'high', fs=R, output='sos'), x)
def env(m, pts):
    t = np.arange(m) / R; return np.interp(t, [p[0] for p in pts], [p[1] for p in pts])
def lento(m, hz, a=0, b=1):
    k = max(int(m / R * hz) + 4, 6); p = rng.random(k); x = np.linspace(0, k - 1, m); i = x.astype(int).clip(0, k - 2); f = x - i; f = f * f * (3 - 2 * f)
    return a + (b - a) * (p[i] * (1 - f) + p[i + 1] * f)
def laco(x, s=1.5):
    k = n(s); w = np.linspace(0, 1, k); y = x[..., :-k].copy(); y[..., :k] = y[..., :k] * np.sqrt(w) + x[..., -k:] * np.sqrt(1 - w); return y
def var_lp(x, fc):
    """passa-baixa de um polo com corte variando no tempo (por blocos)"""
    y = np.empty_like(x); B = 256
    for c in range(x.shape[0]):
        z = np.zeros(1)
        for i in range(0, x.shape[1], B):
            a = np.exp(-2 * np.pi * fc[min(i, len(fc) - 1)] / R); y[c, i:i + B], z = lfilter([1 - a], [1, -a], x[c, i:i + B], zi=z)
    return y
def sala(x, s=1.2, brilho=5000, q=.25):
    m = n(s); ir = np.stack([lp(rng.normal(size=m), brilho) * np.exp(-np.arange(m) / R * 6.9 / s) for _ in range(2)]); ir /= np.sqrt((ir ** 2).sum(1, keepdims=True))
    x = np.atleast_2d(x); x = np.vstack([x, x]) if x.shape[0] == 1 else x
    w = np.stack([fftconvolve(x[c], ir[c]) for c in range(2)]); y = np.zeros_like(w); y[:, :x.shape[1]] = x; return y * (1 - q) + w * q
def bolhas(s, taxa, f0=(400, 2600), amp=1.0, ch=2, dens=None):
    """gotas e bolhas: senoides curtas que sobem de tom, como bolha de verdade ressoando"""
    m = n(s); y = np.zeros((ch, m + n(.2)))
    for _ in range(int(taxa * s)):
        f = np.exp(rng.uniform(np.log(f0[0]), np.log(f0[1]))); d = rng.uniform(.006, .05) * (900 / f) ** .5; k = min(n(d * 4), n(.19)); i = rng.integers(0, m)
        if dens is not None and rng.random() > dens[i]: continue
        t = np.arange(k) / R; g = np.sin(2 * np.pi * f * t * (1 + t * rng.uniform(0, 6))) * np.exp(-t / d) * rng.uniform(.2, 1) ** 2 * np.minimum(t * 3000, 1)
        p = rng.random(); y[0, i:i + k] += g * (1 - p) ** .5
        if ch > 1: y[1, i:i + k] += g * p ** .5
    return y[:, :m] * amp
def sat(x, k=1.5): return np.tanh(x * k) / np.tanh(k)
S = {}
def som(nome, pico=.9, q=5):
    def d(f): S[nome] = (f, pico, q); return f
    return d

@som('mar', .8)
def mar():
    s = 26; m = n(s + 2); base = ruido(s + 2, 1.7); m_ = lento(m, .16, .35, 1); a = bp(base, 45, 420) * 1.6 * m_
    for k in range(5):      # arrebentação ao longe, uma por vez
        c = rng.uniform(0, s - 7); e = env(m, [(0, 0), (c, 0), (c + rng.uniform(1.2, 2.4), 1), (c + 6.5, .12), (c + 9, 0), (s + 9, 0)]); pan = rng.uniform(.25, .75)
        w = bp(ruido(s + 2, 1.1), 120, 2600) * e * .9; a += w * np.array([[1 - pan], [pan]]) * 1.6
    a += hp(ruido(s + 2, .6), 2500) * .035 * m_; return laco(a, 2)
def quebra(t):
    s = 7.5; m = n(s); T = np.arange(m) / R
    baque = np.sin(2 * np.pi * np.cumsum(38 + 30 * np.exp(-T * 9)) / R) * np.exp(-T * 3.2) * env(m, [(0, 0), (.03, 1), (9, 1)])
    tr = lp(ruido(s, 1.9), 160) * env(m, [(0, 0), (.05, 1), (.6, .8), (2.4, .28), (7, 0)]) * 1.7
    corpo = var_lp(hp(ruido(s, .7), 90), env(m, [(0, 500), (.12, 6500), (.9, 3600), (3, 1500), (7, 500)])) * env(m, [(0, 0), (.02, .5), (.10, 1), (.7, .75), (2.5, .34), (7.4, 0)]) * lento(m, 14, .72, 1.0) * 2.6
    ch = hp(ruido(s, .2), 3200) * env(m, [(0, 0), (.08, .8), (.5, .55), (2.5, .22), (7.4, 0)]) * .28
    dens = env(m, [(0, .1), (.5, 1), (3, .6), (7, 0)]); b = bolhas(s, 900, (300, 3800), .20, dens=dens)
    return sala(sat(baque * .9 + tr + corpo + ch + b, 1.3) * (1 + .1 * t), 1.6, 4200, .16)[:, :m]
for i in range(3): S[f'quebra{i+1}'] = ((lambda t=i: quebra(t)), .95, 5)
@som('espumeiro', .85)
def espumeiro():
    s = 9; m = n(s + 1); a = bp(ruido(s + 1, 1.0), 70, 1800) * lento(m, 9, .55, 1) * 1.5 + bp(ruido(s + 1, .35), 1800, 9000) * lento(m, 17, .5, 1) * .45
    return laco(sat(a + lp(ruido(s + 1, 2), 110) * .8 + bolhas(s + 1, 1500, (350, 4200), .22), 1.4), 1)
@som('tubo', .85)
def tubo():
    # dentro do cilindro: ronco grave, eco curto de paredes de água, chiado do lábio
    s = 8; m = n(s + 1); x = ruido(s + 1, 1.3); y = np.zeros_like(x)
    for f, g, q in [(62, 1.0, 6), (118, .8, 8), (190, .5, 9), (310, .33, 9), (520, .2, 8)]:
        y += bp(x, f * (1 - 1 / q), f * (1 + 1 / q)) * g * 5 * lento(m, 5, .6, 1)
    d = n(.0135); c = x * .4 + np.roll(x, d, 1) * .3 - np.roll(x, 2 * d, 1) * .2
    y += bp(c, 300, 3400) * lento(m, 8, .5, 1) * .9 + hp(ruido(s + 1, .3), 3000) * .10
    return laco(sat(sala(y, .7, 2600, .3)[:, :m], 1.3), 1)
@som('prancha', .8)
def prancha():
    s = 6; m = n(s + 1); a = bp(ruido(s + 1, .8), 500, 6500) * lento(m, 24, .6, 1) + bp(ruido(s + 1, 1.2), 120, 600) * lento(m, 30, .3, 1) * .8
    t = np.arange(m) / R; bate = np.zeros(m)
    for k in np.cumsum(rng.uniform(.05, .16, 80)):
        i = n(k)
        if i < m - 2000: bate[i:i + 2000] += np.sin(2 * np.pi * 150 * t[:2000]) * np.exp(-t[:2000] * 70) * rng.uniform(.2, 1)
    return laco(a + bate * .25 + bolhas(s + 1, 500, (900, 5200), .10), 1)
def borda(t):
    s = 1.5; m = n(s); e = env(m, [(0, 0), (.05 + .02 * t, .7), (.20, 1), (.55, .45), (1.45, 0)])
    a = var_lp(hp(ruido(s, .25), 350), env(m, [(0, 1500), (.18, 9500), (.7, 4200), (1.5, 1800)])) * e * 1.3 + bp(ruido(s, 1), 120, 500) * e * .5
    return a + bolhas(s, 2200, (900, 6000), .16, dens=env(m, [(0, 0), (.25, .5), (.6, 1), (1.5, 0)]))
for i in range(4): S[f'borda{i+1}'] = ((lambda t=i: borda(t)), .85, 4)
@som('vento', .7)
def vento():
    s = 11; m = n(s + 1.5); x = ruido(s + 1.5, 1.0); y = np.zeros_like(x)
    for f in (180, 330, 610, 1100): y += bp(x, f * .8, f * 1.25) * lento(m, .7, 0, 1) ** 1.5 * (300 / f) ** .4
    return laco(y * 2 + lp(ruido(s + 1.5, 1.8), 120) * .5, 1.5)
def remada(t):
    s = .9; m = n(s); a = bp(ruido(s, .8), 250 + 60 * t, 2800) * env(m, [(0, 0), (.03, .8), (.12, .5), (.35, .28), (.85, 0)]) * .9
    return a + bolhas(s, 260, (300, 1700), .7, dens=env(m, [(0, .7), (.15, 1), (.5, .5), (.9, 0)]))
for i in range(4): S[f'remada{i+1}'] = ((lambda t=i: remada(t)), .7, 4)
def queda(t):
    s = 3.2; m = n(s); T = np.arange(m) / R; b = np.sin(2 * np.pi * np.cumsum(60 + 70 * np.exp(-T * 16)) / R) * np.exp(-T * 9)
    a = var_lp(ruido(s, .6), env(m, [(0, 7500), (.10, 5000), (.5, 1200), (3, 350)])) * env(m, [(0, 0), (.008, 1), (.16, .8), (.8, .3), (3.1, 0)]) * 1.8
    return sat(b * .9 + a + bolhas(s, 700, (160, 1300), .55, dens=env(m, [(0, .3), (.4, 1), (2, .4), (3, 0)])), 1.4)
for i in range(3): S[f'queda{i+1}'] = ((lambda t=i: queda(t)), .95, 4)
@som('mergulho', .8, 4)
def mergulho():
    s = 1.8; m = n(s); a = bp(ruido(s, .7), 200, 5000) * env(m, [(0, 0), (.01, 1), (.10, .5), (.4, .1), (1.8, 0)]); return a + bolhas(s, 420, (180, 900), .7, dens=env(m, [(0, .4), (.3, 1), (1.7, 0)]))
@som('emerge', .8, 4)
def emerge():
    s = 1.6; m = n(s); return bp(ruido(s, .5), 500, 7500) * env(m, [(0, 0), (.06, 1), (.25, .5), (1.6, 0)]) * .8 + bolhas(s, 700, (900, 4500), .35, dens=env(m, [(0, .2), (.3, 1), (1.5, .1)]))
@som('sub', .8)
def sub():
    s = 12; m = n(s + 1.5); a = lp(ruido(s + 1.5, 2.0), 180) * lento(m, .5, .5, 1) * 1.3 + bp(ruido(s + 1.5, 1.4), 200, 700) * lento(m, 1.2, 0, 1) ** 2 * .4
    a += bolhas(s + 1.5, 34, (140, 620), .5) + hp(bolhas(s + 1.5, 120, (2500, 6000), .03), 2000); return laco(a, 1.5)
@som('chuva', .75)
def chuva():
    s = 9; a = bp(ruido(s + 1, .35), 900, 12000) * .55 + bp(ruido(s + 1, 1), 200, 900) * .3 + bolhas(s + 1, 900, (1400, 7000), .28); return laco(a, 1)
def trovao(t):
    s = 9; m = n(s); a = np.zeros((2, m))
    for k in range(9):
        c = abs(rng.normal(0, .8)) + (.0 if k == 0 else .15); e = env(m, [(0, 0), (c, 0), (c + .03 + .1 * t, 1), (c + 1.0, .35), (c + 3.5, .05), (12, 0)]); a += var_lp(ruido(s, 1.6), env(m, [(0, 100), (c, 2400 - 1500 * t), (c + .5, 420), (c + 4, 110), (12, 80)])) * e * rng.uniform(.4, 1) * np.array([[rng.random()], [rng.random()]]) * 2
    return sala(sat(a, 1.6), 3, 900, .4)[:, :m]
S['trovao1'] = ((lambda: trovao(0)), .95, 4); S['trovao2'] = ((lambda: trovao(1)), .85, 4)
@som('gaivota', .5, 4)
def gaivota():
    y = np.zeros(n(3.4)); c = .1
    for k in range(5):
        d = rng.uniform(.22, .42); t = np.arange(n(d)) / R; f = 1150 + 500 * np.sin(np.pi * t / d) ** .7 - 450 * (t / d) ** 2 + 18 * np.sin(2 * np.pi * 28 * t); ph = 2 * np.pi * np.cumsum(f) / R
        g = sum(np.sin(ph * h) * a for h, a in [(1, .5), (2, 1), (3, .55), (4, .3), (5, .15)]) * np.sin(np.pi * t / d) ** .6 * (1 + .3 * rng.normal(size=len(t)) * .3); i = n(c); y[i:i + len(g)] += g * (1 - k * .12); c += d + rng.uniform(.04, .16)
    return sala(bp(y, 700, 7000), 1.8, 4000, .35)
def voz(d, f0, vog, forca, ar=.12):
    """uma garganta: pulso glotal com vibrado e formantes de vogal"""
    m = n(d); t = np.arange(m) / R; f = f0 * (1 + .012 * np.sin(2 * np.pi * rng.uniform(4.5, 6.5) * t + rng.random() * 6)) * np.interp(t, [0, d * .2, d * .7, d], [.86, 1.06, 1.0, .84]); ph = np.cumsum(f) / R % 1
    g = np.where(ph < .6, np.sin(np.pi * ph / .6) ** 2, 0); g = np.diff(g, prepend=0) * 9 + rng.normal(size=m) * ar; y = np.zeros(m)
    for (fc, a) in zip(vog, (1, .7, .35, .2)): y += bp(g, fc * .92, fc * 1.08, 1) * a
    return y * np.sin(np.pi * np.clip(t / d, 0, 1)) ** .5 * forca
VOG = [(730, 1190, 2540, 3300), (560, 900, 2500, 3200), (520, 1840, 2480, 3400), (400, 820, 2400, 3100)]
def torcida(s, gente, subida, fic=1.0, palma=0):
    m = n(s); y = np.zeros((2, m + n(3)))
    for _ in range(gente):
        d = rng.uniform(.5, 2.6) * fic; c = abs(rng.normal(subida, .35)); fem = rng.random() < .45; v = voz(d, rng.uniform(260, 460) if fem else rng.uniform(150, 290), np.array(VOG[rng.integers(0, 4)]) * (1.14 if fem else 1), rng.uniform(.2, 1), .25); i = n(min(c, s - .1)); p = rng.random(); k = min(len(v), y.shape[1] - i); y[0, i:i + k] += v[:k] * (1 - p); y[1, i:i + k] += v[:k] * p
    for _ in range(gente // 9):       # assobios
        d = rng.uniform(.3, .9); t = np.arange(n(d)) / R; f = rng.uniform(1700, 2700) * (1 + .25 * np.sin(np.pi * t / d)); i = n(rng.uniform(.2, s * .7)); p = rng.random(); w = np.sin(2 * np.pi * np.cumsum(f) / R) * np.sin(np.pi * t / d) * .10; k = min(len(w), y.shape[1] - i); y[0, i:i + k] += w[:k] * (1 - p); y[1, i:i + k] += w[:k] * p
    if palma: y += palmas(s + 3, palma)[:, :y.shape[1]]
    y = y[:, :m] * env(m, [(0, .6), (subida + .5, 1), (s * .6, .7), (s, 0)]); return sala(y, 1.1, 5200, .22)[:, :m]
def palmas(s, taxa):
    m = n(s); y = np.zeros((2, m + 3000)); e = env(m, [(0, 0), (.5, 1), (s * .6, .8), (s, 0)])
    for _ in range(int(taxa * s)):
        i = rng.integers(0, m)
        if rng.random() > e[i]: continue
        k = 1400; t = np.arange(k) / R; fc = rng.uniform(900, 2300); w = bp(rng.normal(size=k), fc * .7, fc * 1.5, 1) * np.exp(-t * rng.uniform(150, 320)) * rng.uniform(.2, 1); p = rng.random(); y[0, i:i + k] += w * (1 - p); y[1, i:i + k] += w * p
    return y[:, :m] * .5
S['torcida1'] = ((lambda: torcida(4.2, 90, .35, 1, 90)), .9, 4); S['torcida2'] = ((lambda: torcida(5.5, 150, .5, 1.25, 160)), .95, 4); S['torcida3'] = ((lambda: torcida(3.0, 50, .2, .8)), .8, 4)
S['aplauso'] = ((lambda: palmas(5, 170)), .7, 4)
@som('uuu', .75, 4)
def uuu():
    global VOG; v = VOG; VOG = [(350, 800, 2300, 3100), (420, 780, 2350, 3100)] * 2; y = torcida(2.6, 60, .15, .8); VOG = v; return y
@som('praia', .5)
def praia():
    s = 16; m = n(s + 1.5); y = np.zeros((2, m + n(3)))
    for _ in range(170):
        v = voz(rng.uniform(.12, .4), rng.uniform(120, 330), VOG[rng.integers(0, 4)], rng.uniform(.1, .7), .3); i = rng.integers(0, m); p = rng.random(); y[0, i:i + len(v)] += v * (1 - p); y[1, i:i + len(v)] += v * p
    return laco(lp(sala(y, 1.4, 2500, .5), 2600)[:, :m], 1.5)
@som('sirene', .9, 4)
def sirene():
    s = 3.2; m = n(s); t = np.arange(m) / R; y = np.zeros(m)
    for f in (277, 349, 415): y += sum(np.sin(2 * np.pi * f * h * t * (1 + .0006 * np.sin(2 * np.pi * 5 * t))) / h ** .8 for h in range(1, 14))
    return sala(sat(y * .3, 2) * env(m, [(0, 0), (.05, 1), (2.6, 1), (2.75, 0), (9, 0)]), 2.2, 3500, .3)[:, :n(3.2)]
def passo(t):
    s = .32; m = n(s); return bp(ruido(s, .4), 700 + 150 * t, 6000) * env(m, [(0, 0), (.015, .7), (.05, .35), (.09, .8), (.30, 0)]) * lento(m, 180, .2, 1) + lp(ruido(s, 1.5), 160) * env(m, [(0, 0), (.01, 1), (.07, 0), (1, 0)]) * .5
for i in range(4): S[f'passo{i+1}'] = ((lambda t=i: passo(t)), .5, 3)
def passo_agua(t): return remada(t)[:, :n(.5)] * env(n(.5), [(0, 1), (.4, .6), (.5, 0)])
for i in range(2): S[f'passo_agua{i+1}'] = ((lambda t=i: passo_agua(t)), .6, 3)
@som('impacto', .95, 4)
def impacto():
    s = .7; m = n(s); t = np.arange(m) / R; return sat((np.sin(2 * np.pi * np.cumsum(55 + 110 * np.exp(-t * 40)) / R) * np.exp(-t * 13) * 1.3 + bp(ruido(s, .8), 200, 2400) * np.exp(-t * 32)), 2)
@som('estala', .9, 4)
def estala():
    s = 1.0; m = n(s); t = np.arange(m) / R; y = np.zeros((2, m))
    for c, g in [(0, 1), (.035, .7), (.06, .9), (.13, .35)]:
        e = np.where(t > c, np.exp(-(t - c) * 55), 0); y += bp(ruido(s, .2), 900, 9000) * e * g + bp(ruido(s, 1), 180, 700) * e * g
    return sala(y, .6, 5000, .15)[:, :m]
@som('tubarao', .8, 4)
def tubarao():
    s = 5; m = n(s); t = np.arange(m) / R; y = np.zeros(m)
    for f, a in [(43.65, 1), (46.25, .9), (87.3, .4)]: y += sum(np.sin(2 * np.pi * f * h * t + h) * a / h ** 1.1 for h in range(1, 18)) * (.7 + .3 * np.sin(2 * np.pi * 11 * t))
    return sala(sat(lp(y, 900) * env(m, [(0, 0), (2.2, .8), (2.6, 1), (4.8, 0)]), 1.5), 2.5, 1500, .35)[:, :m]
def sino(fs, d, g=1.0, at=.002):
    m = n(d); t = np.arange(m) / R; return sum(np.sin(2 * np.pi * f * t) * a * np.exp(-t * k) for f, a, k in fs) * np.minimum(t / at, 1) * g
@som('ui_anda', .30, 3)
def u1(): return bp(np.atleast_2d(sino([(1900, 1, 90), (3100, .4, 130)], .09)), 400, 9000)
@som('ui_ok', .5, 3)
def u2(): a = sino([(523, 1, 14), (1046, .4, 20), (784, .5, 14)], .5); b = np.zeros(n(.5)); k = n(.06); b[k:] = sino([(784, 1, 12), (1568, .35, 18)], .5)[:-k]; return sala(a * .7 + b, .8, 6000, .2)
@som('ui_volta', .4, 3)
def u3(): a = sino([(587, 1, 20), (1174, .3, 30)], .35); b = np.zeros(n(.35)); k = n(.05); b[k:] = sino([(392, 1, 16), (784, .3, 24)], .35)[:-k]; return sala(a * .6 + b, .5, 5000, .15)
@som('ui_ajusta', .25, 3)
def u4(): return np.atleast_2d(sino([(2600, 1, 160), (1300, .5, 120)], .06))
@som('ui_nega', .5, 3)
def u5(): m = n(.3); t = np.arange(m) / R; return np.atleast_2d(lp(np.sign(np.sin(2 * np.pi * 165 * t)) * env(m, [(0, 1), (.09, 1), (.10, 0), (.13, 0), (.14, 1), (.26, 1), (.28, 0)]), 1400))
@som('ui_abre', .4, 3)
def u6(): m = n(.5); return bp(ruido(.5, .6), 500, 5000) * env(m, [(0, 0), (.12, 1), (.45, 0)]) * .5 + sino([(660, 1, 9)], .5) * .4
@som('conquista', .7, 4)
def u7():
    y = np.zeros(n(2.6))
    for i, f in enumerate((523, 659, 784, 1046)): a = sino([(f, 1, 3), (f * 2, .4, 5), (f * 3, .15, 8), (f * 4.2, .08, 14)], 1.9); k = n(i * .09); y[k:k + len(a)] += a
    return sala(y, 1.8, 7000, .3)[:, :n(2.6)]
@som('caixa', .5, 3)
def u8():
    y = np.zeros(n(.9))
    for c, f in [(0, 2100), (.07, 2800), (.09, 3500)]: a = sino([(f, 1, 12), (f * 1.51, .5, 16), (f * 2.3, .3, 22)], .7); k = n(c); y[k:k + len(a)] += a
    return sala(y, .6, 9000, .15)
@som('coracao', .8, 3)
def coracao():
    y = np.zeros(n(.9))
    for c, g, f in [(.02, 1, 52), (.24, .7, 62)]: t = np.arange(n(.3)) / R; a = np.sin(2 * np.pi * f * t * (1 + np.exp(-t * 30))) * np.exp(-t * 17) * g * np.minimum(t * 200, 1); k = n(c); y[k:k + len(a)] += a
    return np.atleast_2d(sat(y, 1.4))
@som('respiro', .6, 3)
def respiro():
    s = 1.5; m = n(s); x = ruido(s, .3); y = np.zeros_like(x)
    for f, a in [(700, 1), (1500, .9), (2700, .7), (3900, .4)]: y += bp(x, f * .8, f * 1.25, 1) * a
    return y * env(m, [(0, 0), (.10, .5), (.42, 1), (.52, .05), (.70, .35), (1.1, .15), (1.5, 0)])
@som('barco', .5)
def barco():
    s = 6; m = n(s + 1); t = np.arange(m) / R; f = 88 * (1 + .02 * lento(m, 1.5, -1, 1)); ph = np.cumsum(f) / R; y = sum(np.sin(2 * np.pi * ph * h + h * h) / h ** .7 for h in range(1, 22)) * (1 + .4 * np.sin(2 * np.pi * ph / 2))
    return laco(lp(np.stack([y, np.roll(y, 300)]) * .2 + bp(ruido(s + 1, .8), 200, 3000) * .35, 2600), 1)
@som('motor', .8, 4)
def motor():
    # quatro cilindros a gasolina: explosão a cada meia volta, um pouco desigual, mais o ronco do escapamento
    s = 4; m = n(s + 1); f = 27.0 * (1 + .012 * lento(m, 3, -1, 1)); ph = np.cumsum(f) / R; c = np.floor(ph * 2).astype(int); g = np.array([1, .86, .95, .80])[c % 4]
    p = (ph * 2) % 1; y = g * (np.exp(-p * 9) * np.sin(2 * np.pi * p * 2.6) + .35 * np.exp(-p * 22) * np.sin(2 * np.pi * p * 9))
    r = bp(ruido(s + 1, .6), 300, 3800) * (.05 + .16 * np.exp(-p * 7) * g); t = .05 * bp(ruido(s + 1), 2000, 6000) * (np.sin(2 * np.pi * ph * 4) > .8)
    return laco(sat(lp(np.stack([y, np.roll(y, 40)]), 900) * 1.3 + r + t, 1.3), 1)


def main():
    out = sys.argv[1]; quer = sys.argv[2:]
    for k, (f, pico, q) in S.items():
        if quer and not any(k.startswith(w) for w in quer): continue
        y = np.atleast_2d(f()); y = np.vstack([y, y]) if y.shape[0] == 1 else y[:2]; y = y - y.mean(1, keepdims=True); y = y / np.abs(y).max() * pico
        p = subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'f32le', '-ar', str(R), '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', str(q), f'{out}/{k}.ogg'], input=y.T.astype('<f4').tobytes()); print(k, round(y.shape[1] / R, 1), p.returncode)
main()
