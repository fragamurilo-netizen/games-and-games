#!/usr/bin/env python3
"""Sons de lance: gravações livres em camadas, com variações para não repetir. python3 efeitos.py [nome ...]
Cada som sai com a mesma força que o antigo de mesmo nome (antes.json), porque as provas já têm o volume acertado."""
import sys
from concurrent.futures import ProcessPoolExecutor
from base import *
I = "jogo/impact-sounds/"; O = "jogo/opengameart/"; R = "jogo/rpg-audio/"; F = "jogo/freesound/"; C = "cena/"


def g(p, k=1.0, lo=None, hi=None, a=0.0, b=None, cauda=None):
    """Uma camada: arquivo, altura, corte de graves e agudos, trecho e cauda (segundos até sumir)."""
    x = ler(p + (".flac" if p.startswith(C) else ".mp3"))
    x = x[int(SR * a):int(SR * b) if b else None]
    x = tom(limpa(x), k); x = filtro(x, lo, hi) if lo or hi else x
    if cauda: x = x * np.exp(-np.arange(len(x)) / SR / cauda)
    return norm(x, 1.0)


def seno(f, d, cai=0.05, desce=0.0, tau=0.03):
    t = T(d); return np.sin(2 * np.pi * np.cumsum(f * (1 + desce * np.exp(-t / tau))) / SR) * np.exp(-t / cai) * np.minimum(1, t / 0.0006)


def modos(ms, d):
    t = T(d); return sum(a * np.sin(2 * np.pi * f * t + i) * np.exp(-t / c) for i, (f, a, c) in enumerate(ms)) * np.minimum(1, t / 0.0004)


def cr(i, v): return [f"{I}{i}_{k:03d}" for k in range(v)]
def J(*c): return soma(*c)


# --------------------------------------------------------- receitas: nome -> lista de variações
def passo_pista(i): return J((g(f"{I}footstep_concrete_{i:03d}", 0.82, 60, 2600), 1, 0), (g(f"{I}impactSoft_medium_{i:03d}", 0.9, None, 900), .5, 0), (g(f"{O}leaves-{i % 5 + 1}", 1.6, 2500, 9000, cauda=.03), .10, .012))
def passo_madeira(i): return J((g(f"{I}footstep_wood_{i:03d}", 1.0, 70, 6000, cauda=.09), 1, 0), (g(f"{I}footstep_concrete_{i:03d}", 1.1, 300, 7000), .5, 0))
def passo_grama(i): return J((g(f"{I}footstep_grass_{i:03d}", 1.0, 150, 9000, cauda=.16), .9, 0), (g(f"{I}impactSoft_medium_{i:03d}", .8, None, 500), .7, 0))
def passo_areia(i): return J((g(f"{I}footstep_snow_{i:03d}", .9, 90, 5200, cauda=.18), 1, 0), (ruido(.16) * env(.16, .02, .04) * .15, 1, 0))
def passo_tatame(i): return J((g(f"{I}footstep_carpet_{i:03d}", .85, 60, 3000), 1, 0), (g(f"{I}impactSoft_medium_{i:03d}", .7, None, 400), .6, 0))
def guincho(i):  # tênis freando na madeira: atrito que gruda e solta
    d = [.13, .19, .1, .24][i]; t = T(d); f = [2350, 1900, 2800, 2100][i] * (1 + .10 * np.sin(np.pi * t / d) + .01 * np.cumsum(ruido(d)) / 60)
    x = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR); x = sino(filtro(x + ruido(d) * .5, 1200, 7500), f.mean(), 14, 5)
    return x * np.sin(np.pi * t / d) ** .6
