"""Passo 4: o molde do jogo. Malha média, relevo, máscaras e os deslocamentos de cada medida do rosto.

Cada medida da ficha (largura do nariz, altura dos olhos...) vira um campo de
deslocamento sobre os pontos da malha. O jogo soma os campos à forma dos
doadores, sem tocar na textura.
"""
import json
import os
import sys
import cv2
import numpy as np
import fontes
import malha

L = malha.LADO
OBRA = fontes.OBRA
M = np.load(f"{OBRA}/malha.npz")
C = M["canon"].astype(np.float64)
X, Y = C[:, 0], C[:, 1]
CX = 513.0
OLHO = [(410.0, 394.0), (614.0, 394.0)]
NOMES, CAMPOS = [], []


def g(cx, cy, sx, sy, x=X, y=Y):
    return np.exp(-((x - cx) / sx) ** 2 - ((y - cy) / sy) ** 2)


def deg(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def modo(nome, dx=0.0, dy=0.0):
    NOMES.append(nome)
    CAMPOS.append(np.stack([np.zeros_like(X) + dx, np.zeros_like(X) + dy], 1))


def olhos(f):
    """Soma um campo local dos dois olhos. f(lado, x relativo, y relativo) -> (dx, dy); lado aponta para fora."""
    dx, dy = np.zeros_like(X), np.zeros_like(X)
    for lado, (cx, cy) in zip((-1, 1), OLHO):
        a, b = f(lado, (X - cx) * lado, Y - cy)
        dx, dy = dx + a, dy + b
    return dx, dy


R = X - CX
FACE = 1 - deg(1.0, 1.75, np.hypot(R / 245, (Y - 520) / 300))          # some fora da cabeça
CABECA = 1 - deg(1.25, 2.0, np.hypot(R / 245, (Y - 480) / 330))
LADO_R = np.clip(R / 230, -1.3, 1.3)
GARGANTA = deg(800, 880, Y)

# ---- olhos ----
modo("olho_larg", *olhos(lambda s, u, v: (s * u * .15 * np.exp(-(u / 62) ** 2 - (v / 34) ** 2), 0 * u)))
modo("olho_alt", *olhos(lambda s, u, v: (0 * u, np.clip(v, -26, 26) * .30 * np.exp(-(u / 48) ** 2 - (v / 26) ** 2))))
modo("olho_dist", *olhos(lambda s, u, v: (s * 9.0 * np.exp(-((u + 4) / 84) ** 2 - ((v + 16) / 76) ** 2), 0 * u)))
modo("olho_incl", *olhos(lambda s, u, v: (0 * u, -u * .11 * np.exp(-(u / 66) ** 2 - (v / 36) ** 2))))
modo("olho_y", 0, 10 * (g(410, 380, 110, 78) + g(614, 380, 110, 78)).clip(0, 1))
modo("palpebra", *olhos(lambda s, u, v: (0 * u, 5.5 * np.exp(-(u / 46) ** 2 - ((v + 11) / 9) ** 2))))
modo("canto", *olhos(lambda s, u, v: (0 * u, -5.0 * np.exp(-((u - 44) / 26) ** 2 - (v / 22) ** 2))))
modo("aperto", *olhos(lambda s, u, v: (0 * u, 5.0 * np.exp(-(u / 50) ** 2 - ((v + 10) / 9) ** 2) - 3.4 * np.exp(-(u / 50) ** 2 - ((v - 17) / 11) ** 2))))
# ---- sobrancelhas ----
SB = lambda u, v: np.exp(-((u - 2) / 78) ** 2 - ((v + 48) / 26) ** 2)
modo("sobr_arco", *olhos(lambda s, u, v: (0 * u, (-7.5 * np.exp(-((u - 18) / 30) ** 2) + 2.5) * SB(u, v))))
modo("sobr_esp", *olhos(lambda s, u, v: (0 * u, np.clip(v + 48, -16, 16) * .30 * SB(u, v))))
modo("sobr_dist", *olhos(lambda s, u, v: (s * 7.5 * np.exp(-((u + 55) / 34) ** 2 - ((v + 40) / 26) ** 2), 0 * u)))
modo("sobr_incl", *olhos(lambda s, u, v: (0 * u, -np.clip(u, -70, 70) * .085 * SB(u, v))))
modo("sobr_y", *olhos(lambda s, u, v: (0 * u, -8.5 * SB(u, v))))
# ---- nariz ----
NZ = deg(385, 430, Y) * (1 - deg(556, 584, Y))
modo("ponte_larg", R * .26 * np.exp(-(R / 40) ** 2) * g(CX, 440, 999, 58))
modo("nariz_larg", R * .24 * np.exp(-(R / 86) ** 2) * g(CX, 526, 999, 34))
modo("ponta", R * .22 * np.exp(-(R / 40) ** 2) * g(CX, 528, 999, 26), (Y - 528) * .16 * np.exp(-(R / 44) ** 2) * g(CX, 528, 999, 28))
modo("nariz_y", 0, 14 * np.exp(-(R / 92) ** 2) * g(CX, 536, 999, 46))
modo("asa", 0, -6 * np.exp(-((np.abs(R) - 62) / 22) ** 2) * g(CX, 524, 999, 24))
modo("desvio", 26 * np.exp(-(R / 52) ** 2) * g(CX, 486, 999, 42) + 8 * np.exp(-(R / 60) ** 2) * g(CX, 530, 999, 30))
modo("giba", 5 * np.sign(R) * np.exp(-((np.abs(R) - 20) / 16) ** 2) * g(CX, 450, 999, 22))
# ---- boca ----
modo("boca_larg", R * .16 * np.exp(-(R / 128) ** 2) * g(CX, 629, 999, 34))
modo("labio_s", 0, -7.0 * np.exp(-(R / 74) ** 2) * g(CX, 606, 999, 13))
modo("labio_i", 0, 8.5 * np.exp(-(R / 66) ** 2) * g(CX, 656, 999, 15))
modo("arco_cup", np.sign(R) * 4 * np.exp(-((np.abs(R) - 20) / 16) ** 2) * g(CX, 602, 999, 14), 2.2 * np.exp(-(R / 14) ** 2) * g(CX, 602, 999, 12))
modo("boca_y", 0, 12 * np.exp(-(R / 150) ** 2) * g(CX, 632, 999, 56))
CANTO_B = np.exp(-((np.abs(R) - 88) / 30) ** 2) * g(CX, 628, 999, 24)
modo("sorriso", np.sign(R) * 8 * CANTO_B, -9 * CANTO_B + 1.8 * np.exp(-(R / 50) ** 2) * g(CX, 632, 999, 20) - 3 * np.exp(-((np.abs(R) - 120) / 50) ** 2) * g(CX, 540, 999, 46))
modo("meio_sorriso", 5 * np.exp(-((R - 88) / 30) ** 2) * g(CX, 628, 999, 24), -9 * np.exp(-((R - 88) / 32) ** 2) * g(CX, 628, 999, 24))
# ---- maxilar e queixo ----
BAIXO = deg(500, 680, Y) * (1 - GARGANTA)
modo("maxilar", R * .092 * deg(520, 668, Y) * (1 - deg(748, 830, Y) * .8) * CABECA)
modo("maxilar_y", 0, 14 * np.exp(-((np.abs(R) - 185) / 70) ** 2) * g(CX, 660, 999, 66))
modo("queixo_larg", R * .20 * np.exp(-(R / 120) ** 2) * g(CX, 752, 999, 46))
modo("queixo_quad", np.sign(R) * 10 * np.exp(-((np.abs(R) - 74) / 40) ** 2) * g(CX, 762, 999, 32), 9 * np.exp(-((np.abs(R) - 74) / 40) ** 2) * g(CX, 762, 999, 34))
modo("queixo_y", 0, 22 * deg(655, 775, Y) * (1 - .55 * deg(800, 1000, Y)))
modo("queixo_lado", 9 * deg(620, 770, Y) * (1 - deg(800, 900, Y)) * np.exp(-(R / 190) ** 2))
# ---- bochechas, têmporas e crânio ----
modo("malar_larg", np.sign(R) * 10 * np.exp(-((np.abs(R) - 225) / 78) ** 2) * g(CX, 470, 999, 74))
modo("malar_y", 0, -8 * np.exp(-((np.abs(R) - 165) / 70) ** 2) * g(CX, 480, 999, 62))
modo("bochecha", np.sign(R) * 15 * np.exp(-((np.abs(R) - 205) / 80) ** 2) * g(CX, 590, 999, 82), 4 * np.exp(-((np.abs(R) - 150) / 80) ** 2) * g(CX, 640, 999, 60))
modo("testa_larg", R * .055 * (1 - deg(300, 430, Y)) * CABECA)
modo("testa_alt", 0, -17 * (1 - deg(130, 350, Y)) * CABECA)
modo("rosto_larg", R * .058 * CABECA * (1 - GARGANTA * .7))
modo("rosto_alt", 0, (Y - 400) * .040 * CABECA)
# ---- orelhas e pescoço ----
OR = lambda: np.exp(-((np.abs(R) - 285) / 34) ** 2 - ((Y - 470) / 125) ** 2)
modo("orelha_fora", np.sign(R) * 13 * np.exp(-((np.abs(R) - 298) / 32) ** 2 - ((Y - 455) / 95) ** 2))
modo("orelha_tam", 0, (Y - 480) * .13 * OR())
modo("orelha_lobulo", 0, 11 * np.exp(-((np.abs(R) - 258) / 30) ** 2 - ((Y - 582) / 30) ** 2))
modo("pescoco", np.sign(R) * 30 * np.exp(-((np.abs(R) - 232) / 95) ** 2) * deg(700, 830, Y))
modo("papada", 0, 15 * np.exp(-(R / 150) ** 2) * g(CX, 806, 999, 34))

CAMPOS = np.stack(CAMPOS)
# O que ainda falta para um rosto real depois das medidas acima: os modos mais
# comuns do resto, medidos no elenco por `10_formas.py`.
if os.path.exists(f"{OBRA}/modos_scan.npz"):
    m = np.load(f"{OBRA}/modos_scan.npz")
    NOMES += [str(x) for x in m["nomes"]]
    CAMPOS = np.concatenate([CAMPOS, m["modos"]])

# ---- relevo: profundidade média e normais ----
F = np.load(f"{OBRA}/formas.npz")
z478 = -F["z"].mean(0)
prof = np.zeros(len(C))
prof[:478] = z478
# Orelhas recuadas, pescoço atrás do queixo, borda no plano do fundo.
prof[478:484] = -118
prof[484:488] = [-70, -70, -78, -78]
r = np.hypot(R[488:] / 240, (Y[488:] - 470) / 310)
prof[488:] = np.interp(r, [1.0, 1.15, 1.45, 2.0], [z478[malha.OVAL].mean() - 18, -95, -130, -140])
# O alto do crânio é uma esfera que se afasta devagar.
topo = (Y[488:] < 230) & (np.abs(R[488:]) < 230)
prof[488:][topo] = np.interp(Y[488:][topo], [60, 230], [-120, -20])


def raster(v):
    out = np.zeros((L, L), np.float32)
    peso = np.zeros((L, L), np.float32)
    from scipy.interpolate import LinearNDInterpolator
    yy, xx = np.mgrid[0:L:4, 0:L:4]
    q = LinearNDInterpolator(C, v, fill_value=v.min())(xx + 2, yy + 2).astype(np.float32)
    return q


zz = raster(prof)                                # 256 x 256
zz = cv2.GaussianBlur(zz, (0, 0), 3.0)
gy, gx = np.gradient(zz / 4)
n = np.dstack([-gx, -gy, np.ones_like(gx)])
n /= np.linalg.norm(n, axis=2, keepdims=True)

# ---- máscaras (512) ----
yy, xx = np.mgrid[0:512, 0:512].astype(np.float64) * 2 + 1
rx = xx - CX


def reg_olhos(x, y, a=.74, b=1.16):
    d = np.minimum(np.hypot((x - 408) / 98, (y - 376) / 62), np.hypot((x - 616) / 98, (y - 376) / 62))
    return 1 - deg(a, b, d)


def reg_nariz(x, y, a=.72, b=1.14):
    meia = np.interp(y, [380, 430, 480, 520, 560], [30, 38, 66, 96, 88])
    return (1 - deg(a, b, np.abs(x - CX) / meia)) * deg(396, 440, y) * (1 - deg(552, 574, y))


def reg_boca(x, y, a=.74, b=1.14):
    return 1 - deg(a, b, np.hypot((x - 514) / 122, (y - 630) / 50))


mo, mn, mb = reg_olhos(xx, yy), reg_nariz(xx, yy), reg_boca(xx, yy)
mn = mn * (1 - mo)
# Distância para fora do contorno do rosto: abaixo do maxilar o pescoço é o do corpo.
dentro = np.zeros((L, L), np.uint8)
cv2.fillPoly(dentro, [C[malha.OVAL].astype(np.int32)], 255)
longe = cv2.resize(cv2.distanceTransform(255 - dentro, cv2.DIST_L2, 5), (512, 512), interpolation=cv2.INTER_AREA)
mask1 = np.dstack([mo, mn, mb, np.clip(longe / 90, 0, 1)])


def poli(idx, s, cresce=0):
    m = np.zeros((L, L), np.uint8)
    cv2.fillPoly(m, [C[idx].astype(np.int32)], 255)
    if cresce:
        k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * abs(cresce) + 1,) * 2)
        m = cv2.dilate(m, k) if cresce > 0 else cv2.erode(m, k)
    m = cv2.GaussianBlur(m.astype(np.float32) / 255, (0, 0), s)
    return cv2.resize(m, (512, 512), interpolation=cv2.INTER_AREA)


