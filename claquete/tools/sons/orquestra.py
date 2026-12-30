"""Orquestra de bolso em numpy: instrumentos sintetizados, sala com eco e mesa de mixagem. Nenhuma gravação de fora.
Tudo soma em círculo (o fim da peça escorre para o começo), então cada música emenda nela mesma sem estalo."""
import subprocess, wave, os, tempfile
import numpy as np

SR = 44100
TAU = 2 * np.pi
_guarda = {}


def hz(midi): return 440.0 * 2 ** ((midi - 69) / 12)
def eixo(dur): return np.arange(int(dur * SR)) / SR
def sorte(*k): return np.random.default_rng(abs(hash(k)) % (2 ** 32) if not all(isinstance(x, (int, float)) for x in k) else int(abs(sum(v * m for v, m in zip(k, (7919, 104729, 1299709, 15485863)))) * 100) % (2 ** 32))


def filtro(d, baixo=0.0, alto=0.0, ordem=4):
    """Corta acima de `baixo` e abaixo de `alto` (em hertz), sem fase."""
    n = len(d); m = 1 << int(np.ceil(np.log2(max(2, n + 2048)))); f = np.fft.rfft(d, m, axis=0); q = np.fft.rfftfreq(m, 1 / SR); g = np.ones_like(q)
    if baixo: g /= (1 + (q / baixo) ** ordem) ** 0.5
    if alto: g *= (q / alto) ** (ordem / 2) / (1 + (q / alto) ** ordem) ** 0.5
    return np.fft.irfft(f * (g if d.ndim == 1 else g[:, None]), m, axis=0)[:n]


def solta(d, dur, fim):
    """Segura até `dur` e apaga em `fim` segundos."""
    a, b = int(dur * SR), int(fim * SR); d = d[:a + b].copy()
    if len(d) > a: k = len(d) - a; d[a:] *= np.cos(np.linspace(0, np.pi / 2, k)) ** 2
    return d


def entra(d, seg):
    k = min(len(d), max(1, int(seg * SR))); d = d.copy(); d[:k] *= np.sin(np.linspace(0, np.pi / 2, k)) ** 2; return d


# ------------------------------------------------------------------ instrumentos: recebem (nota midi, duração, força 0..1)

def piano(n, dur, v, abafo=0.0, desafina=0.5):
    f = hz(n); x = eixo(min(dur + 0.5, 6.0)); r = sorte(n, 1); B = 0.00022 * (1 + (max(0, n - 48) / 18) ** 2); d = np.zeros(len(x))
    t1 = 3.4 * (261 / f) ** 0.55
    for corda in ((-1, 1) if n > 40 else (0,)):
        ff = f * 2 ** (corda * desafina / 1200)
        for k in range(1, 40):
            p = k * ff * np.sqrt(1 + B * k * k)
            if p > 11000: break
            a = k ** -0.75 * abs(np.sin(np.pi * k / 7.3)) ** 0.7 * np.exp(-k * (0.30 - 0.20 * v) * (0.55 + f / 700) - abafo * k)
            tk = t1 / (1 + 0.22 * (k - 1)); env = 0.72 * np.exp(-x / (tk * 0.42)) + 0.28 * np.exp(-x / (tk * 1.9))
            d += a * env * np.sin(TAU * p * x + r.random() * 0.6)
    m = np.zeros(len(x)); k = int(0.035 * SR); m[:k] = r.normal(0, 1, k) * np.exp(-np.arange(k) / (0.006 * SR)); d += filtro(m, 1500 + 1800 * v, 120) * 0.22 * v
    d = entra(d, 0.0018 + 0.010 * abafo); return solta(d, dur, 0.13 + 0.10 * (n < 50)) * v * 0.55


def rhodes(n, dur, v):
    f = hz(n); x = eixo(min(dur + 0.5, 5.0)); t = 1.7 * (261 / f) ** 0.4
    i = (0.35 + 1.25 * v) * np.exp(-x / (0.55 * t)) + 0.12
    y = np.sin(TAU * f * x + i * np.sin(TAU * f * x)) + 0.28 * np.sin(TAU * f * 1.0008 * x + 0.4 * i * np.sin(TAU * 2 * f * x))
    y += 0.16 * v * np.sin(TAU * min(f * 7.03, 9000) * x) * np.exp(-x / 0.045)
    return solta(entra(y * np.exp(-x / t), 0.002), dur, 0.16) * v * 0.5


