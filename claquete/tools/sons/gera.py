"""Sons curtos do Filmdom, todos sintetizados: película, bilhete, carimbo, claquete, caixa registradora, plateia.
   python3 tools/sons/gera.py [nome…]          grava assets/sons/<nome>.ogg"""
import sys, os
import numpy as np
from orquestra import *

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'sons')
R = np.random.default_rng(42)


def vazio(seg): return np.zeros((int(seg * SR), 2))
def poe(b, d, t=0., vol=1., pan=0.):
    i = int(t * SR); d = d[:len(b) - i]; b[i:i + len(d)] += d[:, None] * np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * 1.414 * vol; return b
def clique(f=2400, tau=.004, ar=.5, dur=.05): x = eixo(dur); return np.sin(TAU * f * x) * np.exp(-x / tau) + filtro(R.normal(0, 1, len(x)), 9000, 1800) * np.exp(-x / (tau * .6)) * ar
def baque(f=110, tau=.035, dur=.2, cai=30): x = eixo(dur); return np.sin(TAU * (f * x + cai / 60 * (1 - np.exp(-60 * x)))) * np.exp(-x / tau)
def sopro_(dur, baixo, alto, forma): x = np.linspace(0, 1, int(dur * SR)); return filtro(R.normal(0, 1, len(x)), baixo, alto) * forma(x)
def sala(b, seg=.5, molhado=.25, claro=5000):
    k = int(seg * 1.4 * SR); x = np.arange(k) / SR; sai = np.concatenate([b, np.zeros((k, 2))])
    for c in (0, 1):
        ir = filtro(R.normal(0, 1, k) * np.exp(-x * 6.9 / seg), claro, 200); ir /= np.sqrt((ir ** 2).sum()); m = len(b) + k; f = 1 << int(np.ceil(np.log2(m))); sai[:, c] += np.fft.irfft(np.fft.rfft(b[:, c], f) * np.fft.rfft(ir, f), f)[:m] * molhado
    return sai


def passa(): return poe(vazio(.05), clique(1900, .0035, .35)), .22
def entra(): b = vazio(.16); poe(b, clique(1500, .006, .8), 0, .8); poe(b, baque(150, .022, .12), .004, .7); return poe(b, clique(2300, .005, .7), .052, .55, .1), .5
def escolhe(): b = vazio(.30); poe(b, baque(92, .045, .25), 0, 1.0); poe(b, sopro_(.10, 5200, 700, lambda x: np.exp(-x * 9)), 0, .8); poe(b, sopro_(.13, 8500, 2200, lambda x: np.sin(np.pi * x) ** 2), .07, .30, .2); return sala(b, .25, .15), .62
def nega(): b = vazio(.32); [poe(b, baque(f, .03, .16, 14) + clique(700, .006, .4, .16) * .35, t, v) for f, t, v in ((165, 0, .9), (124, .105, .9))]; return b, .5
def pelicula():
    b = vazio(.46); t = .0
    for i in range(15): poe(b, clique(1500 + 60 * (i % 3), .0035, 1.1, .03), t, .55 * np.sin(np.pi * (i + 1) / 16) + .1, -.4 + i * .055); t += .017 + .013 * abs(i / 14 - .4) * 2
    return poe(b, sopro_(.40, 3800, 900, lambda x: np.sin(np.pi * x) ** 1.5), 0, .16), .45
def claquete(): b = vazio(.12); poe(b, clique(1150, .010, 1.6, .1), 0, 1.0); poe(b, clique(2600, .004, 1.2), .0035, .7); poe(b, baque(240, .014, .08), 0, .7); return sala(b, .35, .3), .62
def moeda():
    b = vazio(1.0); poe(b, clique(1300, .008, 1.4), 0, .7); poe(b, baque(190, .02, .1), 0, .5); poe(b, clique(1700, .006, 1.2), .065, .6); x = eixo(.9); poe(b, sum(a * np.sin(TAU * f * x) * np.exp(-x / t) for f, a, t in ((2093, .5, .30), (2637, .4, .26), (4186, .25, .14), (5510, .15, .09))), .085, .42)
    for i in range(7): poe(b, clique(5200 + R.uniform(-900, 1500), .012, .1, .08), .11 + R.uniform(0, .20), .12, R.uniform(-.6, .6))
    return sala(b, .5, .15), .5
