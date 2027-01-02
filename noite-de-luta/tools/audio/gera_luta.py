"""Som da luta do CagePulse (4.25): golpes, quedas, sino e torcida.

O que muda em relação ao gera_sons_mma.py (que continua sendo a base de cada golpe):
  - cada golpe ganha camadas GRAVADAS por cima da síntese: palma de mão (o tapa de pele), baqueta
    e aro (o osso), bumbo, surdo e tom (o peso do corpo). As gravações saem do banco FluidR3_GM
    (Frank Wen, licença MIT), tocadas pelo FluidSynth em tools/audio/sf.py;
  - os golpes ficam mais longos (cauda de 0,3 a 0,45 s no lugar de 0,23 s) e ganham agudos: a
    medição da 4.24 mostrou de 0 a 2% da energia acima de 4 kHz, som abafado;
  - o grave é saturado para aparecer no alto-falante do celular, que não toca abaixo de ~300 Hz;
  - a torcida passa a três laços de 48 s (calma, viva, quente) com aplauso gravado, vozes de coro
    gravadas por baixo das vozes sintetizadas e ar acima de 4 kHz; as reações ganham mais tomadas;
  - sons novos para o AudioManager: impacto_grave, torcida_voz (gente solta na arquibancada),
    torcida_canto (palmas em coro), torcida_suspense e flash (fotógrafos no nocaute).

Uso (na pasta noite-de-luta): python3 tools/audio/gera_luta.py [--so=golpes|quedas|sinos|torcida]
A torcida também sai por partes: --so=lacos, --so=reacoes ou --so=solta.
Precisa de numpy, scipy, ffmpeg, fluidsynth e fluid-soundfont-gm.
"""
import os
import sys

import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
sys.path.insert(0, os.path.join(AQUI, ".."))
import gera_sons_mma as velho  # noqa: E402
import sf  # noqa: E402
from som_base import (SR, Rng, bp, env_exp, fade, hp, k_loudness, lp, match_bands, n_of, normalize,  # noqa: E402
                      peak_bp, pink, place, report, room_ir, save_ogg, save_wav, soft_clip, trim_tail)
from scipy import signal  # noqa: E402

ROOT = os.path.join(AQUI, "..", "..")
OUT = os.path.join(ROOT, "assets", "audio", "luta")


# --- Material gravado ---------------------------------------------------------------------------

_MAT = {}


def _mono(x):
    m = x.mean(axis=1)
    a = np.abs(m)
    pk = a.max()
    if pk < 1e-7:
        return np.zeros(64)
    start = max(0, int(np.argmax(a > pk * 0.02)) - 8)
    return trim_tail(m[start:] / pk, 0.002)


def mat(name):
    """Uma gravação do banco, mono, do ataque ao fim, com pico 1."""
    if name not in _MAT:
        drums = {"palma": 39, "baqueta": 31, "aro": 37, "bumbo": 36, "surdo": 41, "tom": 45, "caixa": 40,
                 "clave": 75, "bloco": 76, "bloco_grave": 77}
        if name in drums:
            x = sf.one(0, drums[name], 0.6, 118, drum=True, tail=1.5)
        elif name == "tiro":
            x = sf.one(127, 55, 1.0, 120, tail=1.5)
        elif name == "taiko":
            x = sf.one(116, 43, 1.0, 120, tail=1.5)
        elif name == "tom_mel":
            x = sf.one(117, 50, 0.6, 120, tail=1.2)
        else:
            raise KeyError(name)
        _MAT[name] = _mono(x)
    return _MAT[name]


def tune(x, semis):
    """Muda a altura reamostrando (mais grave fica mais longo, como uma fita)."""
    k = 2.0 ** (semis / 12.0)
    n = max(8, int(len(x) / k))
    return np.interp(np.arange(n) * k, np.arange(len(x)), x)


def shape(x, tau, hold=0.0):
    """Encurta a gravação com uma queda exponencial depois de `hold` segundos."""
    n = len(x)
    e = np.ones(n)
    h = min(n, n_of(hold))
    e[h:] = np.exp(-np.arange(n - h) / (tau * SR))
    return x * e


def layer(rng, name, semis, tau, lo=None, hi=None, jitter=1.5):
    x = tune(mat(name), semis + rng.u(-jitter, jitter))
    x = shape(x, tau * rng.u(0.85, 1.2))
    if hi:
        x = lp(x, hi * rng.u(0.9, 1.12), 2)
    if lo:
        x = hp(x, lo, 2)
    cut = min(len(x), n_of(tau * 7 + 0.02))
    return normalize(x[:cut], 1.0)


def early(rng, x, amount):
    """Três retornos curtos da lona e da grade: o microfone do octógono fica a um palmo do chão."""
    y = x.copy()
    for k in range(3):
        d = n_of(rng.u(0.006, 0.031))
        g = amount * rng.u(0.35, 1.0) * (1 if rng.u(0, 1) > 0.4 else -1)
        if d < len(x):
            y[d:] += g * lp(x[:len(x) - d], rng.u(1800, 5200), 1)
    return y


