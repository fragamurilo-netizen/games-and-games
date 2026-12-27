#!/usr/bin/env python3
"""Modela os mascotes dos Jogos e grava assets/mascotes/<nome>.bin.

pe     Pê, a onça-parda de coleira com GPS, que mora no morro da cidade
regis  Régis, o jacaré que apareceu num lago do parque e virou celebridade

Cada corpo é um campo de distâncias: elipsoides e cápsulas fundidos como massa de modelar, transformados em malha
pelo skimage. O arquivo guarda posição, normal, cor (alfa = comprimento do pelo), quatro ossos e pesos por vértice.
Uso: pip install numpy scikit-image && python3 tools/mascotes.py
"""
import os, struct
import numpy as np
from skimage.measure import marching_cubes

AQUI = os.path.dirname(os.path.abspath(__file__))
SAIDA = os.path.join(AQUI, "..", "assets", "mascotes")
PASSO = 0.0135


def cor(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)], np.float32)


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def rot(p, graus, eixo):
    a = np.radians(graus)
    c, s = np.cos(a), np.sin(a)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    if eixo == "x":
        return np.stack([x, c * y + s * z, -s * y + c * z], -1)
    if eixo == "y":
        return np.stack([c * x - s * z, y, s * x + c * z], -1)
    return np.stack([c * x + s * y, -s * x + c * y, z], -1)


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def elip(p, c, r, giro=0.0, eixo="x"):
    q = p - np.array(c, np.float32)
    if giro:
        q = rot(q, giro, eixo)
    r = np.array(r, np.float32)
    k0 = np.linalg.norm(q / r, axis=-1)
    k1 = np.linalg.norm(q / (r * r), axis=-1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)


def caps(p, a, b, ra, rb):
    a, b = np.array(a, np.float32), np.array(b, np.float32)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    d = np.linalg.norm(p - a - t[..., None] * ab, axis=-1)
    return d - (ra + (rb - ra) * t)