def chute(i): return J((g(f"{I}impactPunch_medium_{i:03d}", 1.25, 50, None, cauda=.12), .8, 0), (g(f"{I}impactSoft_heavy_{i:03d}", 1.3, None, 1500, cauda=.10), .8, 0), (g(f"{O}slap-1", .8 + i * .05, 500, 5200, cauda=.03), .55, 0), (seno(105, .2, .05, .9), .6, 0))
def quique(i): return J((seno([92, 88, 97, 90, 94][i], .32, .075, .5), .9, 0), (g(f"{I}impactSoft_medium_{i:03d}", 1.1, None, 1800), .8, 0), (g(f"{I}footstep_wood_{i:03d}", .9, 200, 3500, cauda=.05), .45, 0), (modos([(640 + i * 14, .25, .05), (1130, .12, .035)], .2), .35, 0))
def raquete(i):  # encordoamento: estalo curto e corda que vibra
    k = 1 + .03 * (i - 1.5); return J((modos([(505 * k, .8, .028), (1010 * k, .3, .016), (215 * k, .7, .035), (2300 * k, .12, .008)], .24), .8, 0), (g(f"{I}impactGeneric_light_{i:03d}", 1.2, 200, 7000, cauda=.03), .8, 0), (g(f"{O}clap-2", 1.1, 700, 6000, cauda=.012), .5, 0))
def mesa(i): k = 1 + .025 * (i - 1.5); return J((modos([(1260 * k, 1, .012), (2480 * k, .35, .007), (3900 * k, .15, .004)], .09), 1, 0), (g(f"{I}impactWood_light_{i:03d}", 1.9, 500, 9000, cauda=.012), .5, 0))
def mesa2(i): k = 1 + .025 * (i - 1.5); return J((modos([(960 * k, 1, .013), (1890 * k, .3, .007)], .09), 1, 0), (g(f"{I}impactWood_medium_{i:03d}", 1.5, 300, 6000, cauda=.012), .5, 0))
def peteca(i): return J((g(f"{O}clap-2", 1.25 + .05 * i, 600, 9000, cauda=.02), .7, 0), (modos([(410 + 12 * i, .8, .02), (880, .3, .012)], .16), .7, 0), (g(f"{C}whooshes/whoosh-fast-soft", 1.5, 800, 9000), .22, .01))
def soco(i): return J((g(f"{I}impactPunch_heavy_{i:03d}", 1.2, 45, None, cauda=.14), .9, 0), (g(f"{I}impactPunch_medium_{(i + 2) % 5:03d}", 1.1, 60), .6, 0), (g(f"{R}dropLeather", 1.5 + .08 * i, 300, 5500, cauda=.05), .6, 0), (g(f"{O}slap-1", .7, 700, 6500, cauda=.02), .35, 0))
def queda(i): return J((g(f"{I}impactSoft_heavy_{i:03d}", .85, None, 1600), .9, 0), (g(f"{O}ground_slam-{[1, 2, 4, 5][i % 4]}", .8, 45, 2600, cauda=.16), .8, .004), (g(f"{R}cloth{i % 4 + 1}", 1.0, 250, 6000), .35, .02), (seno(58, .5, .11, .7), .5, 0))
def arco(i): return J((g(f"{O}whoosh-{[1, 4][i % 2]}", 1.3, 800, 9000, cauda=.10), .35, .012), (modos([(172, .9, .07), (344, .45, .05), (517, .25, .03)], .4), .8, 0), (g(f"{I}impactPlank_medium_{i:03d}", 1.6, 300, 5000, cauda=.04), .7, 0))
def alvo(i): return J((g(f"{I}impactWood_heavy_{i:03d}", 1.0, 60, 3200), .9, 0), (g(f"{O}wood_chop-{[2, 4, 5, 3][i]}", 1.1, 100, 4200, cauda=.07), .7, 0), (modos([(148, .6, .05), (39, .3, .03)], .25) * (1 + .4 * np.sin(2 * np.pi * 34 * T(.25))), .45, 0))
def prato(i): return J((g(f"{F}porcelain-{[1, 3, 4][i]}", 1.35, 900, 12000, cauda=.14), .8, 0), (g(f"{I}impactGlass_medium_{i:03d}", .8, 700, 9000, cauda=.10), .5, 0), (g(f"{O}leaves-{i + 1}", 1.2, 2500, 14000, cauda=.09), .4, .03))
def taco(i): k = 1 + .02 * (i - 1.5); return J((modos([(610 * k, .8, .035), (1540 * k, .5, .016), (2900 * k, .2, .008), (178, .5, .03)], .3), .8, 0), (g(f"{O}wood_chop-{[2, 4, 5, 2][i]}", 1.3 * k, 250, 9000, cauda=.03), .9, 0), (g(f"{I}impactPlank_medium_{i:03d}", 1.4, 150, 6000, cauda=.05), .5, 0))
def golfe(i): return J((modos([(2150 + 40 * i, .8, .045), (3480, .35, .03), (5100, .2, .016)], .4), .6, 0), (g(f"{I}impactMetal_light_{i:03d}", 1.5, 1200, 12000, cauda=.05), .6, 0), (g(f"{O}clap-2", 1.5, 900, 9000, cauda=.01), .5, 0), (g(f"{C}whooshes/whoosh-fast-medium", 1.4, 600, 9000), .25, 0))
def ferro(i): return J((g(f"{I}impactMetal_heavy_{i:03d}", .7, 50), .9, 0), (g(f"{I}impactPlate_heavy_{i:03d}", .8, 40), .8, .004), (g(f"{O}clang-{i % 3 + 1}", .8, 120, 6000, cauda=.35), .4, .006), (g(f"{I}impactPlate_medium_{(i + 1) % 5:03d}", 1.0, 60, cauda=.12), .5, .055), (seno(48, .6, .12, .6), .7, 0))
def barra(i): return J((g(f"{I}impactMetal_medium_{i:03d}", .55, 60, 3500), .7, 0), (modos([(138, 1, .12), (409, .5, .08), (925, .25, .05)], .5), .6, 0), (g(f"{I}impactPlank_medium_{i:03d}", .9, 50, 2500), .6, 0))
def esgrima(i): return J((g(f"{R}drawKnife{i % 3 + 1}", 1.2, 1500, 14000, cauda=.09), .5, 0), (g(f"{I}impactMetal_light_{i:03d}", 1.35 + .06 * i, 900, 13000), .8, 0), (modos([(2350 + 60 * i, .7, .11), (3710, .55, .08), (5230, .35, .05), (1480, .3, .09)], .5), .55, 0))
def galope(i):
    h = lambda k, v: J((g(f"{I}footstep_grass_{k:03d}", .75, 60, 3200, cauda=.08), 1, 0), (g(f"{I}impactSoft_heavy_{k:03d}", 1.1, None, 700, cauda=.07), 1, 0))
    return J((h(i, 1), .7, 0), (h((i + 1) % 5, 1), .8, .105), (h((i + 3) % 5, 1), 1, .215))
