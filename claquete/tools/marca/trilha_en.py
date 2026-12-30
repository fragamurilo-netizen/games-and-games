"""Trilha do trailer em inglês: a música sobe a sério e a piada entra no silêncio.
   DUR=91 python3 tools/marca/trilha_en.py <pasta dos instrumentos> <saída.wav>"""
from estudio import *

TEMA = [(0, 1.0, 7), (1.0, 0.5, 5), (1.5, 0.5, 3), (2.0, 1.5, 0), (3.5, 0.5, 3), (4.0, 1.0, 5), (5.0, 1.0, 7), (6.0, 2.0, 5)]


# ---------------------------------------------------------------- ruídos de cena

def para(t, ate, freio=0.45):
    """O toca-discos perde a força em t e fica mudo até o tempo pedido."""
    a, b, n = int(t * SR), int(ate * SR), int(freio * SR)
    u = np.arange(n) / n; onde = (u - u * u / 2) * n
    for q in (L, R):
        trecho = q[a:a + n + 1].copy()
        for c in (0, 1): q[a:a + n, c] = np.interp(onde, np.arange(len(trecho)), trecho[:, c]) * (1 - u) ** 0.6
        q[a + n:b] = 0


def palma(t, vol=0.5, pan=0.0, eco=0.5):
    n = int(0.09 * SR); x = np.arange(n) / SR; d = rng.normal(0, 1, n); d = filtra(d, 2600) - filtra(d, 700)
    env = sum(np.exp(-np.maximum(x - k, 0) * 90) * (x >= k) for k in (0, 0.007, 0.013)); d = d * env
    poe(d / np.abs(d).max(), t, vol, pan, eco)


def claquete(t, vol=0.7):
    palma(t, vol, 0, 0.35); toca('tique', t, -7, vol * 0.8); toca('tarola', t, 7, vol * 0.35, 0, 0.2)


def apito(t, vol=0.16, dur=0.12):
    n = int(dur * SR); poe(np.sin(2 * np.pi * 1000 * np.arange(n) / SR) * np.minimum(1, (n - np.arange(n)) / 300), t, vol, 0, 0.15)


def desliza(t, dur, f0, f1, vol, vib=0.0, corte=1800):
    """Trombone de mentira."""
    n = int(dur * SR); x = np.arange(n) / SR; f = f0 * (f1 / f0) ** (x / dur) * (1 + vib * np.sin(2 * np.pi * 5.5 * x))
    d = filtra(2 * ((np.cumsum(f) / SR) % 1) - 1, corte) * np.minimum(1, x / 0.03) * np.minimum(1, (dur - x) / 0.08); poe(d, t, vol, 0.1, 0.35)


def grilo(t, vol=0.1):
    for k in range(3):
        n = int(0.045 * SR); x = np.arange(n) / SR; poe(np.sin(2 * np.pi * 4300 * x) * np.sin(np.pi * x / 0.045) * (0.6 + 0.4 * np.sin(2 * np.pi * 70 * x)), t + k * 0.065, vol, 0.5, 0.5)


def pe_ante_pe(t, notas, vol=0.42, passo=0.25):
    for i, s in enumerate(notas):
        if s is not None: toca('pizzicato', t + i * passo, D(s) + 12, vol, 0.25 if i % 2 else -0.25, 0.35)


def risada(t, semis, vol=0.4): [toca('metais', t, D(q) + 12, vol, p, 0.4) for q, p in zip(semis, (-0.4, 0, 0.4, 0.2))]