def vibrafone(n, dur, v):
    f = hz(n); x = eixo(min(max(dur, 1.2) + 1.0, 4.5)); y = 0
    for m, a, t in ((1, 1, 1.9), (3.98, 0.26 * v, 0.42), (9.7, 0.09 * v, 0.09)):
        if f * m < 14000: y = y + a * np.sin(TAU * f * m * x) * np.exp(-x / t)
    y = y * (1 - 0.32 * (0.5 - 0.5 * np.cos(TAU * 5.2 * x))); return solta(entra(y, 0.0015), max(dur, 1.2), 0.6) * v * 0.55


def celesta(n, dur, v):
    f = hz(n); x = eixo(1.8); y = np.sin(TAU * f * x) * np.exp(-x / 0.75) + 0.22 * np.sin(TAU * 2 * f * x) * np.exp(-x / 0.4) + 0.16 * np.sin(TAU * min(4.1 * f, 15000) * x) * np.exp(-x / 0.10)
    return solta(entra(y, 0.0012), 1.4, 0.4) * v * 0.45


def corda(n, dur, v, brilho=0.5, t1=1.6, onde=0.17, dedo=0.15, fim=0.09):
    """Corda dedilhada (violão, contrabaixo, harpa): harmônicos do ponto em que o dedo puxa, cada um morrendo no seu tempo."""
    f = hz(n); x = eixo(min(dur + fim + 0.02, 5.0)); r = sorte(n, 3); d = np.zeros(len(x)); t = t1 * (196 / f) ** 0.45
    for k in range(1, 48):
        p = k * f * np.sqrt(1 + 0.00008 * k * k)
        if p > 10500: break
        d += np.sin(np.pi * k * onde) / k ** (1.75 - brilho) * np.exp(-x * (1 + (0.55 - 0.35 * brilho) * (k - 1)) / t) * np.sin(TAU * p * x + 0.3 * r.random())
    k = int(0.02 * SR); m = np.zeros(len(x)); m[:min(k, len(x))] = r.normal(0, 1, k)[:len(x)] * np.exp(-np.arange(min(k, len(x))) / (0.004 * SR)); d += filtro(m, 3800, 500) * dedo * v
    return solta(entra(d, 0.0015), dur, fim) * v * 0.85


def violao(n, dur, v): return corda(n, dur, v, 0.42, 1.5, 0.19, 0.12)
def aco(n, dur, v): return corda(n, dur, v, 0.85, 1.9, 0.13, 0.20)
def harpa(n, dur, v): return corda(n, max(dur, 1.6), v, 0.38, 2.1, 0.31, 0.05, 0.8)
def pizz(n, dur, v): return corda(n, 0.3, v, 0.25, 0.34, 0.22, 0.10, 0.12)
def abafada(n, dur, v): return corda(n, min(dur, 0.09), v, 0.80, 0.42, 0.10, 0.35, 0.05)


def baixo_acustico(n, dur, v):
    d = corda(n, dur, v, 0.18, 0.95, 0.24, 0.35, 0.10); return np.tanh(filtro(d, 1500) * 1.5) * 0.85


def baixo_eletrico(n, dur, v):
    d = corda(n, dur, v, 0.55, 1.5, 0.12, 0.25, 0.05); return np.tanh(filtro(d, 1900) * 1.7) * 0.75


def _vibrato(x, taxa, fundo, atraso, n=0): return 1 + fundo * np.sin(TAU * taxa * x + n) * np.clip((x - atraso) / 0.35, 0, 1)


