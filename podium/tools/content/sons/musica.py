#!/usr/bin/env python3
"""Música e identidade sonora do Podium: composições próprias, tocadas pela orquestra sampleada GeneralUser GS (FluidSynth).
O motivo da marca são três notas que sobem, os três degraus: lá, ré, lá (e o fá sustenido que abre o acorde).
python3 musica.py [nome ...]"""
import sys, tempfile
from concurrent.futures import ThreadPoolExecutor
import mido
from base import *
PIANO, GLOCK, VIBRA, MARIMBA, SINOS, CORDAS, TREMOLO, PIZZ, HARPA, TIMP, CORDAS2, CORO, TROMPETE, TROMBONE, TROMPA, METAIS, FLAUTA, BAIXO, PAD, TAIKO, CELLO, VIOLAO, ACORDEAO, TUBA, CLARINETE = 0, 9, 11, 12, 14, 48, 44, 45, 46, 47, 49, 52, 56, 57, 60, 61, 73, 38, 89, 116, 42, 24, 21, 58, 71


class Peca:
    def __init__(s, bpm, sd=1): s.b = 60 / bpm; s.v = {}; s.r = np.random.default_rng(sd)
    def nota(s, ins, t, d, n, v=80, pan=None, solto=.010):
        """ins: programa GM ou 'kit'/'orq' (percussão). t e d em tempos."""
        s.v.setdefault((ins, pan), []).append((max(0, t * s.b + s.r.normal(0, solto) * (0.6 if ins in ("kit",) else 1)), max(.05, d * s.b), n, int(np.clip(v + s.r.normal(0, 4), 1, 127))))
    def acorde(s, ins, t, d, ns, v=70, pan=None):
        for n in ns: s.nota(ins, t, d, n, v, pan)
    def linha(s, ins, t0, ns, v=85, pan=None, oit=0, liga=.96):
        for t, d, n in ns: s.nota(ins, t0 + t, d * liga, n + oit, v, pan)
    def toca(s, dur, ganho=.5, rev=(.75, .3, .9, .5)):
        """Cada instrumento num canal; mais de 15, em passadas somadas."""
        ks = list(s.v); y = np.zeros((int(SR * (dur + 6)), 2)); mel = [k for k in ks if k[0] not in ("kit", "orq")]; per = [k for k in ks if k[0] in ("kit", "orq")]
        grupos = [mel[i:i + 14] for i in range(0, len(mel), 14)] or [[]]; passadas = [(g, per[i] if i < len(per) else None) for i, g in enumerate(grupos + [[]] * max(0, len(per) - len(grupos)))]
        for g, p in passadas:
            m = mido.MidiFile(ticks_per_beat=1000); tr = mido.MidiTrack(); m.tracks.append(tr); ev = []
            ch = [c for c in range(16) if c != 9]
            for c, k in list(zip(ch, g)) + ([(9, p)] if p else []):
                prog = {"kit": 0, "orq": 48}.get(k[0], k[0]); ev.append((0, 0, mido.Message("program_change", channel=c, program=prog))); ev.append((0, 0, mido.Message("control_change", channel=c, control=10, value=int(64 + 63 * (k[1] or 0))))); ev.append((0, 0, mido.Message("control_change", channel=c, control=91, value=70)))
                for t, d, n, v in s.v[k]: ev.append((t, 2, mido.Message("note_on", channel=c, note=int(n), velocity=v))); ev.append((t + d, 1, mido.Message("note_off", channel=c, note=int(n))))
            ev.sort(key=lambda e: (e[0], e[1])); a = 0
            for t, _, msg in ev: k = int(t * 2000); msg.time = k - a; a = k; tr.append(msg)      # 120 bpm: 2000 pulsos por segundo
            with tempfile.TemporaryDirectory() as td:
                m.save(td + "/a.mid"); subprocess.run(["fluidsynth", "-ni", "-q", "-g", str(ganho), "-r", str(SR), "-o", f"synth.reverb.room-size={rev[0]}", "-o", f"synth.reverb.damp={rev[1]}", "-o", f"synth.reverb.width={rev[2] * 100 / 100}", "-o", f"synth.reverb.level={rev[3]}", "-F", td + "/a.wav", FONTES + "/orquestra.sf2", td + "/a.mid"], check=True, capture_output=True)
                x = ler(td + "/a.wav", 2); n = min(len(x), len(y)); y[:n] += x[:n]
        return y


