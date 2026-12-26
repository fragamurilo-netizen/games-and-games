#!/usr/bin/env python3
"""A torcida do Podium, feita de gente de verdade: milhares de vozes do Speech Commands (Google, CC BY 4.0) somadas,
esticadas e postas num estádio, com aplausos e público gravados (CC0). python3 torcida.py [nome ...]"""
import glob, sys
from concurrent.futures import ProcessPoolExecutor
from base import *
O = "jogo/opengameart/"


def vozes(palavra, n, sd):
    fs = sorted(glob.glob(f"{FONTES}/fala/{palavra}/*.wav")); r = np.random.default_rng(sd); out = []
    for f in r.choice(fs, min(n, len(fs)), replace=False):
        x = np.frombuffer(open(f, "rb").read()[44:], "<i2").astype(float) / 32768; x = x - x.mean()
        e = np.sqrt(np.convolve(x * x, np.ones(400) / 400, "same")); m = e.max()
        if m < 0.02 or np.median(e) > m * 0.35: continue        # baixa demais ou com muito ruído de fundo
        i = np.flatnonzero(e > m * 0.12); x = x[max(0, i[0] - 200):i[-1] + 400]
        x = signal.resample_poly(x, 441, 160); k = min(len(x) // 4, 500); x[:k] *= np.linspace(0, 1, k); x[-k:] *= np.linspace(1, 0, k)
        out.append(x / (np.sqrt(np.mean(x * x)) + 1e-9) * 0.1)
    return out


def grito(x, r, sobe=(1.12, 1.5), longo=(1.8, 3.4), cai=0.0):
    """Fala vira grito: mais aguda, a vogal esticada, com mais força no meio da voz."""
    x = tom(x, r.uniform(*sobe)); x = estica(x, r.uniform(*longo) * 1.2)
    if cai: n = len(x); p = np.cumsum(np.linspace(1.06, 1.06 - cai, n)); x = np.interp(p[p < n - 1], np.arange(n), x)
    x = satura(sino(filtro(x, 220), 1900, 7, .8) * 3.0, 1.6)
    return x / (np.sqrt(np.mean(x * x)) + 1e-9) * 0.1


def espalha(d, fala, n, r, quando, ganho=(.25, 1.0)):
    """Soma n vozes em dois canais, cada uma no seu lugar da arquibancada."""
    y = np.zeros((int(SR * d), 2))
    for _ in range(n):
        x = fala[r.integers(len(fala))]; i = max(0, int(SR * quando(r))); x = x[:max(0, len(y) - i)]
        if len(x) < 100: continue
        p = r.uniform(.12, .88); v = r.uniform(*ganho) ** 1.6
        y[i:i + len(x), 0] += x * v * np.sqrt(1 - p); y[i:i + len(x), 1] += x * v * np.sqrt(p)
    return y


def assobios(d, n, r, quando):
    y = np.zeros((int(SR * d), 2))
    for _ in range(n):
        q = r.uniform(.35, .9); t = T(q); a, b, c = r.uniform(1500, 2100), r.uniform(2700, 3500), r.uniform(1700, 2400)
        f = np.interp(t / q, [0, .35, .6, 1], [a, b, b * .97, c]); x = np.sin(2 * np.pi * np.cumsum(f) / SR) + filtro(ruido(q)[:len(t)], 1500, 5000) * .15
        x *= np.sin(np.pi * np.minimum(1, t / q)) ** .5 * r.uniform(.03, .12); i = max(0, int(SR * quando(r))); x = x[:max(0, len(y) - i)]; p = r.uniform(.1, .9)
        y[i:i + len(x), 0] += x * np.sqrt(1 - p); y[i:i + len(x), 1] += x * np.sqrt(p)
    return y


def palmas_(d, n, r, quando):
    bs = [limpa(ler(O + f"clap-{k}.mp3")) for k in (1, 2)]; bs = [filtro(b, 500, 8000) for b in bs]; y = np.zeros((int(SR * d), 2))
    bs = [tom(b / np.abs(b).max(), k) for b in bs for k in (.8, .9, 1, 1.12, 1.25)]
    for _ in range(n):
        b = bs[r.integers(len(bs))]; i = max(0, int(SR * quando(r))); b = b[:max(0, len(y) - i)]; p = r.uniform(.1, .9); v = r.uniform(.1, 1) ** 2 * .5
        y[i:i + len(b), 0] += b * v * np.sqrt(1 - p); y[i:i + len(b), 1] += b * v * np.sqrt(p)
    return y


ESTADIO = lambda: sala(2.1, brilho=4200, pre=.02, sd=5)
def eq(x): return filtro(sino(sino(x, 320, -2, .8), 1300, 3, .7), 130, 9500)
def real(n, d, ini=0):
    x = ler(O + n + ".mp3"); x = np.tile(x - x.mean(), 3)[int(SR * ini):]; x = np.stack([x, np.roll(x, SR * 5)], 1)[:int(SR * d)]
    return x / np.sqrt(np.mean(x ** 2))
def rms(x, v=.1): return x / (np.sqrt(np.mean(x ** 2)) + 1e-9) * v


def murmurio():   # conversa de arquibancada: calma
    r = np.random.default_rng(1); d = 17; f = sum((vozes(p, 200, 1) for p in ("_unknown_", "left", "right", "on", "down", "up", "off")), [])
    f = [tom(x, r.uniform(.86, 1.14)) for x in f]; y = espalha(d, f, 2600, r, lambda r: r.uniform(-.2, d - .6))
    y = na_sala(rms(y), ESTADIO(), .55)[:SR * d]; y = rms(eq(y)) + rms(real("crowd-1", d), .035) + rms(real("applause-1", d), .006)
    return laco(y, 2.5), .16
def animada():    # torcida acesa: gritos soltos, palmas, assobios
    r = np.random.default_rng(2); d = 17; b = vozes("go", 260, 2) + vozes("yes", 260, 3) + vozes("up", 120, 4); f = [grito(x, r, (1.05, 1.4), (1.1, 2.4)) for x in b]
    y = espalha(d, f, 1100, r, lambda r: r.uniform(0, d - .5)); y = na_sala(rms(y), ESTADIO(), .6)[:SR * d]
    y = rms(eq(y)) + rms(real("applause-1", d, 2), .045) + rms(real("crowd-1", d), .04) + assobios(d, 9, r, lambda r: r.uniform(0, d - 1.5)) * .25
    return laco(y, 2.5), .20
def intensa():    # rugido contínuo do final de prova
    r = np.random.default_rng(3); d = 15; b = vozes("go", 380, 5) + vozes("yes", 200, 6); f = [grito(x, r, (1.2, 1.7), (2.4, 4.6)) for x in b]
    y = espalha(d, f, 1500, r, lambda r: r.uniform(-.0, d - .6)); y = na_sala(rms(y), ESTADIO(), .7)[:SR * d]
    y = rms(eq(y)) + rms(real("applause-1", d, 4), .06) + assobios(d, 22, r, lambda r: r.uniform(0, d - 1)) * .3 + np.stack([filtro(ruido(d), 500, 3200), filtro(ruido(d), 500, 3200)], 1) * .02
    return laco(y, 2.5), .24


def explode(d, n, sd, sobe, longo, tau, atraso, palma, ass):
    r = np.random.default_rng(sd); b = vozes("yes", 300, sd) + vozes("go", 300, sd + 1); f = [grito(x, r, sobe, longo) for x in b]
    q = lambda r: .02 + r.exponential(atraso); y = espalha(d, f, n, r, q); y = na_sala(rms(y), ESTADIO(), .55)[:int(SR * d)]; t = np.arange(len(y)) / SR
    fim = np.minimum(1, (d - t) / 1.2)[:, None]; corpo = (np.minimum(1, t / .16) * np.where(t < tau, 1, np.exp(-(t - tau) / (d * .28))))[:, None]
    y = rms(eq(y)) * corpo + rms(real("applause-1", d, sd), palma) * (np.minimum(1, t / .9) * np.where(t < d * .6, 1, np.exp(-(t - d * .6) / (d * .22))))[:, None]
    return (y + assobios(d, ass, r, lambda r: r.uniform(.3, d * .6)) * .3 * corpo) * fim
def vibra(): return explode(5.2, 520, 11, (1.15, 1.6), (1.8, 3.6), 1.5, .35, .045, 5), .2334
def vibra_2(): return explode(5.0, 460, 14, (1.1, 1.55), (1.7, 3.4), 1.3, .42, .05, 4), .2334
def vibra_3(): return explode(5.4, 560, 17, (1.2, 1.7), (2.0, 3.8), 1.7, .3, .04, 7), .2334
def gol(): return explode(8.5, 1100, 21, (1.2, 1.8), (2.6, 5.0), 3.6, .5, .05, 14), .30
def vibra_curta(): return explode(2.8, 200, 24, (1.05, 1.4), (1.0, 2.0), .6, .22, .05, 1), .19
def geme(sd, d, n, cai, longo, sobe, palavra="no"):
    r = np.random.default_rng(sd); f = [grito(x, r, sobe, longo, cai) for x in vozes(palavra, 330, sd) + vozes("go", 150, sd)]
    y = espalha(d, f, n, r, lambda r: .02 + r.exponential(.13)); y = filtro(na_sala(rms(y), ESTADIO(), .5)[:int(SR * d)], 120, 3600); t = np.arange(len(y)) / SR
    return rms(eq(y)) * (np.minimum(1, t / .08) * np.exp(-np.maximum(0, t - d * .3) / (d * .22)) * np.minimum(1, (d - t) / .6))[:, None]
def lamento(): return geme(31, 3.2, 420, .34, (1.8, 3.0), (.92, 1.2)), .2482
def lamento_2(): return geme(33, 3.0, 380, .28, (1.6, 2.8), (.95, 1.25)), .2482
def uuh(): return geme(35, 2.0, 420, -.12, (1.0, 1.7), (1.1, 1.4), "up"), .22     # quase!
def palmas(): 
    x = rms(real("applause-1", 6.5, 3)); t = np.arange(len(x)) / SR; r = np.random.default_rng(41)
    return (x + rms(palmas_(6.5, 900, r, lambda r: 5.5 * r.random() ** 1.2), .05)) * (np.minimum(1, t / .5) * np.where(t < 3, 1, np.exp(-(t - 3) / 1.3)) * np.minimum(1, (6.5 - t) / .8))[:, None], .1649
def palmas_ritmo():  # palmas no compasso, com volta exata
    r = np.random.default_rng(43); d = 4.0; y = np.zeros((int(SR * 6), 2))
    y += palmas_(6, 1500, r, lambda r: max(0, r.integers(8) * .5 + abs(r.normal(0, .028)))); y = na_sala(rms(y), ESTADIO(), .3)[:int(SR * 6)]; n = int(SR * d); z = y[:n]; z[:len(y) - n] += y[n:]; return eq(z), .1395
def _coro(bat, d, sd, palavra="go"):
    r = np.random.default_rng(sd); f = [grito(x, r, (.95, 1.35), (.8, 1.1)) for x in vozes(palavra, 330, sd)]; y = np.zeros((int(SR * (d + 2)), 2))
    for b, v in bat: y += espalha(d + 2, f, int(230 * v), r, lambda r, b=b: b + abs(r.normal(0, .045)))
    y = na_sala(rms(y), ESTADIO(), .45)[:int(SR * (d + 2))]; n = int(SR * d); z = y[:n]; z[:len(y) - n] += y[n:]; return eq(z)
def coro():  # "ô, ô... ô-ô-ô" com palmas: arquibancada empurrando
    d = 4.8; b = .6; ta = [(0, 1), (b, 1), (2 * b, .8), (2.5 * b, .8), (3 * b, 1), (4 * b, 1), (5 * b, 1), (6 * b, .8), (6.5 * b, .8), (7 * b, 1)]; r = np.random.default_rng(47)
    p = palmas_(d, 1200, r, lambda r: ta[r.integers(len(ta))][0] + abs(r.normal(0, .025))); return rms(_coro(ta, d, 47)) + rms(p, .06), .2
def silencio():  # plateia prendendo a respiração antes da largada
    r = np.random.default_rng(51); d = 9; f = [tom(x, r.uniform(.9, 1.1)) for x in vozes("_unknown_", 300, 51)]; y = espalha(d, f, 90, r, lambda r: r.uniform(0, d - .5), (.05, .5))
    return laco(filtro(na_sala(rms(y), ESTADIO(), .8)[:SR * d], 200, 2600) + np.stack([filtro(ruido(d), 150, 900)] * 2, 1) * .012, 1.5), .05
def publico_da_beira():  # poucas pessoas perto, ao ar livre: golfe, estrada, tiro
    r = np.random.default_rng(53); d = 13; f = [tom(x, r.uniform(.9, 1.12)) for x in vozes("_unknown_", 300, 53) + vozes("on", 150, 53)]; y = espalha(d, f, 420, r, lambda r: r.uniform(0, d - .5))
    return laco(rms(filtro(na_sala(rms(y), sala(.5, brilho=6000), .2)[:SR * d], 170, 7000)) + rms(real("crowd-1", d), .03), 2), .11


L = [murmurio, animada, intensa, vibra, vibra_2, vibra_3, gol, vibra_curta, lamento, lamento_2, uuh, palmas, palmas_ritmo, coro, silencio, publico_da_beira]
def um(n):
    x, alvo = globals()[n](); x = x / nivel(x) * alvo; x = np.where(np.abs(x) > .7, np.sign(x) * (.7 + .27 * np.tanh((np.abs(x) - .7) / .27)), x); grava(n, x, 4)
    return n, 1
if __name__ == "__main__":
    so = sys.argv[1:] or [f.__name__ for f in L]
    with ProcessPoolExecutor(3) as ex: d = dict(ex.map(um, so))
    for k in [k for k in d if k[-2:] in ("_2", "_3")]: d[k[:-2]] = max(d.get(k[:-2], 1), int(k[-1])); del d[k]
    ficha(d)