OLHO_E = [33, 246, 161, 160, 159, 158, 157, 173, 133, 155, 154, 153, 145, 144, 163, 7]
OLHO_D = [362, 398, 384, 385, 386, 387, 388, 466, 263, 249, 390, 373, 374, 380, 381, 382]
LABIOS = [61, 185, 40, 39, 37, 0, 267, 269, 270, 409, 291, 375, 321, 405, 314, 17, 84, 181, 91, 146]
SOBR_E = [70, 63, 105, 66, 107, 55, 65, 52, 53, 46]
SOBR_D = [300, 293, 334, 296, 336, 285, 295, 282, 283, 276]
globo = np.maximum(poli(OLHO_E, 2.0, 1), poli(OLHO_D, 2.0, 1))
sobr = np.maximum(poli(SOBR_E, 7, 9), poli(SOBR_D, 7, 9))
labio = poli(LABIOS, 3.0, 1)
couro = 1 - deg(250, 330, yy + 90 * (1 - deg(150, 215, np.abs(rx))) - 0)
lateral = deg(196, 232, np.abs(rx)) * (1 - deg(430, 470, yy))
couro = np.maximum(couro, lateral) * (1 - deg(1.0, 1.3, np.hypot(rx / 262, (yy - 400) / 330)))
mask2 = np.dstack([globo, sobr, labio, couro])

