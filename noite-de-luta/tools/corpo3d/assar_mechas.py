#!/usr/bin/env python3
"""Folha das mechas do cabelo comprido da luta 3D: oito mechas em pé, da raiz (em cima) à ponta, fio por fio.

    python3 tools/corpo3d/assar_mechas.py assets/corpo3d/mechas.png 1024
    python3 tools/corpo3d/assar_mechas.py pc/imagem/mechas.png 2048

Colunas: 0 e 1 mecha lisa cheia, 2 lisa aberta, 3 fios soltos, 4 e 5 cacho largo, 6 cacho miúdo, 7 fios soltos crespos.
A altura da folha vale 40 cm de fio. R claridade do fio, G cobertura, B número do fio (brilho e cor de cada um).
Quem lê é `loose_fibers.gdshader`; quem põe as mechas na cabeça é `hair_fall.gd`. Precisa de numpy e Pillow."""
import sys
import numpy as np
from PIL import Image

LADO = int(sys.argv[2]) if len(sys.argv) > 2 else 1024
S = 2
N = LADO * S
COL = N // 8
rng = np.random.default_rng(41)
v = (np.arange(N) + .5) / N


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


luz = np.zeros((N, N), np.float32)
alto = np.full((N, N), -9., np.float32)
cobre = np.zeros((N, N), np.float32)
qual = np.zeros((N, N), np.float32)


def fio(col, x, z, grosso, tom, numero, ate):
    """Um fio: `x` de -0,5 a 0,5 dentro da coluna e `z` a altura dele em cada linha."""
    px = (col + .5 + np.clip(x, -.465, .465)) * COL
    w = grosso * S * LADO / 1024 * (1. - .88 * suave(ate - .13, ate, v)) * (.62 + .38 * suave(0., .05, v))
    vivo = np.nonzero(v < ate)[0]
    R = int(np.ceil(w.max())) + 1
    base = np.floor(px).astype(int)
    for o in range(-R, R + 1):
        xx = base + o
        d = np.abs(xx + .5 - px) / np.maximum(w, .35)
        cob = np.clip((1.12 - d) * np.maximum(w, .35) * .9 + .1, 0, 1)
        y = vivo[(cob[vivo] > .02) & (xx[vivo] > col * COL + 2) & (xx[vivo] < (col + 1) * COL - 3)]
        if y.size == 0:
            continue
        c = xx[y]
        perfil = np.sqrt(np.clip(1 - np.minimum(d[y], 1.) ** 2, 0, 1))
        h = z[y] + .05 * perfil
        cima = (h > alto[y, c]) & (cob[y] > .45)
        cobre[y, c] = np.maximum(cobre[y, c], cob[y])
        yy, cc = y[cima], c[cima]
        alto[yy, cc] = h[cima]
        luz[yy, cc] = (tom[yy] if isinstance(tom, np.ndarray) else tom) * (.56 + .44 * perfil[cima])
        qual[yy, cc] = numero


def lisa(col, fios, tufos, aberta, curta):
    """Mecha lisa: os fios saem juntos da raiz e vão se separando em tufos, cada um com a sua ponta."""
    cx = np.sort(rng.uniform(-.40, .40, tufos))
    fim = rng.uniform(1. - curta, .995, tufos)
    fim[rng.integers(tufos)] = .995
    claro = rng.uniform(.84, 1.16, tufos)
    for _ in range(fios):
        x0 = rng.uniform(-.46, .46)
        t = int(np.argmin(np.abs(cx - x0) + rng.uniform(0, .10, tufos)))
        junta = aberta * (.22 * v + .66 * suave(.42, .98, v))
        fuga = rng.normal(0, .016)
        onda = rng.uniform(.003, .018) * np.sin(6.283 * (rng.uniform(.6, 1.9) * v + rng.random())) * suave(0, .3, v)
        x = (x0 * (1 - junta) + cx[t] * junta) * (1 - .22 * suave(.55, 1., v)) + fuga * v + onda
        z = rng.random()
        tom = np.clip((.26 + .52 * z) * rng.uniform(.70, 1.30) * claro[t], 0, 1)
        fio(col, x, np.full(N, z, np.float32), rng.uniform(1.15, 2.05), tom, rng.random(), fim[t] - rng.uniform(0, .11) ** 1.0)


