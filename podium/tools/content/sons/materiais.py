#!/usr/bin/env python3
"""A voz de cada modalidade: contatos, equipamentos e laços que antes eram emprestados de outro esporte.
Modelos físicos (membranas, barras, cordas, grãos, bolhas, atrito) somados às gravações livres de efeitos.py.
python3 materiais.py [nome ...]   |   python3 materiais.py --lista"""
import sys, zlib
from concurrent.futures import ProcessPoolExecutor
import base
from base import *
from efeitos import g, seno, modos, J, I, O, R, F, C


def sd(n): base.rng = np.random.default_rng(zlib.crc32(n.encode()))
def rd(): return base.rng
def ru(d): return base.rng.standard_normal(int(SR * d))
def en(d, a, r): return env(d, a, r)
def v(i, *l): return l[i % len(l)]


# --------------------------------------------------------- modelos físicos
def membrana(f, d, t60, dureza=.5):
    """Pele, bola cheia ou lona: modos do tambor; pancada dura acende os agudos."""
    k = [1, 1.593, 2.136, 2.296, 2.653, 2.918, 3.156, 3.501]
    return modos([(f * r, (dureza ** (j * .55)) / (1 + j * .35), t60 / (1 + j * .7)) for j, r in enumerate(k)], d)


def barra_livre(f, d, t60, brilho=.5):
    """Barra de metal ou fibra solta: 1, 2.76, 5.40, 8.93, 13.3."""
    return modos([(f * r, brilho ** j, t60 / (1 + j * .8)) for j, r in enumerate([1, 2.757, 5.404, 8.933, 13.34]) if f * r < 17000], d)


def bola(f, d, t60, tapa=.5, lo=700, hi=6000):
    """Bola de ar: a coluna de ar soa, o couro estala e a nota cai enquanto ela desamassa."""
    return J((seno(f, d, t60, .55, .012), 1, 0), (seno(f * 2.32, d, t60 * .45, .3, .01), .35, 0), (filtro(ru(.05), lo, hi) * en(.05, .0005, .007), tapa, 0))