def encorpa(x, amount=0.7):
    """Leva o peso do grave para 250 a 900 Hz (harmônicos), a faixa que um celular consegue tocar."""
    low = lp(x, 220.0, 2)
    m = np.max(np.abs(low)) + 1e-9
    harm = bp(np.tanh(low / m * 7.0), 250.0, 900.0, 2)
    return x + amount * m * harm


def level(x, lufs, peak=0.97):
    cur = k_loudness(x)
    y = x * 10 ** ((lufs - cur) / 20)
    m = np.max(np.abs(y))
    return y * (peak / m) if m > peak else y


# Camadas gravadas de cada golpe: (material, semitons, queda em s, ganho, corta-agudo, corta-grave).
# Depois: duração, sonoridade-alvo e pico. A base sintetizada entra sempre com ganho 1.
RECEITA = {
    "golpe_jab":     ([("palma", -4, 0.020, 0.50, 6500, 500), ("baqueta", -5, 0.004, 0.14, None, 1500),
                       ("tom_mel", -2, 0.030, 0.26, 900, None)], 0.30, -19.0, 0.80),
    "golpe_forte":   ([("palma", -7, 0.034, 0.62, 5500, 350), ("bumbo", 2, 0.050, 0.55, 700, None),
                       ("tiro", -3, 0.060, 0.42, 1100, 90), ("baqueta", -7, 0.005, 0.16, None, 1200)], 0.40, -15.0, 0.92),
    "golpe_corpo":   ([("surdo", 1, 0.075, 0.62, 600, None), ("palma", -10, 0.036, 0.34, 3200, 300),
                       ("tiro", -6, 0.080, 0.46, 800, 70)], 0.42, -16.0, 0.88),
    "chute_perna":   ([("palma", -2, 0.038, 0.95, 9000, 600), ("caixa", -9, 0.022, 0.24, 5000, 900),
                       ("tom_mel", -4, 0.040, 0.34, 900, None), ("baqueta", -3, 0.004, 0.12, None, 2000)], 0.38, -15.5, 0.94),
    "chute_corpo":   ([("palma", -6, 0.040, 0.66, 6000, 400), ("surdo", 0, 0.085, 0.58, 600, None),
                       ("tiro", -5, 0.085, 0.50, 900, 70)], 0.45, -14.5, 0.95),
    "chute_cabeca":  ([("palma", -4, 0.036, 0.78, 7500, 500), ("bumbo", 3, 0.045, 0.44, 800, None),
                       ("baqueta", -6, 0.005, 0.22, None, 1200), ("tiro", -2, 0.055, 0.34, 1200, 100)], 0.40, -15.0, 0.95),
    "joelhada":      ([("surdo", 2, 0.080, 0.66, 650, None), ("palma", -11, 0.034, 0.32, 2800, 300),
                       ("tiro", -7, 0.085, 0.48, 750, 70)], 0.42, -15.5, 0.90),
    "cotovelada":    ([("baqueta", -8, 0.007, 0.34, None, 900), ("aro", -9, 0.012, 0.22, 6000, 800),
                       ("palma", -3, 0.018, 0.42, 7000, 600), ("tom_mel", 0, 0.028, 0.24, 1000, None)], 0.30, -18.0, 0.86),
    "gnp":           ([("palma", -6, 0.028, 0.50, 5500, 400), ("bumbo", 1, 0.050, 0.44, 700, None),
                       ("surdo", -3, 0.070, 0.30, 320, None)], 0.38, -17.5, 0.86),
    "defesa_luva":   ([("palma", -9, 0.022, 0.38, 2400, 300), ("tom_mel", 3, 0.022, 0.16, 800, None)], 0.28, -20.0, 0.66),
    "defesa_braco":  ([("palma", -6, 0.026, 0.44, 4200, 350), ("tom_mel", -1, 0.030, 0.22, 900, None)], 0.30, -20.5, 0.74),
    "defesa_canela": ([("baqueta", -9, 0.008, 0.32, None, 800), ("palma", -2, 0.022, 0.48, 7500, 700),
                       ("aro", -12, 0.014, 0.18, 5000, 600)], 0.30, -19.0, 0.80),
}
# Equilíbrio do espectro de cada golpe: <250 Hz, 250 a 1k, 1k a 4k, >4k (em %).
BANDAS = {"golpe_jab": (26, 30, 34, 10), "golpe_forte": (38, 29, 25, 8), "golpe_corpo": (50, 30, 16, 4),
          "chute_perna": (24, 20, 40, 16), "chute_corpo": (42, 27, 23, 8), "chute_cabeca": (36, 27, 27, 10),
          "joelhada": (52, 31, 14, 3), "cotovelada": (24, 28, 36, 12), "gnp": (40, 34, 21, 5),
          "defesa_luva": (25, 42, 29, 4), "defesa_braco": (29, 32, 32, 7), "defesa_canela": (20, 27, 41, 12)}
TOMADAS = {"golpe_jab": 6, "golpe_forte": 6, "golpe_corpo": 5, "chute_perna": 6, "chute_corpo": 5, "chute_cabeca": 4,
           "joelhada": 4, "cotovelada": 4, "gnp": 5, "defesa_luva": 5, "defesa_braco": 4, "defesa_canela": 4}