def caixa(p, c, h, r, giro=0.0, eixo="x"):
    q = p - np.array(c, np.float32)
    if giro:
        q = rot(q, giro, eixo)
    q = np.abs(q) - (np.array(h, np.float32) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r


def esp(v, s):
    return [v[0] * s, v[1], v[2]]


# Ossos: nome, pai, posição de repouso. A ordem é a mesma de scripts/venue/mascote.gd.
OSSOS = [("quadril", -1, (0, 0.60, 0)), ("tronco", 0, (0, 0.80, 0)), ("cabeca", 1, (0, 1.18, 0.02)), ("queixo", 2, (0, 1.30, 0.20)),
         ("braco_e", 1, (0.27, 1.04, 0.02)), ("mao_e", 4, (0.47, 0.80, 0.05)), ("braco_d", 1, (-0.27, 1.04, 0.02)), ("mao_d", 6, (-0.47, 0.80, 0.05)),
         ("perna_e", 0, (0.15, 0.50, 0)), ("pe_e", 8, (0.165, 0.13, 0.0)), ("perna_d", 0, (-0.15, 0.50, 0)), ("pe_d", 10, (-0.165, 0.13, 0.0)),
         ("cauda", 0, (0, 0.56, -0.24))]


def comum(p, s, pele, sola, tenis, faixa):
    """Perna e tênis, iguais nos dois."""
    perna = caps(p, esp((0.15, 0.56, 0.0), s), esp((0.165, 0.17, 0.0), s), 0.135, 0.098)
    pe = smin(elip(p, esp((0.172, 0.105, 0.075), s), (0.118, 0.095, 0.205)), elip(p, esp((0.168, 0.15, -0.02), s), (0.112, 0.105, 0.125)), 0.05)
    pe = smax(pe, -(p[..., 1] - 0.012), 0.01)
    return perna, pe


def seg2(x, y, a, b):
    a, b = np.array(a, np.float32), np.array(b, np.float32)
    ab = b - a
    t = np.clip(((x - a[0]) * ab[0] + (y - a[1]) * ab[1]) / (ab @ ab), 0, 1)
    return np.hypot(x - a[0] - t * ab[0], y - a[1] - t * ab[1])


def numero(x, y, cx, cy, h):
    """28 em traços grossos, lido de frente."""
    d = np.full(np.shape(x), 9.0, np.float32)
    l = h * 0.30
    pts2 = [(-l, 0.62 * h), (-0.6 * l, 0.95 * h), (0.6 * l, 0.95 * h), (l, 0.62 * h), (0.8 * l, 0.25 * h), (-l, -0.95 * h), (l, -0.95 * h)]
    for ox, pts in ((-0.40 * h, pts2),):
        for a, b in zip(pts[:-1], pts[1:]):
            d = np.minimum(d, seg2(x, y, (cx + ox + a[0], cy + a[1] * 0.5), (cx + ox + b[0], cy + b[1] * 0.5)))
    ox = 0.40 * h
    for cy2, ry in ((0.24 * h, 0.225 * h), (-0.24 * h, 0.245 * h)):
        q = np.hypot((x - cx - ox) / (l * 0.98), (y - cy - cy2) / ry)
        d = np.minimum(d, np.abs(q - 1.0) * l * 0.9)
    return d


def braco_mao(p, s, corpo, grossura=0.092):
    b = caps(p, esp((0.225, 1.045, 0.01), s), esp((0.44, 0.835, 0.045), s), grossura, grossura - 0.016)
    m = smin(elip(p, esp((0.485, 0.775, 0.055), s), (0.088, 0.098, 0.082)), elip(p, esp((0.435, 0.775, 0.125), s), (0.040, 0.055, 0.045)), 0.03)
    for dx, dz in ((0.45, 0.085), (0.495, 0.075), (0.53, 0.045)):
        m = smin(m, caps(p, esp((dx, 0.735, dz), s), esp((dx + 0.012, 0.680, dz + 0.005), s), 0.036, 0.031), 0.022)
    return smin(smin(corpo, b, 0.05), m, 0.035)


def pe(p):
    """Onça-parda: cara larga, focinho branco com o risco escuro, coleira de rastreio e cauda comprida de ponta preta."""
    y, z, x = p[..., 1], p[..., 2], p[..., 0]
    G = {}
    corpo = smin(elip(p, (0, 0.71, -0.005), (0.258, 0.300, 0.228)), elip(p, (0, 0.99, 0.0), (0.232, 0.210, 0.192)), 0.10)
    corpo = smin(corpo, caps(p, (0, 1.05, 0), (0, 1.26, 0.005), 0.142, 0.150), 0.07)
    tronco = corpo
    cab = elip(p, (0, 1.475, -0.015), (0.252, 0.222, 0.228))
    cab = smin(cab, elip(p, (0, 1.455, 0.150), (0.082, 0.082, 0.110)), 0.07)           # ponte do nariz
    for s in (1, -1):
        cab = smin(cab, elip(p, esp((0.165, 1.385, 0.045), s), (0.112, 0.100, 0.125)), 0.07)       # bochecha
        cab = smin(cab, elip(p, esp((0.058, 1.378, 0.222), s), (0.082, 0.064, 0.076)), 0.022)      # almofada do bigode
        o = elip(p, esp((0.182, 1.688, -0.035), s), (0.084, 0.094, 0.048), 16 * s, "z")
        cab = smin(cab, smax(o, -elip(p, esp((0.180, 1.692, 0.012), s), (0.056, 0.068, 0.036), 16 * s, "z"), 0.02), 0.035)
    cab = smin(cab, elip(p, (0, 1.312, 0.178), (0.078, 0.050, 0.070)), 0.03)
    for s in (1, -1):
        corpo = braco_mao(p, s, corpo)
        perna, pes = comum(p, s, 0, 0, 0, 0)
        corpo = smin(corpo, perna, 0.06)
        G["tenis%d" % s] = pes
        G["olho%d" % s] = elip(p, esp((0.108, 1.512, 0.176), s), (0.058, 0.066, 0.040), -24 * s, "y")
        G["palpebra%d" % s] = smax(elip(p, esp((0.108, 1.512, 0.172), s), (0.066, 0.075, 0.045), -24 * s, "y"), 1.561 + 0.16 * (x * s - 0.108) - y, 0.006)
        for j, (dy, vira) in enumerate(((0.012, 0.030), (0.0, -0.004), (-0.014, -0.040))):
            G["fio%d%d" % (s, j)] = caps(p, esp((0.115, 1.385 + dy, 0.262), s), esp((0.262, 1.385 + dy + vira, 0.215), s), 0.0042, 0.0022)
    G["pelo"] = smin(corpo, cab, 0.045)
    G["nariz"] = smin(elip(p, (0, 1.442, 0.288), (0.046, 0.022, 0.024)), elip(p, (0, 1.424, 0.292), (0.022, 0.024, 0.020)), 0.018)
    # sorriso: o fio desce do nariz e se abre para as bochechas
    r = caps(p, (0, 1.415, 0.305), (0, 1.372, 0.300), 0.0055, 0.0055)
    for s in (1, -1):
        pts = [(0, 1.372, 0.300), (0.034, 1.350, 0.299), (0.076, 1.344, 0.282), (0.118, 1.362, 0.236), (0.140, 1.384, 0.200)]
        for a, b in zip(pts[:-1], pts[1:]):
            r = np.minimum(r, caps(p, esp(a, s), esp(b, s), 0.0062, 0.0055))
    G["risco"] = r
    G["lingua"] = elip(p, (0.0, 1.334, 0.262), (0.034, 0.020, 0.030), 24, "x")
    # coleira: cinta larga, caixa do GPS embaixo do queixo, antena e plaqueta
    pesc = np.sqrt((x / 0.178) ** 2 + ((z - 0.012) / 0.172) ** 2)
    G["coleira"] = smax(np.abs(pesc - 1.0) * 0.172 - 0.014, np.abs(y - 1.222 + 0.13 * z) - 0.030, 0.008)
    G["gps"] = caixa(p, (0, 1.178, 0.205), (0.052, 0.036, 0.030), 0.012, 10, "x")
    G["led"] = elip(p, (0.028, 1.194, 0.235), (0.008, 0.008, 0.006))
    G["placa"] = smax(np.linalg.norm(np.stack([x, y - 1.108], -1), axis=-1) - 0.034, np.abs(z - 0.216) - 0.006, 0.003)
    G["antena"] = caps(p, (0.150, 1.235, -0.105), (0.205, 1.330, -0.175), 0.007, 0.005)
    G["brinco"] = caixa(p, (0.232, 1.735, -0.002), (0.017, 0.020, 0.008), 0.004, 16, "z")
    G["colete"] = colete(p, tronco)
    G["numero"] = smax(np.abs(tronco - 0.020) - 0.008, np.maximum(numero(x, y, 0.0, 0.815, 0.135) - 0.0135, 0.05 - z), 0.004)
    t = 9.0
    pts = [(0, 0.56, -0.17), (0, 0.42, -0.37), (0.02, 0.41, -0.52), (0.05, 0.53, -0.64), (0.07, 0.72, -0.67), (0.06, 0.86, -0.62)]
    for a, b in zip(pts[:-1], pts[1:]):
        t = np.minimum(t, caps(p, a, b, 0.047, 0.047)) if isinstance(t, float) else smin(t, caps(p, a, b, 0.047, 0.049), 0.02)
    G["cauda"] = t
    return G


def eixo_braco(p, s):
    """Distância ao longo do braço, a partir do ombro, e distância até o eixo dele."""
    a = np.array(esp((0.225, 1.045, 0.012), s), np.float32)
    d = np.array(esp((0.715, -0.698, 0.05), s), np.float32)
    q = p - a
    ao = q @ (d / np.linalg.norm(d))
    return ao, np.linalg.norm(q - ao[..., None] * (d / np.linalg.norm(d)), axis=-1)


def molde_colete(p):
    """Contorno da regata da equipe: gola redonda, cavas e barra reta. Negativo dentro."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    fundo = 0.165 * suave(-0.02, 0.10, z) + 0.055 * (1 - suave(-0.02, 0.10, z))
    gola = (1.0 - np.hypot(x / 0.125, (y - 1.150) / (fundo + 0.02))) * 0.10
    d = np.maximum(gola, np.maximum(0.592 - y, y - 1.150))
    for s in (1, -1):
        ao, r = eixo_braco(p, s)
        cava = np.where(ao > -0.02, 0.118 - r, 0.118 - np.hypot(r, ao + 0.02))
        d = np.maximum(d, cava)
    return d


def colete(p, tronco):
    return smax(np.abs(tronco - 0.013) - 0.009, molde_colete(p), 0.006)


def pinta_colete(C, p, g, base, friso):
    # o pelo não cresce debaixo da regata
    d = molde_colete(p)
    C[(g["_g"] == "pelo") & (d < 0.004) & (np.abs(p[:, 0]) < 0.31), 3] = 0.0
    m = g["_g"] == "colete"
    C[m] = np.append(base, 0.0)
    C[m & (d > -0.017)] = np.append(friso, 0.0)
    lado = np.abs(p[:, 2] - 0.0) < 0.030
    C[m & lado & (p[:, 1] < 0.93)] = np.append(friso, 0.0)


def calcado(C, p, g, cabedal, sola, detalhe):
    y, z, x = p[:, 1], p[:, 2], p[:, 0]
    lado = np.abs(x)
    for s in ("1", "-1"):
        t = g["_g"] == "tenis" + s
        C[t] = np.append(cabedal, 0.0)
        C[t & (y < 0.062)] = np.append(sola, 0.0)
        C[t & (y >= 0.062) & (y < 0.076)] = np.append(detalhe, 0.0)
        C[t & (z > 0.215) & (y >= 0.076)] = np.append(sola, 0.0)
        C[t & (np.abs((z - 0.10) * 0.9 + (y - 0.12) * 0.7) < 0.014) & (np.abs(lado - 0.17) > 0.075)] = np.append(sola, 0.0)
        for zz in (0.075, 0.110, 0.145):
            C[t & (np.abs(z - zz + 0.25 * (y - 0.17)) < 0.0075) & (y > 0.145) & (np.abs(lado - 0.17) < 0.055)] = np.append(sola, 0.0)


def pe_cor(p, g):
    y, z, x = p[:, 1], p[:, 2], p[:, 0]
    C = np.zeros((len(p), 4), np.float32)
    areia, creme, escuro = cor("#c58a4e"), cor("#f6ead4"), cor("#3b2a22")
    C[:, :3] = areia
    C[:, 3] = 0.72
    lado = np.abs(x)

    def pinta(k, c):
        k = np.clip(k, 0, 1)[:, None]
        C[:, :3] = C[:, :3] * (1 - k) + c * k
    # dorso mais escuro
    pinta(0.35 * np.clip((-z - 0.02) / 0.12, 0, 1), cor("#8f5c33"))
    cabeca = y > 1.24
    foc = np.minimum(np.clip((z - 0.155) / 0.035, 0, 1), np.clip((1.425 - y) / 0.022, 0, 1)) * cabeca
    pinta(foc, creme)
    pinta(np.clip((1.335 - y) / 0.03, 0, 1) * np.clip((z - 0.02) / 0.06, 0, 1) * cabeca, creme)
    # risco escuro de cada lado do focinho
    q = np.hypot((lado - 0.128) / 0.030, (y - 1.398) / 0.050)
    pinta(np.clip((1.15 - q) / 0.35, 0, 1) * (z > 0.13) * cabeca, escuro)
    # manchas claras em cima e embaixo do olho
    for cy, ry, rx in ((1.600, 0.022, 0.052), (1.432, 0.018, 0.050)):
        q = np.hypot((lado - 0.105) / rx, (y - cy) / ry)
        pinta(0.95 * np.clip((1.2 - q) / 0.4, 0, 1) * (z > 0.08) * cabeca, creme)
    pinta(0.5 * np.clip((0.030 - lado) / 0.02, 0, 1) * np.clip((y - 1.58) / 0.04, 0, 1) * (z > 0) * cabeca, cor("#7d4c29"))
    ore = (y > 1.625) & (lado > 0.120)
    pinta(ore * np.clip((-0.035 - z) / 0.012, 0, 1), escuro)
    dentro = ore & (z > -0.028) & (np.hypot((lado - 0.180) / 0.055, (y - 1.692) / 0.066) < 1.0)
    C[dentro, :3] = cor("#efc9ae")
    C[dentro, 3] = 0.45
    pinta_colete(C, p, g, cor("#12345f"), cor("#f2b93b"))
    maos = (lado > 0.42) & (y < 0.80)
    pinta(maos * np.clip((0.74 - y) / 0.03, 0, 1), creme)
    C[(y < 0.255) & (lado < 0.40), :3] = cor("#f1f4f5")
    C[(y < 0.255) & (lado < 0.40), 3] = 0.08
    liso = {"nariz": "#a4545a", "risco": "#33221c", "lingua": "#e0707a", "coleira": "#1d2127", "gps": "#2b3038", "led": "#49ff7a", "placa": "#f2b93b",
            "antena": "#14171b", "brinco": "#e8492e", "numero": "#fbfaf4"}
    for nome, h in liso.items():
        C[g["_g"] == nome] = np.append(cor(h), 0.0)
    gomo = (g["_g"] == "coleira") & (np.abs(y - 1.222 + 0.13 * z) > 0.021)
    C[gomo, :3] = cor("#f2b93b")
    for s in ("1", "-1"):
        C[g["_g"] == "palpebra" + s] = np.append(cor("#33221c"), 0.0)
        for j in "012":
            C[g["_g"] == "fio" + s + j] = np.append(cor("#f7f3ea"), 0.0)
        olho(C, p, g, s, (0.108, 1.512, 0.176), -24, cor("#8aa83a"))
    c = g["_g"] == "cauda"
    C[c] = np.append(areia, 0.72)
    C[c & (y > 0.74) & (z < -0.5), :3] = escuro
    calcado(C, p, g, cor("#e8492e"), cor("#f6f7f8"), cor("#f2b93b"))
    return C


def regis(p):
    """Jacaré: focinho largo de ponta redonda, olhos no alto, dentes para fora, crista nas costas e cauda pesada."""
    y, z, x = p[..., 1], p[..., 2], p[..., 0]
    G = {}
    corpo = smin(elip(p, (0, 0.70, 0.0), (0.285, 0.308, 0.246)), elip(p, (0, 0.99, 0.0), (0.226, 0.210, 0.190)), 0.10)
    corpo = smin(corpo, caps(p, (0, 1.05, 0), (0, 1.34, 0.0), 0.146, 0.160), 0.07)
    tronco = corpo
    cab = elip(p, (0, 1.415, -0.015), (0.205, 0.165, 0.205))
    foc = caixa(p, (0, 1.392, 0.265), (0.148, 0.058, 0.250), 0.056)
    afina = 0.030 * np.exp(-((z - 0.30) / 0.10) ** 2)                 # cintura do focinho
    foc = foc + afina
    cab = smin(cab, foc, 0.06)
    for s in (1, -1):
        cab = smin(cab, elip(p, esp((0.108, 1.555, 0.035), s), (0.082, 0.086, 0.080)), 0.045)      # calombo do olho
        cab = smin(cab, elip(p, esp((0.052, 1.438, 0.478), s), (0.046, 0.036, 0.042)), 0.035)      # narina
        cab = smin(cab, elip(p, esp((0.155, 1.372, 0.060), s), (0.078, 0.070, 0.095)), 0.05)
    cab = smax(cab, np.minimum(1.350 - y, z - 0.045), 0.012)          # a boca separa o focinho do queixo
    qx = caixa(p, (0, 1.300, 0.225), (0.134, 0.040, 0.245), 0.038) + afina * 0.8
    qx = smin(qx, elip(p, (0, 1.305, 0.02), (0.165, 0.055, 0.10)), 0.04)
    G["queixo"] = smax(qx, y - 1.330, 0.010)
    G["lingua"] = smin(elip(p, (0, 1.330, 0.24), (0.078, 0.018, 0.17)), elip(p, (0, 1.338, 0.36), (0.070, 0.014, 0.06)), 0.02)
    for s in (1, -1):
        corpo = braco_mao(p, s, corpo, 0.094)
        perna, pes = comum(p, s, 0, 0, 0, 0)
        corpo = smin(corpo, perna, 0.06)
        G["tenis%d" % s] = pes
        G["olho%d" % s] = elip(p, esp((0.112, 1.575, 0.086), s), (0.054, 0.060, 0.040), -14 * s, "y")
        G["palpebra%d" % s] = smax(elip(p, esp((0.112, 1.574, 0.078), s), (0.064, 0.072, 0.050), -14 * s, "y"), 1.616 - 0.06 * (x * s - 0.112) - y, 0.006)
        G["furo%d" % s] = elip(p, esp((0.054, 1.462, 0.500), s), (0.014, 0.010, 0.015), 20 * s, "y")
        dentes = None
        for zz, xx, tam in ((0.10, 0.146, 0.024), (0.19, 0.140, 0.030), (0.28, 0.117, 0.022), (0.37, 0.126, 0.030), (0.455, 0.118, 0.026)):
            d = caps(p, esp((xx, 1.354, zz), s), esp((xx + 0.004, 1.354 - tam, zz + 0.002), s), 0.0135, 0.0035)
            dentes = d if dentes is None else np.minimum(dentes, d)
        G["dentes%d" % s] = np.minimum(dentes, caps(p, esp((0.045, 1.352, 0.500), s), esp((0.045, 1.330, 0.503), s), 0.012, 0.0035))
    # crista: duas fileiras de placas que viram uma na cauda
    for s in (1, -1):
        for yy, zz, r in ((1.50, -0.185, 0.034), (1.36, -0.190, 0.032), (1.20, -0.165, 0.032), (1.05, -0.200, 0.036), (0.90, -0.222, 0.038), (0.75, -0.250, 0.040)):
            corpo = smin(corpo, elip(p, esp((0.055, yy, zz), s), (0.020, r, 0.038)), 0.014)
    G["pelo"] = smin(corpo, cab, 0.045)
    pts = [(0, 0.60, -0.10, 0.135), (0, 0.42, -0.30, 0.112), (0.01, 0.27, -0.48, 0.080), (0.04, 0.19, -0.64, 0.050), (0.09, 0.20, -0.76, 0.024)]
    t = None
    for a, b in zip(pts[:-1], pts[1:]):
        d = caps(p, a[:3], b[:3], a[3], b[3])
        t = d if t is None else smin(t, d, 0.02)
    for (yy, zz, xx, r) in ((0.585, -0.285, 0.0, 0.036), (0.455, -0.415, 0.005, 0.034), (0.345, -0.525, 0.018, 0.030), (0.262, -0.625, 0.035, 0.024)):
        t = smin(t, elip(p, (xx, yy, zz), (0.018, r * 1.25, r * 1.1), 40, "x"), 0.012)
    G["cauda"] = t
    G["colete"] = colete(p, tronco)
    G["numero"] = smax(np.abs(tronco - 0.020) - 0.008, np.maximum(numero(x, y, 0.0, 0.815, 0.135) - 0.0135, 0.05 - z), 0.004)
    for s in (1, -1):
        eixo = np.array([0.155, -0.151, 0.025]) / np.linalg.norm([0.155, -0.151, 0.025])
        q = p - np.array(esp((0.425, 0.850, 0.043), s), np.float32)
        ao = q @ np.array(esp(eixo, s), np.float32)
        rr = np.linalg.norm(q - ao[..., None] * np.array(esp(eixo, s), np.float32), axis=-1)
        G["punho%d" % s] = smax(np.abs(rr - 0.090) - 0.011, np.abs(ao) - 0.026, 0.008)
    return G


def regis_cor(p, g):
    y, z, x = p[:, 1], p[:, 2], p[:, 0]
    C = np.zeros((len(p), 4), np.float32)
    verde, escuro, barriga = cor("#5c9a3c"), cor("#2f6430"), cor("#f0e3a4")
    lado = np.abs(x)
    grupo = g["_g"]

    def pinta(k, c):
        k = np.clip(k, 0, 1)[:, None]
        C[:, :3] = C[:, :3] * (1 - k) + c * k
    C[:, :3] = verde
    C[:, 3] = 0.12
    # placas: losangos largos que escurecem o dorso
    u, v = (x + 0.35 * z) * 17.0, (y - 0.25 * z) * 17.0
    lozango = np.maximum(np.abs(((u + v) % 1.0) - 0.5), np.abs(((u - v) % 1.0) - 0.5))
    pinta(0.42 * np.clip((lozango - 0.38) / 0.08, 0, 1), escuro)
    pinta(0.60 * np.clip((-z - 0.05) / 0.12, 0, 1), escuro)
    crista = (z < -0.17) & (np.abs(lado - 0.055) < 0.026) & (y > 0.68)
    pinta(0.9 * crista, cor("#24522c"))
    # papo e barriga em faixas
    papo = np.clip((0.150 - lado) / 0.03, 0, 1) * np.clip((z - 0.05) / 0.04, 0, 1) * (y < 1.30) * (y > 0.42)
    faixas = 0.90 + 0.10 * np.clip((np.abs(((y * 15.0) % 1.0) - 0.5) - 0.06) / 0.05, 0, 1)
    C[:, :3] = C[:, :3] * (1 - papo[:, None]) + (barriga * faixas[:, None]) * papo[:, None]
    pinta_colete(C, p, g, cor("#e8492e"), cor("#fbf1da"))
    maos = (lado > 0.42) & (y < 0.80)
    pinta(0.8 * maos * np.clip((0.735 - y) / 0.03, 0, 1), barriga)
    C[(y < 0.255) & (lado < 0.40), :3] = cor("#f1f4f5")
    C[(y < 0.255) & (lado < 0.40), 3] = 0.08
    q = grupo == "pelo"
    ceu = q & (np.abs(y - 1.350) < 0.012) & (z > 0.07) & (lado < 0.135)
    C[ceu, :3] = cor("#8c2f36")
    q = grupo == "queixo"
    C[q, :3] = barriga
    C[q & (y > 1.318) & (z > 0.05)] = np.append(cor("#a63c44"), 0.0)
    liso = {"lingua": "#e8808a", "dentes1": "#fffdf2", "dentes-1": "#fffdf2", "furo1": "#1c3a20", "furo-1": "#1c3a20", "numero": "#fbfaf4"}
    for nome, h in liso.items():
        C[grupo == nome] = np.append(cor(h), 0.0)
    for s in ("1", "-1"):
        C[grupo == "punho" + s] = np.append(cor("#fbfaf4"), 0.12)
        C[grupo == "palpebra" + s] = np.append(cor("#3f7a34"), 0.0)
        olho(C, p, g, s, (0.112, 1.575, 0.086), -14, cor("#c98a1c"))
    c = grupo == "cauda"
    k = np.clip((np.abs(((z * 9.0 - y * 4.0) % 1.0) - 0.5) - 0.28) / 0.08, 0, 1)[c][:, None]
    C[c, :3] = verde * (1 - 0.6 * k) + escuro * 0.6 * k
    C[c, 3] = 0.12
    calcado(C, p, g, cor("#1f7fa8"), cor("#f6f7f8"), cor("#f2b93b"))
    return C


def olho(C, p, g, s, c, giro, iris):
    m = g["_g"] == "olho" + s
    if not m.any():
        return
    sg = float(s)
    q = rot(p[m] - np.array(esp(c, sg), np.float32), giro * sg, "y")
    r = np.hypot(q[:, 0] + 0.010 * sg, (q[:, 1] - 0.002) * 0.93)
    col = np.tile(np.append(cor("#fbfbf8"), 0.0), (m.sum(), 1)).astype(np.float32)
    col[r < 0.046, :3] = iris * 0.55
    col[r < 0.0425, :3] = iris
    col[r < 0.029, :3] = cor("#0b0a0c")
    br = np.hypot(q[:, 0] - 0.004, q[:, 1] - 0.022) < 0.0115
    col[br, :3] = 1.0
    br2 = np.hypot(q[:, 0] + 0.022 * 1, q[:, 1] + 0.017) < 0.006
    col[br2, :3] = 0.9
    C[m] = col


def pesos(p, g):
    """Pesos por região, com transição macia nas juntas."""
    y, z, x = p[:, 1], p[:, 2], p[:, 0]
    n = len(p)
    W = np.zeros((n, len(OSSOS)), np.float32)
    cab = suave(1.13, 1.27, y)
    tr = suave(0.60, 0.86, y)
    W[:, 2] = cab
    W[:, 1] = (1 - cab) * tr
    W[:, 0] = (1 - cab) * (1 - tr)
    for s, ib, im, ip, it in ((1, 4, 5, 8, 9), (-1, 6, 7, 10, 11)):
        lado = x * s
        # braço: só quem está perto do eixo dele, com a axila dividida entre braço e tronco
        ao, r = eixo_braco(p, s)
        k = suave(0.035, 0.190, ao) * suave(0.150, 0.110, r - 0.10 * suave(0.24, 0.32, ao)) * (lado > 0.12) * (g["_g"] != "colete")
        mao = suave(0.40, 0.47, lado) * suave(0.90, 0.80, y)
        W *= (1 - k)[:, None]
        W[:, ib] += k * (1 - mao)
        W[:, im] += k * mao
        kp = suave(0.50, 0.36, y) * (lado > 0) * (1 - k)
        kp *= suave(0.0, 0.05, lado)
        pe = suave(0.24, 0.14, y)
        W *= (1 - kp)[:, None]
        W[:, ip] += kp * (1 - pe)
        W[:, it] += kp * pe
    for nome in ("queixo", "lingua"):
        m = g["_g"] == nome
        W[m] = 0
        W[m, 3] = 1
    if g["_nome"] == "pe":
        m = g["_g"] == "lingua"
        W[m] = 0
        W[m, 2] = 1
    m = np.array([str(k).rstrip("-0123456789") in ("nariz", "risco", "faixa", "olho", "palpebra", "fio", "dentes", "furo", "brinco", "antena") for k in g["_g"]])
    W[m] = 0
    W[m, 2] = 1
    m = np.isin(g["_g"], ["coleira", "gps", "led", "placa", "numero"])
    W[m] = 0
    W[m, 1] = 1
    m = g["_g"] == "cauda"
    W[m] = 0
    W[m, 12] = 1
    for nome, s, i in (("tenis", "1", 9), ("tenis", "-1", 11), ("punho", "1", 4), ("punho", "-1", 6)):
        m = g["_g"] == nome + s
        W[m] = 0
        W[m, i] = 1
    o = np.argsort(-W, 1)[:, :4]
    w = np.take_along_axis(W, o, 1)
    w /= np.maximum(w.sum(1, keepdims=True), 1e-6)
    return o, w


def faz(nome, campo, pinta):
    lo, hi = np.array([-0.70, -0.03, -0.82]), np.array([0.70, 1.86, 0.62])
    ax = [np.arange(lo[i], hi[i], PASSO, np.float32) for i in range(3)]
    P = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
    G = campo(P)
    V, N, C, I, O, W = [], [], [], [], [], []
    base = 0
    for k, d in G.items():
        fino = k not in ("pelo",)
        if fino and d.min() < 0.1:
            # peça pequena: refaz só a caixa dela com passo menor
            m = np.argwhere(d < 0.02)
            if len(m) == 0:
                print("vazio", k)
                continue
            a = np.array([ax[i][m[:, i].min()] for i in range(3)]) - 0.03
            b = np.array([ax[i][m[:, i].max()] for i in range(3)]) + 0.03
            ps = max(0.0032, float((b - a).max()) / 74.0)
            bx = [np.arange(a[i], b[i], ps, np.float32) for i in range(3)]
            d = campo(np.stack(np.meshgrid(*bx, indexing="ij"), -1))[k]
            org, ps = a, ps
        else:
            org, ps = lo, PASSO
        v, f, _, _ = marching_cubes(d, 0.0, spacing=(ps,) * 3)
        v = (v + org).astype(np.float32)
        e = 0.0025
        full = lambda q: campo(q)[k]
        nrm = np.stack([full(v + np.eye(3, dtype=np.float32)[i] * e) - full(v - np.eye(3, dtype=np.float32)[i] * e) for i in range(3)], -1)
        nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9)
        # orientação: o Godot desenha a face em sentido horário vista de fora
        c = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        if (np.einsum("ij,ij->i", c, nrm[f[:, 0]]) > 0).mean() > 0.5:
            f = f[:, ::-1]
        g = {"_g": np.full(len(v), k, object), "_nome": nome}
        col = pinta(v, g)
        o, w = pesos(v, g)
        V.append(v); N.append(nrm.astype(np.float32)); C.append(col); O.append(o); W.append(w); I.append(f + base)
        base += len(v)
    V, N, C, O, W, I = np.concatenate(V), np.concatenate(N), np.concatenate(C), np.concatenate(O), np.concatenate(W), np.concatenate(I)
    os.makedirs(SAIDA, exist_ok=True)
    with open(os.path.join(SAIDA, nome + ".bin"), "wb") as q:
        q.write(struct.pack("<4sII", b"MASC", len(V), I.size))
        q.write(V.astype("<f4").tobytes())
        q.write(np.round(N * 127).astype("i1").tobytes())
        q.write(np.round(np.clip(C, 0, 1) * 255).astype("u1").tobytes())
        q.write(O.astype("u1").tobytes())
        q.write(np.round(W * 255).astype("u1").tobytes())
        q.write(I.astype("<u4").tobytes())
    print(nome, len(V), "vértices", I.size // 3, "faces", os.path.getsize(os.path.join(SAIDA, nome + ".bin")) // 1024, "KB")


if __name__ == "__main__":
    faz("pe", pe, pe_cor)
    faz("regis", regis, regis_cor)