def rede(i): return J((g(f"{R}cloth{i % 4 + 1}", 1.3, 500, 9000), .8, 0), (g(f"{O}leaves-{i % 3 + 1}", 1.1, 1500, 9000, cauda=.18), .5, .02), (g(f"{C}swishes-and-zips/swish-soft", 1.0, 800), .4, 0))
def trave(i): return J((g(f"{I}impactMetal_heavy_{i:03d}", .9, 80), .7, 0), (g(f"{I}impactBell_heavy_{i:03d}", .75, 100, 5000, cauda=.28), .75, 0), (modos([(318, 1, .22), (841, .5, .15), (1560, .25, .1)], .8), .45, 0), (seno(90, .2, .05, .5), .4, 0))
def trampolim(i): return J((modos([(24 + i, .0, .1), (118, .9, .16), (236, .3, .09)], .7) * (1 + .7 * np.sin(2 * np.pi * (11 - i) * T(.7))), .8, 0), (g(f"{I}impactPlank_medium_{i:03d}", .8, 50, 3500), .8, 0), (g(f"{O}spring-{[1, 4, 3][i]}", .55, 150, 3500, cauda=.2), .28, .01))
def skate_bate(i): return J((g(f"{I}impactPlank_medium_{i:03d}", 1.15, 90, 8000, cauda=.09), .9, 0), (g(f"{I}footstep_concrete_{i:03d}", .9, 200, 9000), .6, .004), (g(f"{O}wood_chop-{[2, 4, 5, 2, 4][i]}", 1.0, 200, 7000, cauda=.04), .5, 0), (g(f"{F}casing-1", .8, 3000, 9000, cauda=.03), .15, .015))
def corrimao(i):
    d = .9; x = filtro(ruido(d), 1400, 8500) * (1 + .5 * np.sin(2 * np.pi * 67 * T(d) + 2 * np.sin(2 * np.pi * 9 * T(d)))); x = sino(sino(x, 2650, 11, 6), 4300, 9, 7)
    return J((norm(x, 1) * np.minimum(1, T(d) / .02) * np.minimum(1, (d - T(d)) / .12), .7, 0), (g(f"{I}impactMetal_medium_{i:03d}", .9, 300), .5, 0))