def sopro(n, dur, v, harm, ataque=0.05, vib=(5.0, 0.004, 0.25), ar=0.03, fim=0.09, puxa=0.0, cresce=0.0):
    f = hz(n); x = eixo(dur + fim); r = sorte(n, 5)
    fase = np.cumsum(f * _vibrato(x, *vib) * 2 ** (-puxa / 12 * np.exp(-x / 0.035))) / SR; d = np.zeros(len(x))
    brilho = np.clip(x / (ataque * 2.2), 0, 1) * (1 - 0.18 * np.clip((x - 0.25) / 0.8, 0, 1))
    for k, a in enumerate(harm, 1):
        if a and k * f < 12000: d += a * (brilho ** (0.5 * (k - 1) ** 0.6 if k > 1 else 1)) * np.sin(TAU * k * fase)
    if ar: s = filtro(r.normal(0, 1, len(x)), min(9000, f * 6), f * 0.9); d += s / (np.abs(s).max() + 1e-9) * ar * 2.2
    env = np.clip(x / ataque, 0, 1) ** 0.8 * (1 + cresce * np.minimum(1, x / max(dur, 0.1)))
    return solta(d * env, dur, fim) * v


def flauta(n, dur, v): return sopro(n, dur, v, (1, 0.30, 0.11, 0.03), 0.055, (5.1, 0.0055, 0.22), 0.05, 0.10) * 0.42
def clarinete(n, dur, v): return sopro(n, dur, v, (1, 0.03, 0.52 * v + 0.1, 0.04, 0.28 * v, 0.05, 0.17 * v, 0.03, 0.10 * v, 0.02, 0.05 * v), 0.032, (4.8, 0.0035, 0.30), 0.012, 0.07) * 0.36
def surdina(n, dur, v):
    f = hz(n); h = [(0.35 + 1.1 * np.exp(-((k * f - 2100) / 900) ** 2)) / (1 + 0.10 * k) for k in range(1, 15)]
    return sopro(n, dur, v, h, 0.022, (5.3, 0.005, 0.28), 0.015, 0.06, 0.35) * 0.17
def trompa(n, dur, v): return sopro(n, dur, v, (1, 0.62, 0.36, 0.2, 0.1, 0.05, 0.03), 0.09, (4.6, 0.0022, 0.4), 0.006, 0.18, 0.1) * 0.30


def _serra(f, x, r, vib=0.0018):
    fase = np.cumsum(f * (1 + vib * np.sin(TAU * (4.6 + r.random()) * x + r.random() * 6))) / SR + r.random(); return 2 * (fase % 1) - 1


def cordas(n, dur, v, corte=2100, ataque=0.16, fim=0.35, vozes=5):
    x = eixo(dur + fim); r = sorte(n, 9); d = sum(_serra(hz(n) * (1 + r.normal(0, 0.0026)), x, r) for _ in range(vozes)) / vozes ** 0.5
    d = filtro(d, corte * (0.6 + 0.6 * v), hz(n) * 0.6); return solta(d * np.clip(x / ataque, 0, 1) ** 1.3, dur, fim) * v * 0.34


def saxes(n, dur, v):
    x = eixo(dur + 0.10); r = sorte(n, 11); d = sum(_serra(hz(n) * (1 + r.normal(0, 0.0015)), x, r, 0.0025) for _ in range(2)); d = np.tanh(filtro(d, 1250 + 900 * v, 150) * 0.8)
    return solta(d * np.clip(x / 0.035, 0, 1), dur, 0.10) * v * 0.42


def sinte(n, dur, v, claro=5200, escuro=900, tau=0.22, fim=0.12, ataque=0.004, vozes=3, espalha=0.0022, sustenta=0.6):
    """Serra analógica com filtro que fecha: mistura uma cópia clara com uma escura no tempo do envelope."""
    x = eixo(dur + fim); r = sorte(n, 13); d = sum(_serra(hz(n) * (1 + e), x, r, 0) for e in np.linspace(-espalha, espalha, vozes)) / vozes ** 0.7
    k = np.exp(-x / tau); y = filtro(d, claro) * k + filtro(d, escuro) * (1 - k); return solta(y * np.clip(x / ataque, 0, 1) * (sustenta + (1 - sustenta) * np.exp(-x / 0.5)), dur, fim) * v * 0.36


