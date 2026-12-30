"""A música do Filmdom: um tema só, original, vestido por dez bandas, uma para cada época do cinema e outra para o menu.
   python3 tools/sons/musica.py [nome…]        grava assets/sons/musica/<nome>.ogg      (--ver imprime volumes e confere os acordes)"""
import sys, os
import numpy as np
from orquestra import *

AQUI = os.path.dirname(os.path.abspath(__file__)); SAIDA = os.path.join(AQUI, '..', '..', 'assets', 'sons', 'musica')

# ------------------------------------------------------------------ o tema (dó maior, 32 compassos: A A' B A)
D5, E5, F5, G5, A5, B5, C5, B4, A4, G4 = 74, 76, 77, 79, 81, 83, 72, 71, 69, 67
A = [[(0, 1.5, E5), (1.5, .5, D5), (2, 1, C5), (3, 1, G4)], [(0, 1.5, A4), (1.5, .5, C5), (2, 2, E5)], [(0, 1.5, F5), (1.5, .5, E5), (2, 1, D5), (3, 1, A4)], [(0, 1.5, B4), (1.5, .5, D5), (2, 2, G5)],
     [(0, 1, G5), (1, 1, E5), (2, 1, B4), (3, 1, E5)], [(0, 1.5, 73), (1.5, .5, E5), (2, 2, A5)], [(0, 1, A5), (1, 1, F5), (2, 1, D5), (3, 1, B4)], [(0, 3, C5)]]
A2 = A[:7] + [[(0, 2, C5), (3, .5, E5), (3.5, .5, G5)]]
B = [[(0, 2, A5), (2, 1, G5), (3, 1, F5)], [(0, 2, 80), (2, 1, F5), (3, 1, D5)], [(0, 1.5, G5), (1.5, .5, E5), (2, 2, B4)], [(0, 1, 73), (1, 1, E5), (2, 2, G5)],
     [(0, 1.5, F5), (1.5, .5, E5), (2, 1, D5), (3, 1, F5)], [(0, 1, E5), (1, 1, D5), (2, 1, B4), (3, 1, G4)], [(0, 2, C5), (2, 1, E5), (3, 1, G5)], [(0, 3, D5), (3, 1, G4)]]
o = lambda *ns: [(i * .5, .5, n) for i, n in enumerate(ns) if n]
# variações, como um solo escrito
SA = [o(0, G4, C5, E5, D5, C5, B4, G4), [(0, 1, A4), (1, .5, C5), (1.5, .5, E5), (2, 1, G5), (3, 1, E5)], [*o(F5, E5, D5, C5), (2, 1, A4), (3, 1, D5)], [*o(F5, D5, B4, G4, A4, B4), (3, 1, D5)],
      [(0, 1.5, E5), (1.5, .5, D5), (2, .5, B4), (2.5, .5, D5), (3, 1, E5)], [*o(G5, E5, 73, A4, B4, 73), (3, 1, E5)], [(0, 1, F5), (1, .5, D5), (1.5, .5, A4), (2, .5, B4), (2.5, .5, D5), (3, .5, F5), (3.5, .5, E5)], [*o(E5, C5, A4, G4), (2, 1.5, C5)]]
SB = [[(0, .5, C5), (.5, .5, F5), (1, 1, A5), (2, .5, G5), (2.5, .5, F5), (3, 1, E5)], [(0, .5, D5), (.5, .5, F5), (1, 1, 80), (2, .5, G5), (2.5, .5, F5), (3, 1, D5)], [(0, .5, E5), (.5, .5, G5), (1, 1, B5), (2, .5, A5), (2.5, .5, G5), (3, 1, E5)],
      [(0, .5, 73), (.5, .5, E5), (1, 1, G5), (2, .5, F5), (2.5, .5, E5), (3, 1, 73)], [(0, .5, D5), (.5, .5, F5), (1, 1, A5), (2, .5, G5), (2.5, .5, F5), (3, 1, D5)], [(0, .5, B4), (.5, .5, D5), (1, 1, F5), (2, .5, E5), (2.5, .5, D5), (3, 1, B4)],
      [(0, 1, C5), (1, 1, E5), (2, 1, G5), (3, 1, B5)], [(0, 1.5, A5), (1.5, .5, G5), (2, 2, D5)]]
CA = [(67, 71), (69, 67), (65, 69), (67, 65), (64, 67), (67, 73), (72, 71), (69, 67)]       # segunda voz, em mínimas
CB = [(69, 72), (68, 72), (67, 71), (69, 67), (65, 69), (67, 65), (64, 67), (65, 62)]
# acorde: (baixo, quatro vozes, quinta)
CMA, AM, DM, G7, EM, A7, C6 = (36, (52, 55, 59, 62), 7), (33, (55, 57, 60, 64), 7), (38, (53, 57, 60, 64), 7), (31, (53, 57, 59, 64), 7), (40, (55, 59, 62, 64), 7), (33, (55, 59, 61, 64), 7), (36, (52, 55, 57, 62), 7)
FMA, FM6, SUS = (41, (52, 55, 57, 60), 7), (41, (50, 53, 56, 60), 7), (31, (53, 57, 60, 62), 7)
HA = [[CMA], [AM], [DM], [G7], [EM], [A7], [DM, G7], [C6]]; HB = [[FMA], [FM6], [EM], [A7], [DM], [G7], [CMA], [SUS]]
PCS = {id(CMA): (0, 4, 7, 11, 2), id(AM): (9, 0, 4, 7, 11), id(DM): (2, 5, 9, 0, 4), id(G7): (7, 11, 2, 5, 9, 4), id(EM): (4, 7, 11, 2), id(A7): (9, 1, 4, 7, 11), id(C6): (0, 4, 7, 9, 2), id(FMA): (5, 9, 0, 4, 7), id(FM6): (5, 8, 0, 2), id(SUS): (7, 0, 2, 5, 9)}
PARTES = {'A': (A, HA, CA), 'a': (A2, HA, CA), 'B': (B, HB, CB), 'S': (SA, HA, CA), 'R': (SB, HB, CB)}