# ================================================================ a música
# 7 a 10: a promessa
naipe(7, 2.9, [-24, -12, -5, 0], 0.1, 900, 0.5, 0.2, 0.5); naipe(8.5, 1.4, [3, 7, 12], 0.075, 2600, 0.5, 0.2, 0.7)
toca('braam', 7, -7, 0.5, 0, 0.5); pancada(7, 1.1); toca('braam', 8.6, -2, 0.42, 0, 0.5)
for q, p in ((0, -0.5), (3, 0), (7, 0.5)): toca('coro', 8.5, D(q) + 12, 0.17, p, 0.7)
# 13 a 19: o desfile de roupas
pancada(13)
for k in range(3): compasso(13 + k * 2, pizz=0.26, grave=0.62, tique=0.18, bat=1.0, cordas=0.045 if k else 0, metal=0.13 if k == 2 else 0)
for i in range(12):
    t = 13 + i * 0.5; toca('sopro', t - 0.13, 5, 0.24, (-1) ** i * 0.5); toca('tarola', t, 4, 0.22, 0, 0.3)
    a = ACORDES[ac(t)]; toca('sinte', t + 0.25, D(a[i % 3]) + 24, 0.2, 0.3, 0.4)
melodia(15, TEMA[:4], 0.085)
# 21 a 25: fanfarra, e o tom sobe junto com o logo
for t, up, f in ((21, 0, 0.9), (23, 2, 1.1), (24, 5, 1.35)):
    pancada(t, f); naipe(t, 1.9 if t == 21 else 0.95, [-12 + up, up, 4 + up, 7 + up, 12 + up], 0.07 * f, 2600, 0.04, 0.12)
    for z, s in ([(0, 0), (0.75, 0), (1.0, 4), (1.25, 7), (1.5, 12)] if t == 21 else [(0, 12), (0.25, 12), (0.5, 16)]): toca('metais', t + z, D(s + up) + 12, 0.36 * f, 0.1, 0.5); toca('metais', t + z, D(s + up - 5) + 12, 0.22 * f, -0.3, 0.5)
toca('braam', 24, -2, 0.55, 0, 0.5); toca('subida', 22, 0, 0.3)
# 25 a 33.5: o estúdio e a parede de rostos
pancada(25)
for k in range(5): t = 25 + k * 2; compasso(t, piano=0.24, pizz=0.22, grave=0.52, tique=0.14, bat=0.8 if k != 2 else 0.4, cordas=0.05)
melodia(25, TEMA, 0.09)
for i in range(6): toca('sino', 29 + i * 0.3, 2 + [0, 3, 7, 10, 12, 15][i] - 12, 0.12, 0.3 - i * 0.1, 0.7)
toca('subida', 31.5, 0, 0.4)
# 35.5 a 37.75: nasce uma lenda, em alta velocidade
pancada(35.5)
for i in range(18): toca('tarola', 35.5 + i * 0.125, 0, 0.08 + 0.012 * i, 0, 0.3)
for i in range(8): x = 35.5 + i * 0.28125; toca('bumbo', x, 0, 0.6); toca('sopro', x - 0.1, 8, 0.16, (-1) ** i * 0.5); risada(x, [q + i for q in (0, 4, 7)], 0.17 + 0.02 * i)
naipe(35.5, 2.2, [-12, 0, 4, 7], 0.075, 2400, 0.05, 0.1, 0.4)
# 39 a 42: luz, câmera, atuação
naipe(39, 2.9, [-24, -12, 0], 0.075, 900, 0.1, 0.1, 0.7)
for t, v, s in ((39, 0.9, -7), (40, 1.0, -5), (41, 1.2, 1)): pancada(t, v); toca('braam', t, s, 0.4, 0, 0.35)
for i in range(8): toca('tarola', 41 + i * 0.125, 0, 0.1 + 0.03 * i, 0, 0.3)
# 42 a 46.5: a mesma deixa dramática, cada vez mais cansada
for t, dur, cai in ((42, 0.95, 0), (43, 0.95, 0), (44, 0.45, -1), (44.5, 0.45, -2), (45, 0.45, -4), (45.5, 0.95, -9)):
    v = 1.0 if t < 45.5 else 0.7
    naipe(t + 0.12, dur - 0.15, [cai, 3 + cai, 6 + cai, 12 + cai], 0.085 * v, 2200, 0.03, 0.06); toca('piano', t + 0.12, D(-12 + cai), 0.6 * v, 0, 0.3); toca('bumbo', t + 0.12, -4, 0.5 * v)