def onda(n, dur, v, larga=0.5, corte=3200, fim=0.10):
    f = hz(n); x = eixo(dur + fim); d = np.zeros(len(x)); fase = np.cumsum(f * _vibrato(x, 5.4, 0.004, 0.25)) / SR
    for k in range(1, 30):
        if k * f > 11000: break
        d += np.sin(np.pi * k * larga) * 2 / (np.pi * k) * np.cos(TAU * k * fase) / (1 + (k * f / corte) ** 2) ** 0.5
    return solta(entra(d, 0.012), dur, fim) * v * 0.55


def almofada(n, dur, v, corte=1300):
    x = eixo(dur + 1.0); r = sorte(n, 15); d = sum(_serra(hz(n) * (1 + r.normal(0, 0.0032)), x, r, 0.0008) for _ in range(6)) / 2.4
    d = filtro(d, corte, 110); return solta(d * np.clip(x / 0.7, 0, 1) ** 1.2, dur, 1.0) * v * 0.26


def sub(n, dur, v):
    x = eixo(dur + 0.08); return solta(entra(np.tanh(1.5 * np.sin(TAU * hz(n) * x)) + 0.12 * np.sin(TAU * 2 * hz(n) * x), 0.008), dur, 0.08) * v * 0.6


def coral(n, dur, v):
    f = hz(n); x = eixo(dur + 0.7); r = sorte(n, 17); d = np.zeros(len(x))
    for voz in range(4):
        fase = np.cumsum(f * (1 + r.normal(0, 0.002)) * _vibrato(x, 4.8 + r.random(), 0.005, 0.2, r.random() * 6)) / SR + r.random()
        for k in range(1, 18):
            q = k * f
            if q > 5000: break
            d += (np.exp(-((q - 620) / 190) ** 2) + 0.55 * np.exp(-((q - 1080) / 210) ** 2) + 0.16 * np.exp(-((q - 2600) / 420) ** 2) + 0.05) * np.sin(TAU * k * fase)
    return solta(d * np.clip(x / 0.45, 0, 1) ** 1.2, dur, 0.7) * v * 0.16


# ------------------------------------------------------------------ percussão: (variação, força)

def bumbo(k, v, f0=48, dur=0.34, estalo=0.35):
    x = eixo(dur); d = np.sin(TAU * (f0 * x + 62 / 34 * (1 - np.exp(-34 * x)))) * np.exp(-x / (dur * 0.33)); n = int(0.006 * SR); d[:n] += sorte(k, 21).normal(0, 1, n) * np.linspace(estalo, 0, n); return solta(filtro(d, 6000), dur * 0.8, dur * 0.2) * v
def caixa(k, v, f0=185, dur=0.22, ar=0.75):
    x = eixo(dur); r = sorte(k, 22); d = np.sin(TAU * f0 * x) * np.exp(-x / 0.05) * 0.6 + np.sin(TAU * f0 * 1.78 * x) * np.exp(-x / 0.03) * 0.3
    return solta(d + filtro(r.normal(0, 1, len(x)), 9500, 1400) * np.exp(-x / (dur * 0.33)) * ar, dur * 0.8, dur * 0.2) * v * 0.7
def aro(k, v):
    x = eixo(0.07); return solta((np.sin(TAU * 1720 * x) * np.exp(-x / 0.007) + 0.7 * np.sin(TAU * 480 * x) * np.exp(-x / 0.013)) + filtro(sorte(k, 23).normal(0, 1, len(x)), 7000, 1500) * np.exp(-x / 0.003) * 0.4, 0.05, 0.02) * v * 0.6
def chimbal(k, v, dur=0.05, aberto=False):
    dur = 0.32 if aberto else dur; x = eixo(dur * 2); r = sorte(k, 24); d = filtro(r.normal(0, 1, len(x)), 15000, 7200, 6) * np.exp(-x / (dur * 0.55)); return solta(d, dur * 1.6, dur * 0.4) * v * 0.42