_cal = {}
def calibra(inst, perc, **k):
    """Todo instrumento chega à mesa com a mesma força, medida como o ouvido mede."""
    q = (inst.__name__, tuple(sorted(k.items())))
    if q not in _cal:
        d = inst(1, 0.8, **k) if perc else inst({'baixo_acustico': 38, 'baixo_eletrico': 38, 'sub': 36}.get(inst.__name__, 67), 0.6, 0.7, **k)
        w = circular(np.stack([np.pad(d, (0, SR // 2))] * 2, 1), 0, 70, 4, ((4500, 2.2, 3.5),))[:, 0]; j = int(0.05 * SR); e = np.convolve(w ** 2, np.ones(j) / j, 'same').max() ** 0.5; _cal[q] = 0.11 / max(e, 1e-6)
    return _cal[q]


class Faixa:
    def __init__(s, bpm, forma, suingue=.5, tom=0, semente=3, fino=.5):
        s.b = 60 / bpm; s.su, s.fino, s.tom = suingue, fino, tom; s.r = np.random.default_rng(semente); s.mel, s.har, s.cm, s.parte = [], [], [], []
        for k in forma:
            m, h, c = PARTES[k]; s.mel += m; s.har += h; s.cm += c; s.parte += [k] * 8
        s.n = len(s.har); s.mesas = {}; s.notas = []

    def t(s, c, p):
        i = np.floor(p); f = p - i
        f = np.interp(f, [0, .5, 1], [0, s.su, 1]) if s.su != .5 else f
        if s.fino != .5: h = np.floor(f * 2) / 2; f = h + np.interp((f - h) * 2, [0, .5, 1], [0, s.fino, 1]) / 2
        return (c * 4 + i + f) * s.b

    def grupo(s, g):
        if g not in s.mesas: s.mesas[g] = Mesa(s.n * 4 * s.b)
        return s.mesas[g]

    def toca(s, g, inst, c, p, dur, nota, v=.7, vol=1., pan=0., eco=.2, solto=.004, atraso=0., **k):
        s.grupo(g).toca(inst, int(nota + s.tom), max(0., s.t(c, p) + s.r.normal(0, solto) + atraso), dur * s.b, float(np.clip(v * (1 + s.r.normal(0, .06)), .08, 1)), vol * calibra(inst, False, **k), pan, eco, **k)
        if inst.__name__ not in ('abafada',): s.notas.append((s.t(c, p) / s.b, dur, nota))

    def bate(s, inst, c, p, v=.7, vol=1., pan=0., eco=.12, solto=.003, g='bateria', **k):
        s.grupo(g).bate(inst, max(0., s.t(c, p) + s.r.normal(0, solto)), float(np.clip(v * (1 + s.r.normal(0, .08)), .08, 1)), vol * calibra(inst, True, **k), pan, eco, int(s.r.integers(0, 4)), **k)

    def acordes(s, c):
        """[(início, duração, acorde)] do compasso."""
        h = s.har[c % s.n]; d = 4 / len(h); return [(i * d, d, x) for i, x in enumerate(h)]

    def acorde(s, c, p): h = s.har[c % s.n]; return h[int(p // (4 / len(h))) % len(h)]

    def canta(s, g, inst, c, v=.7, vol=1., oitava=0, pan=0., eco=.3, liga=.96, junto=(), **k):
        for p, d, n in s.mel[c]:
            s.toca(g, inst, c, p, d * liga, n + 12 * oitava, v * (1.05 if p in (0, 2) else .92), vol, pan, eco, **k)
            for j in junto: s.toca(g, inst, c, p, d * liga, n + j, v * .75, vol * .7, pan, eco, **k)

    def anda(s, c, inst=None, vol=.8, v=.75):
        """Baixo que anda: fundamental, terça ou quinta, e uma nota de passagem para o próximo compasso."""
        inst = inst or baixo_acustico; prox = s.har[(c + 1) % s.n][0][0]
        for ini, dur, (f, voz, q) in s.acordes(c):
            menor = any((x - f) % 12 == 3 for x in voz); terca = 3 if menor else (5 if (f, voz) == SUS[:2] else 4)
            alvo = prox if ini + dur >= 4 else s.har[c][1][0]; sobe = alvo + (12 if alvo + 12 - f in (1, 2, 5) else 0)
            passo = [f, f + terca, f + q, sobe + (1 if s.r.random() < .4 and sobe < f + q else -1)] if dur == 4 else [f, sobe - 1 if sobe > f else sobe + 1]
            if dur == 4 and c % 2: passo[1:3] = [f + q, f + (9 if not menor else 10)]
            for i, n in enumerate(passo): s.toca('baixo', inst, c, ini + i, .92, n, v * (1.08 if i % 2 == 0 else .95), vol, 0, .05, .005)

    def fecha(s, sala=1.4, molhado=.5, claro=5200, **alvo):
        """Junta os grupos. `alvo` diz quantos decibéis cada um fica abaixo da melodia, contando só os trechos em que ele toca."""
        s.stems = {k: m.mistura(sala, molhado, claro) for k, m in s.mesas.items()}; ref = forca(s.stems['canto'])
        for k, db in alvo.items(): s.stems[k] *= 10 ** ((db + ref - forca(s.stems[k])) / 20)
        return sum(s.stems.values())


def forca(d):
    """Volume em decibéis com o peso do ouvido, só nos trechos em que há som."""
    k = circular(d, 0, 90, 4, ((4500, 2.2, 3.5),)); j = SR // 2; e = (k[:len(k) // j * j] ** 2).reshape(-1, j, 2).sum(2).mean(1); return 10 * np.log10(e[e > e.max() * .004].mean() + 1e-12)


VOZ3 = lambda x: x[1][:3]


def tema():
    """Menu: a orquestra do estúdio aquecendo antes da sessão."""
    f = Faixa(74, 'AaBA', semente=1)
    for c in range(f.n):
        k = c // 8
        for ini, d, (b, voz, q) in f.acordes(c):
            for i, n in enumerate(voz): f.toca('naipes', cordas, c, ini, d * .99, n + (12 if k == 2 and i > 1 else 0), .5 if k < 2 else .62, .30, (-.55, -.2, .25, .55)[i], .45, corte=1900, ataque=.30, fim=.6)
            f.toca('naipes', cordas, c, ini, d * .98, b + 12, .6, .42, .25, .3, corte=1100, ataque=.2, fim=.5); f.toca('baixo', cordas, c, ini, d * .97, b if b > 34 else b + 12, .6, .36, .15, .25, corte=800, ataque=.2, fim=.5)
            arp = [b + 12, *[n for n in voz], voz[1] + 12, voz[2] + 12, voz[3] + 12]
            for i in range(int(d * 2)): f.toca('harpa', harpa, c, ini + i * .5, 1.5, arp[[0, 2, 3, 4, 5, 4, 3, 2][i % 8]], .5 if i else .65, .42 if k != 2 else .34, .45, .45)
        if k == 0: f.canta('canto', celesta, c, .7, .95, 1, .1, .55); f.canta('canto', piano, c, .5, .55, 0, -.1, .4)
        elif k == 1: f.canta('canto', trompa, c, .75, 1.15, -1, -.35, .5); f.canta('canto', piano, c, .5, .42, 0, -.1, .4)
        elif k == 2: f.canta('canto', cordas, c, .85, .85, 0, -.3, .5, corte=2900, ataque=.10, fim=.3); f.canta('canto', cordas, c, .7, .5, 1, -.45, .5, corte=3600, ataque=.12, fim=.3)
        else: f.canta('canto', cordas, c, .75, .72, 0, -.3, .5, corte=2700, ataque=.12, fim=.35); f.canta('canto', celesta, c, .55, .5, 1, .2, .55); f.canta('canto', trompa, c, .5, .5, -1, -.35, .5)
        if k: [f.toca('segunda', trompa if k == 2 else cordas, c, i * 2, 1.95, n - (12 if k == 2 else 0), .5, .34, .4, .45, **({} if k == 2 else dict(corte=1700, ataque=.25, fim=.4))) for i, n in enumerate(f.cm[c])]
        if c % 8 == 7: [f.toca('harpa', harpa, c, 2 + i * .125, 1.2, n, .35 + i * .02, .32, .45 - i * .05, .6) for i, n in enumerate([55, 57, 59, 62, 64, 65, 67, 69, 71, 74, 76, 77, 79, 81, 83, 86])]
        if c % 8 == 0 and k: f.bate(prato, c, 0, .5, .20, .3, .5)
    return finaliza(circular(f.fecha(2.3, .75, 5600, naipes=-5, baixo=-9, harpa=-8, segunda=-9, bateria=-20), 12500, 38, realce=((3000, 1.2, -1.5),))), f


def mudo():
    """Até 1929: o pianista da sala, com a cópia riscada no projetor."""
    f = Faixa(186, 'AaBASaRA', .54, semente=2)
    pn = dict(desafina=6.5)
    for c in range(f.n):
        k = c // 8; h = f.acordes(c); corre = c % 8 == 7 and c % 16 != 15
        for ini, d, (b, voz, q) in h:
            for i in range(int(d)):
                if i % 2 == 0:
                    n = b if i == 0 else b + q - (12 if b + q > 43 else 0)
                    if corre and i == 2: continue
                    f.toca('esquerda', piano, c, ini + i, .7, n, .78, .8, -.2, .15, **pn); f.toca('esquerda', piano, c, ini + i, .7, n + 12, .55, .5, -.2, .15, **pn)
                elif not (corre and i == 3): [f.toca('esquerda', piano, c, ini + i, .32, x, .5, .42, -.1, .15, **pn) for x in VOZ3((b, voz, q))]
        if corre: [(f.toca('esquerda', piano, c, 2 + i * .5, .45, n, .7, .75, -.2, .15, **pn), f.toca('esquerda', piano, c, 2 + i * .5, .45, n + 12, .5, .5, -.2, .15, **pn)) for i, n in enumerate((31, 33, 35, 36) if f.parte[(c + 1) % f.n] != 'B' else (36, 38, 40, 41))]
        solo = f.parte[c] in 'SR'; oit = 1 if k in (2, 6) else 0
        for p, d, n in f.mel[c]:
            n += 12 * oit; b, voz, q = f.acorde(c, p); perto = sorted((x + y for x in voz for y in (0, 12, 24)), key=lambda x: abs(x - (n - 5)))
            f.toca('canto', piano, c, p, d * .9, n, .85, 1, .2, .2, **pn)
            if not solo or d >= 1: f.toca('canto', piano, c, p, d * .9, n + 12 if not oit else n - 12, .6, .62, .25, .2, **pn)
            if d >= 1.5: f.toca('canto', piano, c, p + 1, .4, perto[0], .5, .55, .15, .2, **pn)
            if d >= 2: f.toca('canto', piano, c, p + .5, .4, perto[1], .45, .5, .15, .2, **pn); f.toca('canto', piano, c, p + 1.5, .4, perto[1], .5, .55, .15, .2, **pn)
            if d >= 3: [f.toca('canto', piano, c, p + 2 + i * .25, .22, perto[i % 2], .42, .5, .15, .2, **pn) for i in range(4)]
    return finaliza(pelicula(f.fecha(.7, .35, 3500, esquerda=-5), 3900, 190, .0011, .5, .0008, mono=.65), teto=.8), f


def swing():
    """1930 a 1945: a orquestra de baile no rádio do estúdio."""
    f = Faixa(134, 'AaBASaRA', .645, semente=3)
    for c in range(f.n):
        k = c // 8; f.anda(c, vol=.92)
        for p in range(4):
            [f.toca('ritmo', abafada, c, p, .1, x, .62 if p % 2 else .45, .20, -.4, .12) for x in f.acorde(c, p)[1]]
            f.bate(conducao, c, p, .62 if p % 2 == 0 else .72, .20, .35, .15)
            if p % 2: f.bate(conducao, c, p + .5, .42, .16, .35, .15); f.bate(chimbal, c, p, .55, .20, .25); f.bate(vassourada, c, p, .5, .20, .05, .2)
            f.bate(bumbo, c, p, .3, .26, 0, .05, f0=52)
        if c % 8 == 7: [f.bate(caixa, c, 2 + i * .5, .4 + i * .1, .26, .05, .2) for i in range(4)]; f.bate(prato, (c + 1) % f.n, 0, .4, .16, .4, .3)
        # a frente troca de mão a cada oito compassos
        if k in (0, 3): f.canta('canto', clarinete, c, .8, 1.0, 0, .15, .3)
        elif k == 1: f.canta('canto', clarinete, c, .8, .95, 0, .15, .3)
        elif k == 2: f.canta('canto', surdina, c, .8, 1.0, 0, -.2, .3)
        elif k == 4: f.canta('canto', surdina, c, .75, .95, 0, -.2, .3)
        elif k == 5: f.canta('canto', piano, c, .75, .85, 0, .1, .25, junto=(12,))
        elif k == 6: f.canta('canto', clarinete, c, .8, .95, 0, .15, .3)
        else: # a última volta é do naipe inteiro, em bloco
            for p, d, n in f.mel[c]:
                voz = sorted({x + y for x in f.acorde(c, p)[1] for y in (0, 12, 24) if n - 13 < x + y < n - 2})[-3:]
                f.toca('canto', saxes, c, p, d * .92, n, .85, .72, -.25, .3); f.toca('canto', surdina, c, p, d * .9, n, .6, .45, -.2, .3)
                for i, x in enumerate(voz): f.toca('canto', saxes, c, p, d * .92, x, .65, .42, -.45 + i * .15, .3)
        if k in (1, 3, 5): [f.toca('fundo', saxes, c, ini, d * .97, x, .45, .20, -.5 + i * .12, .35) for ini, d, h in f.acordes(c) for i, x in enumerate(h[1])]
        elif k in (2, 4, 6):
            for p in ((1.5, 3.5) if c % 2 == 0 else (.5, 2)): [f.toca('fundo', saxes, c, p, .3, x, .62, .26, -.5 + i * .12, .3) for i, x in enumerate(f.acorde(c, p)[1])]
        if k in (0, 2, 4) and c % 2: [f.toca('fundo', piano, c, p, .35, x + 12, .45, .26, .4, .25) for p in (1.5, 3) for x in f.acorde(c, p)[1][1:]]
    return finaliza(pelicula(f.fecha(1.1, .5, 4200, baixo=-4, bateria=-10, ritmo=-13, fundo=-10), 6800, 90, .0007, .10, .0003, mono=.45)), f


def ouro():
    """1946 a 1959: cordas largas, vibrafone e vassourinha."""
    f = Faixa(88, 'AaBABA', .58, semente=4)
    for c in range(f.n):
        k = c // 8
        for ini, d, (b, voz, q) in f.acordes(c):
            for i, n in enumerate(voz): f.toca('naipes', cordas, c, ini, d * .99, n + (12 if i == 0 or (k in (2, 4) and i == 1) else 0), .5, .30, (-.6, -.25, .2, .5)[i], .45, corte=2100, ataque=.28, fim=.55)
            f.toca('baixo', baixo_acustico, c, ini, d * .45, b, .75, .9, 0, .08)
            if d == 4: f.toca('baixo', baixo_acustico, c, 2, 1.6, b + q - (12 if b + q > 43 else 0), .65, .85, 0, .08); (f.toca('baixo', baixo_acustico, c, 3.5, .4, f.har[(c + 1) % f.n][0][0] + (1 if c % 2 else -1), .5, .7, 0, .08) if c % 2 else None)
        for p in range(4):
            f.bate(vassoura, c, p, .55, .22, .1, .2, dur=.42); f.bate(conducao, c, p, .38, .10, .35, .2)
            if p % 2: f.bate(conducao, c, p + .5, .3, .08, .35, .2); f.bate(vassourada, c, p, .5, .16, .05, .2)
        if k in (0, 3): f.canta('canto', vibrafone, c, .78, 1.05, 0, .15, .4)
        elif k == 1: f.canta('canto', flauta, c, .7, .9, 0, .2, .45); f.canta('canto', vibrafone, c, .5, .4, 0, .1, .4)
        elif k in (2, 4): f.canta('canto', cordas, c, .85, .80, 0, -.35, .5, corte=3000, ataque=.09, fim=.28); f.canta('canto', cordas, c, .7, .42, 1, -.5, .5, corte=3800, ataque=.1, fim=.28)
        else: f.canta('canto', surdina, c, .7, .9, 0, -.15, .45); f.canta('canto', celesta, c, .5, .4, 1, .25, .5)
        [f.toca('segunda', trompa, c, i * 2, 1.9, n - 12, .5, .40, .4, .45) for i, n in enumerate(f.cm[c]) if k]
        if k in (0, 3) and any(d >= 2 for _, d, _ in f.mel[c]): [f.toca('segunda', vibrafone, c, 2.5 + i * .5, .9, x + 12, .38, .34, .3, .45) for i, x in enumerate(f.acorde(c, 2)[1][1:])]
        if c % 8 == 7: [f.toca('harpa', harpa, c, 3 + i / 14, 1.4, n, .4, .30, .5, .6) for i, n in enumerate([55, 59, 62, 65, 67, 71, 74, 77, 79, 83, 86, 89, 91, 95])]
        if c % 4 == 0: [f.toca('harpa', harpa, c, i * .125, 2, x, .45, .30, .5, .5) for i, x in enumerate([f.acorde(c, 0)[0] + 12, *f.acorde(c, 0)[1], *[y + 12 for y in f.acorde(c, 0)[1]]])]
    return finaliza(circular(f.fecha(2.0, .7, 5000, naipes=-6, baixo=-7, bateria=-14, harpa=-11, segunda=-9), 9500, 45, realce=((250, 1, 1), (2800, 1, -1.5)))), f


def bossa():
    """1960 a 1969: violão, flauta e aro."""
    f = Faixa(136, 'AaBASaRA', semente=5)
    def ginga(c): # a segunda metade do compasso chega adiantada
        v = f.mel[c]
        if len(v) == 3 and v[0][1] == 1.5 and v[2][0] == 2: return [(0, 1, v[0][2]), (1, .5, v[1][2]), (1.5, 2.4, v[2][2])]
        if len(v) == 4 and v[0][1] == 1.5: return [(0, 1.5, v[0][2]), (1.5, .5, v[1][2]), (2, 1.5, v[2][2]), (3.5, .5, v[3][2])]
        if len(v) == 4 and all(x[1] == 1 for x in v): return [(0, 1.5, v[0][2]), (1.5, 1, v[1][2]), (2.5, 1, v[2][2]), (3.5, .5, v[3][2])]
        return v
    f.mel = [ginga(c) for c in range(f.n)]
    for c in range(f.n):
        k = c // 8
        for p, d in (((0, 1.2), (1.5, 1.2), (3, .8)) if c % 2 == 0 else ((.5, 1.2), (2, 1.2), (3.5, .6))):
            h = f.acorde(c, p) if p < 3.5 else f.har[(c + 1) % f.n][0]
            for i, n in enumerate(h[1]): f.toca('ritmo', violao, c, p + i * .012, d, n, .6, .36, -.35, .2)
        for ini, d, (b, voz, q) in f.acordes(c):
            quinta = b + q - (12 if b + q > 43 else 0)
            for p, dd, n in (((0, 1.4, b), (1.5, .45, quinta), (2, 1.4, quinta), (3.5, .45, f.har[(c + 1) % f.n][0][0])) if d == 4 else ((0, 1.4, b), (1.5, .45, b))): f.toca('baixo', baixo_acustico, c, ini + p, dd, n, .7 if p in (0, 2) else .5, .82, 0, .05)
        for p in ((0, 1.5, 3) if c % 2 == 0 else (1, 2.5)): f.bate(aro, c, p, .6, .30, .25, .25)
        for i in range(8): f.bate(ganza, c, i * .5, .7 if i % 2 == 0 else .42, .16, -.3, .12, dur=.09)
        for p in (0, 1.5, 2, 3.5): f.bate(bumbo, c, p, .5 if p in (0, 2) else .32, .34, 0, .05, f0=50)
        if k in (0, 1, 3): f.canta('canto', flauta, c, .75, .95, 0, .2, .35)
        elif k == 2: f.canta('canto', vibrafone, c, .75, .95, 0, .1, .35)
        elif k == 4: f.canta('canto', violao, c, .85, 1.0, 0, -.1, .3)
        elif k == 5: f.canta('canto', piano, c, .62, .85, 0, .1, .3)
        elif k == 6: f.canta('canto', flauta, c, .7, .9, 0, .2, .35)
        else: f.canta('canto', flauta, c, .7, .8, 0, .2, .35); f.canta('canto', vibrafone, c, .55, .5, 0, .05, .35)
        if k in (2, 3, 6, 7): [f.toca('naipes', cordas, c, ini, d * .98, x + 12, .42, .16, -.5 + i * .3, .45, corte=2300, ataque=.3, fim=.5) for ini, d, h in f.acordes(c) for i, x in enumerate(h[1][1:])]
        if k in (1, 5) and c % 2: [f.toca('segunda', vibrafone, c, 2 + i * .5, .8, x + 12, .4, .30, .35, .4) for i, x in enumerate(f.acorde(c, 3)[1][1:])]
    return finaliza(circular(f.fecha(1.5, .55, 5600, ritmo=-6, baixo=-5, bateria=-11, naipes=-12, segunda=-11), 12000, 45, realce=((3200, 1, -1),))), f


def funk():
    """1970 a 1979: piano elétrico, guitarra abafada e baixo na frente."""
    f = Faixa(99, 'AaBASA', semente=6, fino=.55)
    for c in range(f.n):
        k = c // 8
        for ini, d, (b, voz, q) in f.acordes(c):
            menor = any((x - b) % 12 == 10 for x in voz); st = 10 if menor else 9
            for p, dd, n in (((0, .55, 0), (.75, .2, 0), (1.5, .35, 12), (2.25, .2, 0), (2.5, .4, 7), (3, .2, st), (3.5, .4, 12)) if d == 4 else ((0, .55, 0), (.75, .2, 0), (1.5, .35, 7))): f.toca('baixo', baixo_eletrico, c, ini + p, dd, b + n, .8 if p in (0, 2.5) else .62, .95, 0, .04)
        for p, d in ((0, 1.1), (1.75, .5), (2.5, 1.2)): [f.toca('ritmo', rhodes, c, p, d, x, .5, .34, -.25 + i * .08, .2) for i, x in enumerate(f.acorde(c, p)[1])]
        for i in range(16):
            if i % 4 in (2, 3) or i in (5, 12): [f.toca('ritmo', abafada, c, i * .25, .06, x + 12, .4 + .25 * (i % 4 == 2), .13, .5, .12) for x in f.acorde(c, i * .25)[1][1:]]
            f.bate(chimbal, c, i * .25, .62 if i % 4 == 0 else (.45 if i % 2 == 0 else .28), .17, .3, .08, aberto=(i == 14 and c % 2 == 1))
        for p, v in ((0, .85), (.75, .45), (2.5, .75), *(((3.75, .4),) if c % 2 else ())): f.bate(bumbo, c, p, v, .66, 0, .04)
        for p, v in ((1, .8), (3, .85), (1.75, .16), (2.25, .14), (3.75, .15)): f.bate(caixa, c, p, v, .42, .05, .2)
        if c % 8 == 7: [f.bate(conga, c, 2 + p, .6, .34, -.4 + p * .2, .25, f0=x) for p, x in ((0, 210), (.5, 210), (.75, 250), (1, 170), (1.5, 210), (1.75, 170))]
        elif k: [f.bate(conga, c, p, v, .20, -.45, .2, f0=x) for p, v, x in ((.5, .5, 250), (1.5, .6, 200), (1.75, .4, 200), (3.25, .5, 250), (3.5, .6, 200))]
        if k in (0, 3): f.canta('canto', flauta, c, .8, .95, 0, .15, .3); f.canta('canto', rhodes, c, .55, .45, 0, -.05, .2)
        elif k == 1: f.canta('canto', rhodes, c, .8, 1.0, 0, .05, .3, junto=(12,))
        elif k == 2: f.canta('canto', cordas, c, .85, .75, 0, -.3, .4, corte=3300, ataque=.05, fim=.2); f.canta('canto', flauta, c, .6, .5, 1, .3, .4)
        elif k == 4: f.canta('canto', rhodes, c, .85, 1.0, 0, .1, .3)
        else: f.canta('canto', cordas, c, .8, .6, 1, -.3, .4, corte=3600, ataque=.05, fim=.2); f.canta('canto', flauta, c, .75, .8, 0, .15, .3)
        if k in (1, 3, 5): [f.toca('segunda', cordas, c, i * 2, 1.9, n + 12, .5, .24, -.4, .45, corte=2900, ataque=.12, fim=.3) for i, n in enumerate(f.cm[c])]
        if c % 4 == 3: [f.toca('segunda', surdina, c, p, .22, x + 12, .75, .26, .4, .3) for p in (3, 3.5) for x in f.acorde(c, p)[1][1:]]
    return finaliza(circular(f.fecha(1.1, .4, 5600, baixo=-4, ritmo=-6, bateria=-4.5, segunda=-10), 13000, 42, realce=((90, .8, 1), (3200, 1, -1)))), f


def neon():
    """1980 a 1989: sintetizador, caixa com eco cortado e arpejo."""
    f = Faixa(110, 'AaBASA', semente=7)
    for c in range(f.n):
        k = c // 8
        for i in range(8):
            b = f.acorde(c, i * .5)[0]; f.toca('baixo', sinte, c, i * .5, .36, b + (12 if i % 4 == 3 else 0), .75 if i % 2 == 0 else .6, .52, 0, .04, 0.001, claro=1900, escuro=420, tau=.10, vozes=2)
        for i in range(16):
            voz = f.acorde(c, i * .25)[1]; n = [voz[0], voz[1], voz[2], voz[3], voz[1] + 12, voz[3], voz[2], voz[1]][i % 8] + 12
            f.toca('arpejo', onda, c, i * .25, .16, n, .5 if i % 4 == 0 else .36, .26, .55 if i % 2 else -.55, .35, .001, larga=.25, corte=2600)
        for ini, d, (b, voz, q) in f.acordes(c): [f.toca('naipes', almofada, c, ini, d, x, .55, .30, (-.6, -.2, .2, .6)[i], .4) for i, x in enumerate(voz)]
        for p in range(4):
            f.bate(bumbo, c, p, .85, .62, 0, .03, .001, f0=50)
            f.bate(chimbal, c, p + .5, .6, .17, .3, .08, .001, aberto=(p == 3)); f.bate(chimbal, c, p, .35, .13, .3, .08, .001)
            if p % 2: f.bate(caixa, c, p, .9, .55, 0, .9, .001, dur=.30, f0=170); f.bate(palma, c, p, .6, .24, .15, .5, .001)
        if c % 8 == 7: [f.bate(conga, c, 2.5 + i * .25, .8, .42, -.6 + i * .24, .6, .001, f0=x) for i, x in enumerate((190, 190, 150, 150, 110, 110))]
        eco = lambda inst, c, v, vol, oit, **kk: (f.canta('canto', inst, c, v, vol, oit, .05, .35, .9, **kk), [f.toca('canto', inst, c, p + .75, min(d, 1) * .8, n + 12 * oit, v * .6, vol * .30, -.6, .4, .001, **kk) for p, d, n in f.mel[c] if p + .75 < 4])
        if k in (0, 3): eco(onda, c, .75, .80, 0, larga=.32, corte=3000)
        elif k == 1: eco(sinte, c, .7, .72, 0, claro=4200, escuro=1500, tau=.4, ataque=.012)
        elif k == 2: eco(sinte, c, .8, .75, 0, claro=5200, escuro=1900, tau=.5, ataque=.012, vozes=5, espalha=.005); eco(celesta, c, .5, .35, 1)
        elif k == 4: eco(rhodes, c, .8, .85, 0)
        else: eco(onda, c, .75, .65, 0, larga=.32, corte=3000); eco(sinte, c, .6, .42, 1, claro=4600, escuro=1700, tau=.4, ataque=.012)
        if k in (1, 2, 5): [f.toca('segunda', almofada, c, i * 2, 1.9, n + 12, .6, .22, .4, .5, corte=2400) for i, n in enumerate(f.cm[c])]
    return finaliza(circular(f.fecha(1.5, .5, 6000, baixo=-6, arpejo=-9, naipes=-8, bateria=-4.5, segunda=-12), 14000, 40, realce=((3500, 1.2, -1.5),))), f


def balada():
    """1990 a 2004: piano, cordas e violão de aço, como nos créditos finais."""
    f = Faixa(80, 'AaBAA', semente=8)
    for c in range(f.n):
        k = c // 8; cheio = k in (2, 3)
        for ini, d, (b, voz, q) in f.acordes(c):
            seq = [b + 12, voz[0], voz[2], voz[1], voz[3], voz[1], voz[2], voz[1]]
            for i in range(int(d * 2)): f.toca('esquerda', piano, c, ini + i * .5, .9, seq[i], .52 if i == 0 else .38, .48, -.3, .35, .006)
            if k: f.toca('baixo', baixo_eletrico, c, ini, d * .7 if d == 4 else d * .9, b, .65, .85, 0, .06); (f.toca('baixo', baixo_eletrico, c, 3, .9, b + q, .5, .7, 0, .06) if d == 4 else None)
            if k: [f.toca('naipes', cordas, c, ini, d * .99, n + (12 if i < 2 and cheio else 0), .48 if not cheio else .6, .27, (-.6, -.25, .25, .6)[i], .5, corte=2100, ataque=.35, fim=.6) for i, n in enumerate(voz)]
            if k in (1, 2, 3): [f.toca('ritmo', aco, c, ini + i * .5, .8, [voz[0], voz[2], voz[3], voz[1] + 12][i % 4], .5, .22, .5, .3) for i in range(int(d * 2))]
        if cheio or k == 1:
            for p, v in ((0, .7), (2.5, .5), *(((1.75, .3),) if cheio else ())): f.bate(bumbo, c, p, v, .55, 0, .08)
            for p in (1, 3): f.bate(caixa if cheio else aro, c, p, .6 if cheio else .45, .34 if cheio else .24, .05, .5)
            for i in range(8): f.bate(chimbal, c, i * .5, .45 if i % 2 == 0 else .3, .12, .3, .1)
            if c % 8 == 0 and cheio: f.bate(prato, c, 0, .55, .22, .3, .5)
        if k in (0, 1, 4): f.canta('canto', piano, c, .68, 1.0, 0, .1, .4)
        elif k == 2: f.canta('canto', cordas, c, .85, .75, 0, -.3, .5, corte=3000, ataque=.09, fim=.3); f.canta('canto', piano, c, .6, .6, 1, .15, .4)
        else: f.canta('canto', piano, c, .78, .9, 0, .1, .4, junto=(12,)); f.canta('canto', cordas, c, .7, .42, 1, -.35, .5, corte=3300, ataque=.12, fim=.35)
        if k in (1, 3): [f.toca('segunda', trompa, c, i * 2, 1.9, n - 12, .55, .40, .4, .5) for i, n in enumerate(f.cm[c])]
        if k == 4: [f.toca('segunda', cordas, c, i * 2, 1.95, n, .45, .26, .35, .5, corte=1900, ataque=.3, fim=.5) for i, n in enumerate(f.cm[c])]
    return finaliza(circular(f.fecha(2.1, .65, 5600, esquerda=-6, baixo=-8, naipes=-7, ritmo=-13, bateria=-10, segunda=-10), 13000, 40, realce=((3000, 1, -1),))), f


def vinil():
    """2005 a 2019: batida lenta de quarto, piano elétrico e agulha no disco."""
    f = Faixa(77, 'AaBAS', semente=9, fino=.60)
    for c in range(f.n):
        k = c // 8
        for ini, d, (b, voz, q) in f.acordes(c):
            [f.toca('ritmo', rhodes, c, ini + i * .03, d * .8, x, .5, .46, -.2 + i * .12, .3) for i, x in enumerate(voz)]
            if d == 4: [f.toca('ritmo', rhodes, c, 2.75 + i * .02, .9, x, .36, .34, -.2 + i * .12, .3) for i, x in enumerate(voz[1:])]
            f.toca('baixo', sub, c, ini, 1.3 if d == 4 else .9, b + (12 if b < 33 else 0), .7, .75, 0, .02); (f.toca('baixo', sub, c, 2.5, .8, b + (12 if b < 33 else 0), .55, .7, 0, .02) if d == 4 else None); (f.toca('baixo', sub, c, 3.5, .4, b + q, .5, .62, 0, .02) if d == 4 and c % 2 else None)
        if c >= 2:
            for p, v in ((0, .8), (2.5, .6), *(((.75, .35),) if c % 2 else ((3.25, .3),))): f.bate(bumbo, c, p, v, .72, 0, .05, f0=46, estalo=.15)
            for p in (1, 3): f.bate(caixa, c, p, .6, .36, .05, .25, .006, dur=.16, ar=.5); f.bate(aro, c, p, .4, .16, .05, .25, .006)
            for i in range(8): f.bate(chimbal, c, i * .5, .5 if i % 2 == 0 else .34, .14, .25, .08, .006)
            if c % 4 == 3: f.bate(chimbal, c, 3.75, .3, .14, .25, .08)
        if k in (0, 3): f.canta('canto', piano, c, .55, 1.0, 0, .1, .35, abafo=.05)
        elif k == 1: f.canta('canto', vibrafone, c, .6, .9, 0, .15, .35)
        elif k == 2: f.canta('canto', piano, c, .55, .95, 0, .1, .35, abafo=.05); f.canta('canto', flauta, c, .5, .38, 0, .3, .4)
        else: f.canta('canto', violao, c, .7, .9, 0, .1, .3)
        if k in (1, 3): [f.toca('segunda', almofada, c, i * 2, 1.9, n, .5, .24, .3, .4, corte=1100) for i, n in enumerate(f.cm[c])]
    d = f.fecha(1.2, .45, 4200, ritmo=-4, baixo=-8, bateria=-6, segunda=-12); n = len(d); x = np.arange(n) / SR; s = np.ones(n)
    for c in range(2, f.n):
        for p in (0, 2.5): i = int(f.t(c, p) * SR); j = min(n, i + int(.28 * SR)); s[i:j] = np.minimum(s[i:j], .72 + .28 * np.sin(np.linspace(0, np.pi / 2, j - i)))
    bat = f.stems['bateria']; d = (d - bat) * s[:, None] + bat
    return finaliza(pelicula(d, 6200, 45, .0009, .22, .0007, mono=.25)), f


def agora():
    """2020 em diante: piano de feltro, pulsos e coro distante."""
    f = Faixa(102, 'AaBAaA', semente=10)
    for c in range(f.n):
        k = c // 8
        for i in range(8):
            voz = f.acorde(c, i * .5)[1]; n = [voz[0], voz[2], voz[1], voz[3]][i % 4] + 12
            f.toca('arpejo', onda, c, i * .5, .20, n, .5 if i % 4 == 0 else .38, .28, .5 if i % 2 else -.5, .5, .001, larga=.5, corte=1500, fim=.16); f.toca('arpejo', onda, c, i * .5 + .25, .16, n, .3, .11, -.6 if i % 2 else .6, .6, .001, larga=.5, corte=1200, fim=.16)
        for ini, d, (b, voz, q) in f.acordes(c):
            [f.toca('naipes', almofada if k < 2 or k == 4 else cordas, c, ini, d * .99, x, .5, .26, (-.6, -.2, .2, .6)[i], .5, **(dict(corte=1000) if k < 2 or k == 4 else dict(corte=1900, ataque=.4, fim=.6))) for i, x in enumerate(voz)]
            if k: f.toca('baixo', sub, c, ini, d * .9, b + (12 if b < 33 else 0), .65, .72, 0, .02)
            if k in (2, 3, 5): [f.toca('coro', coral, c, ini, d * .97, x + 12, .5, .20, (-.5, .5)[i], .7) for i, x in enumerate(voz[1:3])]
        if k:
            for p in (0, 2): f.bate(bumbo, c, p, .7, .55, 0, .05, .001, f0=47, estalo=.12)
            if k > 1 and k != 4:
                for p in (1, 3): f.bate(palma, c, p, .5, .22, .05, .5, .002); f.bate(aro, c, p, .4, .18, .05, .4, .002)
                for i in range(16): f.bate(ganza, c, i * .25, .5 if i % 4 == 0 else .28, .10, .35, .1, .002)
        if k in (0, 1, 4): f.canta('canto', piano, c, .55, 1.0, 0, .05, .5, abafo=.10); (f.canta('canto', piano, c, .4, .45, 1, .2, .6, abafo=.10) if k == 1 else None)
        elif k == 2: f.canta('canto', cordas, c, .8, .72, 0, -.25, .5, corte=2900, ataque=.08, fim=.3); f.canta('canto', piano, c, .55, .6, 1, .15, .5, abafo=.06)
        else: f.canta('canto', piano, c, .65, .95, 0, .05, .5, abafo=.06, junto=(12,)); f.canta('canto', cordas, c, .6, .38, 1, -.3, .5, corte=3100, ataque=.12, fim=.35)
        if k in (1, 3, 5): [f.toca('segunda', pizz, c, i * .5, .3, n, .5, .30, .45, .45) for i, n in enumerate([x + 12 for x in f.acorde(c, 0)[1]] + [x + 12 for x in f.acorde(c, 3)[1]])]
    return finaliza(circular(f.fecha(2.4, .7, 5600, arpejo=-8, naipes=-8, baixo=-8, coro=-12, bateria=-9, segunda=-12), 13500, 38, realce=((3000, 1, -1),))), f


TODAS = [tema, mudo, swing, ouro, bossa, funk, neon, balada, vinil, agora]


def confere(d, f, nome):
    """Volume, picos, emenda e afinação: em cada meio compasso, quanto da energia cai nas notas do acorde e da melodia."""
    k = circular(d, 0, 90, 4, ((4500, 2.2, 3.5),)); rms = 10 * np.log10((k ** 2).mean() * 2); jan = [10 * np.log10((k[i:i + 3 * SR] ** 2).mean() * 2 + 1e-12) for i in range(0, len(k) - 3 * SR, SR)]
    passo = np.abs(np.diff(d, axis=0)).max(); emenda = np.abs(d[0] - d[-1]).max(); certo = []
    for c in range(f.n):
        a, b = int(f.t(c, 0) * SR), int(f.t(c, 1.9) * SR); w = d[a:b].mean(1) * np.hanning(b - a); e = np.abs(np.fft.rfft(w, 1 << 17)) ** 2; q = np.fft.rfftfreq(1 << 17, 1 / SR); s = (q > 120) & (q < 2000); m = 69 + 12 * np.log2(q[s] / 440) - f.tom; pc = np.round(m).astype(int) % 12
        ok = set(PCS[id(f.har[c][0])]) | {n % 12 for p, _, n in f.mel[c] if p < 2}; certo.append(e[s][np.isin(pc, list(ok))].sum() / e[s].sum())
    print('%-7s %5.1f s  %5.1f LU  (%.1f a %.1f)  pico %.2f  salto %.2f  emenda %.3f  no acorde %d%% (pior %d%%, compasso %d)' % (nome, len(d) / SR, rms, min(jan), max(jan), np.abs(d).max(), passo, emenda, 100 * np.mean(certo), 100 * min(certo), int(np.argmin(certo))))
    ref = forca(f.stems['canto']); print('        ', '  '.join('%s %+.1f' % (g, forca(e) - ref) for g, e in f.stems.items()))


if __name__ == '__main__':
    pede = [a for a in sys.argv[1:] if not a.startswith('--')]; os.makedirs(SAIDA, exist_ok=True)
    for t in TODAS:
        if pede and t.__name__ not in pede: continue
        d, f = t(); confere(d, f, t.__name__) if '--ver' in sys.argv else None; grava(d, os.path.join(SAIDA, t.__name__ + '.ogg'), 1.5)