# 49 a 57: cada época com a sua banda
for i in range(16):
    x = 49 + i * 0.125; q = [0, 3, 7, 12, 7, 3, 8, 7, 0, 3, 7, 12, 10, 8, 7, 5][i]; toca('piano', x, 2 + q, 0.42, 0.1, 0.12)
    if i % 4 == 0: toca('piano', x, 2 - 24 + (0 if i % 8 == 0 else 7), 0.5, -0.1, 0.1)
    elif i % 4 == 2: [toca('piano', x, 2 - 12 + z, 0.26, -0.1, 0.1) for z in (0, 3, 7)]
for i in range(2): toca('projetor', 49 + i, 0, 0.13)
naipe(51, 1.8, [-4, 0, 3, 8, 12], 0.08, 1500, 0.1, 0.2); [toca('metais', 51 + z, D(q) + 12, 0.34, 0, 0.5) for z in (0, 0.75, 1.5) for q in (-4, 0, 3)]; toca('bumbo', 51, -6, 0.6); toca('prato', 51, 0, 0.18)
for i in range(8): x = 53 + i * 0.25; [toca('orgao', x, D(q) + 12, 0.17, -0.3, 0.2, 0.17) for q in (3, 7, 10)] if i % 2 else None; toca('baixo', x, [5, 5, 12, 5, 17, 12, 10, 8][i], 0.6); toca('tarola' if i % 4 == 2 else 'bumbo', x, 0, 0.4); toca('tique', x + 0.125, 4, 0.2, 0.4)
for i in range(16): x = 55 + i * 0.125; toca('sinte', x, D([-2, 2, 5, 10][i % 4]) + 12, 0.46, 0.4 if i % 2 else -0.4, 0.4); toca('baixo', x, 0, 0.45, 0, 0.05); (toca('bumbo', x, 0, 0.75) if i % 4 == 0 else None); (toca('tarola', x, -3, 0.6, 0, 0.9) if i % 8 == 4 else None)
naipe(55, 1.9, [-2, 2, 5, 10], 0.05, 2800, 0.05, 0.1); [toca('sinte', 56.25 + i * 0.125, D([10, 12, 14, 17][i]) + 24, 0.3, 0, 0.6) for i in range(4)]
for t in (51, 53, 55): toca('sopro', t - 0.25, 0, 0.3)
# 57 a 60: a franquia sobe de tom a cada cartaz
for i in range(4): t = 57 + i * 0.75; pancada(t, 0.85 + 0.12 * i); toca('braam', t, -7 + i * 2, 0.4 + 0.05 * i, 0, 0.35); naipe(t, 0.7, [-12 + i * 2, i * 2, 3 + i * 2, 7 + i * 2], 0.07, 2200, 0.02, 0.05)
# 60 a 63.4: todos os cartazes
pancada(60, 1.2)
for t in (60, 62): 
    a = [[0, 3, 7], [-4, 0, 3]][t == 62]
    for i in range(16):
        x = t + i * 0.125; toca('pizzicato', x, D(a[i % 3]) + 12, 0.24, 0.3, 0.25)
        if i % 2 == 0: toca('baixo', x, a[0] + 2, 0.6, 0, 0.05)
        if i % 4 == 0: toca('bumbo', x, 0, 0.74, 0, 0.06)
        if i % 8 == 4: toca('tarola', x, -2, 0.45, 0, 0.3)
    naipe(t, 2, [a[0] - 12] + a + [a[0] + 12], 0.075, 2400); risada(t, a, 0.3); risada(t + 0.75, a, 0.24); [toca('coro', t, D(q) + 12, 0.13, 0, 0.6, 2.4) for q in a]