def golpe(rng, name):
    layers, dur, lufs, peak = RECEITA[name]
    x = np.zeros(n_of(dur))
    base = velho.contact(rng, name, *velho.CONTACTS[name][1:])
    place(x, base, 0.0)
    low = np.zeros(len(x))
    for material, semis, tau, gain, hi, lo in layers:
        y = layer(rng, material, semis, tau, lo, hi) * gain * rng.u(0.82, 1.15)
        # O peso chega um instante depois do estalo, como no corpo de verdade.
        late = rng.u(0.0015, 0.0045) if material in ("bumbo", "surdo", "tiro", "taiko") else rng.u(0.0, 0.0012)
        if material in ("bumbo", "surdo", "tiro", "taiko"):
            place(low, y, late)
        else:
            place(x, y, late)
    # Grave saturado: os harmônicos de 150 a 600 Hz são o que sobra do peso num celular.
    if np.max(np.abs(low)) > 0:
        low = encorpa(soft_clip(normalize(low, 1.0), 2.6), 0.6) * np.max(np.abs(low))
        x += low
    x = match_bands(hp(x, 48.0), BANDAS[name], 8.0)
    x = early(rng, x, 0.11)
    x = soft_clip(normalize(x, 1.0), 1.5)
    x = fade(x, 0.0003, 0.05)
    return level(x, lufs + rng.u(-0.6, 0.6), peak)


def golpes(rng):
    s = {}
    for name, count in TOMADAS.items():
        for k in range(count):
            s["%s_%d" % (name, k + 1)] = golpe(rng, name)
    # Raspão, couro, apoio e vento seguem a síntese (o som é de atrito e ar, sem batida seca).
    old = velho.golpes(Rng(1561))
    for key, x in old.items():
        if key.startswith(("resvala", "contato_couro", "contato_apoio", "vento")):
            s[key] = x
    # Pele: a palma gravada no lugar do ruído filtrado.
    for k in range(5):
        x = np.zeros(n_of(0.16))
        place(x, layer(rng, "palma", rng.u(-5, 1), rng.u(0.014, 0.024), 900, rng.u(7000, 11000)), 0.0005)
        place(x, 0.30 * velho.rub(rng, 0.032, 580, 4800, 11), rng.u(0.003, 0.009))
        s["contato_pele_%d" % (k + 1)] = normalize(fade(x, 0.0004, 0.016), 0.68)
    # Peso: a carga de quem bate, agora com harmônicos que o celular toca.
    for k in range(5):
        x = np.zeros(n_of(0.30))
        place(x, layer(rng, "surdo", rng.u(-2, 3), rng.u(0.050, 0.075), None, 520), 0.002)
        place(x, 0.7 * layer(rng, "tiro", rng.u(-8, -4), rng.u(0.050, 0.070), 60, 700), 0.004)
        x = encorpa(soft_clip(normalize(x, 1.0), 2.8), 1.1)
        s["peso_%d" % (k + 1)] = level(fade(early(rng, x, 0.08), 0.003, 0.04), -19.5, 0.76)
    # Impacto grave: só nos golpes mais fortes, por cima do golpe (AudioManager.play).
    for k in range(4):
        x = np.zeros(n_of(0.48))
        place(x, layer(rng, "taiko", rng.u(-3, 1), rng.u(0.085, 0.12), None, 420), 0.003)
        place(x, 0.8 * layer(rng, "bumbo", rng.u(-4, 0), rng.u(0.06, 0.09), None, 500), 0.0)
        place(x, 0.6 * layer(rng, "tiro", rng.u(-10, -6), rng.u(0.09, 0.13), 50, 650), 0.006)
        x = encorpa(soft_clip(normalize(x, 1.0), 3.2), 1.0)
        s["impacto_grave_%d" % (k + 1)] = level(fade(x, 0.002, 0.08), -17.0, 0.9)
    return s


# --- Quedas, sino, madeira ----------------------------------------------------------------------

def queda(rng, kind):
    base = velho.lona(rng, kind == "arremesso", kind == "ko")
    x = np.zeros(n_of(0.75))
    place(x, base, 0.0)
    gap = rng.u(0.05, 0.10) if kind == "ko" else rng.u(0.015, 0.04)
    for at, g in [(0.0, 1.0), (gap, rng.u(0.5, 0.75))]:
        place(x, g * 0.75 * layer(rng, "surdo", rng.u(-6, -2), rng.u(0.09, 0.13), None, 420), at + 0.002)
        place(x, g * 0.55 * layer(rng, "tiro", rng.u(-9, -5), rng.u(0.10, 0.14), 55, 700), at + 0.004)
        place(x, g * 0.40 * layer(rng, "palma", rng.u(-12, -8), rng.u(0.03, 0.045), 250, 2600), at)
    if kind == "arremesso":
        place(x, 0.5 * layer(rng, "taiko", -2, 0.12, None, 380), 0.002)
    x = encorpa(soft_clip(normalize(hp(x, 45.0), 1.0), 2.0), 0.5)
    x = early(rng, x, 0.16)
    return level(fade(x, 0.001, 0.10), velho.TARGET["lona"] + (1.5 if kind == "arremesso" else 0.5), 0.95)