def aviso(): b = vazio(1.0); [poe(b, celesta(n, .4, .8), t, .8, p) for n, t, p in ((79, 0, -.1), (84, .11, .15))]; return sala(b, .8, .25), .42
def carimbo(): b = vazio(.35); poe(b, baque(78, .05, .3, 40), 0, 1.1); poe(b, sopro_(.07, 3800, 300, lambda x: np.exp(-x * 8)), 0, 1.0); poe(b, clique(900, .008, .5), .002, .4); return sala(b, .3, .2), .7
def papel(): b = vazio(.34); poe(b, sopro_(.26, 8200, 1900, lambda x: np.sin(np.pi * x ** .7) ** 2 * (1 + .5 * np.sin(x * 47))), 0, .8, -.1); poe(b, sopro_(.05, 6000, 900, lambda x: np.exp(-x * 7)), .21, .55, .2); return b, .36
def flash(): b = vazio(.9); poe(b, sopro_(.05, 9000, 700, lambda x: np.exp(-x * 9)), 0, 1.0); poe(b, clique(1100, .008, .9), 0, .8); x = eixo(.8); poe(b, np.sin(TAU * np.cumsum(5200 + 3600 * (1 - np.exp(-x * 2.4))) / SR) * np.clip(x / .2, 0, 1) * np.exp(-x * 2.6), .06, .05, .2); return sala(b, .4, .25), .55
def sino():
    b = vazio(2.6); x = eixo(2.5); g = sum(a * np.sin(TAU * 523.25 * m * x) * np.exp(-x / t) for m, a, t in ((1, .7, 1.1), (2.0, .6, .8), (2.4, .35, .6), (3.0, .28, .45), (4.5, .22, .25), (5.4, .15, .16))); poe(b, entra_(g), 0, .8); return sala(b, 1.4, .35), .5
def entra_(d): d = d.copy(); d[:60] *= np.linspace(0, 1, 60); return d
def maquina(): b = vazio(.10); poe(b, clique(1250, .006, 1.3), 0, .9); poe(b, baque(210, .012, .06), .001, .6); return poe(b, clique(3100, .003, .7), .028, .35), .42
def aplauso():
    b = vazio(3.4)
    for i in range(620):
        t = R.beta(1.5, 1.9) * 3.1; n = int(.045 * SR); x = np.arange(n) / SR; f = R.uniform(900, 2300); d = filtro(R.normal(0, 1, n), f * 1.8, f * .6) * np.exp(-x / R.uniform(.005, .012)); poe(b, d, t, R.uniform(.25, 1.0) * np.sin(np.pi * min(1, .12 + t / 3.3)) ** .7, R.uniform(-.9, .9))
    return sala(b, 1.2, .45, 4200), .55
def rolo():
    b = vazio(1.5); t = 0.
    for i in range(24): poe(b, clique(1350, .005, 1.2, .03) + baque(130, .01, .03) * .5, t, .4 + .25 * (i % 2), (-.2, .2)[i % 2]); t += max(.041, .16 * np.exp(-i * .28))
    d = sopro_(1.4, 1400, 90, lambda x: np.clip(x * 3, 0, 1) * np.clip((1 - x) * 4, 0, 1)); poe(b, d, 0, .25); b[-int(.4 * SR):] *= np.linspace(1, 0, int(.4 * SR))[:, None]; return b, .42


if __name__ == '__main__':
    os.makedirs(SAIDA, exist_ok=True)
    for nome in sys.argv[1:] or 'passa entra escolhe nega pelicula claquete moeda aviso carimbo papel flash sino maquina aplauso rolo'.split():
        d, pico = globals()[nome](); d = d / np.abs(d).max() * pico; k = int(.004 * SR); d[-k:] *= np.linspace(1, 0, k)[:, None]
        grava(d, os.path.join(SAIDA, nome + '.ogg'), 2.0); e = np.abs(np.fft.rfft(d.mean(1))) ** 2; q = np.fft.rfftfreq(len(d), 1 / SR)
        print('%-9s %.2f s  centro %5.0f Hz  rms %.1f dB  %d bytes' % (nome, len(d) / SR, (e * q).sum() / e.sum(), 20 * np.log10(np.sqrt((d ** 2).mean())), os.path.getsize(os.path.join(SAIDA, nome + '.ogg'))))