def volta(y, dur):
    n = int(SR * dur); z = y[:n].copy(); c = y[n:n * 2]; z[:len(c)] += c; return z
def acaba(y, forca=.24, ar=2.5):
    """Mixagem final: limpa o grave, abre o agudo, cola com compressão suave e segura os picos."""
    y = filtro(y, 30); y = sino(sino(sino(y, 95, 1.5, .8), 380, -2.5, .8), 7500, ar, .6)
    e = np.sqrt(signal.fftconvolve(np.mean(y ** 2, 1), np.ones(4000) / 4000, "same").clip(1e-9)); m = np.sqrt(np.mean(y ** 2)) * 1.1; g = np.minimum(1, (e / m) ** -.35); y = y * g[:, None]
    y = y / nivel(y) * forca; return np.where(np.abs(y) > .75, np.sign(y) * (.75 + .22 * np.tanh((np.abs(y) - .75) / .22)), y)
def bat(p, t, forte=1.0, orq=True):
    p.nota(TAIKO, t, 1, 45, 118 * forte); p.nota(TIMP, t, 2, 38, 112 * forte); p.nota("orq", t, 1, 36, 110 * forte)
    if orq: p.nota("orq", t, 2, 49, 92 * forte)


# acordes: (baixo, vozes)
D, Bm, G_, A_, Fm, Em = (38, [62, 66, 69, 74]), (35, [62, 66, 71, 74]), (31, [59, 62, 67, 74]), (33, [61, 64, 69, 73]), (30, [61, 66, 69, 73]), (40, [59, 64, 67, 71])
MOTIVO = [(0, .5, 69), (.5, .5, 74), (1, 3, 81)]
TEMA = [[(0, .5, 69), (.5, .5, 74), (1, 2, 81), (3, 1, 78)], [(0, 1.5, 79), (1.5, .5, 78), (2, 2, 74)], [(0, .5, 71), (.5, .5, 74), (1, 2, 79), (3, 1, 78)], [(0, 1.5, 76), (1.5, .5, 74), (2, 2, 73)],
        [(0, .5, 69), (.5, .5, 74), (1, 2, 81), (3, 1, 83)], [(0, 1.5, 85), (1.5, .5, 83), (2, 2, 81)], [(0, 1, 79), (1, 1, 78), (2, 1, 76), (3, 1, 78)], [(0, 1, 76), (1, 3, 74)]]
PROG = [D, Bm, G_, A_, D, Fm, G_, A_]