def vento_passa(i): return g(f"{C}whooshes/whoosh-{['fast-medium', 'medium-soft', 'fast-soft', 'medium-medium'][i]}", [.8, 1, .7, .95][i], 180, 8000)
def tiro(i): return J((g(f"{O}gunshot-3", 1.1, 60, a=0), .9, 0), (g(f"{O}gunshot-1", 1.25, 120, 9000, cauda=.4), .6, .002), (ruido(.4) * env(.4, .0004, .012), .5, 0))
def pistola(i): return J((g(f"{O}gunshot-3", 1.9 + .1 * i, 250, cauda=.05), .7, 0), (g(f"{O}clap-2", 1.0, 500, 11000, cauda=.015), .8, 0), (g(f"{R}metalLatch", 1.3, 1500), .18, .03))
def espingarda(i): return J((g(f"{O}gunshot-{[1, 3][i % 2]}", .8, 40), 1, 0), (g(f"{O}gunshot-3", .6, 40, 3000), .7, .003), (ruido(.6) * env(.6, .0004, .02), .5, 0), (seno(46, .7, .16, .8), .6, 0))
def mergulho(i): return J((g(f"{O}splash-3", .8 + .08 * i, 70), .9, 0), (g(f"{O}splash-{[1, 5, 2][i]}", .75, 200), .6, .03), (g(f"{O}ground_slam-{[1, 2, 4][i]}", .7, 40, 900), .7, 0), (filtro(ruido(1.1), 2200, 9000) * env(1.1, .10, .25), .22, .05), (g(f"{O}bubbles-2", .7, 100, 2500), .35, .22))
def mergulho_limpo(i): return J((g(f"{O}splash-{[5, 2, 1][i]}", .85, 250, 8000, cauda=.10), .6, 0), (g(f"{O}bubbles-{[2, 5, 3][i]}", .6, 80, 1800), .6, .05), (seno(135, .3, .05, 1.2, .06), .6, 0), (filtro(ruido(.5), 1800, 9000) * env(.5, .02, .06), .2, .01))
def bracada(i): return J((g(f"{O}swim-1", [.9, 1.0, 1.12, .82][i], 200, 9500), .9, 0), (g(f"{O}splash-{[2, 5, 1, 4][i]}", .9, 250, 8000, cauda=.12), .4, .03))
def remada(i): return J((g(f"{O}splash-{[5, 2, 1][i]}", .65, 120, 5200, cauda=.16), .7, 0), (g(f"{O}swim-1", .75, 120, 5000), .5, .05), (g(f"{I}impactWood_heavy_{i:03d}", .9, 50, 1200), .5, 0), (filtro(ruido(.7), 200, 2200) * env(.7, .10, .16), .25, 0))
def sino_(i):  # sino de última volta: bronze, com batimento
    ms = [(523, .45, 1.6), (524.4, .35, 1.5), (1046, 1, 1.1), (1256, .5, .8), (1568, .5, .6), (2093, .35, .45), (2790, .2, .3), (3520, .12, .2)]
    x = modos(ms, 2.6); return J((x, .8, 0), (g(f"{I}impactBell_heavy_000", 1.3, 300), .4, 0), (g(f"{I}impactMetal_light_000", 1.2, 1500, cauda=.03), .3, 0))