melodia(60, TEMA[:4], 0.12)
# 65 a 69: noite de estreia
pancada(65, 0.9)
for k in range(2): compasso(65 + k * 2, piano=0.26, cordas=0.075, coro=0.15, grave=0.45, bat=0.6, metal=0.1 if k else 0)
melodia(65, TEMA[:5], 0.1); toca('subida', 67, 0, 0.36)
ruido(65, 4, 0.12, 1100, pan=-0.3); ruido(65.2, 3.8, 0.11, 1500, pan=0.4)
for x in np.sort(rng.uniform(65.3, 68.8, 26)): toca('tique', x, rng.integers(2, 12), 0.18, rng.uniform(-0.9, 0.9), 0.3)
# 73 a 76: rufo. 76 a 78.6: vitória
for i in range(48): toca('tarola', 73 + i * 0.0625, 0, 0.2 + 0.011 * i, 0.1 * (-1) ** i, 0.35)
naipe(73, 2.9, [-12, 0, 6], 0.1, 1200, 0.4, 0.05, 0.8); toca('subida', 74, 0, 0.4)
pancada(76, 1.25); toca('prato', 76, -2, 0.4, -0.3, 0.6)
for t, ch in ((76, (0, 4, 7, 12)), (77, (5, 9, 12, 17)), (77.5, (7, 11, 14, 19)), (78, (0, 4, 7, 12))): naipe(t, 0.95 if t != 77 else 0.45, ch, 0.08, 2800, 0.03, 0.1); risada(t, ch, 0.32); toca('bumbo', t, 0, 0.7); toca('sino', t, ch[-1] + 2 - 12, 0.16, 0.2, 0.7)
ruido(76, 2.8, 0.17, 1600, pan=-0.3); ruido(76.1, 2.6, 0.16, 1900, pan=0.4)
# 82: o nome
pancada(82, 1.35); toca('braam', 82, -7, 0.62, 0, 0.5); toca('boom', 82.02, -5, 0.7, 0, 0.5)
naipe(82, 4.4, [-12, 0, 4, 7, 12, 16], 0.08, 2600, 0.04, 1.2); [toca('metais', 82, D(q) + 12, 0.36, 0, 0.6) for q in (0, 4, 7, 12)]; [toca('coro', 82, D(q) + 12, 0.2, p, 0.7) for q, p in ((0, -0.4), (4, 0), (7, 0.4))]
pancada(83.5, 0.7); pancada(84.5, 0.8)
for i, s in enumerate((0, 7, 12, 16)): toca('sino', 85.2 + i * 0.25, s + 2 - 12, 0.15, -0.5 + i * 0.3, 0.8)

# ---------------------------------------------------------------- onde ela para
para(9.85, 10.4, 0.4); para(18.85, 19.45, 0.35); para(33.45, 35.45, 0.4); para(37.8, 38.95, 0.3)
para(46.45, 48.9, 0.3); para(63.2, 64.9, 0.35); para(68.95, 72.95, 0.1); para(78.75, 81.95, 0.3)
i, j = int(87.3 * SR), int(87.95 * SR); L[i:j] *= np.linspace(1, 0, j - i)[:, None]; R[i:j] *= np.linspace(1, 0, j - i)[:, None]; L[j:] = 0; R[j:] = 0