def tema():
    p = Peca(104, 1); n = 0
    def pulso(b, c, v, oito=True):
        for k in range(8): p.nota(CELLO, b + k * .5, .42, c[0] + 12, v * (1 if k % 4 == 0 else .72), -.15); p.nota(BAIXO, b + k * .5, .4, c[0], v * (.95 if k % 2 == 0 else .6))
        if oito:
            for k in range(16): p.nota(PIZZ, b + k * .25, .2, c[1][[0, 2, 1, 3][k % 4]] + (12 if k % 8 > 3 else 0), v * (.8 if k % 4 == 0 else .5), .35)
    def bateria(b, f, vira=False):
        for q in range(4):
            if q in (0, 2): p.nota("kit", b + q, .5, 36, 108 * f)
            p.nota("kit", b + q + .5, .2, 42, 46 * f); p.nota("kit", b + q, .2, 42, 58 * f)
            if q in (1, 3): p.nota("kit", b + q, .5, 40, 92 * f); p.nota("kit", b + q, .5, 39, 60 * f)
        p.nota("kit", b + 2.75, .3, 36, 80 * f); p.nota(TAIKO, b, 1, 43, 90 * f); p.nota(TAIKO, b + 1.5, 1, 48, 62 * f); p.nota(TAIKO, b + 2.5, 1, 48, 70 * f)
        if vira:
            for k in range(8): p.nota(TAIKO, b + 2 + k * .25, .3, 45 + k % 3, 60 + k * 7)
    # A: piano com o motivo, pulsação crescendo
    for i in range(8):
        b = i * 4; c = PROG[i]; p.acorde(PAD, b, 4, c[1], 52); p.acorde(CORDAS, b, 4, [x - 12 for x in c[1][:3]], 44 + i * 3)
        if i % 2 == 0: p.linha(PIANO, b, [(0, .5, 69), (.5, .5, 74), (1, 2.6, [81, 79, 78, 79][i // 2])], 78); p.linha(GLOCK, b + 1, [(0, 2, [81, 79, 78, 79][i // 2])], 46, .4)
        p.nota(PIANO, b, 3.8, c[0] + 12, 60)
        if i >= 2: pulso(b, c, 58 + i * 3, i >= 4)
        for q in range(4): p.nota("kit", b + q, .3, 42, 30 + i * 4)
        if i >= 4: p.nota(TAIKO, b, 1, 43, 60 + i * 5)
    for k in range(8): p.nota("orq", 30 + k * .25, .25, 38, 30 + k * 10)
    # B: tema nas trompas e cordas
    for i in range(8):
        b = 32 + i * 4; c = PROG[i]; pulso(b, c, 78); bateria(b, .92, i == 7); p.acorde(CORDAS, b, 4, c[1], 64)
        p.linha(TROMPA, b, TEMA[i], 98, -.3, -12); p.linha(CORDAS2, b, TEMA[i], 84, .2); p.acorde(TROMBONE, b, 3.8, [c[0] + 12, c[0] + 19], 58, .3)
        if i % 4 == 0: bat(p, b, .95)
    # C: respiro com coro e harpa
    for i, c in enumerate([Bm, G_, D, A_, Bm, G_, Em, A_]):
        b = 64 + i * 4; p.acorde(CORO, b, 4, c[1][:3], 66); p.acorde(CORDAS, b, 4, [x - 12 for x in c[1][:3]], 56); p.nota(CORDAS, b, 4, c[0] + 12, 62)
        for k in range(8): p.nota(HARPA, b + k * .5, 1.2, sorted(c[1] + [c[1][0] + 12, c[1][1] + 12])[[0, 1, 2, 3, 4, 5, 3, 2][k]], 60 - k, .3)
        p.linha(CLARINETE if i < 4 else TROMPA, b, [[(0, 3, 78), (3, 1, 76)], [(0, 3, 74), (3, 1, 76)], [(0, 3, 78), (3, 1, 81)], [(0, 4, 76)], [(0, 3, 78), (3, 1, 76)], [(0, 3, 79), (3, 1, 78)], [(0, 2, 76), (2, 2, 79)], [(0, 4, 81)]][i], 74, -.2, -12 if i >= 4 else 0)
        if i >= 4: pulso(b, c, 48 + i * 5, i >= 6); p.nota(TAIKO, b, 1, 43, 55 + i * 6)
    for k in range(16): p.nota("orq", 92 + k * .25, .25, 38, 24 + k * 6); p.nota(TIMP, 92 + k * .25, .3, 45, 34 + k * 5)
    # D: tema inteiro com metais
    for i in range(8):
        b = 96 + i * 4; c = PROG[i]; pulso(b, c, 88); bateria(b, 1.05, i in (3, 7)); p.acorde(CORDAS, b, 4, c[1], 76); p.acorde(CORO, b, 4, c[1][:3], 58)
        p.linha(TROMPETE, b, TEMA[i], 100, .15); p.linha(METAIS, b, TEMA[i], 88, -.2, -12); p.linha(CORDAS2, b, TEMA[i], 92, .3, 12 if i < 4 else 0); p.linha(TROMPA, b, TEMA[i], 90, -.35, -12)
        p.acorde(TROMBONE, b, 3.8, [c[0] + 12, c[0] + 19, c[0] + 24], 78, .3); p.nota(TUBA, b, 3.8, c[0] + 12, 74)
        if i % 2 == 0: bat(p, b, 1)
    # E: desce e entrega para o começo
    for i, c in enumerate([D, Bm, G_, A_]):
        b = 128 + i * 4; f = 1 - i * .18; pulso(b, c, 80 * f, i < 2); p.acorde(CORDAS, b, 4, c[1], 66 * f); p.nota(TAIKO, b, 1, 43, 80 * f)
        p.linha(TROMPA if i < 2 else PIANO, b, [(0, .5, 69), (.5, .5, 74), (1, 2.8, [81, 78, 79, 76][i])], 84 * f + 8, -.2, -12 if i < 2 else 0)
        if i < 2: bateria(b, .8 * f)
    bat(p, 128, .9); d = 144 * p.b; return volta(p.toca(d), d), .30, 5


def cerimonia():
    p = Peca(76, 2)   # fanfarra e hino solene
    F = [(0, .75, 69), (.75, .25, 69), (1, 1, 74), (2, 1, 78), (3, 1, 81), (4, 1.5, 83), (5.5, .5, 81), (6, 2, 78), (8, .75, 74), (8.75, .25, 76), (9, 1, 78), (10, 1, 79), (11, 1, 83), (12, 4, 81)]
    for ins, o, v, pan in [(TROMPETE, 0, 104, -.2), (TROMPETE, -5, 74, .2), (TROMPA, -12, 96, -.4), (METAIS, -12, 74, .3)]:
        p.linha(ins, 0, [(t, d, n + o if o != -5 else [n - 3, n - 4, n - 5][int(t) % 3]) for t, d, n in F] if o != -5 else [(t, d, {69: 66, 74: 69, 78: 74, 81: 78, 83: 79, 76: 73, 79: 76}[n]) for t, d, n in F], v, pan)
    for t, c in [(0, D), (4, G_), (6, D), (8, Bm), (10, Em), (12, A_)]: p.acorde(TROMBONE, t, 2 if t in (4, 6, 8, 10) else 3.9, [c[0] + 12, c[0] + 19, c[0] + 24], 80, .3); p.nota(TUBA, t, 2, c[0] + 12, 80); p.nota(TIMP, t, 1, c[0] + 12 if c[0] + 12 < 50 else c[0], 104)
    for k in range(12): p.nota("orq", 13 + k * .25, .25, 38, 34 + k * 7)
    bat(p, 0, .9); bat(p, 12, .8)
    H = [[(0, 2, 74), (2, 1, 76), (3, 1, 78)], [(0, 3, 79), (3, 1, 78)], [(0, 2, 76), (2, 2, 81)], [(0, 4, 78)], [(0, 2, 83), (2, 1, 81), (3, 1, 79)], [(0, 3, 78), (3, 1, 74)], [(0, 2, 76), (2, 1, 78), (3, 1, 76)], [(0, 4, 74)]]
    C = [D, G_, A_, D, G_, Bm, A_, D]
    for vez in range(2):
        for i in range(8):
            b = 16 + vez * 32 + i * 4; c = C[i]; v = 68 + vez * 18; p.linha(CORDAS2, b, H[i], v + 12, -.2); p.linha(TROMPA, b, H[i], v, .3, -12); p.acorde(CORDAS, b, 4, c[1], v - 8); p.nota(CORDAS, b, 4, c[0] + 12, v); p.nota(TUBA, b, 3.9, c[0] + 12, v - 14)
            if vez: p.linha(TROMPETE, b, H[i], 88, .1); p.acorde(CORO, b, 4, c[1][:3], 74); p.acorde(TROMBONE, b, 3.9, [c[0] + 12, c[0] + 19, c[0] + 24], 74, .35); p.nota(TIMP, b, 1.5, max(c[0], 33), 84); p.nota(SINOS, b, 3, c[1][3], 50, .4)
            else: [p.nota(HARPA, b + k * .5, 1.2, (c[1] + [c[1][0] + 12])[k % 5], 52, .3) for k in range(8)]
        if vez == 0: [p.nota("orq", 44 + k * .25, .25, 38, 26 + k * 5) for k in range(16)]; bat(p, 48, .9)
    d = 80 * p.b; return volta(p.toca(d, rev=(.88, .25, 1, .6)), d), .30, 5


def resultado():
    p = Peca(96, 3); C = [G_, D, Em, Bm, G_, D, A_, A_]   # tabela: leve, confiante
    for i in range(16):
        b = i * 4; c = C[i % 8]; p.acorde(PAD, b, 4, c[1], 50); p.nota(BAIXO, b, 1.4, c[0], 80); p.nota(BAIXO, b + 1.5, .4, c[0], 62); p.nota(BAIXO, b + 2.5, 1.2, c[0] + 7, 70)
        for k in range(8): p.nota(MARIMBA, b + k * .5, .3, c[1][[0, 2, 1, 3, 2, 1, 3, 2][k]], 62 - 14 * (k % 2), .3)
        p.nota("kit", b, .5, 36, 84); p.nota("kit", b + 2.5, .5, 36, 70); [p.nota("kit", b + q, .5, 39, 56) for q in (1, 3)]; [p.nota("kit", b + k * .5, .2, 42, 44 - 12 * (k % 2)) for k in range(8)]
        if i >= 8: p.acorde(CORDAS, b, 4, c[1][:3], 54)
        if i % 4 == 0: p.linha(VIBRA, b, MOTIVO, 70, -.3)
        elif i % 4 == 2: p.linha(VIBRA, b, [(0, .5, 71), (.5, .5, 74), (1, 3, 79)], 64, -.3)
    d = 64 * p.b; return volta(p.toca(d), d), .22, 4


def tensao():
    p = Peca(126, 4)
    for i in range(16):
        b = i * 4; r = [38, 38, 41, 36][i // 2 % 4]
        for k in range(16): p.nota(CELLO, b + k * .25, .2, r + 12 + (12 if k in (3, 6, 11, 14) else 0), 92 if k % 4 == 0 else 62, -.2); p.nota(BAIXO, b + k * .25, .2, r, 80 if k % 4 == 0 else 50)
        p.acorde(TREMOLO, b, 4, [r + 24, r + 27, r + 31], 58 + (i % 8) * 4, .2)
        for q in range(4): p.nota("kit", b + q, .4, 36, 96); [p.nota("kit", b + q + e * .25, .15, 42, 50 if e == 2 else 34) for e in range(4)]
        for t in (0, .75, 1.5, 2.5, 3.25): p.nota(TAIKO, b + t, .6, 43 if t == 0 else 48, 100 if t == 0 else 74)
        for k, n in enumerate([r + 36, r + 39, r + 43, r + 39] * 2): p.nota(PIZZ, b + k * .5 + .25, .2, n, 72, .35)
        if i >= 8 and i % 2 == 0: p.linha(TROMPA, b, [(0, .5, r + 19), (.5, .5, r + 24), (1, 5, r + 27)], 88, -.3)
        if i % 4 == 0: bat(p, b, .85)
    d = 64 * p.b; return volta(p.toca(d), d), .28, 4


def samba():
    p = Peca(104, 5); tam = [1, 0, 1, 0, 1, 1, 0, 1, 0, 1, 1, 0, 1, 0, 1, 0]; P = [[45, 60, 64, 67, 71], [38, 57, 60, 65, 69], [43, 59, 62, 65, 69], [48, 59, 64, 67, 71]]
    ML = [[(0, .75, 76), (1, .5, 79), (1.75, .75, 78), (2.75, 1, 76)], [(0, .75, 74), (1, .5, 77), (1.75, 2, 76)], [(0, .75, 74), (1, .5, 71), (1.75, .75, 74), (2.75, 1, 77)], [(0, 2.5, 76), (3, .5, 74), (3.5, .5, 72)]]
    for i in range(16):
        b = i * 4; c = P[i % 4]
        for q in range(4): p.nota("kit", b + q, .6, 41 if q % 2 else 45, 112 if q % 2 else 70); p.nota("kit", b + q, .5, 36, 78 if q % 2 else 50)
        for k in range(16):
            p.nota("kit", b + k * .25, .1, 82 if k % 4 in (0, 3) else 70, 72 if k % 4 in (0, 3) else 40); p.nota("kit", b + k * .25, .1, 54, 62 if k % 4 == 0 else 30)
            if tam[k]: p.nota("kit", b + k * .25, .1, 76, 80); p.nota("kit", b + k * .25, .1, 37, 40)
            if tam[(k + 3) % 16]: p.acorde(VIOLAO, b + k * .25, .22, c[1:], 74, -.3)
            if k in (2, 6, 7, 10, 14): p.nota("kit", b + k * .25, .2, [78, 79][k % 2], 60)
        for t in (0, 1.5, 2, 3.5): p.nota(33, b + t, .45, c[0] if t in (0, 1.5) else c[0] + 7 - 12, 96)
        p.linha(FLAUTA if i < 8 else ACORDEAO, b, ML[i % 4], 88, .2, 12 if i < 8 else 0)
        if i >= 8: p.linha(TROMPETE, b, ML[i % 4], 62, .35)
    d = 64 * p.b; return volta(p.toca(d, rev=(.45, .4, .8, .3)), d), .28, 4


def valsa():
    p = Peca(138, 6); P = [[45, 57, 60, 64], [41, 57, 60, 65], [48, 55, 60, 64], [43, 55, 59, 62], [50, 57, 62, 65], [45, 57, 60, 64], [40, 56, 59, 64], [45, 57, 60, 64]]
    ML = [[(0, 2, 76), (2, 1, 72)], [(0, 1, 69), (1, 1, 72), (2, 1, 77)], [(0, 2, 76), (2, 1, 79)], [(0, 3, 74)], [(0, 1, 77), (1, 1, 76), (2, 1, 74)], [(0, 2, 72), (2, 1, 76)], [(0, 1, 74), (1, 1, 71), (2, 1, 68)], [(0, 3, 69)]]
    for i in range(48):
        b = i * 3; c = P[i % 8]; f = [.62, .8, 1.0, .7, .9, 1.05][i // 8]; p.nota(CELLO, b, 1.2, c[0], 84 * f, -.2); [p.acorde(PIZZ if i // 8 not in (2, 5) else CORDAS, b + q, .5, c[1:], 58 * f, .2) for q in (1, 2)]
        p.acorde(CORDAS, b, 3, c[1:], 48 * f); s = i // 8; p.linha([FLAUTA, CLARINETE, CORDAS2, PIANO, FLAUTA, CORDAS2][s], b, ML[i % 8], 96 * f, -.1, 12 if s in (0, 2, 4, 5) else 0)
        if s in (2, 5): p.linha(TROMPA, b, ML[i % 8], 74, .3); p.nota(TIMP, b, 1, 45 if c[0] in (45, 41) else 40, 62)
        if s >= 1: p.linha(GLOCK, b, ML[i % 8][:1], 50, .4, 12)
        if i % 8 == 0 and s: p.nota("orq", b, 2, 49, 60 * f)
    d = 144 * p.b; return volta(p.toca(d, rev=(.8, .3, 1, .55)), d), .28, 4


# ---------------------------------------------------------------- vinhetas
def cena(n, k=1.0): x = ler("cena/" + n + ".flac"); return tom(x, k) / np.abs(x).max()
def poe(y, x, t, g):
    x = x if x.ndim == 2 else np.stack([x, x], 1); i = int(SR * t); n = min(len(x), len(y) - i); y[i:i + n] += x[:n] * g
def curto(y, d, some=.6):
    y = y[:int(SR * d)]; k = int(SR * some); y[-k:] *= np.linspace(1, 0, k)[:, None] ** 1.5; return y
def vinheta_logo():      # a marca: três degraus e o acorde que abre
    p = Peca(100, 7); s = [(.9, .4, 69), (1.4, .4, 74), (1.9, 4, 81)]
    for ins, o, v, pan in [(TROMPA, -12, 108, -.3), (TROMPETE, 0, 88, .2), (PIANO, 0, 96, 0), (SINOS, 0, 78, .3), (CORDAS2, 0, 90, -.1)]: p.linha(ins, 0, s, v, pan, o)
    p.acorde(CORDAS, 1.9, 4.2, [50, 57, 62, 66, 69, 74], 92); p.acorde(CORO, 1.9, 4.2, [62, 66, 69], 74); p.acorde(METAIS, 1.9, 4, [50, 57, 62, 66], 82, .2); p.nota(BAIXO, 1.9, 4, 26, 104); bat(p, .9, .55, False); bat(p, 1.4, .72, False); bat(p, 1.9, 1.08)
    y = p.toca(5.2, rev=(.9, .2, 1, .7)); y = y / np.abs(y).max(); poe(y, cena("risers-and-fallers/riser-1s-strong"), 0, .30); poe(y, cena("cinematic-hits/cinematic-drum-massive"), 1.14, .55); poe(y, cena("shimmers/shimmer-long-soft"), 1.2, .16); return curto(y, 5.2, 1.6), .32, 5
def vinheta_abertura():  # a transmissão entra no ar
    p = Peca(120, 8)
    for k in range(6): p.nota(TAIKO, k * .5, .5, 43 + 2 * (k % 3), 70 + k * 8); p.nota(CELLO, k * .5, .4, 50, 80 + k * 5); p.nota(CELLO, k * .5 + .25, .2, 50, 60 + k * 5)
    p.linha(TROMPA, 3, [(0, .5, 69), (.5, .5, 74), (1, 2.5, 81)], 106, -.3, -12); p.linha(TROMPETE, 3, [(0, .5, 69), (.5, .5, 74), (1, 2.5, 81)], 94, .2); p.acorde(CORDAS, 4, 3, D[1], 90); p.acorde(METAIS, 4, 2.4, [50, 57, 62], 88, .2); bat(p, 0, .8); bat(p, 4, 1.05)
    p.acorde(CORDAS, 7, 4, G_[1], 74); p.acorde(CORO, 7, 4, G_[1][:3], 66); p.linha(PIANO, 7, [(0, .5, 71), (.5, .5, 74), (1, 3, 79)], 82); p.nota(BAIXO, 7, 4, 31, 88); p.nota(TAIKO, 7, 1, 43, 84)
    y = p.toca(5.8, rev=(.85, .25, 1, .55)); y = y / np.abs(y).max(); poe(y, cena("whooshes/whoosh-slow-hard"), .0, .3); poe(y, cena("cinematic-hits/cinematic-slam-big"), 2.0, .4); return curto(y, 5.8, 1.4), .30, 5
def vinheta_vencedor():
    p = Peca(112, 9); s = [(0, .5, 74), (.5, .5, 78), (1, 1, 81), (2, .5, 79), (2.5, .5, 81), (3, 4.5, 86)]
    for ins, o, v, pan in [(TROMPETE, 0, 108, .1), (TROMPA, -12, 100, -.35), (CORDAS2, 0, 96, .25), (METAIS, -12, 84, -.1)]: p.linha(ins, 0, s, v, pan, o)
    for t, c, d in [(0, D, 1), (1, G_, 1), (2, A_, 1), (3, D, 4.5)]: p.acorde(CORDAS, t, d, c[1], 88); p.acorde(TROMBONE, t, d, [c[0] + 12, c[0] + 19, c[0] + 24], 88, .3); p.nota(TUBA, t, d, c[0] + 12, 88); p.nota(TIMP, t, 1, c[0] + (12 if c[0] < 36 else 0), 106)
    p.acorde(CORO, 3, 4.5, [62, 66, 69, 74], 84); [p.nota(GLOCK, 3 + k * .25, .5, n, 72, .4) for k, n in enumerate([86, 90, 93, 98])]; [p.nota("orq", 2 + k * .125, .1, 38, 50 + k * 8) for k in range(8)]; bat(p, 0, .8); bat(p, 3, 1.1)
    y = p.toca(5.6, rev=(.88, .25, 1, .6)); y = y / np.abs(y).max(); poe(y, cena("cinematic-hits/cinematic-drum-big"), 3 * p.b, .4); return curto(y, 5.6, 1.6), .32, 5
def vinheta_replay():    # a tela fecha em 0,42 s: o golpe cai aí
    y = np.zeros((int(SR * 1.5), 2)); w = cena("whooshes/whoosh-medium-hard"); poe(y, np.stack([w, np.roll(w, 500)], 1), .20, .9); poe(y, cena("impacts/impact-deep-firm"), .41, .8); poe(y, cena("reverse-whooshes/reverse-whoosh-short-strong"), .05, .5)
    p = Peca(120, 10); p.linha(METAIS, 0, [(0, .12, 69), (.14, .12, 74), (.28, .9, 81)], 104, 0, -12); p.linha(VIBRA, 0, [(0, .12, 81), (.14, .12, 86), (.28, 1, 93)], 90, .2); x = p.toca(1.2); poe(y, x / np.abs(x).max(), .30, .5); return curto(y, 1.5, .5), .26, 5


# ---------------------------------------------------------------- tela
def _tela(evs, d, sd=11, bpm=120): p = Peca(bpm, sd); [p.nota(*e, solto=0) for e in evs]; return curto(p.toca(d, rev=(.4, .5, .7, .2)), d, d * .45)
def ui_move(): return _tela([(MARIMBA, 0, .1, 81, 70), ("kit", 0, .1, 76, 34)], .16), .20, 4
def ui_ok(): return _tela([(MARIMBA, 0, .2, 74, 96), (VIBRA, 0, .3, 74, 60), (MARIMBA, .14, .4, 81, 104), (VIBRA, .14, .6, 81, 76), ("kit", 0, .1, 37, 46)], .5), .28, 4
def ui_volta(): return _tela([(MARIMBA, 0, .2, 81, 84), (MARIMBA, .14, .4, 74, 88), (VIBRA, .14, .4, 74, 50)], .4), .25, 4
def ok(): return _tela([(VIBRA, 0, .2, 81, 96), (GLOCK, 0, .2, 93, 40), (VIBRA, .12, .5, 86, 100)], .5), .30, 4
def perfeito(): return _tela([(VIBRA, 0, .2, 81, 98), (VIBRA, .11, .2, 86, 102), (VIBRA, .22, .9, 93, 110), (GLOCK, .22, .9, 98, 66), (HARPA, .22, .9, 81, 80)], .85), .30, 4
def erro(): return _tela([(PIZZ, 0, .3, 51, 108), (PIZZ, 0, .3, 45, 108), (TIMP, 0, .3, 38, 70), (PIZZ, .2, .4, 44, 112), (TIMP, .2, .3, 36, 74)], .55), .30, 4
def recorde():
    e = [(ins, k * .16, .4 if k < 5 else 2.2, n, v) for ins, v in ((VIBRA, 100), (HARPA, 92), (TROMPETE, 74)) for k, n in enumerate([69, 74, 78, 81, 86, 93][:6])]
    return _tela(e + [(CORDAS2, .8, 2, n, 84) for n in (74, 78, 81, 86)] + [(SINOS, .8, 2, 86, 84), ("orq", .8, 2, 49, 70)], 2.4), .30, 4


L = [tema, cerimonia, resultado, tensao, samba, valsa, vinheta_logo, vinheta_abertura, vinheta_vencedor, vinheta_replay, ui_move, ui_ok, ui_volta, ok, perfeito, erro, recorde]
def um(n):
    y, f, q = globals()[n](); y = acaba(y, f) if len(y) > SR * 1.3 else y / nivel(y) * f
    k = min(len(y) // 6, 60)
    if n not in ("tema", "cerimonia", "resultado", "tensao", "samba", "valsa"): y[:k] *= np.linspace(0, 1, k)[:, None]
    grava(n, np.clip(y, -.97, .97) * .86, q); return n, 1
if __name__ == "__main__":
    with ThreadPoolExecutor(4) as ex: ficha(dict(ex.map(um, sys.argv[1:] or [f.__name__ for f in L])))