def sino(rng, hits, gap=0.27):
    """O sino do córner: a batida sintetizada (latão) com um sino tubular gravado por baixo."""
    base = velho.sino(rng, hits, gap)
    x = np.zeros(len(base) + n_of(0.6))
    place(x, base / (np.max(np.abs(base)) + 1e-9), 0.0)
    bell = sf.one(14, 84, 1.6, 118, tail=2.5).mean(axis=1)
    bell = bell / (np.max(np.abs(bell)) + 1e-9)
    onset = int(np.argmax(np.abs(bell) > 0.02))
    bell = shape(hp(bell[onset:], 700.0), 0.55, 0.05)
    for k in range(hits):
        place(x, 0.42 * rng.u(0.85, 1.0) * bell, k * gap + 0.001)
    return level(trim_tail(x, 0.002), velho.TARGET["sino"], 0.9)


def madeira(rng, hits=3, gap=0.3):
    """Os dez segundos: duas tábuas batidas, com clave e bloco de madeira gravados."""
    base = velho.madeira(rng, hits, gap)
    x = np.zeros(len(base) + n_of(0.2))
    place(x, base / (np.max(np.abs(base)) + 1e-9), 0.0)
    for k in range(hits):
        place(x, 0.55 * layer(rng, "bloco_grave", rng.u(-4, -1), 0.05, 300, 7000, 0.5), k * gap)
        place(x, 0.35 * layer(rng, "clave", rng.u(-9, -6), 0.03, 500, None, 0.5), k * gap + 0.001)
    return level(trim_tail(x, 0.002), velho.TARGET["madeira"], 0.92)


def quedas(rng):
    s = {}
    for k in range(4):
        s["queda_lona_%d" % (k + 1)] = queda(rng, "lona")
    for k in range(3):
        s["queda_arremesso_%d" % (k + 1)] = queda(rng, "arremesso")
    for k in range(3):
        s["queda_ko_%d" % (k + 1)] = queda(rng, "ko")
    return s


def sinos():
    return {"sino_round": sino(Rng(1564), 3), "sino_fim": sino(Rng(1565), 4, 0.24), "batida_10s": madeira(Rng(1566))}


# --- Torcida ------------------------------------------------------------------------------------

def st_place(out, sig, at, gain=1.0):
    i = n_of(at)
    m = min(len(sig), len(out) - i)
    if m > 0 and i >= 0:
        out[i:i + m] += sig[:m] * gain


def pan(x, p):
    a = (p + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], axis=1)


def hall(x, wet, seed, rt60=2.2):
    return velho.reverb_st(x, wet, seed, rt60)


_PALMAS = {}