def _metal(x, base, r): return sum(np.sign(np.sin(TAU * base * m * x + r.random() * 6)) for m in (2.0, 3.0, 4.16, 5.43, 6.79, 8.21)) / 6
def conducao(k, v):
    x = eixo(1.1); r = sorte(k, 25); d = filtro(_metal(x, 420, r) + r.normal(0, 0.5, len(x)), 13000, 5200, 6); s = np.sin(TAU * 3150 * x) * np.exp(-x / 0.05) * 0.10
    return solta(entra(d * (0.35 * np.exp(-x / 0.04) + 0.22 * np.exp(-x / 0.42)) + s, 0.001), 0.8, 0.3) * v * 0.6
def prato(k, v):
    x = eixo(2.6); r = sorte(k, 26); d = filtro(_metal(x, 333, r) * 0.6 + r.normal(0, 0.8, len(x)), 12000, 3200, 4); return solta(entra(d * np.exp(-x / 0.75), 0.003), 2.0, 0.6) * v * 0.45
def vassoura(k, v, dur=0.22):
    x = eixo(dur); r = sorte(k, 27); return solta(filtro(r.normal(0, 1, len(x)), 7500, 1500) * np.sin(np.pi * np.clip(x / dur, 0, 1)) ** 1.4, dur * 0.9, dur * 0.1) * v * 0.30
def vassourada(k, v):
    x = eixo(0.20); r = sorte(k, 28); return solta(entra(filtro(r.normal(0, 1, len(x)), 8500, 900) * np.exp(-x / 0.045), 0.002), 0.16, 0.04) * v * 0.50
def ganza(k, v, dur=0.075):
    x = eixo(dur); r = sorte(k, 29); return solta(filtro(r.normal(0, 1, len(x)), 12500, 5200) * np.sin(np.pi * np.clip(x / dur, 0, 1) ** 0.7) ** 1.2, dur * 0.9, dur * 0.1) * v * 0.36
def conga(k, v, f0=210):
    x = eixo(0.32); return solta(entra(np.sin(TAU * f0 * (x + 0.012 * (1 - np.exp(-x / 0.02)))) * np.exp(-x / 0.10) + filtro(sorte(k, 30).normal(0, 1, len(x)), 4500, 700) * np.exp(-x / 0.006) * 0.35, 0.001), 0.25, 0.07) * v * 0.55
def palma(k, v):
    x = eixo(0.25); r = sorte(k, 31); e = sum(np.where(x > a, np.exp(-(x - a) / 0.007), 0) for a in (0, 0.011, 0.021)) + np.where(x > 0.03, np.exp(-(x - 0.03) / 0.055), 0); return solta(filtro(r.normal(0, 1, len(x)), 5200, 900) * e, 0.2, 0.05) * v * 0.42


# ------------------------------------------------------------------ a mesa

