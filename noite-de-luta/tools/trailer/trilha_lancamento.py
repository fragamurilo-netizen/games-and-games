"""Trilha dos vídeos de lançamento, feita com os instrumentos de gera_musica.py (tudo sintetizado, sem
amostra nem música de terceiros). 128 BPM, mi menor, um compasso = 1,875 s.
Uso: python3 trilha_lancamento.py SAIDA.wav iirDDmm…e   (uma letra por compasso)
  i entrada  r subida  x pancada e silêncio  D refrão  m base  b quebra  c clímax  e fim"""
import os
import sys
import wave

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import gera_musica as g  # noqa: E402

BPM = 128.0
BEAT = 60.0 / BPM
BAR = BEAT * 4
ROOT = {"E": "E2", "C": "C2", "D": "D2", "G": "G2", "A": "A2", "B": "B1"}
FIFTH = {"E": "B2", "C": "G2", "D": "A2", "G": "D3", "A": "E3", "B": "F#2"}
PROG = {"D": "ECGD", "m": "EECD", "b": "CDEE", "c": "ECGB", "i": "EEEC", "r": "D", "x": "E", "e": "E"}


def main(out, form):
    n = len(form)
    rng = g.Rng(12801)
    dr = g.Drums(12802, "trap")
    rk = g.Drums(12803, "rock")
    mix = g.Mix(BAR * n + 4.0)
    T = lambda b, q=0.0: (b * 4 + q) * BEAT  # noqa: E731
    count = 0
    chords = []
    for b, k in enumerate(form):
        count = count + 1 if b and form[b - 1] == k else 0
        chords.append(PROG[k][count % len(PROG[k])])
    for b, k in enumerate(form):
        c = chords[b]
        r0, r5 = g.hz(ROOT[c]), g.hz(FIFTH[c])
        first = b == 0 or form[b - 1] != k
        third = 1.189 if c in "EAB" else 1.26
        if k in "ir":
            mix.add(g.pad(rng, [r0 * 2, r5 * 2, r0 * 4 * third], BAR + 0.6, 700.0 + 60 * b, 0.5), T(b), 0.75, 0, 0.6)
            # Pulso de coração, a batida do nome do jogo.
            for q in (0.0, 0.5):
                mix.add(g.sine_sweep(0.3, 90, 42, 0.03, 0.12), T(b, q), 0.75 if q == 0 else 0.5, 0, 0.1)
            if k == "i" and first:
                mix.add(g.braam(rng, g.hz("E2"), BAR * 1.4), T(b), 0.4, 0, 0.5)
            if b % 2:
                mix.add(rk.tom(90.0), T(b, 2.0), 0.55, -0.2, 0.5)
                mix.add(rk.tom(70.0), T(b, 3.0), 0.6, 0.2, 0.5)
        if k == "r":
            mix.add(g.riser(rng, BAR), T(b), 0.42, 0, 0.4)
            for q in range(12):
                mix.add(dr.snare(), T(b, q * 0.25), 0.10 + 0.035 * q, 0, 0.25)
            mix.add(g.rev_cymbal(dr, BAR * 0.9), T(b + 1) - BAR * 0.9, 0.4, 0, 0.3)
        if k == "x":
            mix.add(g.boom(rng, 2.6), T(b), 1.0, 0, 0.5)
            mix.add(g.braam(rng, g.hz("E2"), BAR), T(b), 0.55, 0, 0.5)
            mix.add(dr.crash(), T(b), 0.4, 0, 0.4)
        if k in "Dc":
            for q in ([0.0, 0.75, 1.5, 2.5, 3.25] if k == "c" or b % 2 else [0.0, 1.5, 2.5]):
                mix.add(dr.kick(), T(b, q), 0.68)
            for q in (1.0, 3.0) if k == "c" else (2.0,):
                mix.add(dr.snare(), T(b, q), 0.6, 0.05, 0.3)
                mix.add(dr.clap(), T(b, q), 0.55, -0.05, 0.35)
            for q in range(16 if k == "c" else 8):
                mix.add(dr.hat(), T(b, q * (0.25 if k == "c" else 0.5)), 0.2 if q % 2 == 0 else 0.13, 0.35, 0.05)
            if first:
                mix.add(dr.crash(), T(b), 0.45, -0.3, 0.3)
                mix.add(g.boom(rng), T(b), 0.7, 0, 0.25)
            for q, d in ((0, 1.4), (1.5, 0.9), (2.5, 1.4)):
                mix.add(g.bass808(rng, r0, BEAT * d), T(b, q), 0.33)
            mix.add(g.pad(rng, [r0 * 2, r5 * 2, r0 * 4 * third], BAR + 0.4, 1300.0, 0.2), T(b), 0.45, 0, 0.6)
        if k == "m":
            for q in (0.0, 1.5, 2.75) if b % 2 else (0.0, 2.5):
                mix.add(dr.kick(), T(b, q), 0.6)
            mix.add(dr.clap(), T(b, 1.0), 0.42, -0.05, 0.3)
            mix.add(dr.clap(), T(b, 3.0), 0.45, 0.05, 0.3)
            for q in range(8):
                mix.add(dr.hat(), T(b, q * 0.5), 0.17 if q % 2 else 0.11, 0.35, 0.05)
            for q in range(8):
                mix.add(g.pick_bass(rng, r0, BEAT * 0.45, 0.35), T(b, q * 0.5), 0.34)
            mix.add(g.pad(rng, [r0 * 2, r5 * 2, r0 * 4 * third], BAR + 0.4, 1000.0, 0.2), T(b), 0.5, 0, 0.6)
            for q, nm in ((0, "E4"), (0.75, "G4"), (1.5, "B4"), (2.25, "A4"), (3.0, "G4")):
                mix.add(g.lead(rng, g.hz(nm), BEAT * 0.35, 0.6), T(b, q), 0.16, -0.3, 0.6)
            if first:
                mix.add(g.boom(rng), T(b), 0.55, 0, 0.3)
        if k == "b":
            mix.add(g.pad(rng, [r0 * 2, r5 * 2, r0 * 4 * third, r0 * 4 * 1.4983], BAR + 0.8, 1100.0, 0.4), T(b), 0.9, 0, 0.7)
            mix.add(dr.kick(), T(b), 0.55, 0, 0.1)
            mix.add(rk.tom(80.0), T(b, 2.5), 0.4, 0.2, 0.5)
            for q in range(4):
                mix.add(dr.hat(), T(b, q), 0.12, 0.3, 0.2)
            mix.add(g.bass808(rng, r0, BEAT * 3), T(b), 0.3)
        if k in "cb" or (k == "D" and count):
            motif = [("E5", 0.0, 1.0), ("G5", 1.0, 0.5), ("F#5", 1.5, 0.5), ("D5", 2.0, 1.0), ("B4", 3.0, 1.0)] if b % 2 == 0 else \
                [("C5", 0.0, 1.5), ("D5", 1.5, 0.5), ("E5", 2.0, 2.0)]
            for nm, q, d in motif:
                mix.add(g.lead(rng, g.hz(nm), BEAT * d * 0.95, 0.7 if k == "b" else 1.0), T(b, q), 0.2 if k == "b" else 0.3, 0.12, 0.6)
        if k == "e" and first:
            mix.add(g.boom(rng, 3.0), T(b), 1.0, 0, 0.5)
            mix.add(g.braam(rng, g.hz("E2"), BAR * 1.8), T(b), 0.6, 0, 0.6)
            mix.add(dr.crash(), T(b), 0.45, 0, 0.5)
            mix.add(g.pad(rng, [r0 * 2, r5 * 2, r0 * 4 * third], BAR * max(1.5, n - b), 900.0, 0.05), T(b), 0.6, 0, 0.7)
            for q in (0.0, 0.5, 4.0, 4.5):
                mix.add(g.sine_sweep(0.3, 90, 42, 0.03, 0.12), T(b, q), 0.6, 0, 0.1)
        # Virada antes de cada parte cheia.
        if b + 1 < n and form[b + 1] in "Dcx" and k not in "Dcxr":
            for j, q in enumerate((3.0, 3.25, 3.5, 3.75)):
                mix.add(rk.tom([200.0, 160.0, 120.0, 90.0][j]), T(b, q), 0.5, 0.2, 0.3)
            mix.add(g.rev_cymbal(dr, 1.4), T(b + 1) - 1.4, 0.35, 0, 0.3)
    for side, sd in ((-0.75, 12810), (0.75, 12811)):
        gr = g.Rng(sd)
        bus = np.zeros(mix.n)
        for b, k in enumerate(form):
            if k not in "Dc":
                continue
            r0 = g.hz(ROOT[chords[b]])
            pat = [(q, 0.24, q != 0) for q in (0, 0.5, 0.75, 1.5, 1.75, 2.5, 2.75, 3.25, 3.5)] if k == "D" else \
                [(0, 1.4, False), (1.5, 0.9, False), (2.5, 1.4, False)]
            for q, d, mute in pat:
                s = g.guitar_notes(gr, [r0, r0 * 1.4983] if mute else [r0, r0 * 1.4983, r0 * 2], BEAT * (d if mute else max(d, 0.7)), mute)
                i = g.n_of(T(b, q) + gr.u(0, 0.007))
                m = min(len(s), mix.n - i)
                bus[i:i + m] += s[:m] * (0.75 if mute else 1.0)
        if np.any(bus):
            mix.add(g.amp_cab(bus, 14.0), 0.0, 0.4, side, 0.12)
    x = g.finish(g.master(mix, g.irs(12820, 1.7)), BAR * n, -14.5)
    # Fim: 0,8 s de saída suave.
    f = g.n_of(0.8)
    x[-f:] *= np.linspace(1, 0, f)[:, None] ** 1.5
    with wave.open(out, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(g.SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    print(out, "%.2f s" % (len(x) / g.SR))


main(sys.argv[1], sys.argv[2])