def aplauso_fonte(rng, sec, pitch):
    """Aplauso gravado sem fim. A gravação do banco cai uns 2,5 dB por segundo, então o som
    é montado com trechos de 3,4 s que se cruzam, cada um numa altura vizinha."""
    n = n_of(sec)
    out = np.zeros(n + n_of(4.0))
    t = -rng.u(0.0, 2.0)
    while t < sec:
        p = pitch + rng.i(-4, 4)
        if p not in _PALMAS:
            g = sf.one(126, p, 3.6, 100, tail=0.3).mean(axis=1)[:n_of(3.4)]
            a, r = n_of(0.5), n_of(1.3)
            g[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
            g[-r:] *= np.cos(np.linspace(0, np.pi / 2, r)) ** 2
            _PALMAS[p] = g
        g = _PALMAS[p] * rng.u(0.8, 1.1)
        i = n_of(t)
        if i < 0:
            g = g[-i:]
            i = 0
        out[i:i + len(g)] += g
        t += rng.u(1.3, 1.8)
    return out[:n]


def aplauso_gravado(rng, sec, dens, env_pts):
    """Aplauso de verdade: a gravação do banco em várias alturas e pontos, uma em cada lado."""
    n = n_of(sec)
    out = np.zeros((n, 2))
    for k in range(dens):
        seg = aplauso_fonte(rng, sec, rng.i(52, 68))
        seg = seg / (np.std(seg) + 1e-9)
        dist = rng.u(0.25, 1.0)
        if dist < 0.6:
            seg = lp(seg, 2500 + 6000 * dist, 1)
        out += pan(seg * dist, rng.u(-1, 1))
    t = np.linspace(0, 1, n)
    out *= np.interp(t, env_pts[0], env_pts[1])[:, None]
    return out / np.sqrt(dens)


def coro(rng, sec, voices, kind):
    """Vozes gravadas (coro) gritando fora do tom: dão corpo de gente às vozes sintetizadas."""
    n = n_of(sec)
    out = np.zeros((n, 2))
    for k in range(voices):
        fem = rng.u(0, 1) < 0.3
        pitch = rng.i(57, 67) if fem else rng.i(45, 57)
        d = {"uuuh": rng.u(0.8, 1.4), "grito": rng.u(1.4, 2.4), "explode": rng.u(2.4, 4.2), "vaia": rng.u(1.4, 2.4),
             }[kind]
        start = {"explode": abs(rng.g.normal(0.05, 0.25)), "vaia": abs(rng.g.normal(0.3, 0.4)),
                 }.get(kind, abs(rng.g.normal(0.08, 0.08)))
        d = min(d, sec - start - 0.05)
        if d < 0.3:
            continue
        det = rng.u(-0.5, 0.5)
        if kind == "uuuh":
            bends = [(0, det), (d * 0.3, det + rng.u(0.1, 0.25)), (d, det - rng.u(0.25, 0.45))]
        elif kind == "vaia":
            bends = [(0, det), (d, det - rng.u(0.1, 0.25))]
        else:
            bends = [(0, det - 0.2), (d * 0.15, det + rng.u(0.2, 0.45)), (d * 0.7, det + rng.u(0.05, 0.3)), (d, det - 0.3)]
        v = sf.one(53 if kind in ("uuuh", "vaia") else 52, pitch, d, rng.i(80, 120), tail=0.6, bends=bends,
                   bend_range=7).mean(axis=1)
        v = v[:n_of(d + 0.5)]
        # A voz de coro é limpa demais: rouquidão (modulação rápida) e ar.
        t = np.arange(len(v)) / SR
        v = v * (1 + 0.35 * lp(rng.n(len(v)), 60.0, 1) * 8) + 0.05 * np.std(v) * hp(rng.n(len(v)), 1500.0)
        v = v / (np.std(v) + 1e-9) * np.minimum(1, t / rng.u(0.05, 0.2))
        dist = rng.u(0.3, 1.0)
        if dist < 0.6:
            v = lp(v, 2400.0, 1)
        st_place(out, pan(v * dist, rng.u(-0.9, 0.9)), start)
    return out / np.sqrt(max(1, voices))


def coro_massa(rng, sec, streams):
    """Massa de vozes de coro para o burburinho, num render só: quinze canais, cada um com a sua
    deriva de altura (fora do tom, sem degrau) e o seu lugar na arquibancada. Poucas vozes soltas
    soariam a coral; dezenas ao mesmo tempo viram o corpo de gente do salão."""
    tracks = []
    for ch in [c for c in range(16) if c != 9]:
        notes = []
        for _stream in range(streams):
            fem = rng.u(0, 1) < 0.3
            t = rng.u(0.0, 1.5)
            while t < sec:
                d = rng.u(0.5, 2.0)
                notes.append((t * 2, d * 2, rng.i(57, 67) if fem else rng.i(45, 57), rng.i(60, 115)))
                t += d + rng.u(0.0, 0.5)
        v, bends = rng.u(-0.5, 0.5), []
        for k in range(int(sec * 20)):
            v = max(-1.0, min(1.0, v + rng.u(-0.07, 0.07)))
            bends.append((k * 0.1, v))
        tracks.append({"ch": ch, "prog": 52 if ch % 3 else 53, "notes": notes, "bends": bends, "bend_range": 2,
                       "cc": [(0, 10, rng.i(6, 121))]})
    x = sf.render(tracks, 120.0, 0.25, 2.0)[:n_of(sec)]
    if len(x) < n_of(sec):
        x = np.concatenate([x, np.zeros((n_of(sec) - len(x), 2))])
    # Rouquidão e ar: a voz de coro é limpa demais para ser torcida.
    for chn in range(2):
        r = 1 + 0.3 * lp(rng.n(len(x)), 55.0, 1) * 8
        x[:, chn] = x[:, chn] * r + 0.04 * np.std(x[:, chn]) * hp(rng.n(len(x)), 1500.0)
    return x


def unit(x):
    return x / (np.std(x) + 1e-9)


def ar(rng, sec, excite):
    """O chiado de milhares de pessoas: o que faltava acima de 4 kHz."""
    n = n_of(sec)
    out = np.zeros((n, 2))
    for ch in range(2):
        p = bp(rng.n(n), 2200, 11000, 2)
        mod = 1 + (0.25 + 0.2 * excite) * lp(rng.n(n), 0.7, 1) * 35
        out[:, ch] = p / (np.std(p) + 1e-9) * np.clip(mod, 0.3, 2.0)
    return out


def voz_solta(rng, kind):
    """Uma pessoa (ou um grupinho) que se destaca: grito, assobio, palmas, 'uuu' de torcedor."""
    sec = 2.6
    out = np.zeros((n_of(sec), 2))
    p = rng.u(-0.9, 0.9)
    if kind == "assobio":
        for j in range(rng.i(1, 2)):
            st_place(out, pan(velho.whistle(rng, sec) * rng.u(0.5, 0.9), p + rng.u(-0.1, 0.1)), 0.05 + j * rng.u(0.5, 0.9))
    elif kind == "palmas":
        cl = aplauso_gravado(rng, 1.8, 2, ([0, 0.1, 0.6, 1], [0, 1, 0.7, 0]))
        st_place(out, cl * 0.8, 0.02)
    elif kind == "grito":
        for j in range(rng.i(1, 3)):
            fem = rng.u(0, 1) < 0.3
            f0 = (rng.u(230, 330) if fem else rng.u(140, 220))
            d = rng.u(0.5, 1.1)
            v = velho.crowd_voice(rng, d, [rng.pick(["a", "eh", "o", "e"])], f0,
                                  ([0, 0.2, 0.7, 1], [1.0, rng.u(1.2, 1.4), rng.u(1.1, 1.3), rng.u(0.8, 0.95)]), rng.u(0.6, 1.0), fem)
            v *= velho.env_adsr(len(v), 0.05, 0.1, 0.8, min(0.3, d * 0.4))
            st_place(out, pan(v * 0.25, p + rng.u(-0.15, 0.15)), 0.03 + j * rng.u(0.15, 0.5))
        st_place(out, coro(rng, 1.6, 2, "grito") * 0.12, 0.02)
    else:  # "uuu" comprido de um grupo
        st_place(out, coro(rng, 2.2, 4, "grito") * 0.3, 0.02)
        st_place(out, velho.crowd_reaction(rng, "grito", 2.2, 7) / 7.0 * 1.2, 0.02)
    out = hall(out, 0.5, 930 + rng.i(0, 9))
    for ch in range(2):
        out[:, ch] = lp(hp(out[:, ch], 180.0), 9000.0)
    if kind in ("grito", "grupo"):
        # Voz de perto tem consoante e ar: sem isso o grito some no meio do burburinho.
        out = velho.bands_st(out, (2, 58, 33, 7))
    return velho.level_st(velho.fade_st(velho.trim_st(out), 0.01, 0.5), -24.0, 0.8)


def canto(rng, bpm):
    """Palmas em coro: 'pá, pá, pá-pá-pá' com a batida de pé e um 'ôôô' no fim de cada volta."""
    beat = 60.0 / bpm
    bars = 4
    sec = bars * 4 * beat + 2.0
    out = np.zeros((n_of(sec), 2))
    pattern = [0.0, 1.0, 2.0, 2.5, 3.0]
    people = 46
    for person in range(people):
        late = abs(rng.g.normal(0.0, 0.028))
        dist = rng.u(0.3, 1.0)
        p = rng.u(-1, 1)
        join = 0 if rng.u(0, 1) < 0.5 else rng.i(1, 2)
        for bar in range(join, bars):
            for hit in pattern:
                if rng.u(0, 1) < 0.08:
                    continue
                c = layer(rng, "palma", rng.u(-5, 3), rng.u(0.012, 0.02), 600, 3000 + 7000 * dist, 2.0)
                st_place(out, pan(c * dist * rng.u(0.6, 1.0), p), 0.05 + (bar * 4 + hit) * beat + late + rng.u(-0.012, 0.012))
    for bar in range(bars):
        for hit in (0.0, 1.0, 2.0, 3.0):
            st_place(out, pan(layer(rng, "surdo", -6, 0.08, None, 300) * 0.8, rng.u(-0.3, 0.3)), 0.05 + (bar * 4 + hit) * beat)
    grow = np.interp(np.linspace(0, 1, len(out)), [0, 0.3, 0.85, 1], [0.35, 0.8, 1.0, 0.0])
    out = out * grow[:, None] / 6.0
    st_place(out, coro(rng, 3.0, 18, "grito") * 0.22, (bars - 1) * 4 * beat)
    out = hall(out, 0.6, 941)
    for ch in range(2):
        out[:, ch] = hp(out[:, ch], 90.0)
    return velho.level_st(velho.fade_st(velho.trim_st(out), 0.02, 1.2), -22.0, 0.85)


def suspense(rng):
    """A arquibancada pressente o fim: um 'ooo' que sobe em altura e em volume."""
    sec = 3.4
    out = coro(rng, sec, 30, "grito") * 0.9 + velho.crowd_reaction(rng, "grito", sec, 60) / 60.0 * 6.0
    out += 0.25 * ar(rng, sec, 0.8)[:len(out)] * np.linspace(0.2, 1.0, len(out))[:, None]
    out *= np.interp(np.linspace(0, 1, len(out)), [0, 0.7, 0.92, 1], [0.08, 0.75, 1.0, 0.0])[:, None]
    out = hall(out, 0.55, 951)
    return velho.level_st(velho.fade_st(velho.trim_st(velho.bands_st(out, (4, 46, 40, 10))), 0.05, 0.6), -19.0)


def flash(rng):
    """Os fotógrafos na grade: uma rajada de obturadores."""
    sec = 1.8
    out = np.zeros((n_of(sec), 2))
    for k in range(rng.i(14, 24)):
        at = abs(rng.g.normal(0.25, 0.4))
        if at > sec - 0.1:
            continue
        c = np.zeros(n_of(0.07))
        place(c, layer(rng, "baqueta", rng.u(-2, 6), 0.004, 1500, None, 1.0), 0.0)
        place(c, 0.7 * layer(rng, "clave", rng.u(2, 8), 0.006, 2000, None, 1.0), rng.u(0.022, 0.04))
        st_place(out, pan(c * rng.u(0.3, 1.0), rng.u(-1, 1)), at)
    return velho.level_st(velho.fade_st(out, 0.002, 0.3), -27.0, 0.6)


def laco(rng, excite, sec=48.0):
    """Burburinho em laço. excite 0,2 (calma), 0,6 (viva), 1,0 (quente). Cada camada entra com
    um peso fixo em relação ao fundo, para nenhuma tomar conta: fundo de ruído 1, falatório 1,
    coro 0,5 a 0,9, ar 0,3 a 0,6, e na quente o grito contínuo por cima de tudo."""
    total = sec + 3.0
    n = n_of(total)
    x = 1.0 * unit(velho.crowd_bed(rng, total, excite))[:n]
    x += 1.0 * unit(velho.babble(rng, total, int(70 + 60 * excite), min(1.0, excite)))[:n]
    x += (0.3 + 0.3 * excite) * unit(ar(rng, total, excite))[:n]
    x += (0.4 + 0.5 * excite) * unit(coro_massa(rng, total, 2 if excite < 0.4 else (3 if excite < 0.9 else 4)))[:n]
    if excite > 0.4:
        for k in range(int(8 + 14 * excite)):
            st_place(x, pan(velho.whistle(rng, sec) * rng.u(0.25, 0.7), rng.u(-1, 1)), rng.u(0.5, sec - 1))
        for k in range(int(4 + 8 * excite)):
            at = rng.u(0.5, sec - 4)
            st_place(x, unit(velho.crowd_reaction(rng, "grito", 2.4, 6)), at, rng.u(0.25, 0.5))
            st_place(x, unit(coro(rng, 2.2, 5, "grito")), at, rng.u(0.08, 0.16))
        waves = ([0, 0.15, 0.3, 0.5, 0.65, 0.8, 1.0], [0.15, 0.6, 0.2, 0.7, 0.25, 0.55, 0.15])
        x += (0.5 + 0.5 * (excite - 0.4)) * unit(aplauso_gravado(rng, total, 6, waves))[:n]
    if excite > 0.9:
        # Arena explodindo: grito contínuo por cima. Cada leva de gente dura uns 4 s, então uma
        # leva nova entra a cada segundo: o grito não tem começo nem fim dentro do laço.
        roar = np.zeros((n, 2))
        for at in np.arange(-3.0, total, 1.0):
            wave_ = velho.crowd_reaction(rng, "explode", 5.2, 36)
            if at < 0:
                wave_ = wave_[n_of(-at):]
            st_place(roar, wave_, max(0.0, float(at)))
        x += 1.3 * unit(roar)
    x = hall(x, 0.55, 905 + int(excite * 10))[:n]
    x = velho.loopify(x, 3.0)
    for ch in range(2):
        x[:, ch] = lp(hp(x[:, ch], 90.0), 12000.0)
    return x


def salto(x):
    """Quanto o trecho mais alto do laço passa do nível típico (dB, janelas de 0,2 s). Um laço
    de fundo não pode ter um momento que se destaque: ele se repetiria a cada volta."""
    m = x.mean(axis=1)
    w = n_of(0.2)
    db = np.array([10 * np.log10(np.mean(m[i:i + w] ** 2) + 1e-12) for i in range(0, len(m) - w, w)])
    return float(db.max() - np.median(db))


def torcida_lacos(rng):
    s = {}
    alvo = {0.2: ((7, 50, 34, 9), -24.0), 0.6: ((6, 46, 37, 11), -20.5), 1.0: ((5, 42, 40, 13), -17.5)}
    for name, excite in (("torcida_calma", 0.2), ("torcida_viva", 0.6), ("torcida_quente", 1.0)):
        bands, lufs = alvo[excite]
        x = laco(rng, excite)
        for ch in range(2):
            x[:, ch] = match_bands(x[:, ch], bands, 9.0, circular=True)
        s[name] = velho.level_st(x, lufs)
        print("  %s: o trecho mais alto passa %.1f dB do típico%s" % (name, salto(x), "  << ALTO DEMAIS" if salto(x) > 3.5 else ""))
    return s


def torcida_reacoes(rng):
    s = {}
    for k in range(5):
        x = velho.crowd_reaction(rng, "uuuh", 2.6, 140) + 5.0 * coro(rng, 2.6, 60, "uuuh")
        x += 0.5 * ar(rng, 2.6, 0.5)[:len(x)] * np.interp(np.linspace(0, 1, len(x)), [0, 0.1, 1], [0, 1, 0])[:, None]
        x = hall(x, 0.5, 910 + k)
        s["torcida_uuuh_%d" % (k + 1)] = velho.level_st(velho.fade_st(velho.trim_st(velho.bands_st(x, (9, 58, 27, 6)))), -19.0)
    for k in range(4):
        x = velho.crowd_reaction(rng, "grito", 3.8, 160) + 6.0 * coro(rng, 3.8, 70, "grito")
        x += aplauso_gravado(rng, 3.8, 4, ([0, 0.15, 0.5, 1], [0, 0.7, 0.5, 0])) * 3.0
        x += 1.0 * ar(rng, 3.8, 0.8)[:len(x)] * np.interp(np.linspace(0, 1, len(x)), [0, 0.08, 0.6, 1], [0, 1, 0.5, 0])[:, None]
        for j in range(4):
            st_place(x, pan(velho.whistle(rng, 3.6) * 0.3, rng.u(-1, 1)), rng.u(0.2, 2.2))
        x = hall(x, 0.5, 915 + k)
        s["torcida_grito_%d" % (k + 1)] = velho.level_st(velho.fade_st(velho.trim_st(velho.bands_st(x, (5, 45, 40, 10)))), -16.0)
    for k in range(3):
        sec = 8.5
        x = velho.crowd_reaction(rng, "explode", sec, 260)
        st_place(x, velho.crowd_reaction(rng, "explode", sec - 3.0, 200), 2.6, 0.8)
        x += 7.0 * coro(rng, sec, 110, "explode")
        x += aplauso_gravado(rng, sec, 7, ([0, 0.08, 0.4, 0.8, 1], [0, 0.8, 1.0, 0.6, 0])) * 5.0
        x += 1.6 * ar(rng, sec, 1.0)[:len(x)] * np.interp(np.linspace(0, 1, len(x)), [0, 0.04, 0.5, 1], [0, 1, 0.7, 0])[:, None]
        for j in range(12):
            st_place(x, pan(velho.whistle(rng, 6.0) * 0.35, rng.u(-1, 1)), rng.u(0.3, 6.0))
        x = hall(x, 0.55, 920 + k)
        s["torcida_explode_%d" % (k + 1)] = velho.level_st(
            velho.fade_st(velho.trim_st(velho.bands_st(x, (4, 42, 41, 13))), 0.005, 1.5), -14.0)
    for k in range(3):
        sec = 5.0 + k * 0.8
        x = aplauso_gravado(rng, sec, 9, ([0, 0.06, 0.5, 0.8, 1], [0, 1, 0.8, 0.45, 0])) * 4.0
        x += velho.crowd_reaction(rng, "grito", sec, 50) / 3.0 * 0.4 + coro(rng, sec, 20, "grito")
        for j in range(3):
            st_place(x, pan(velho.whistle(rng, 3.0) * 0.25, rng.u(-1, 1)), rng.u(0.3, 3.0))
        x = hall(x, 0.45, 925 + k)
        s["aplauso_%d" % (k + 1)] = velho.level_st(velho.fade_st(velho.trim_st(x), 0.005, 0.9), -17.0)
    for k in range(2):
        x = velho.crowd_reaction(rng, "vaia", 4.4, 180) + 6.0 * coro(rng, 4.4, 70, "vaia")
        x = hall(x, 0.5, 928 + k)
        s["vaia_%d" % (k + 1)] = velho.level_st(velho.fade_st(velho.trim_st(velho.bands_st(x, (16, 60, 20, 4)))), -19.0)
    return s


def torcida_solta(rng):
    s = {}
    kinds = ["grito", "assobio", "palmas", "grupo", "grito", "assobio", "grito", "grupo", "palmas", "grito"]
    for k, kind in enumerate(kinds):
        s["torcida_voz_%d" % (k + 1)] = voz_solta(rng, kind)
    s["torcida_canto_1"] = canto(rng, 112.0)
    s["torcida_canto_2"] = canto(rng, 126.0)
    for k in range(2):
        s["torcida_suspense_%d" % (k + 1)] = suspense(rng)
    for k in range(3):
        s["flash_%d" % (k + 1)] = flash(rng)
    return s


# Sons que mudaram de nome (um arquivo virou várias tomadas): o antigo sai da pasta.
VELHOS = ["torcida_explode.ogg", "aplauso.ogg", "vaia.ogg"]


def main():
    only = ""
    for a in sys.argv[1:]:
        if a.startswith("--so="):
            only = a[5:]
    s = {}
    if only in ("", "golpes"):
        s.update(golpes(Rng(4251)))
    if only in ("", "quedas"):
        s.update(quedas(Rng(4252)))
    if only in ("", "sinos"):
        s.update(sinos())
    # A torcida do jogo é gravada desde a 4.63 (gera_torcida.py). A sintetizada só sai com `--so=torcida`, e escreve por cima dela.
    if only in ("torcida", "lacos"):
        s.update(torcida_lacos(Rng(4253)))
    if only in ("torcida", "reacoes"):
        s.update(torcida_reacoes(Rng(4254)))
    if only in ("torcida", "solta"):
        s.update(torcida_solta(Rng(4255)))
    if only in ("torcida", "reacoes"):
        for name in VELHOS:
            for ext in ("", ".import"):
                path = os.path.join(OUT, name + ext)
                if os.path.exists(path):
                    os.remove(path)
    for name, x in s.items():
        long_ = len(x) / SR > 1.6 or x.ndim == 2
        path = os.path.join(OUT, name + (".ogg" if long_ else ".wav"))
        other = os.path.join(OUT, name + (".wav" if long_ else ".ogg"))
        if os.path.exists(other):
            os.remove(other)
        if long_:
            save_ogg(path, x, 3 if x.ndim == 2 else 4)
        else:
            save_wav(path, x)
        print(report(name, x))


if __name__ == "__main__":
    main()