class Mesa:
    def __init__(s, seg):
        s.n = int(round(seg * SR)); s.seco = np.zeros((s.n, 2)); s.eco = np.zeros((s.n, 2))

    def poe(s, d, t, vol=1.0, pan=0.0, eco=0.2):
        i = int(round(t * SR)) % s.n; e = np.stack([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * vol * 1.414
        while len(d):
            k = min(len(d), s.n - i); p = d[:k, None] * e; s.seco[i:i + k] += p; s.eco[i:i + k] += p * eco; d = d[k:]; i = 0

    def toca(s, inst, n, t, dur, v=0.7, vol=1.0, pan=0.0, eco=0.2, **k):
        q = (inst.__name__, n, round(dur * 25) / 25, round(v * 12) / 12, tuple(sorted(k.items())))
        if q not in _guarda: _guarda[q] = inst(n, max(0.04, q[2]), max(0.08, q[3]), **k).astype(np.float32)
        s.poe(_guarda[q], t, vol, pan, eco)

    def bate(s, inst, t, v=0.7, vol=1.0, pan=0.0, eco=0.15, k=0, **kw):
        q = (inst.__name__, k % 4, round(v * 12) / 12, tuple(sorted(kw.items())))
        if q not in _guarda: _guarda[q] = inst(k % 4 + 1, max(0.08, q[2]), **kw).astype(np.float32)
        s.poe(_guarda[q], t, vol, pan, eco)

    def mistura(s, sala=1.6, molhado=0.5, claro=5200, pre=0.018):
        """Sala: reflexões iniciais e cauda de ruído que morre em `sala` segundos, dobrada em círculo."""
        r = np.random.default_rng(77); k = int(sala * 1.5 * SR); x = np.arange(k) / SR; sai = s.seco.copy()
        for c in (0, 1):
            ir = r.normal(0, 1, k) * np.exp(-x * 6.9 / sala) * np.clip(x / 0.02, 0, 1)
            for _ in range(9): ir[int(r.uniform(0.007, 0.06) * SR)] += r.choice([-1, 1]) * r.uniform(3, 8)
            ir = filtro(ir, claro, 160); ir /= np.sqrt((ir ** 2).sum()); ir = np.concatenate([np.zeros(int(pre * SR)), ir])
            m = np.zeros(s.n); m[:min(s.n, len(ir))] = ir[:s.n]
            sai[:, c] += np.fft.irfft(np.fft.rfft(s.eco[:, c]) * np.fft.rfft(m), s.n) * molhado
        return sai


def circular(d, baixo=0.0, alto=0.0, ordem=4, realce=()):
    """Filtro da peça inteira, também em círculo. `realce` são picos (hertz, largura em oitavas, decibéis)."""
    f = np.fft.rfft(d, axis=0); q = np.fft.rfftfreq(len(d), 1 / SR); g = np.ones_like(q)
    if baixo: g /= (1 + (q / baixo) ** ordem) ** 0.5
    if alto: g *= (q / alto) ** (ordem / 2) / (1 + (q / alto) ** ordem) ** 0.5
    for h, l, db in realce: g *= 10 ** (db / 20 * np.exp(-(np.log2(np.maximum(q, 1) / h) / l) ** 2))
    return np.fft.irfft(f * g[:, None], len(d), axis=0)


def pelicula(d, baixo, alto, chiado=0.0, estalos=0.0, oscila=0.0, semente=5, mono=0.0):
    """Som de época: faixa estreita, velocidade que oscila, chiado e estalos."""
    r = np.random.default_rng(semente); n = len(d); d = circular(d, baixo, alto, 6)
    if mono: m = d.mean(1, keepdims=True); d = d * (1 - mono) + m * mono
    if oscila:
        v = round(n / SR * 0.55); w = round(n / SR * 6.3); x = np.arange(n); p = x + oscila * SR * (np.sin(TAU * v * x / n) * 0.9 + 0.06 * np.sin(TAU * w * x / n)); i = np.floor(p).astype(int); f = (p - i)[:, None]; d = d[i % n] * (1 - f) + d[(i + 1) % n] * f
    if chiado: d = d + circular(r.normal(0, 1, (n, 2)), 5200, 700) * chiado
    if estalos:
        e = np.zeros(n); k = int(n / SR * 9 * estalos ** 0.5); e[r.integers(0, n, k)] = r.pareto(2.6, k).clip(0, 9) * r.choice([-1, 1], k); d = d + circular(np.stack([e, e], 1), 5200, 500) * 0.10 * estalos ** 0.5
    return d


def finaliza(d, alvo=-20.0, teto=0.84):
    """Volume igual para todas: mede a energia com o peso do ouvido, aproxima do alvo e segura os picos."""
    d = circular(d, 0, 32, 4); q = circular(d, 0, 90, 4, ((4500, 2.2, 3.5),)); g = 10 ** (alvo / 20) / np.sqrt((q ** 2).mean() * 2 + 1e-12) * 1.0; d = d * g
    a = np.abs(d); return np.where(a > teto * 0.6, np.sign(d) * (teto * 0.6 + teto * 0.4 * np.tanh((a - teto * 0.6) / (teto * 0.4))), d)


def grava(d, saida, q=2.0, mono=False):
    fd, tmp = tempfile.mkstemp(suffix='.wav'); os.close(fd); d = d if d.ndim == 2 else np.stack([d, d], 1); w = wave.open(tmp, 'w'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(d, -1, 1) * 32767).astype('<i2').tobytes()); w.close()
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', tmp, *(['-ac', '1'] if mono else []), '-c:a', 'libvorbis', '-q:a', str(q), '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact', saida], check=True); os.remove(tmp)