# ================================================================ as piadas, por cima do silêncio
# a contagem que enrosca e queima
for i in range(3): toca('projetor', i * 1.0 - 0.02, 0, 0.2 * min(1, i / 2 + 0.4), 0.3, 0.2)
naipe(0.1, 2.8, [-24, -12, -5], 0.09, 500, 0.8, 0.1, 0.5); toca('subida', 0.9, 0, 0.34)
for t in (1, 2): apito(t); toca('tique', t, 0, 0.3)
for i in range(16): toca('projetor', 3 + i * 0.1 * (1 - i * 0.008), -i * 0.9, 0.34, 0.3, 0.1, 0.1); toca('tique', 3 + i * 0.09, -i, 0.3)
desliza(3.0, 1.6, 1000, 90, 0.07, 0.02, 3000); ruido(3.6, 1.0, 0.3, 3800, True)
toca('boom', 4.6, 3, 0.5, 0, 0.6)
for t, v in ((5.25, 0.9), (5.75, 1.15)): pancada(t, v); toca('braam', t, -5 if t < 5.5 else -7, 0.42, 0, 0.4)
# o gerente do banco
pe_ante_pe(10.5, [0, 7, 3, 7, 0, 7], 0.5); pe_ante_pe(12.0, [None, None, 0, -4], 0.5)
toca('sino', 11.0, 2, 0.3, 0.2, 0.5); toca('sino', 11.08, 7, 0.26, 0.2, 0.5); desliza(11.9, 0.5, 220, 147, 0.14, 0.0, 1100)
# o produtor
toca('baixo', 19.5, 2, 0.8); risada(19.5, (0, 3, 6, 10), 0.36); toca('tarola', 19.5, -3, 0.5, 0, 0.6); toca('prato', 19.5, 3, 0.2); risada(19.75, (0, 3, 6, 10), 0.24)
[toca('tique', 20 + i * 0.25, -2 if i % 2 else 3, 0.3, 0.3) for i in range(4)]; [toca('baixo', 20 + i * 0.25, [2, 5, 7, 8][i], 0.5) for i in range(4)]
# o desconhecido
for t in (33.75, 34.05, 34.85, 35.1): grilo(t, 0.14)
toca('pizzicato', 34.2, D(0) + 12, 0.6, 0, 0.4); toca('pizzicato', 34.45, D(-4), 0.6, 0, 0.4)
# a lenda não larga o osso
for k, (f0, f1, d) in enumerate(((233, 220, 0.28), (220, 208, 0.28), (208, 147, 0.6))): desliza(38.0 + k * 0.3, d, f0, f1, 0.2, 0.012 if k < 2 else 0.03)
# as tomadas
for t in (42, 43, 44, 44.5, 45, 45.5): claquete(t, 0.75)
toca('sino', 47.45, 9, 0.24, 0.1, 0.6); claquete(48.1, 0.9); desliza(48.25, 0.7, 165, 110, 0.17, 0.02, 900)
# os bons também
pe_ante_pe(63.5, [0, None, 7, 12], 0.55, 0.125); toca('sino', 64.0, 14, 0.34, 0.2, 0.7)
# uma pessoa batendo palma
for i in range(16): palma(69.02 + i * 0.25, 0.85 if i % 2 else 0.7, 0.05, 0.8)
for i, s in enumerate((4, 7, 12, 11, 12)): toca('piano', 70.75 + i * 0.375, D(s) + 12, 0.36, 0.1, 0.6)
naipe(70.75, 2.0, [-12, 0, 4, 7], 0.05, 1300, 0.3, 0.2)
# todo mundo feliz por você
pe_ante_pe(78.9, [0, 3, 6], 0.5, 0.22)
naipe(79.6, 2.35, [23, 24, 25, 30, 31], 0.045, 7000, 0.02, 0.05, 0.25); toca('boom', 79.6, -3, 0.8, 0, 0.6); toca('braam', 79.6, -9, 0.4, 0, 0.5)
for i in range(9): naipe(79.6 + i * 0.25, 0.12, [24, 25, 31], 0.06, 7000, 0.01, 0.04)
# o 1 que faltava
apito(88.75, 0.2); toca('tique', 88.75, 0, 0.3); toca('projetor', 88.7, 0, 0.26, 0.3, 0.2); toca('projetor', 89.6, -3, 0.24, 0.3, 0.2, 0.9)
toca('boom', 89.6, 4, 0.7, 0, 0.3); toca('pizzicato', 89.6, D(-12) + 12, 0.7); desliza(89.62, 0.35, 90, 190, 0.12, 0.05, 900); toca('tique', 90.52, -6, 0.6)
fecha()