def apito(i):  # apito com bolinha: dois tons próximos cortados pela esfera, com sopro
    d = [.62, .34, .95][i]; t = T(d); trem = signal.sawtooth(2 * np.pi * 36 * t + np.cumsum(ruido(d)) * .01, .6); sopro = np.minimum(1, t / .025) * np.minimum(1, (d - t) / .05)
    f = 2620 + 45 * trem + 90 * (np.minimum(1, t / .05) - 1); ph = 2 * np.pi * np.cumsum(f) / SR
    x = (np.sin(ph) + .55 * np.sin(ph * 1.077) + .16 * np.sin(2 * ph)) * (.72 + .28 * trem); return (x + filtro(ruido(d), 2200, 9000) * .35) * sopro
def buzina(i):  # buzina de placar: três cornetas de ar
    d = 1.15; t = T(d); x = sum(signal.sawtooth(2 * np.pi * f * t * (1 + .002 * np.sin(2 * np.pi * 5 * t)) + i) for i, f in enumerate((196, 233.1, 293.7, 392.5)))
    x = sino(sino(filtro(x, 160, 4200), 900, 6, 1.2), 2100, 4, 1.5); return satura(norm(x, 1), 2) * np.minimum(1, t / .03) * np.minimum(1, (d - t) / .16)
def clique(i): return g(f"{O}camera-{[2, 3][i]}", [1, 1.1][i], 700)
def coracao(i): return g(f"{O}heartbeat-2", 1.0, 30, 400)
def respira(i):  # puxa e solta o ar com esforço
    a, b = [(1, 2), (2, 1), (1, 1)][i]; return J((g(f"{O}breath-{a}", .92, 250, 6500), .8, 0), (g(f"{O}breath-{b}", .74, 180, 4500), .7, [.52, .42, .47][i]))


NOMES = {"passo": (passo_pista, 5), "passo_madeira": (passo_madeira, 5), "passo_grama": (passo_grama, 5), "passo_areia": (passo_areia, 5), "passo_tatame": (passo_tatame, 5), "guincho": (guincho, 4),
    "chute": (chute, 4), "quique": (quique, 5), "raquete": (raquete, 4), "mesa": (mesa, 4), "mesa2": (mesa2, 4), "peteca": (peteca, 3), "soco": (soco, 5), "queda": (queda, 5), "arco": (arco, 3), "alvo": (alvo, 4), "prato": (prato, 3),
    "taco": (taco, 4), "golfe": (golfe, 3), "ferro": (ferro, 4), "barra": (barra, 4), "esgrima": (esgrima, 5), "galope": (galope, 4), "rede": (rede, 3), "trave": (trave, 3), "trampolim": (trampolim, 3), "skate_bate": (skate_bate, 5),
    "corrimao": (corrimao, 1), "vento_passa": (vento_passa, 4), "tiro": (tiro, 1), "pistola": (pistola, 3), "espingarda": (espingarda, 2), "mergulho": (mergulho, 3), "mergulho_limpo": (mergulho_limpo, 3), "bracada": (bracada, 4), "remada": (remada, 3),
    "sino": (sino_, 1), "apito": (apito, 1), "apito_curto": (lambda i: apito(1), 1), "apito_longo": (lambda i: apito(2), 1), "buzina": (buzina, 1), "clique": (clique, 2), "coracao": (coracao, 1), "respira": (respira, 3)}
# força dos nomes novos, igual à de um antigo
IGUAL = {"passo_madeira": "passo", "passo_grama": "passo", "passo_areia": "passo", "passo_tatame": "passo", "guincho": "peteca", "apito_curto": "apito", "apito_longo": "apito", "clique": "mesa", "coracao": "quique", "respira": "bracada"}