def graos(d, taxa, lo, hi, dur=.003, forma=None):
    """Muitos grãos pequenos caindo: areia, saibro, magnésio, brita."""
    n = int(SR * d); y = np.zeros(n + SR // 10); r = rd(); q = r.poisson(taxa * d)
    t = r.random(q) if forma is None else np.interp(r.random(q), np.linspace(0, 1, 400), _cdf(forma, 400))
    for x in t:
        L = int(SR * dur * r.uniform(.4, 2.2)); i = int(x * n); y[i:i + L] += r.standard_normal(L) * np.exp(-np.arange(L) / (L * .3)) * r.random() ** 2
    return filtro(y[:n], lo, hi)


def _cdf(forma, n):
    p = np.maximum(1e-6, [forma(k / n) for k in range(n)]); c = np.cumsum(p); c /= c[-1]
    return np.interp(np.linspace(0, 1, n), c, np.linspace(0, 1, n))


def bolhas(d, taxa, f0, f1, amp=None):
    """Bolhas de ar na água: cada uma é um seno que sobe um pouco enquanto some."""
    n = int(SR * d); y = np.zeros(n + SR // 4); r = rd()
    for _ in range(r.poisson(taxa * d)):
        f = np.exp(r.uniform(np.log(f0), np.log(f1))); t60 = 14.0 / f; L = int(SR * min(t60 * 4, .2)); t = np.arange(L) / SR; i = int(r.random() * n)
        a = r.random() ** 2.4 * (amp(i / n) if amp else 1); y[i:i + L] += np.sin(2 * np.pi * f * t * (1 + .35 * t / t60)) * np.exp(-t / t60) * np.minimum(1, t / .0008) * a
    return y[:n]


def atrito(d, f0, f1, res, aspero=.2):
    """Range: o par gruda e solta (impulsos cada vez mais perto) e a peça responde nos seus modos."""
    n = int(SR * d); y = np.zeros(n); r = rd(); t = 0.0
    while t < d - .002:
        u = t / d; f = f0 + (f1 - f0) * np.sin(np.pi * u) ** .8; y[int(t * SR)] += (.4 + .6 * r.random()) * np.sin(np.pi * u) ** .5; t += (1 + r.normal(0, aspero)) / f if f > 1 else .05
        if t < 0: t = 0
    out = np.zeros(n)
    for fr, a, q in res: b, c = signal.iirpeak(fr, q, fs=SR); out += signal.lfilter(b, c, y) * a
    return out


def sopro(d, fs, amp, q=2.0):
    """Ar cortado por algo que passa: ruído numa banda que anda. fs(u) em Hz, amp(u)."""
    x = ru(d + .05); f, t, Z = signal.stft(x, SR, nperseg=1024, noverlap=896); u = np.clip(t / d, 0, 1); F0 = np.array([fs(a) for a in u]); A = np.array([amp(a) for a in u])
    lf = np.log2(np.maximum(f, 20))[:, None] - np.log2(F0)[None]; Z *= np.exp(-(lf * q) ** 2 / 2) * A[None]; _, y = signal.istft(Z, SR, nperseg=1024, noverlap=896)
    return y[:int(SR * d)]


def passa(d, f0, f1, k=.5, q=2.0): return sopro(d, lambda u: f0 + (f1 - f0) * np.sin(np.pi * min(1, u / (2 * k)) if u < k else np.pi * (.5 + .5 * (u - k) / (1 - k))), lambda u: np.sin(np.pi * np.clip(u, 0, 1) ** (np.log(.5) / np.log(k))) ** 1.6, q)
def tapa(k=1.0, c=.02): return g(f"{O}slap-1", k, 500, 9000, cauda=c)
def surdo(i, k=1.0, hi=900, c=.1): return g(f"{I}impactSoft_heavy_{i % 5:03d}", k, None, hi, cauda=c)
def pano(i, k=1.0, lo=400, hi=8000): return g(f"{R}cloth{i % 4 + 1}", k, lo, hi)


# --------------------------------------------------------- atletismo
def cravo(i):  # sapatilha de pregos na pista: estalinho seco, borracha surda
    return J((g(f"{I}footstep_concrete_{i % 5:03d}", .95, 90, 3000, cauda=.05), .9, 0), (graos(.05, 260, 2600, 11000, .0012, lambda u: np.exp(-u * 6)), .5, 0), (surdo(i, 1.35, 700, .04), .7, 0), (graos(.05, 160, 3000, 12000, .001), .16, .045))
def bloco(i):  # os dois pés empurram o bloco de partida: metal curto e trilho que responde
    return J((barra_livre(v(i, 410, 455, 380), .4, .06, .5), .5, 0), (g(f"{I}impactPlate_medium_{i % 5:03d}", .85, 120, 6000, cauda=.09), .8, 0), (surdo(i, 1.1, 1200, .07), .7, 0), (g(f"{I}impactMetal_medium_{(i + 1) % 5:03d}", .8, 150, 5000, cauda=.05), .5, .055))
def barreira(i):  # batida na barreira: ripa de plástico, tubo e base que balança
    return J((g(f"{I}impactPlank_medium_{i % 5:03d}", 1.25, 160, 7000, cauda=.07), .9, 0), (barra_livre(v(i, 236, 262, 220, 248), .7, .13, .45), .45, .002), (g(f"{I}impactTin_medium_{i % 5:03d}", .8, 300, 6000, cauda=.12), .35, .01))
def barreira_cai(i):  # e o tombo dela na pista, com dois quiques
    b = lambda k, a: J((g(f"{I}impactPlate_heavy_{k % 5:03d}", 1.05, 90, 6500, cauda=.16), a, 0), (barra_livre(210 + 17 * k, .6, .14, .5), a * .5, 0))
    return J((b(i, .8), 1, 0), (b(i + 1, .5), 1, .13 + .02 * i), (b(i + 2, .3), 1, .22 + .03 * i))
def bastao(i):  # tubo oco de alumínio batendo na palma
    return J((modos([(v(i, 742, 768, 720), 1, .035), (1490, .5, .02), (2860, .25, .012)], .16), .7, 0), (tapa(1.15, .02), .7, 0), (g(f"{I}impactMetal_light_{i % 5:03d}", 1.1, 600, 9000, cauda=.03), .3, 0))
def sarrafo(i):  # barra de fibra tremendo no apoio
    t = T(.9); return J((barra_livre(v(i, 96, 104, 90), .9, .22, .62) * (1 + .5 * np.sin(2 * np.pi * 11 * t) * np.exp(-t / .3)), .8, 0), (g(f"{I}impactPlank_medium_{i % 5:03d}", 1.5, 300, 6000, cauda=.03), .5, 0), (graos(.4, 40, 700, 5000, .004, lambda u: np.exp(-u * 4)), .5, .02))
def sarrafo_cai(i):  # cai no colchão ou na pista e quica
    k = [0, .17, .27, .335]; return J(*[(barra_livre(v(i + j, 118, 126, 111, 121), .5, .12, .6), .8 * .62 ** j, k[j]) for j in range(4)], *[(g(f"{I}impactPlank_medium_{(i + j) % 5:03d}", 1.3, 200, 5000, cauda=.04), .7 * .6 ** j, k[j]) for j in range(4)])
def vara_caixa(i):  # ponta da vara entrando no encaixe
    return J((g(f"{I}impactPlate_heavy_{i % 5:03d}", .75, 60, 4200, cauda=.12), 1, 0), (barra_livre(v(i, 150, 163), .5, .09, .5), .5, 0), (atrito(.35, 40, 130, [(310, 1, 14), (720, .7, 16), (1350, .4, 18)]), .5, .03))
def vara_verga(i):  # a vara dobra e devolve: range e depois assobia
    return J((atrito(.75, 30, 95, [(240, 1, 18), (560, .8, 20), (1180, .5, 22), (2300, .2, 20)], .12), .8, 0), (passa(.6, 240, 820, .55, 1.4), .5, .42))
def colchao(i):  # corpo no colchão de queda: ar que sai por baixo da lona
    return J((membrana(v(i, 52, 48, 56), .6, .11, .35), .9, 0), (g(f"{O}ground_slam-{[1, 2, 4, 5][i % 4]}", .7, 40, 1100, cauda=.18), .8, 0), (filtro(ru(.7), 250, 2600) * en(.7, .05, .16), .28, .015), (pano(i, .8, 200, 4500), .5, .01))
def caixa_areia(i):  # aterrissagem na caixa: areia que voa e volta
    return J((surdo(i, .8, 600, .12), 1, 0), (graos(.5, 1500, 900, 9000, .002, lambda u: np.exp(-u * 5)), 1.0, 0), (g(f"{I}footstep_snow_{i % 5:03d}", .7, 80, 4000, cauda=.2), .8, 0), (graos(.6, 260, 1800, 10000, .0015, lambda u: u * np.exp(-u * 4)), .5, .1))
def tabua(i):  # pé cheio na tábua de impulsão
    return J((g(f"{I}impactPlank_medium_{i % 5:03d}", .85, 60, 5200, cauda=.09), 1, 0), (modos([(v(i, 168, 176, 160), 1, .05), (392, .5, .03), (905, .3, .015)], .25), .7, 0), (tapa(.75, .02), .6, 0))
def peso_cai(i):  # sete quilos de ferro na grama
    return J((seno(v(i, 44, 41, 47), .5, .10, .6), 1, 0), (surdo(i, .7, 500, .16), 1, 0), (g(f"{O}dig-1", .8, 100, 3500, cauda=.12), .5, 0), (g(f"{I}footstep_grass_{i % 5:03d}", .7, 200, 5000), .5, .01))
def disco_cai(i): return J((g(f"{I}footstep_grass_{i % 5:03d}", .85, 150, 7000), .9, 0), (g(f"{I}impactPlate_light_{i % 5:03d}", .7, 200, 3500, cauda=.05), .4, 0), (surdo(i, 1.0, 600, .08), .7, 0), (g(f"{I}footstep_grass_{(i + 2) % 5:03d}", 1.0, 300, 8000), .5, .16))
def dardo_crava(i):  # ponta de aço no gramado e a haste que vibra
    t = T(.6); return J((g(f"{I}footstep_grass_{i % 5:03d}", 1.1, 300, 8000, cauda=.08), .8, 0), (surdo(i, 1.3, 900, .05), .8, 0), (modos([(v(i, 128, 137, 121), 1, .16), (346, .5, .08)], .6) * (1 + .7 * np.sin(2 * np.pi * 17 * t)), .55, .004), (modos([(410, .6, .07), (860, .3, .04)], .3), .4, .003))
def gira_implemento(i): return passa(v(i, .42, .36, .48), 260, v(i, 900, 1050, 820), .55, 1.7)
def gaiola(i):  # martelo ou disco na rede da gaiola
    return J((g(f"{O}chain-{i % 4 + 1}", .8, 200, 7000, cauda=.4), .7, 0), (surdo(i, .9, 700, .12), .7, 0), (atrito(.5, 18, 40, [(520, 1, 20), (1240, .7, 24), (2600, .4, 26)], .5), .5, .02), (pano(i, .8, 200, 3000), .5, 0))
def martelo_cabo(i): return J((modos([(v(i, 620, 655, 590), .8, .10), (1870, .5, .07), (3710, .25, .04)], .5), .5, 0), (g(f"{O}chain-{i % 4 + 1}", 1.2, 700, 9000, cauda=.06), .6, 0))
def mao_giz(i):  # palmas com magnésio
    return J((tapa(v(i, .95, 1.05, .88), .02), .7, 0), (graos(.3, 500, 1800, 9000, .003, lambda u: np.exp(-u * 5)), .5, .004), (tapa(v(i, 1.05, .92, 1.0), .018), .55, .19), (graos(.3, 420, 1800, 9000, .003, lambda u: np.exp(-u * 5)), .45, .194), (graos(.35, 260, 1200, 6000, .006), .3, .32))


# --------------------------------------------------------- água
def bracada_crawl(i):  # mão que entra, puxa e sai pingando
    return J((g(f"{O}swim-1", v(i, .95, 1.05, .88, 1.12), 180, 9000, cauda=.3), .8, 0), (bolhas(.5, 170, 380, 2600, lambda u: np.exp(-u * 3)), .5, .03), (filtro(ru(.45), 700, 5500) * en(.45, .05, .10), .35, .02), (graos(.4, 90, 2500, 9000, .002, lambda u: u), .35, .15))
def pernada(i):  # batida de pernas: pancadas graves e espuma
    b = lambda k: J((seno(120 + 14 * k, .16, .03, .8, .02), .8, 0), (filtro(ru(.14), 400, 4200) * en(.14, .012, .035), .7, 0), (bolhas(.15, 260, 300, 1800), .4, 0))
    return J((b(i), .9, 0), (b(i + 1), .7, .15), (b(i + 2), .85, .30))
def pernada_golfinho(i): return J((seno(74 + 5 * i, .35, .08, .9, .05), 1, 0), (g(f"{O}splash-{[1, 5, 2][i % 3]}", .8, 200, 5500, cauda=.16), .6, .02), (bolhas(.5, 200, 220, 1500, lambda u: np.exp(-u * 3)), .5, .03))
def largada_agua(i):  # oito corpos entram quase juntos
    r = rd(); return J(*[(J((g(f"{O}splash-{[1, 2, 3, 5][(i + k) % 4]}", r.uniform(.75, 1.0), 120, 8000, cauda=.35), .7, 0), (seno(95 + 9 * k, .25, .05, 1.0, .05), .5, 0)), r.uniform(.35, .8), .02 + r.uniform(0, .16)) for k in range(7)], (bolhas(1.1, 320, 240, 2200, lambda u: np.exp(-u * 2.5)), .7, .1))
def virada(i):  # pés na parede: baque na água, turbilhão
    return J((seno(68, .4, .07, .8), .9, 0), (surdo(i, .8, 500, .12), .9, 0), (g(f"{O}splash-{[2, 5, 1][i % 3]}", .7, 150, 5000, cauda=.22), .6, .01), (bolhas(.9, 330, 180, 1400, lambda u: np.exp(-u * 3)), .9, .04))
def toque_placa(i): return J((g(f"{I}impactPlate_medium_{i % 5:03d}", .8, 90, 3500, cauda=.06), .8, 0), (tapa(.8, .02), .5, 0), (g(f"{O}splash-{[5, 2, 1][i % 3]}", .9, 250, 7000, cauda=.18), .6, .008), (bolhas(.4, 160, 400, 2400, lambda u: np.exp(-u * 4)), .4, .03))
def golfada(i):  # respiração de nadador: boca na superfície, ar rápido
    return J((g(f"{F}gasp-{[1, 2][i % 2]}", v(i, .95, 1.05, 1.12), 350, 7500, cauda=.22), .9, 0), (filtro(ru(.28), 900, 5200) * en(.28, .05, .05), .25, 0), (graos(.25, 140, 1500, 7000, .003), .4, .02))
def bola_agua(i): return J((bola(150 + 8 * i, .25, .04, .5, 600, 5000), .8, 0), (g(f"{O}splash-{[5, 2, 1][i % 3]}", .95, 220, 7500, cauda=.18), .7, .004), (bolhas(.4, 150, 400, 2500, lambda u: np.exp(-u * 4)), .4, .03))
def onda_prancha(i):  # rasgada: borda da prancha abre a água e o leque cai
    return J((passa(.9, 700, 3200, .3, .9), .9, 0), (filtro(ru(.9), 1400, 9000) * en(.9, .10, .2), .5, .05), (graos(.9, 500, 1800, 10000, .002, lambda u: u * np.exp(-u * 3)), .8, .2), (seno(62, .5, .12, .4), .4, 0))
def remada_mao(i): return J((g(f"{O}swim-1", v(i, .8, .9, .74), 150, 6000, cauda=.25), .8, 0), (surdo(i, 1.2, 700, .05), .3, 0), (bolhas(.35, 120, 300, 1800), .35, .04))
def forqueta(i):  # remo gira e encosta na forqueta
    return J((g(f"{I}impactPlank_medium_{i % 5:03d}", .95, 90, 3800, cauda=.05), .9, 0), (modos([(v(i, 214, 228, 205), 1, .04), (505, .5, .02), (1180, .25, .012)], .2), .6, 0), (g(f"{I}impactPlate_light_{i % 5:03d}", .8, 300, 5000, cauda=.03), .35, .05))
def remo_entra(i):  # oito palmos de pá pegam a água juntos
    return J((seno(88, .3, .06, .8, .04), .8, 0), (g(f"{O}splash-{[5, 2, 1][i % 3]}", .62, 110, 4200, cauda=.2), .7, 0), (filtro(ru(.8), 180, 2400) * en(.8, .12, .2), .5, .03), (bolhas(.7, 200, 180, 1300, lambda u: np.exp(-u * 2.5)), .7, .05))
def pa_canoa(i): return J((g(f"{O}splash-{[1, 5, 2][i % 3]}", .85, 200, 6500, cauda=.14), .8, 0), (seno(130, .2, .035, .8, .03), .5, 0), (filtro(ru(.45), 350, 3600) * en(.45, .07, .10), .45, .02), (graos(.4, 70, 2500, 9000, .002), .3, .22))
def casco_onda(i): return J((seno(v(i, 58, 64, 52), .5, .11, .7), 1, 0), (surdo(i, .75, 600, .14), .8, 0), (g(f"{O}splash-{[3, 1, 2][i % 3]}", .7, 150, 6000, cauda=.35), .8, .03))


# --------------------------------------------------------- bolas e campos
def passe_pe(i): return J((bola(v(i, 128, 134, 122, 130), .16, .028, .35, 500, 3500), .9, 0), (surdo(i, 1.5, 1600, .03), .6, 0))
def chute_forte(i): return J((bola(v(i, 96, 101, 92, 98), .3, .055, .9, 450, 7000), 1, 0), (g(f"{I}impactPunch_heavy_{i % 5:03d}", 1.2, 45, 5000, cauda=.09), .8, 0), (tapa(v(i, .72, .78, .68, .75), .03), .7, 0), (passa(.32, 420, 1300, .35, 1.8), .22, .02))
def cabeceio(i): return J((bola(v(i, 176, 168, 184), .16, .03, .4, 400, 2600), .9, 0), (surdo(i, 1.6, 1200, .035), .8, 0))
def bola_grama(i): return J((bola(v(i, 88, 92, 84, 90), .2, .035, .15, 300, 1800), .9, 0), (g(f"{I}footstep_grass_{i % 5:03d}", 1.15, 300, 7000, cauda=.06), .4, 0))
def bola_areia(i): return J((bola(76 + 3 * i, .2, .03, .1, 300, 1200), .9, 0), (graos(.22, 900, 1000, 7000, .002, lambda u: np.exp(-u * 5)), .5, 0))
def bola_grama_molhada(i): return J((bola_grama(i), .9, 0), (g(f"{O}splash-{[5, 2, 1][i % 3]}", 1.2, 900, 9000, cauda=.09), .55, .003), (graos(.2, 160, 3000, 11000, .0015), .3, .02))
def carrinho(i):  # corpo e chuteira rasgando o gramado
    return J((filtro(ru(.7), 500, 5200) * en(.7, .05, .17), .6, 0), (graos(.65, 700, 900, 6500, .003, lambda u: np.exp(-u * 3)), .7, 0), (g(f"{I}footstep_grass_{i % 5:03d}", .7, 100, 5000), .7, 0), (pano(i, .9, 200, 4000), .4, .05), (surdo(i, .9, 500, .1), .6, 0))
def luva_goleiro(i): return J((bola(v(i, 118, 124, 112), .16, .025, .3, 400, 2500), .7, 0), (tapa(v(i, .7, .76, .65), .03), .9, 0), (g(f"{R}dropLeather", 1.3, 250, 4500, cauda=.05), .6, .004))
def espalma(i): return J((bola(140 + 6 * i, .14, .022, .5, 500, 4500), .8, 0), (tapa(.95 + .05 * i, .02), .8, 0))
def canela(i): return J((g(f"{I}impactWood_medium_{i % 5:03d}", 1.05, 200, 3800, cauda=.03), .8, 0), (surdo(i, 1.2, 900, .05), .8, 0), (pano(i, 1.2, 500, 6000), .3, .01))
def rede_gol(i):  # náilon esticando: a malha segura e assenta
    return J((passa(.55, 900, 2600, .25, 1.0), .7, 0), (pano(i, 1.2, 500, 9000), .8, .01), (graos(.5, 260, 1500, 9000, .003, lambda u: np.exp(-u * 4)), .45, .03), (seno(70, .3, .06, .4), .35, 0))
def mao_bola(i): return J((bola(v(i, 158, 166, 150, 162), .13, .02, .3, 400, 3000), .7, 0), (tapa(v(i, .85, .92, .8, .88), .018), .7, 0))
def handebol_chao(i): return J((bola(v(i, 118, 124, 113, 121), .22, .045, .45, 500, 4200), .9, 0), (g(f"{I}footstep_wood_{i % 5:03d}", 1.1, 250, 4000, cauda=.04), .5, 0))
def futsal_chao(i): return J((bola(v(i, 104, 109, 100), .16, .024, .25, 400, 2600), .9, 0), (g(f"{I}footstep_wood_{i % 5:03d}", 1.0, 200, 3200, cauda=.03), .45, 0))
def tabela_basq(i):  # acrílico da tabela: baque com o aro chacoalhando
    t = T(.5); return J((modos([(v(i, 112, 118, 107), 1, .07), (268, .6, .05), (610, .3, .03)], .4), .9, 0), (g(f"{I}impactGlass_heavy_{i % 5:03d}", .55, 90, 2600, cauda=.07), .6, 0), (barra_livre(330, .5, .10, .5) * (1 + .5 * np.sin(2 * np.pi * 19 * t)), .22, .012))
def aro(i):  # bola no aro: anel de aço que canta curto, com a mola
    return J((modos([(v(i, 392, 408, 377, 400), 1, .11), (v(i, 948, 975, 920, 960), .6, .08), (1730, .35, .05), (2820, .18, .03)], .5), .75, 0), (bola(112, .16, .03, .4, 400, 3000), .7, 0), (g(f"{I}impactMetal_medium_{i % 5:03d}", .85, 200, 5000, cauda=.08), .5, 0), (atrito(.25, 24, 34, [(620, 1, 18), (1450, .5, 20)], .3), .2, .05))
def rede_basq(i):  # chuá: a corda abre, a bola raspa e ela estala de volta
    return J((passa(.30, 1500, 4600, .35, 1.1), .9, 0), (filtro(ru(.3), 2200, 10000) * en(.3, .03, .05), .55, .01), (tapa(1.7, .012), .5, .13 + .01 * i), (graos(.25, 200, 2500, 9000, .002), .3, .12))
def enterrada(i): return J((aro(i), 1, 0), (tabela_basq(i), .7, .01), (g(f"{I}impactPlate_heavy_{i % 5:03d}", .8, 60, 4000, cauda=.18), .7, 0), (atrito(.6, 14, 24, [(480, 1, 16), (1050, .7, 18), (2200, .4, 20)], .25), .5, .06), (rede_basq(i), .5, .05))
def cortada(i):  # mão cheia na bola de vôlei
    return J((bola(v(i, 148, 156, 141, 152), .24, .042, .9, 700, 8000), 1, 0), (tapa(v(i, .78, .84, .73, .8), .03), 1.0, 0), (g(f"{I}impactPunch_medium_{i % 5:03d}", 1.5, 200, 6500, cauda=.04), .6, 0))
def manchete(i): return J((bola(v(i, 176, 183, 169, 180), .16, .028, .25, 400, 2400), .9, 0), (surdo(i, 1.5, 1400, .035), .5, 0), (tapa(.68, .012), .3, 0))
def levanta(i): return J((bola(v(i, 215, 224, 207), .1, .014, .2, 700, 3000), .7, 0), (g(f"{I}footstep_carpet_{i % 5:03d}", 1.6, 400, 5000, cauda=.02), .6, 0))
def bloqueio_volei(i): return J((cortada(i), .6, 0), (bola(128, .22, .04, .7, 500, 6000), .8, .012), (rede_gol(i), .22, .02))
def volei_chao(i): return J((bola(v(i, 121, 127, 116), .26, .05, .6, 500, 5000), 1, 0), (g(f"{I}footstep_wood_{i % 5:03d}", .8, 120, 3500, cauda=.06), .7, 0), (seno(62, .2, .05, .4), .5, 0))
def fita_rede(i): return J((pano(i, 1.1, 300, 6000), .7, 0), (bola(135, .12, .02, .3, 400, 2500), .5, 0), (atrito(.3, 20, 36, [(290, 1, 14), (700, .5, 16)], .2), .35, .01))
def peixinho(i):  # pele e tecido deslizando no piso
    return J((surdo(i, 1.0, 700, .09), .8, 0), (filtro(ru(.55), 700, 4200) * en(.55, .04, .14), .45, .02), (guincha(.28, v(i, 900, 1080, 780)), .4, .06))
def guincha(d, f):
    t = T(d); w = f * (1 + .12 * np.sin(np.pi * t / d) + .008 * np.cumsum(ru(d)) / 60); x = signal.sawtooth(2 * np.pi * np.cumsum(w) / SR); x = sino(filtro(x + ru(d) * .6, f * .5, 6500), f, 12, 4); return norm(x * np.sin(np.pi * t / d) ** .6, 1)
def taco_hoquei(i): return J((modos([(v(i, 880, 925, 840, 900), 1, .018), (2050, .5, .010), (3900, .2, .006), (242, .5, .02)], .12), .9, 0), (g(f"{I}impactWood_heavy_{i % 5:03d}", 1.5, 300, 9000, cauda=.02), .8, 0))
def tabua_gol(i): return J((g(f"{I}impactPlank_medium_{i % 5:03d}", .65, 45, 3800, cauda=.16), 1, 0), (modos([(92, 1, .10), (214, .6, .07), (480, .3, .04)], .4), .8, 0))
def lacrosse_rede(i): return J((pano(i, 1.5, 700, 9000), .6, 0), (passa(.2, 700, 2200, .4, 1.5), .5, 0), (modos([(1320 + 40 * i, .6, .02), (2700, .3, .01)], .1), .4, .01))
def tackle(i): return J((g(f"{I}impactPunch_heavy_{i % 5:03d}", .75, 40, 2600, cauda=.14), 1, 0), (surdo(i, .75, 700, .16), .9, 0), (pano(i, .85, 200, 5000), .7, .01), (g(f"{I}footstep_grass_{i % 5:03d}", .7, 200, 5000), .6, .12), (seno(50, .4, .09, .5), .7, 0))
def fita_flag(i): return J((g("cena/swishes-and-zips/zip-out-hard", v(i, 1.3, 1.5, 1.15), 700, 11000, cauda=.09), .9, 0), (graos(.12, 900, 2500, 12000, .0015, lambda u: np.exp(-u * 3)), .7, 0), (tapa(1.8, .01), .5, .06))
def luva_beisebol(i): return J((g(f"{R}dropLeather", 1.15, 150, 6000, cauda=.05), .9, 0), (tapa(v(i, .62, .68, .57), .035), 1.0, 0), (modos([(v(i, 176, 188, 168), 1, .035), (410, .4, .02)], .2), .8, 0))
def taco_aluminio(i): return J((modos([(v(i, 1640, 1710, 1580, 1670), 1, .16), (2980, .55, .10), (4650, .3, .06), (540, .5, .04)], .6), .8, 0), (tapa(1.3, .012), .7, 0), (g(f"{I}impactMetal_light_{i % 5:03d}", 1.1, 800, 11000, cauda=.05), .5, 0))
def taco_criquete(i): return J((modos([(v(i, 372, 390, 356, 380), 1, .035), (910, .6, .02), (1980, .25, .01)], .2), .9, 0), (g(f"{O}wood_chop-{[2, 4, 5, 2][i % 4]}", 1.05, 150, 6500, cauda=.035), .9, 0), (g(f"{I}impactPlank_medium_{i % 5:03d}", 1.1, 100, 4500, cauda=.04), .6, 0))
def wicket(i): return J(*[(modos([(v(i + j, 1180, 1320, 1040, 1250), 1, .03), (2650, .4, .015)], .2), .7 * .8 ** j, j * .035 + (.09 if j > 2 else 0)) for j in range(5)], (g(f"{I}impactWood_light_{i % 5:03d}", 1.2, 400, 8000, cauda=.03), .8, 0), (g(f"{I}impactWood_medium_{i % 5:03d}", 1.1, 200, 6000, cauda=.05), .8, .02))
def bola_grama_dura(i): return J((surdo(i, 1.5, 1100, .035), .9, 0), (g(f"{I}footstep_grass_{i % 5:03d}", 1.3, 400, 7000, cauda=.05), .5, 0), (seno(140, .1, .02, .4), .5, 0))
def desliza_base(i): return J((graos(.8, 1600, 800, 7000, .003, lambda u: np.exp(-u * 3)), .9, 0), (filtro(ru(.8), 350, 2600) * en(.8, .06, .2), .6, 0), (surdo(i, .9, 500, .1), .6, 0), (surdo(i + 1, 1.2, 1200, .05), .5, .55))


# --------------------------------------------------------- raquetes
def raquete_forte(i):  # topspin cheio: corda, quadro e ar
    k = 1 + .025 * (i - 1.5); return J((modos([(452 * k, 1, .032), (905 * k, .4, .018), (188 * k, .9, .04), (2150 * k, .16, .008)], .28), 1, 0), (tapa(1.0, .014), .8, 0), (g(f"{I}impactGeneric_light_{i % 5:03d}", 1.0, 180, 7500, cauda=.03), .8, 0), (passa(.26, 500, 1500, .3, 1.7), .2, 0))
def raquete_slice(i): return J((modos([(590 + 15 * i, .7, .02), (1260, .3, .012)], .16), .7, 0), (passa(.18, 1500, 3800, .3, 1.6), .5, 0), (graos(.07, 500, 2500, 9000, .0015), .4, 0))
def raquete_voleio(i): return J((modos([(520 + 12 * i, .9, .014), (1090, .35, .008), (240, .6, .018)], .12), .9, 0), (g(f"{I}impactGeneric_light_{i % 5:03d}", 1.3, 300, 6500, cauda=.018), .7, 0))
def bola_tenis(i, p):  # p: dura, saibro ou grama
    b = J((seno(v(i, 208, 216, 200, 212), .12, .018, .5, .01), .9, 0), (modos([(980 + 25 * i, .25, .01)], .06), .5, 0))
    return {"dura": J((b, 1, 0), (tapa(1.3, .01), .45, 0)), "saibro": J((b, .8, 0), (graos(.14, 900, 900, 6500, .002, lambda u: np.exp(-u * 5)), .8, 0)), "grama": J((b, .75, 0), (g(f"{I}footstep_grass_{i % 5:03d}", 1.4, 400, 6500, cauda=.04), .5, 0))}[p]
def deslize_saibro(i):  # a sola arrasta o pó e freia
    d = v(i, .55, .7, .45); return J((graos(d, 2600, 700, 7500, .003, lambda u: np.sin(np.pi * min(1, u * 1.15 + .02)) ** .7), 1, 0), (filtro(ru(d), 300, 2400) * np.sin(np.pi * T(d) / d) ** .7, .55, 0), (surdo(i, 1.3, 800, .04), .6, d * .86))
def passo_saibro(i): return J((g(f"{I}footstep_snow_{i % 5:03d}", 1.15, 120, 6000, cauda=.07), .6, 0), (surdo(i, 1.4, 900, .035), .8, 0), (graos(.12, 700, 1200, 8000, .002, lambda u: np.exp(-u * 4)), .55, .006))
def peteca_smash(i): return J((modos([(v(i, 520, 548, 497), 1, .022), (1180, .5, .012), (260, .6, .02)], .15), .9, 0), (tapa(v(i, 1.35, 1.45, 1.25), .016), .9, 0), (passa(.3, 900, 3600, .25, 1.4), .45, 0))
def peteca_leve(i): return J((modos([(v(i, 720, 760, 690), 1, .012), (1600, .3, .007)], .08), .8, 0), (tapa(1.9, .007), .35, 0))
def squash_parede(i): return J((bola(v(i, 182, 190, 174, 186), .2, .028, .7, 500, 5000), .9, 0), (g(f"{I}impactPlank_medium_{i % 5:03d}", 1.0, 80, 4500, cauda=.07), .7, 0), (modos([(96, .8, .06), (233, .4, .04)], .25), .5, 0))
def lata_squash(i): return J((g(f"{I}impactTin_medium_{i % 5:03d}", .8, 200, 7000, cauda=.12), 1, 0), (g(f"{I}impactPlate_light_{i % 5:03d}", .9, 200, 6000, cauda=.10), .6, 0))


# --------------------------------------------------------- lutas
def jab(i): return J((g(f"{I}impactPunch_medium_{i % 5:03d}", 1.35, 90, 6000, cauda=.06), .9, 0), (g(f"{R}dropLeather", 1.7 + .08 * i, 350, 6000, cauda=.03), .8, 0), (tapa(1.0, .012), .4, 0))
def golpe_rosto(i): return J((g(f"{I}impactPunch_heavy_{i % 5:03d}", 1.05, 45, 5500, cauda=.12), 1, 0), (tapa(v(i, .75, .8, .7, .78), .03), .7, 0), (g(f"{R}dropLeather", 1.3, 250, 5000, cauda=.05), .7, 0), (seno(76, .2, .045, .6), .6, 0))
def golpe_corpo(i): return J((membrana(v(i, 84, 90, 79, 87), .25, .05, .35), .9, 0), (g(f"{I}impactPunch_heavy_{i % 5:03d}", .8, 40, 1900, cauda=.12), 1, 0), (g(f"{R}dropLeather", 1.05, 180, 3500, cauda=.06), .5, 0))
def luva_guarda(i): return J((g(f"{R}dropLeather", v(i, 1.45, 1.6, 1.35, 1.52), 300, 5500, cauda=.04), 1, 0), (surdo(i, 1.6, 1500, .03), .6, 0))
def corda_ringue(i): return J((atrito(.5, 22, 60, [(92, 1, 9), (214, .8, 12), (530, .4, 15)], .15), .8, 0), (seno(v(i, 74, 82, 68), .5, .13, -.15, .05), .7, 0), (pano(i, .8, 200, 3500), .3, 0))
def lona(i): return J((membrana(v(i, 66, 71, 61, 69), .3, .06, .3), .9, 0), (g(f"{I}footstep_carpet_{i % 5:03d}", .75, 60, 3000), .8, 0), (g(f"{I}footstep_wood_{i % 5:03d}", .6, 60, 1400, cauda=.05), .5, 0))
def corpo_lona(i): return J((membrana(v(i, 46, 50, 43), .7, .13, .4), 1, 0), (g(f"{O}ground_slam-{[1, 2, 4][i % 3]}", .75, 38, 2200, cauda=.2), .9, 0), (g(f"{I}footstep_wood_{i % 5:03d}", .5, 45, 1600, cauda=.1), .6, .01), (pano(i, 1, 250, 5000), .3, .02), (surdo(i + 1, 1.0, 900, .08), .5, .16))
def colete(i):  # chute no protetor do taekwondo: espuma e vinil
    return J((membrana(v(i, 118, 126, 111, 122), .22, .04, .5), .8, 0), (tapa(v(i, .85, .92, .8, .88), .035), 1.0, 0), (g(f"{R}dropLeather", 1.2, 250, 5500, cauda=.05), .6, 0), (g(f"{I}impactPunch_heavy_{i % 5:03d}", 1.1, 60, 3000, cauda=.07), .7, 0))
def capacete(i): return J((g(f"{I}impactPlastic_medium_000" if False else f"{I}impactGeneric_light_{i % 5:03d}", .7, 150, 5000, cauda=.05), .8, 0), (tapa(.95, .02), .7, 0), (surdo(i, 1.2, 1100, .05), .8, 0), (modos([(395, .6, .03), (870, .3, .016)], .15), .5, 0))
def tatame(i):  # queda inteira no tatame, com a mão batendo junto
    return J((membrana(v(i, 58, 54, 62, 56), .6, .09, .3), 1, 0), (g(f"{O}ground_slam-{[1, 2, 4, 5][i % 4]}", .9, 45, 2600, cauda=.13), .9, 0), (tapa(v(i, .6, .66, .55, .63), .04), .8, .006), (pano(i, .9, 250, 6000), .4, .02), (g(f"{I}footstep_carpet_{i % 5:03d}", .6, 60, 2000), .6, .05))
def pegada(i): return J((pano(i, v(i, 1.15, 1.3, 1.0, 1.22), 300, 8000), .9, 0), (g(f"{R}handleSmallLeather{'' if i % 2 == 0 else '2'}", 1.2, 300, 7000), .5, .02), (filtro(ru(.22), 700, 5000) * en(.22, .03, .05), .35, 0))
def batida_mao(i): return J((tapa(v(i, .62, .7, .58), .03), .9, 0), (surdo(i, 1.1, 900, .05), .7, 0))
def pisa_esgrima(i): return J((g(f"{I}footstep_wood_{i % 5:03d}", .75, 60, 4500, cauda=.09), 1, 0), (g(f"{I}impactPlate_medium_{i % 5:03d}", .6, 70, 2200, cauda=.09), .55, 0), (tapa(.8, .015), .4, 0))
def esgrima_leve(i): return J((modos([(2700 + 70 * i, .7, .05), (4260, .4, .035), (6100, .22, .02)], .25), .7, 0), (g(f"{I}impactMetal_light_{i % 5:03d}", 1.7, 1500, 13000, cauda=.04), .6, 0))
def esgrima_liga(i): return J((atrito(.45, 90, 240, [(2300, 1, 26), (3650, .7, 28), (5100, .5, 30)], .25), .8, 0), (g(f"{R}drawKnife{i % 3 + 1}", 1.35, 1800, 14000, cauda=.18), .5, 0))
def esgrima_toque(i): return J((modos([(v(i, 1180, 1260, 1110), .6, .03), (390, .7, .03)], .2), .7, 0), (surdo(i, 1.5, 1500, .03), .8, 0), (g(f"{R}cloth{i % 4 + 1}", 1.5, 500, 7000, cauda=.05), .4, 0))


# --------------------------------------------------------- ginástica e força
def tablado(i): return J((membrana(v(i, 62, 67, 58, 64), .5, .10, .3), 1, 0), (g(f"{I}impactPlank_medium_{i % 5:03d}", .6, 45, 1900, cauda=.12), .7, 0), (atrito(.3, 30, 60, [(420, 1, 12), (930, .5, 14)], .4), .22, .02), (g(f"{I}footstep_carpet_{i % 5:03d}", .7, 60, 2600), .6, 0))
def trampolim_salto(i):  # trampolim de mola do salto e das paralelas
    return J((g(f"{I}impactPlank_medium_{i % 5:03d}", .7, 45, 4200, cauda=.10), 1, 0), (membrana(74, .4, .08, .5), .8, 0), (atrito(.35, 34, 80, [(610, 1, 14), (1380, .6, 16), (2600, .3, 18)], .2), .5, .015))
def cavalo_salto(i): return J((g(f"{R}dropLeather", .85, 120, 4000, cauda=.09), .9, 0), (membrana(v(i, 98, 105, 92), .3, .05, .4), .9, 0), (tapa(.72, .03), .8, 0))
def barra_range(i):  # a barra de fibra verga e canta no giro gigante
    return J((atrito(.6, 26, 70, [(v(i, 182, 196, 171, 188), 1, 16), (430, .8, 20), (1020, .5, 22), (2150, .25, 22)], .10), .9, 0), (barra_livre(v(i, 62, 66, 58, 64), .6, .16, .4), .5, 0))
def mao_barra(i):  # pega: palma com magnésio, cabo de aço que responde
    return J((tapa(v(i, .8, .88, .74, .84), .025), .9, 0), (barra_livre(v(i, 84, 90, 79, 87), .7, .18, .5), .7, 0), (graos(.12, 500, 1500, 8000, .002, lambda u: np.exp(-u * 4)), .4, .002), (atrito(.4, 20, 34, [(640, 1, 22), (1510, .5, 24)], .3), .3, .04))
def trave_pe(i): return J((g(f"{I}impactWood_heavy_{i % 5:03d}", .7, 60, 2600, cauda=.07), .9, 0), (g(f"{I}footstep_carpet_{i % 5:03d}", .9, 80, 3600), .7, 0), (modos([(v(i, 104, 111, 98), 1, .05), (238, .4, .03)], .25), .7, 0))
def crava(i): return J((colchao(i), .8, 0), (surdo(i, 1.0, 900, .08), .9, 0), (tapa(.6, .02), .35, 0))
def cama_elastica(i):  # molas em volta e a lona que devolve
    t = T(.8); return J((modos([(v(i, 88, 92, 84), 1, .14), (176, .4, .08)], .8) * (1 + .5 * np.sin(2 * np.pi * 9 * t)), .9, 0), (atrito(.5, 40, 120, [(780, 1, 18), (1720, .7, 20), (3100, .4, 22)], .35), .55, .01), (pano(i, .8, 200, 4000), .4, 0), (g(f"{O}spring-{[1, 4, 3][i % 3]}", .7, 300, 5000, cauda=.18), .22, .01))
def prancha_salto(i):  # prancha de 3 m: alumínio que bate no apoio e fica oscilando
    t = T(1.2); f = v(i, 5.6, 5.9, 5.3); p = (np.sin(2 * np.pi * f * t) > .55) * np.exp(-t / .35)
    return J((modos([(v(i, 132, 138, 127), 1, .20), (344, .5, .13), (772, .3, .08), (1390, .15, .05)], 1.2) * (1 + .8 * np.sin(2 * np.pi * f * t)), .8, 0), (g(f"{I}impactPlate_heavy_{i % 5:03d}", .8, 80, 5000, cauda=.10), .8, 0), (filtro(ru(1.2), 200, 1800) * p, .35, .02))
def plataforma(i): return J((g(f"{I}footstep_concrete_{i % 5:03d}", .7, 60, 3000, cauda=.07), .9, 0), (surdo(i, 1.0, 800, .08), .8, 0), (graos(.1, 200, 1800, 8000, .002), .2, 0))
def aparelho_fita(i): return passa(v(i, .5, .62, .42), 1300, v(i, 4200, 3600, 4800), .5, 1.2)
def anilha(i):  # discos de borracha no tablado: baque, segundo quique e aros que chacoalham
    b = lambda a: J((seno(v(i, 46, 43, 49, 45), .6, .13, .5), a, 0), (g(f"{O}ground_slam-{[1, 2, 4, 5][i % 4]}", .7, 35, 1700, cauda=.18), a * .9, 0), (membrana(96, .35, .07, .4), a * .6, 0))
    ch = lambda a: J((g(f"{I}impactPlate_heavy_{i % 5:03d}", 1.0, 200, 7500, cauda=.16), a, 0), (g(f"{I}impactMetal_heavy_{(i + 1) % 5:03d}", .9, 250, 8000, cauda=.14), a * .7, .02), (barra_livre(260 + 12 * i, .7, .2, .55), a * .4, 0))
    return J((b(1.0), 1, 0), (ch(.6), 1, .004), (b(.5), 1, .30), (ch(.4), 1, .303), (b(.25), 1, .47), (ch(.25), 1, .472))
def barra_ombro(i): return J((g(f"{I}impactPlate_medium_{i % 5:03d}", .9, 200, 7000, cauda=.10), .8, 0), (barra_livre(v(i, 118, 124, 112), .7, .2, .55), .6, 0), (surdo(i, 1.1, 900, .07), .7, 0), (g(f"{I}impactMetal_light_{i % 5:03d}", .9, 800, 9000, cauda=.08), .4, .035))
def barra_sai(i): return J((atrito(.5, 40, 90, [(310, 1, 18), (820, .8, 22), (1930, .5, 24)], .2), .7, 0), (g(f"{I}impactMetal_medium_{i % 5:03d}", .8, 200, 6500, cauda=.10), .7, 0), (g(f"{I}impactPlate_light_{i % 5:03d}", .9, 400, 8000, cauda=.10), .45, .05))


# --------------------------------------------------------- tiro, arco e golfe
def carabina(i):  # ar comprimido: estalo seco e sopro curto
    return J((tapa(2.0, .008), .9, 0), (filtro(ru(.12), 1500, 12000) * en(.12, .0006, .018), .8, 0), (modos([(1850 + 60 * i, .5, .02), (3400, .25, .01)], .1), .4, 0), (g(f"{R}metalLatch", 1.8, 1500, cauda=.05), .3, .06))
def alvo_papel(i): return J((tapa(1.7, .008), .8, 0), (g(f"{I}impactPlate_light_{i % 5:03d}", 1.2, 500, 7000, cauda=.03), .5, .002))
def lanca_prato(i): return J((g("cena/mechanical/mechanical-ratchet-heavy", 1.2, 150, 7000, cauda=.10), .5, 0), (g(f"{O}spring-{[1, 4, 3][i % 3]}", 1.0, 200, 6000, cauda=.10), .5, .01), (passa(.35, 500, 1600, .25, 1.8), .8, .02), (g(f"{I}impactMetal_heavy_{i % 5:03d}", 1.0, 100, 4000, cauda=.06), .6, 0))
def cartucho(i): return J((g(f"{F}casing-{i % 3 + 1}", .75, 700, 9000, cauda=.35), .7, .08), (g(f"{R}metalLatch", .9, 400, 9000, cauda=.08), .8, 0))
def flecha_passa(i): return J((passa(.32, 2200, 900, .35, 2.2), .8, 0), (sopro(.32, lambda u: 5200 - 2600 * u, lambda u: np.sin(np.pi * u) ** 2, 2.5), .35, 0))
def arco_puxa(i): return J((atrito(1.0, 14, 32, [(420, 1, 22), (980, .7, 24), (2100, .3, 24)], .25), .7, 0), (graos(.9, 60, 1500, 6000, .003), .25, 0))
def driver(i):  # cabeça oca de titânio: estalo agudo que abre
    return J((modos([(v(i, 3350, 3480, 3240), 1, .06), (4820, .6, .04), (6300, .3, .025), (1450, .35, .03)], .4), .7, 0), (tapa(1.4, .01), .9, 0), (g(f"{I}impactMetal_light_{i % 5:03d}", 1.3, 900, 12000, cauda=.05), .4, 0), (passa(.4, 500, 2100, .22, 1.5), .35, 0))
def ferro_golfe(i): return J((modos([(v(i, 2050, 2140, 1970), .8, .018), (3900, .3, .01)], .1), .6, 0), (tapa(1.5, .009), .8, 0), (g(f"{I}footstep_grass_{i % 5:03d}", .85, 200, 7000, cauda=.09), .7, .004), (surdo(i, 1.2, 700, .06), .6, .003))
def tacada_leve(i): return J((modos([(v(i, 1780, 1850, 1720), 1, .016), (3500, .3, .008), (620, .4, .014)], .1), .9, 0), (g(f"{I}impactGeneric_light_{i % 5:03d}", 1.7, 500, 8000, cauda=.012), .5, 0))
def bunker(i): return J((graos(.5, 2600, 700, 8000, .0025, lambda u: np.exp(-u * 5)), 1, 0), (surdo(i, .95, 700, .09), .9, 0), (passa(.25, 500, 1500, .3, 1.6), .3, 0))
def buraco(i):  # bola caindo no copo: três toques ocos
    k = [0, .075, .13, .165]; return J(*[(modos([(v(i, 640, 668, 612) * (1 + .03 * j), 1, .03), (1490, .5, .018), (2900, .2, .008)], .15), .9 * .62 ** j, k[j]) for j in range(4)])


# --------------------------------------------------------- rodas, cavalo e escalada
def pop_skate(i): return J((g(f"{I}impactPlank_medium_{i % 5:03d}", 1.35, 150, 9000, cauda=.05), 1, 0), (modos([(v(i, 512, 540, 488, 526), 1, .025), (1230, .6, .014), (2600, .3, .008)], .15), .8, 0), (tapa(1.1, .012), .5, 0), (passa(.18, 700, 1900, .3, 1.6), .2, .02))
def pouso_skate(i):
    r = lambda k: J((g(f"{I}footstep_concrete_{k % 5:03d}", .85, 100, 8000, cauda=.05), .9, 0), (g(f"{I}impactPlank_medium_{k % 5:03d}", .95, 90, 6500, cauda=.09), .9, 0), (g(f"{F}casing-1", .7, 2500, 9000, cauda=.03), .15, .01))
    return J((r(i), 1, 0), (r(i + 2), .85, .028 + .006 * i), (surdo(i, 1.0, 700, .08), .6, 0))
def grind(i): return J((g(f"{I}impactMetal_heavy_{i % 5:03d}", 1.1, 200, 8000, cauda=.09), 1, 0), (barra_livre(v(i, 305, 322, 290), .5, .12, .55), .5, 0))
def tranco_bike(i): return J((surdo(i, .85, 700, .12), 1, 0), (g(f"{O}chain-{i % 4 + 1}", 1.2, 700, 8000, cauda=.10), .55, .012), (g(f"{I}impactMetal_medium_{i % 5:03d}", .8, 120, 4500, cauda=.06), .5, .004), (graos(.25, 380, 900, 7000, .003, lambda u: np.exp(-u * 5)), .5, 0))
def derrapa(i): return J((graos(.7, 1700, 600, 6000, .004, lambda u: np.exp(-u * 2.5)), 1, 0), (filtro(ru(.7), 250, 2200) * en(.7, .06, .2), .6, 0))
def derrapa_asfalto(i): return g(f"{F}tire_skid-{i % 3 + 1}", v(i, 1.1, 1.0, 1.25), 350, 7000)
def cascos(i, p):  # quatro tempos do galope, por piso
    def h(k): return {"areia": J((surdo(k, .8, 480, .09), 1, 0), (g(f"{I}footstep_snow_{k % 5:03d}", .7, 80, 3200, cauda=.10), .7, 0), (graos(.14, 500, 800, 5000, .003, lambda u: np.exp(-u * 4)), .5, .01)),
        "grama": J((surdo(k, .72, 420, .11), 1, 0), (g(f"{I}footstep_grass_{k % 5:03d}", .7, 60, 3600, cauda=.09), .8, 0), (seno(61, .16, .04, .5), .6, 0))}[p]
    return J((h(i), .7, 0), (h(i + 1), .85, .10), (h(i + 3), 1.0, .205))
def casco_um(i): return J((surdo(i, .8, 480, .08), 1, 0), (g(f"{I}footstep_snow_{i % 5:03d}", .75, 80, 3200, cauda=.09), .8, 0))
def bufa(i):  # sopro pelo focinho: ar com o lábio tremendo
    d = v(i, .55, .42, .7); t = T(d); return norm(filtro(ru(d), 180, 3600) * (.45 + .55 * (np.sin(2 * np.pi * (31 - 12 * t / d) * t) > .1)) * np.minimum(1, t / .03) * np.exp(-t / (d * .4)), 1)
def sela(i): return atrito(v(i, .35, .45, .3), 28, 75, [(340, 1, 12), (760, .8, 14), (1650, .4, 16)], .3)
def vara_cai(i): return J((g(f"{I}impactPlank_medium_{i % 5:03d}", .75, 70, 4000, cauda=.10), 1, 0), (modos([(v(i, 162, 171, 154), 1, .09), (446, .6, .06), (874, .35, .04)], .4), .7, 0), (g(f"{I}impactWood_heavy_{(i + 1) % 5:03d}", .8, 80, 3500, cauda=.09), .7, .30), (g(f"{I}impactWood_heavy_{(i + 2) % 5:03d}", .85, 80, 3500, cauda=.07), .45, .43), (surdo(i, 1, 500, .08), .4, .30))
def vara_toca(i): return J((modos([(v(i, 172, 181, 164), 1, .07), (468, .6, .045), (905, .3, .03)], .3), .8, 0), (g(f"{I}impactWood_medium_{i % 5:03d}", .85, 100, 4000, cauda=.05), .8, 0))
def agarra(i): return J((tapa(v(i, .85, .95, .78, .9), .018), .8, 0), (graos(.12, 500, 1500, 8500, .002, lambda u: np.exp(-u * 4)), .5, .003), (g(f"{I}impactPlank_medium_{i % 5:03d}", .85, 80, 1600, cauda=.05), .4, 0))
def pe_agarra(i): return J((g(f"{I}footstep_carpet_{i % 5:03d}", 1.05, 120, 5200), .8, 0), (g(f"{I}impactPlank_medium_{i % 5:03d}", .75, 60, 1300, cauda=.06), .6, 0), (guincha(.09, v(i, 1250, 1420, 1100, 1330)), .18, .02))
def mosquetao(i): return J((g(f"{R}metalClick", v(i, 1.1, 1.2, 1.0), 700, 12000, cauda=.06), .9, 0), (modos([(v(i, 2650, 2780, 2540), .7, .06), (4380, .4, .04), (6900, .2, .02)], .25), .5, .004), (g(f"{I}impactMetal_light_{i % 5:03d}", 1.4, 1000, 12000, cauda=.05), .5, .07))
def saco_giz(i): return J((pano(i, 1.0, 400, 5000), .5, 0), (graos(.5, 420, 900, 6000, .005, lambda u: np.sin(np.pi * u)), .7, .05))
def quebra(i): return J((g(f"{O}whip-1", 1.0, 400, 9000, cauda=.05), .6, 0), (surdo(i, 1, 800, .06), .5, 0))
def botao(i): return J((g("cena/interface/click-button-firm", v(i, .8, .75), 200, 7000), .8, 0), (surdo(i, 1.4, 1200, .04), .8, 0))


# --------------------------------------------------------- gente, juízes e arena
def palma_massa(i):  # uma palma de alguns milhares de pessoas, para marcar o ritmo ao vivo
    r = rd(); y = np.zeros((int(SR * .42), 2)); c = [g(f"{O}clap-{k + 1}", 1, 300, 9000, cauda=.03) for k in range(3)]
    for _ in range(420):
        x = tom(c[r.integers(3)], r.uniform(.8, 1.25)); a = int(SR * abs(r.normal(.03, .020))); x = x[:len(y) - a]; p = r.random(); d = r.random() ** 2; y[a:a + len(x), 0] += x * d * np.sqrt(1 - p); y[a:a + len(x), 1] += x * d * np.sqrt(p)
    return na_sala(norm(filtro(y, 180, 7000)), sala(1.1, brilho=3800, sd=i + 5), .30)[:int(SR * .75)]
def campainha(i): t = T(.75); return (signal.square(2 * np.pi * 620 * t) * .4 + signal.square(2 * np.pi * 1240 * t) * .18 + np.sin(2 * np.pi * 2480 * t) * .2) * np.minimum(1, t / .004) * np.minimum(1, (.75 - t) / .02)
def gongo(i): ms = [(392, .6, .9), (394.6, .5, .9), (784, 1, .7), (1092, .5, .5), (1650, .5, .35), (2310, .3, .25), (3250, .2, .15)]; x = modos(ms, 1.5); return J((x, .8, 0), (g(f"{I}impactMetal_medium_{i % 5:03d}", 1.2, 500, cauda=.04), .5, 0))
def gongo3(i): return J((gongo(0), 1, 0), (gongo(1), 1, .26), (gongo(2), 1, .52))
def corneta_nado(i): t = T(.55); x = sum(np.sin(2 * np.pi * 940 * k * t) / k ** 1.4 for k in (1, 2, 3, 4)); return x * np.minimum(1, t / .003) * np.minimum(1, (.55 - t) / .03)
def trovao(i): x = ler(O + "thunder-1.mp3"); return filtro(tom(limpa(x, False), v(i, .8, .65)), 28, v(i, 2600, 1100))


N = {  # nome -> (receita, variações, força)
    "cravo": (cravo, 5, .20), "bloco": (bloco, 3, .26), "barreira": (barreira, 4, .30), "barreira_cai": (barreira_cai, 3, .24), "bastao": (bastao, 3, .20), "sarrafo": (sarrafo, 3, .22), "sarrafo_cai": (sarrafo_cai, 3, .24), "vara_caixa": (vara_caixa, 2, .28), "vara_verga": (vara_verga, 2, .20),
    "colchao": (colchao, 4, .24), "caixa_areia": (caixa_areia, 3, .24), "tabua": (tabua, 3, .30), "peso_cai": (peso_cai, 3, .22), "disco_cai": (disco_cai, 3, .18), "dardo_crava": (dardo_crava, 3, .18), "gira_implemento": (gira_implemento, 3, .16), "gaiola": (gaiola, 2, .24), "martelo_cabo": (martelo_cabo, 3, .14), "mao_giz": (mao_giz, 3, .16),
    "bracada_crawl": (bracada_crawl, 4, .19), "pernada": (pernada, 4, .15), "pernada_golfinho": (pernada_golfinho, 3, .19), "largada_agua": (largada_agua, 2, .26), "virada": (virada, 3, .22), "toque_placa": (toque_placa, 3, .22), "golfada": (golfada, 3, .16), "bola_agua": (bola_agua, 3, .20), "onda_prancha": (onda_prancha, 4, .20), "remada_mao": (remada_mao, 3, .17),
    "forqueta": (forqueta, 3, .18), "remo_entra": (remo_entra, 3, .22), "pa_canoa": (pa_canoa, 3, .20), "casco_onda": (casco_onda, 3, .22),
    "passe_pe": (passe_pe, 4, .20), "chute_forte": (chute_forte, 4, .28), "cabeceio": (cabeceio, 3, .20), "bola_grama": (bola_grama, 4, .18), "bola_areia": (bola_areia, 3, .18), "bola_grama_molhada": (bola_grama_molhada, 3, .19), "carrinho": (carrinho, 3, .18), "luva_goleiro": (luva_goleiro, 3, .24), "espalma": (espalma, 3, .22), "canela": (canela, 3, .18), "rede_gol": (rede_gol, 3, .21),
    "mao_bola": (mao_bola, 4, .17), "handebol_chao": (handebol_chao, 4, .26), "futsal_chao": (futsal_chao, 3, .24), "tabela_basq": (tabela_basq, 3, .28), "aro": (aro, 4, .27), "rede_basq": (rede_basq, 3, .20), "enterrada": (enterrada, 3, .30),
    "cortada": (cortada, 4, .30), "manchete": (manchete, 4, .20), "levanta": (levanta, 3, .13), "bloqueio_volei": (bloqueio_volei, 3, .28), "volei_chao": (volei_chao, 3, .30), "fita_rede": (fita_rede, 3, .18), "peixinho": (peixinho, 3, .18), "taco_hoquei": (taco_hoquei, 4, .20), "tabua_gol": (tabua_gol, 3, .30), "lacrosse_rede": (lacrosse_rede, 3, .15),
    "tackle": (tackle, 4, .24), "fita_flag": (fita_flag, 3, .20), "luva_beisebol": (luva_beisebol, 3, .24), "taco_aluminio": (taco_aluminio, 4, .22), "taco_criquete": (taco_criquete, 4, .22), "wicket": (wicket, 2, .24), "bola_grama_dura": (bola_grama_dura, 4, .16), "desliza_base": (desliza_base, 2, .20),
    "raquete_forte": (raquete_forte, 4, .25), "raquete_slice": (raquete_slice, 3, .17), "raquete_voleio": (raquete_voleio, 3, .18), "bola_dura": (lambda i: bola_tenis(i, "dura"), 4, .18), "bola_saibro": (lambda i: bola_tenis(i, "saibro"), 4, .17), "bola_gramado": (lambda i: bola_tenis(i, "grama"), 4, .15), "deslize_saibro": (deslize_saibro, 3, .17), "passo_saibro": (passo_saibro, 5, .20),
    "peteca_smash": (peteca_smash, 3, .22), "peteca_leve": (peteca_leve, 3, .12), "squash_parede": (squash_parede, 4, .24), "lata_squash": (lata_squash, 2, .22),
    "jab": (jab, 4, .17), "golpe_rosto": (golpe_rosto, 4, .23), "golpe_corpo": (golpe_corpo, 4, .22), "luva_guarda": (luva_guarda, 4, .15), "corda_ringue": (corda_ringue, 3, .16), "lona": (lona, 5, .20), "corpo_lona": (corpo_lona, 3, .27), "colete": (colete, 4, .25), "capacete": (capacete, 3, .22),
    "tatame": (tatame, 4, .28), "pegada": (pegada, 4, .14), "batida_mao": (batida_mao, 3, .20), "pisa_esgrima": (pisa_esgrima, 3, .22), "esgrima_leve": (esgrima_leve, 4, .14), "esgrima_liga": (esgrima_liga, 3, .15), "esgrima_toque": (esgrima_toque, 3, .20),
    "tablado": (tablado, 4, .27), "trampolim_salto": (trampolim_salto, 3, .30), "cavalo_salto": (cavalo_salto, 3, .25), "barra_range": (barra_range, 4, .17), "mao_barra": (mao_barra, 4, .21), "trave_pe": (trave_pe, 3, .20), "crava": (crava, 3, .27), "cama_elastica": (cama_elastica, 3, .27), "prancha_salto": (prancha_salto, 3, .28), "plataforma": (plataforma, 3, .18), "aparelho_fita": (aparelho_fita, 3, .12),
    "anilha": (anilha, 4, .30), "barra_ombro": (barra_ombro, 3, .22), "barra_sai": (barra_sai, 3, .17), "carabina": (carabina, 3, .15), "alvo_papel": (alvo_papel, 3, .13), "lanca_prato": (lanca_prato, 3, .17), "cartucho": (cartucho, 3, .12), "flecha_passa": (flecha_passa, 3, .15), "arco_puxa": (arco_puxa, 2, .10),
    "driver": (driver, 3, .23), "ferro_golfe": (ferro_golfe, 3, .20), "tacada_leve": (tacada_leve, 3, .14), "bunker": (bunker, 3, .20), "buraco": (buraco, 3, .20), "pop_skate": (pop_skate, 4, .24), "pouso_skate": (pouso_skate, 4, .25), "grind": (grind, 3, .22), "tranco_bike": (tranco_bike, 4, .21), "derrapa": (derrapa, 3, .18), "derrapa_asfalto": (derrapa_asfalto, 3, .15),
    "galope_areia": (lambda i: cascos(i, "areia"), 4, .19), "galope_grama": (lambda i: cascos(i, "grama"), 4, .20), "casco": (casco_um, 5, .15), "bufa": (bufa, 3, .15), "sela": (sela, 3, .08), "vara_cai": (vara_cai, 3, .27), "vara_toca": (vara_toca, 3, .20),
    "agarra": (agarra, 4, .19), "pe_agarra": (pe_agarra, 4, .17), "mosquetao": (mosquetao, 3, .15), "saco_giz": (saco_giz, 3, .11), "botao": (botao, 2, .26),
    "palma_massa": (palma_massa, 5, .22), "campainha": (campainha, 1, .22), "gongo": (gongo, 1, .28), "gongo3": (gongo3, 1, .28), "corneta_nado": (corneta_nado, 1, .30), "trovao": (trovao, 2, .16)}


# --------------------------------------------------------- laços
def estereo(f, d):
    a, b = f(d), f(d); return np.stack([a * .8 + b * .35, b * .8 + a * .35], 1)
def ritmo(d, f, w=.5, q=.35):  # abre e fecha f vezes por segundo, com o passo irregular
    t = T(d); r = rd(); fase = np.cumsum(f * (1 + .06 * np.interp(t, np.linspace(0, d, 40), r.standard_normal(40)))) / SR
    return np.clip((np.cos(2 * np.pi * fase) * .5 + .5 - (1 - w)) / q, 0, 1)
def pulsos(d, f, x, var=.05):  # repete um som curto f vezes por segundo
    n = int(SR * d); y = np.zeros(n + len(x)); r = rd(); t = 0.0
    while t < d: i = int(t * SR); y[i:i + len(x)] += x * r.uniform(.55, 1); t += (1 + r.normal(0, var)) / f
    return y[:n]
L = {}
def laço(nome, forca, d=6.0, volta=.6):
    def dec(f): L[nome] = (f, forca, d, volta); return f
    return dec
@laço("pneu_asfalto", .10)
def _a(d): return filtro(ru(d), 90, 900) * .7 + sino(filtro(ru(d), 900, 4200), 1700, 5, 1.2) * .25 + filtro(ru(d), 5000, 11000) * .06
@laço("pneu_terra", .12)
def _b(d): return filtro(ru(d), 70, 500) * .8 + graos(d, 700, 700, 6500, .004) * 1.6 + graos(d, 40, 200, 1500, .012) * 2
@laço("pneu_madeira", .11)
def _c(d): x = filtro(ru(d), 80, 1400); return sino(sino(x, 172, 9, 3), 348, 6, 3) + pulsos(d, 6.5, seno(96, .12, .025, .4)) * .25
@laço("corrente", .08)
def _d(d): return pulsos(d, 24, J((modos([(2900, 1, .006), (5200, .6, .004), (7600, .3, .003)], .03), 1, 0), (ru(.012) * en(.012, .0005, .003), .5, 0)), .10) + filtro(ru(d), 2500, 9000) * .02
@laço("roda_livre", .09, 5.0)
def _e(d): return pulsos(d, 30, modos([(3300, 1, .004), (4700, .7, .003), (8100, .4, .002)], .02), .015)
@laço("vento_rosto", .13, 8.0, 1.2)
def _f(d): t = T(d); m = np.interp(t, np.linspace(0, d, 26), .6 + .4 * rd().random(26)); return (filtro(ru(d), 45, 420) + sino(filtro(ru(d), 300, 1800), 620, 4, .8) * .28) * m
@laço("brisa", .10, 14.0, 2.0)
def _g(d): t = T(d); m = np.interp(t, np.linspace(0, d, 18), rd().random(18) ** 1.5); return filtro(ru(d), 90, 700) * (.35 + .65 * m) + filtro(ru(d), 900, 4200) * m ** 2 * .22
@laço("ventania", .14, 12.0, 2.0)
def _h(d): t = T(d); m = np.interp(t, np.linspace(0, d, 22), .25 + .75 * rd().random(22)); a = filtro(ru(d), 60, 900) * m; f = 420 + 260 * m; ph = 2 * np.pi * np.cumsum(f) / SR; return a + sino(filtro(ru(d), 250, 1600), 520, 8, 2.5) * m ** 2 * .5 + filtro(np.sin(ph) * ru(d), 200, 2000) * .12 * m ** 3
@laço("vela_pano", .15, 7.0)
def _i(d): p = J((g(f"{R}cloth1", .75, 120, 5500, cauda=.05), 1, 0), (tapa(.8, .014), .7, 0)); q = J((g(f"{R}cloth3", .85, 140, 6500, cauda=.04), .8, 0), (tapa(.95, .012), .6, 0)); return pulsos(d, 6.3, p, .25) + pulsos(d, 4.1, q, .3) * .8 + filtro(ru(d), 150, 1500) * .04
@laço("casco_agua", .12, 7.0)
def _j(d): return filtro(ru(d), 180, 1700) * (.6 + .4 * ritmo(d, .7, .6, .5)) + bolhas(d, 130, 260, 1700) * 1.3 + filtro(ru(d), 2200, 7500) * .10
@laço("submerso", .16, 9.0, 1.5)
def _k(d): return filtro(ru(d), 30, 170) * 1.1 + bolhas(d, 14, 160, 900) * 1.6 + filtro(ru(d), 200, 700) * .10
@laço("bolhas_nado", .13, 6.0)
def _l(d): return bolhas(d, 190, 220, 1800) * 1.0 * (.5 + .5 * ritmo(d, 1.6, .6, .5)) + filtro(ru(d), 60, 420) * .35
@laço("piscina_borda", .09, 9.0, 1.2)
def _m(d): return bolhas(d, 60, 300, 1900) * (.3 + .7 * ritmo(d, .55, .55, .6)) + filtro(ru(d), 350, 2600) * .05 * ritmo(d, .4, .6, .6)
@laço("onda_quebra", .17, 10.0, 1.6)
def _n(d): t = T(d); m = np.interp(t, np.linspace(0, d, 14), .55 + .45 * rd().random(14)); return filtro(ru(d), 45, 500) * m + filtro(ru(d), 700, 6500) * .30 * m + graos(d, 260, 1800, 9000, .003) * .5
@laço("tubo", .16, 7.0, 1.0)
def _o(d): x = filtro(ru(d), 60, 2400); return sino(sino(x, 128, 10, 2.5), 262, 7, 3) + bolhas(d, 60, 200, 900) * .6
@laço("prancha_agua", .11, 6.0)
def _p(d): return filtro(ru(d), 500, 4200) * .6 + filtro(ru(d), 3500, 10000) * .22 + pulsos(d, 7, seno(130, .06, .014, .4), .3) * .16
@laço("roda_concreto", .12)
def _q(d): x = filtro(ru(d), 160, 3200); return sino(sino(x, 780, 6, 1.6), 1650, 4, 2) * (1 + .22 * np.sin(2 * np.pi * 19 * T(d))) + filtro(ru(d), 3500, 9000) * .13
@laço("roda_madeirite", .12)
def _r(d): x = filtro(ru(d), 80, 1700); return sino(sino(x, 210, 10, 2), 540, 6, 2.5) + pulsos(d, 2.2, J((surdo(1, .9, 700, .05), 1, 0), (surdo(2, .95, 700, .05), .8, .05)), .3) * .3
@laço("trilho", .17)
def _s(d): x = filtro(ru(d), 1200, 9000) * (1 + .4 * np.sin(2 * np.pi * 53 * T(d))); return sino(sino(x, 2450, 12, 7), 3900, 9, 8) + filtro(ru(d), 300, 1200) * .18
@laço("deslize_shape", .14)
def _t(d): return sino(filtro(ru(d), 350, 3800), 900, 7, 1.5) + graos(d, 300, 900, 5000, .003) * .5
@laço("chuva_teto", .10, 10.0, 1.5)
def _u(d): return filtro(ru(d), 250, 2600) * .5 + graos(d, 420, 300, 2600, .006) * 1.1
@laço("autoblocante", .10, 4.0)
def _v(d): return pulsos(d, 46, modos([(1450, 1, .006), (2900, .5, .004)], .02), .03) + filtro(ru(d), 700, 3500) * .08
@laço("mata", .10, 16.0, 2.0)
def _w(d):
    y = filtro(ru(d), 1500, 6500) * .05 * (.5 + .5 * np.interp(T(d), np.linspace(0, d, 20), rd().random(20)))
    for k in range(9): b = tom(ler(O + f"bird-{k % 5 + 1}.mp3"), rd().uniform(.85, 1.2)); i = int(rd().random() * (len(y) - SR)); b = b[:len(y) - i]; y[i:i + len(b)] += b * rd().uniform(.06, .35)
    return y


def forca(x, f): x = filtro(x, 40); x = x / nivel(x) * f; return np.where(np.abs(x) > .6, np.sign(x) * (.6 + .36 * np.tanh((np.abs(x) - .6) / .36)), x)
def um(n):
    sd(n)
    if n in L:
        f, k, d, w = L[n]; y = estereo(f, d + w); y = laco(y, w); grava(n, forca(y, k), 3); return n, 1
    f, k, a = N[n]
    for i in range(k):
        x = f(i); m = min(len(x) // 3, 900); w = np.linspace(1, 0, m); x[-m:] = x[-m:] * (w if x.ndim == 1 else w[:, None])
        if x.ndim == 1: x = limpa(x, False); e = np.cumsum(x[::-1] ** 2)[::-1]; x = x[:max(SR // 12, int(np.searchsorted(-e, -e[0] * 2e-5)) + 900)]; x[-900:] *= np.linspace(1, 0, 900)
        grava(n if i == 0 else f"{n}_{i + 1}", forca(x, a), 3)
    return n, k


if __name__ == "__main__":
    so = sys.argv[1:]; todos = list(N) + list(L)
    if so == ["--lista"]: print(len(todos), " ".join(todos)); sys.exit()
    with ProcessPoolExecutor(2) as ex: ficha(dict(ex.map(um, [n for n in todos if not so or n in so])))