sys.path.insert(0, ".")
import importlib
cam = importlib.import_module("3_camadas")


class _M:
    canon = C.astype(np.float32)


barba = cv2.resize(cam.regiao_barba(_M), (512, 512), interpolation=cv2.INTER_AREA)
orelha = np.exp(-((np.abs(rx) - 285) / 34) ** 2 - ((yy - 480) / 100) ** 2)
normal = cv2.resize(n.astype(np.float32), (512, 512), interpolation=cv2.INTER_CUBIC)
mask3 = np.dstack([normal[..., 0] * .5 + .5, normal[..., 1] * .5 + .5, barba, orelha])

g8 = lambda q: (np.clip(q, 0, 1) * 255 + .5).astype(np.uint8)
for k, m in enumerate((mask1, mask2, mask3)):
    cv2.imwrite(f"{OBRA}/mascara{k + 1}.png", g8(m)[..., [2, 1, 0, 3]])

# Pesos por ponto para misturar formas de doadores diferentes.
po, pn, pb = reg_olhos(X, Y, .7, 1.7), reg_nariz(X, Y, .7, 1.5), reg_boca(X, Y, .7, 1.7)
pn = pn * (1 - po)
pb = pb * (1 - pn)
pesos = np.stack([po, pn, pb], 1)
np.savez(f"{OBRA}/molde.npz", canon=C, tri=M["tri"], prof=prof, modos=CAMPOS, nomes=NOMES, pesos=pesos)
json.dump(NOMES, open(f"{OBRA}/modos.json", "w"))
print(len(NOMES), "medidas; maior deslocamento", {n: round(float(np.abs(c).max()), 1) for n, c in zip(NOMES, CAMPOS)})