def lacos():
    """Contínuos: água, vento, rodas."""
    w = ler(O + "water_flow-2.mp3"); a = filtro(w - w.mean(), 90, 9000); b = filtro(tom(w, 1.35), 200); n = min(len(a), len(b))
    f = np.stack([a[:n] + .4 * np.roll(b[:n], 9000), np.roll(a[:n], SR * 3) + .4 * np.roll(b[:n], 40000)], 1)
    y = laco(f, 1.2); ganho("corredeira", y)
    # mar: cinco quebras reais espalhadas sobre um fundo contínuo
    d = 16; x = np.zeros((SR * (d + 3), 2)); fundo = filtro(ruido(d + 3), 70, 900) * .10
    for c in (0, 1): x[:, c] += np.roll(fundo, c * 7000) * (.7 + .3 * np.sin(2 * np.pi * np.arange(len(fundo)) / SR / 8))
    for k, t0 in enumerate([.2, 3.4, 6.3, 9.8, 12.6]):
        s = tom(limpa(ler(O + f"ocean_wave-{[1, 4, 3, 4, 1][k]}.mp3"), False), [.62, .7, .6, .8, .72][k]); s = norm(s, 1) * np.minimum(1, np.arange(len(s)) / SR / .6); i = int(SR * t0); m = min(len(s), len(x) - i); p = [.3, .7, .45, .6, .35][k]
        x[i:i + m, 0] += s[:m] * p; x[i:i + m, 1] += s[:m] * (1 - p)
    ganho("mar", laco(x, 2.5))
    v = ler(O + "wind-4.mp3"); v = filtro(v - v.mean(), 60, 3500); s = filtro(ruido(len(v) / SR), 300, 2200)[:len(v)] * (.5 + .5 * np.sin(2 * np.pi * np.arange(len(v)) / SR / 5)) * .12
    ganho("vento", laco(np.stack([v + s, np.roll(v, SR * 4) + np.roll(s, SR)], 1), 2))
    d = 5; t = T(d); r = filtro(ruido(d), 500, 5200) * (.55 + .45 * (signal.sawtooth(2 * np.pi * 34 * t) > .6)); ganho("roda", laco(norm(r, .5) + norm(filtro(ruido(d), 60, 260), .22), .5))
    r = filtro(ruido(d), 120, 2600); r = sino(r, 420, 7, 2); s = filtro(ruido(d), 3000, 9000) * .2; ganho("rola_skate", laco((r + s) * (1 + .35 * np.sin(2 * np.pi * 21 * t) * np.sin(2 * np.pi * 3 * t)), .5))
    p = np.stack([ler(O + "bird-1.mp3"), np.roll(ler(O + "bird-2.mp3"), 60000)], 1); n = SR * 14; y = np.zeros((n + SR, 2)); y[:len(p)] += p; q = ler(O + "bird-3.mp3"); y[SR * 7:SR * 7 + len(q), 1] += q * .7; y[SR * 10:SR * 10 + len(q), 0] += tom(q, 1.0) * .4
    y += np.stack([filtro(ruido(15), 200, 1800), filtro(ruido(15), 200, 1800)], 1)[:len(y)] * .012; grava("campo", norm(laco(filtro(y, 180), 1), .35))
    ficha({k: 1 for k in ("corredeira", "mar", "vento", "roda", "rola_skate", "campo")})


ANTES = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "antes.json")))
def ganho(nome, x, var=0):
    x = x / nivel(x) * ANTES[IGUAL.get(nome.rsplit("_", 1)[0] if var else nome, nome.rsplit("_", 1)[0] if var else nome)]
    p = np.abs(x).max()
    if p > .96: x = np.where(np.abs(x) > .6, np.sign(x) * (.6 + .36 * np.tanh((np.abs(x) - .6) / .36)), x)   # segura só os picos
    grava(nome, x)


def um(n):
    f, k = NOMES[n]
    for i in range(k):
        x = f(i); m = min(len(x) // 3, 700); x[-m:] *= np.linspace(1, 0, m)
        nome = n if i == 0 else f"{n}_{i + 1}"; ref = IGUAL.get(n, n); x = x / nivel(x) * ANTES[ref]
        x = np.where(np.abs(x) > .6, np.sign(x) * (.6 + .36 * np.tanh((np.abs(x) - .6) / .36)), x); grava(nome, x)
    return n, k


if __name__ == "__main__":
    so = sys.argv[1:]
    with ProcessPoolExecutor() as ex: ficha(dict(ex.map(um, [n for n in NOMES if not so or n in so])))
    if not so or "lacos" in so: lacos()