def cacho(col, rolos, voltas, raio, fios):
    """Cacho: cada rolo é uma fita de fios em hélice. A volta da frente é clara e passa por cima da de trás."""
    cx = (np.arange(rolos) + .5) / rolos - .5
    for r in range(rolos):
        fase = rng.random() * 6.283
        f = voltas * rng.uniform(.84, 1.16)
        vaga = rng.uniform(.5, 1.1) * np.sin(6.283 * (rng.uniform(.8, 1.7) * v + rng.random()))
        grossa = 1 + .22 * np.sin(6.283 * (rng.uniform(1.1, 2.3) * v + rng.random()))
        fim = rng.uniform(.90, .995)
        solto = .010 * np.sin(6.283 * (1.3 * v + rng.random()))
        larg = raio * rng.uniform(.88, 1.10) * (.55 + .45 * suave(.02, .22, v)) * (1. - .30 * suave(.72, 1., v))
        for _ in range(fios):
            d = rng.normal(0, .58)
            th = 6.283 * f * v + fase + vaga + d + .45 * np.sin(6.283 * (1.4 * v + rng.random()))
            a = larg * grossa * rng.uniform(.72, 1.20)
            x = cx[r] * .86 + solto + a * np.sin(th) + rng.normal(0, .010)
            z = np.cos(th) * .5 + rng.uniform(0, .10)
            tom = np.clip((.46 + .34 * np.cos(th)) * rng.uniform(.72, 1.26), .08, 1.)
            fio(col, x, z.astype(np.float32), rng.uniform(1.05, 1.75), tom, rng.random(), fim - rng.uniform(0, .07))


def soltos(col, fios, crespo):
    for _ in range(fios):
        x0 = rng.uniform(-.27, .27)
        x = x0 + rng.uniform(-.16, .16) * v
        if crespo:
            x = x + rng.uniform(.03, .11) * np.sin(6.283 * (rng.uniform(6., 13.) * v + rng.random())) * suave(0, .2, v)
        else:
            x = x + rng.uniform(.01, .07) * np.sin(6.283 * (rng.uniform(.8, 2.6) * v + rng.random())) * suave(0, .4, v)
        z = rng.random()
        fio(col, x, np.full(N, z, np.float32), rng.uniform(.95, 1.35), rng.uniform(.52, .96), rng.random(), rng.uniform(.62, .99))


lisa(0, 190, 6, .80, .16)
lisa(1, 170, 5, .86, .22)
lisa(2, 84, 7, .95, .30)
soltos(3, 11, False)
cacho(4, 2, 7.0, .188, 66)
cacho(5, 3, 9.5, .128, 50)
cacho(6, 4, 16.0, .096, 36)
soltos(7, 15, True)

peso = cobre[..., None]
cheio = np.dstack([luz, qual]) * peso


def reduz(x):
    return x.reshape(LADO, S, LADO, S, -1).mean((1, 3))


G = reduz(peso)[..., 0]
RB = reduz(cheio)
# Fora do fio a folha guarda a cor dos fios mais perto: sem isso as reduções escurecem a beira.
andar = [(RB, G[..., None])]
while andar[-1][0].shape[0] > 1:
    c, k = (q.reshape(q.shape[0] // 2, 2, q.shape[1] // 2, 2, -1).mean((1, 3)) for q in andar[-1])
    andar.append((c, k))
cor = andar[-1][0] / np.maximum(andar[-1][1], 1e-6)
for c, k in reversed(andar[:-1]):
    cor = cor.repeat(2, 0).repeat(2, 1)
    f = np.clip(k * 4, 0, 1)
    cor = cor * (1 - f) + c / np.maximum(k, 1e-6) * f
RB = cor
out = np.dstack([RB[..., 0], G, RB[..., 1]])
Image.fromarray((np.clip(out, 0, 1) * 255 + .5).astype(np.uint8), 'RGB').save(sys.argv[1], optimize=True)
print('cobertura por coluna', [round(float(G[:, k * LADO // 8:(k + 1) * LADO // 8].mean()), 2) for k in range(8)], 'claridade', round(float(luz[cobre > .5].mean()), 3))
