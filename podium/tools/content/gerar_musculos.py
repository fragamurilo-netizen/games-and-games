#!/usr/bin/env python3
"""Musculatura dos braços, das pernas e do tronco, desenhada pela anatomia. Nada vem de foto nem de modelo de terceiros.

Cada músculo é um ventre num mapa do membro: posição ao longo do osso e ângulo em volta dele. Onde dois ventres se
encontram nasce o sulco. O resultado sai em duas partes que se completam:

- alvos de forma `musculos/male` e `musculos/female` em alvos.bin: o volume que a malha consegue mostrar (silhueta e roupa justa);
- musculos.png (2048): R, G o relevo que falta na malha, na mesma base de pele_relevo; B veias; A sulco (0,5 = plano).

O peso dos dois é a definição de cada atleta (MhBase.definition), então quem tem mais gordura mostra menos.

Uso: python3 tools/content/gerar_musculos.py [--so-mapa]
Precisa de numpy, scipy e pillow. Leva um minuto. Depois rode tools/chk.sh: é ele que reimporta a imagem."""
import sys

import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import distance_transform_edt, gaussian_filter
from scipy.spatial import cKDTree

import gerar_anatomia as ga

N = 2048
MM = 0.001
pele = ga.malha["partes"]["pele"]
V, UV = np.array(pele["v"]), np.array(pele["uv"]).reshape(-1, 2)
T = np.array(pele["tri"]).reshape(-1, 3)

# Cada músculo: pontos (lugar, ângulo, meia largura em graus, altura em mm).
# Lugar no braço: 0 ombro, 1 cotovelo, 2 punho. Na perna: 0 quadril, 1 joelho, 2 tornozelo.
# Ângulo: 0 frente (ou palma), 90 lado de fora (ou polegar), 180 costas, -90 lado de dentro.
BRACO = {
    "deltoide_anterior": [(-0.22, 38, 24, 0), (0.02, 44, 27, 4.2), (0.22, 58, 21, 4.6), (0.40, 76, 11, 2.4), (0.52, 84, 6, 0)],
    "deltoide_medio": [(-0.22, 92, 25, 0), (0.02, 92, 25, 4.8), (0.22, 90, 19, 5.2), (0.42, 88, 10, 2.8), (0.55, 87, 6, 0)],
    "deltoide_posterior": [(-0.22, 146, 28, 0), (0.02, 142, 27, 4.0), (0.22, 124, 20, 4.2), (0.40, 104, 10, 2.2), (0.52, 94, 6, 0)],
    "biceps_longo": [(0.22, 18, 14, 0), (0.42, 16, 20, 4.0), (0.62, 14, 23, 6.6), (0.80, 10, 18, 4.4), (0.97, 2, 7, 0.6), (1.06, 0, 5, 0)],
    "biceps_curto": [(0.20, -22, 14, 0), (0.42, -20, 20, 3.8), (0.62, -19, 22, 6.2), (0.79, -14, 17, 4.0), (0.94, -4, 8, 0.5), (1.02, 0, 5, 0)],
    "braquial": [(0.48, 62, 9, 0), (0.64, 58, 14, 2.6), (0.82, 52, 16, 3.2), (0.98, 38, 12, 0)],
    "triceps_lateral": [(0.10, 138, 18, 0), (0.28, 134, 25, 5.0), (0.44, 131, 25, 6.0), (0.60, 128, 17, 3.2), (0.76, 128, 9, 0)],
    "triceps_longo": [(0.05, -146, 20, 0), (0.28, -150, 28, 4.6), (0.50, -152, 29, 6.0), (0.68, -152, 20, 3.6), (0.84, -152, 10, 0)],
    "triceps_medial": [(0.58, -104, 10, 0), (0.74, -112, 17, 2.8), (0.88, -118, 14, 2.0), (0.99, -124, 8, 0)],
    "braquiorradial": [(0.74, 72, 8, 0), (0.94, 66, 17, 4.2), (1.12, 60, 21, 5.6), (1.32, 64, 17, 4.0), (1.52, 74, 9, 1.4), (1.72, 82, 6, 0)],
    "extensor_radial": [(0.90, 104, 8, 0), (1.10, 104, 15, 4.0), (1.30, 104, 15, 3.8), (1.50, 104, 9, 1.4), (1.66, 104, 6, 0)],
    "extensor_dedos": [(1.02, 138, 10, 0), (1.18, 140, 16, 3.6), (1.36, 144, 16, 3.6), (1.56, 150, 10, 1.4), (1.78, 154, 6, 0)],
    "ulnar_dorsal": [(1.00, -172, 9, 0), (1.18, -172, 13, 3.0), (1.36, -170, 13, 2.8), (1.58, -168, 8, 1.0), (1.74, -166, 6, 0)],
    "flexor_ulnar": [(0.98, -112, 10, 0), (1.16, -114, 21, 4.2), (1.34, -114, 20, 3.8), (1.56, -106, 11, 1.4), (1.80, -92, 6, 0)],
    "flexor_radial": [(0.98, -52, 10, 0), (1.14, -46, 22, 4.6), (1.32, -30, 19, 4.0), (1.52, -8, 10, 1.6), (1.72, 12, 5, 0.9), (1.93, 18, 4, 0)],
    "palmar": [(1.40, -28, 6, 0), (1.58, -14, 6, 1.0), (1.78, -4, 4, 1.3), (1.96, 0, 4, 0)],
}
PERNA = {
    "reto_femoral": [(0.08, 14, 10, 0), (0.24, 9, 18, 3.6), (0.46, 5, 22, 5.6), (0.66, 3, 18, 4.0), (0.82, 1, 11, 1.0), (0.92, 0, 8, 0)],
    "vasto_lateral": [(0.10, 60, 14, 0), (0.30, 54, 25, 4.6), (0.54, 48, 27, 6.4), (0.74, 44, 22, 5.6), (0.88, 38, 14, 2.6), (0.97, 32, 8, 0)],
    "vasto_medial": [(0.44, -34, 10, 0), (0.62, -38, 20, 3.8), (0.79, -44, 25, 7.4), (0.90, -46, 20, 5.8), (0.99, -42, 10, 0)],
    "sartorio": [(-0.02, 40, 7, 0), (0.14, 14, 8, 1.6), (0.32, -30, 9, 1.8), (0.56, -72, 9, 1.8), (0.80, -92, 9, 1.6), (1.02, -86, 7, 0.8), (1.12, -60, 6, 0)],
    "adutores": [(-0.04, -72, 18, 0), (0.12, -78, 32, 3.4), (0.32, -92, 28, 3.6), (0.54, -108, 16, 1.6), (0.70, -112, 8, 0)],
    "trato_iliotibial": [(0.12, 98, 9, 0), (0.36, 96, 11, 1.8), (0.66, 92, 10, 1.7), (0.92, 80, 8, 1.2), (1.05, 66, 6, 0)],
    "biceps_femoral": [(0.12, 148, 14, 0), (0.32, 146, 25, 4.6), (0.54, 142, 25, 6.0), (0.76, 134, 15, 3.8), (0.94, 122, 7, 2.6), (1.07, 106, 5, 0)],
    "semitendineo": [(0.12, -160, 14, 0), (0.32, -162, 26, 4.6), (0.54, -160, 25, 5.8), (0.76, -146, 14, 3.4), (0.94, -132, 7, 2.6), (1.08, -112, 5, 0)],
    "gemeo_medial": [(1.00, -152, 12, 0), (1.12, -146, 26, 5.4), (1.27, -140, 33, 8.0), (1.40, -140, 27, 6.0), (1.49, -144, 16, 1.8), (1.56, -148, 9, 0)],
    "gemeo_lateral": [(1.00, 154, 12, 0), (1.12, 150, 25, 4.8), (1.25, 146, 31, 7.0), (1.37, 146, 24, 4.8), (1.45, 150, 14, 1.4), (1.52, 154, 9, 0)],
    "soleo_medial": [(1.24, -94, 7, 0), (1.42, -98, 13, 3.0), (1.58, -110, 14, 2.6), (1.76, -132, 10, 0)],
    "soleo_lateral": [(1.20, 112, 7, 0), (1.40, 114, 13, 2.8), (1.58, 122, 13, 2.4), (1.76, 140, 9, 0)],
    "fibulares": [(1.06, 84, 7, 0), (1.22, 84, 11, 2.6), (1.44, 88, 10, 2.2), (1.66, 98, 7, 1.0), (1.82, 112, 5, 0)],
    "tibial_anterior": [(1.05, 40, 8, 0), (1.18, 36, 16, 4.2), (1.34, 33, 16, 4.4), (1.56, 24, 9, 2.0), (1.78, 6, 5, 1.2), (1.95, -10, 4, 0)],
    "aquiles": [(1.50, 178, 11, 0), (1.68, 178, 12, 2.0), (1.86, 178, 11, 2.4), (2.00, 178, 10, 0)],
}
# Tronco: 0 umbigo, 1 fúrcula do esterno; ângulo 0 na linha do meio da frente, 180 na coluna. Vale para os dois lados.
TRONCO = {
    "reto_baixo": [(-0.62, 7, 6, 0), (-0.44, 10, 9, 0.9), (-0.20, 12, 11, 1.5), (-0.07, 13, 11.5, 1.5), (0.012, 12, 8, 0)],
    "reto_2": [(-0.012, 12, 8, 0), (0.035, 13, 11, 1.4), (0.082, 13, 12, 2.1), (0.130, 13, 11.5, 1.5), (0.186, 13, 8, 0)],
    "reto_3": [(0.160, 13, 8, 0), (0.208, 13, 11.5, 1.4), (0.256, 14, 12.4, 2.1), (0.302, 14, 12, 1.5), (0.352, 14, 8, 0)],
    "reto_4": [(0.328, 14, 8, 0), (0.376, 14, 12, 1.2), (0.420, 15, 12, 1.4), (0.480, 16, 9, 0)],
    "obliquo": [(-0.40, 60, 10, 0), (-0.24, 64, 22, 2.4), (-0.06, 64, 27, 2.8), (0.12, 60, 22, 2.0), (0.32, 52, 12, 0)],
    "serratil_1": [(0.24, 44, 5, 0), (0.29, 56, 8, 2.0), (0.34, 72, 7, 1.6), (0.39, 86, 5, 0)],
    "serratil_2": [(0.33, 46, 5, 0), (0.38, 58, 8, 2.2), (0.43, 74, 7, 1.8), (0.48, 88, 5, 0)],
    "serratil_3": [(0.42, 52, 5, 0), (0.47, 62, 8, 2.2), (0.52, 77, 7, 1.8), (0.57, 90, 5, 0)],
    "dorsal": [(-0.08, 156, 9, 0), (0.12, 142, 18, 2.4), (0.36, 122, 25, 4.0), (0.56, 108, 20, 3.8), (0.70, 100, 12, 1.4), (0.80, 96, 7, 0)],
    "eretor": [(-0.56, 164, 7, 0), (-0.36, 166, 10, 2.8), (-0.08, 166, 11, 3.6), (0.20, 167, 9, 2.6), (0.42, 169, 6, 0)],
    "trapezio": [(0.24, 176, 4, 0), (0.46, 170, 8, 1.6), (0.68, 163, 14, 2.6), (0.90, 154, 22, 3.0), (1.10, 146, 24, 1.6), (1.22, 140, 18, 0)],
    "infraespinal": [(0.52, 134, 8, 0), (0.64, 136, 14, 2.6), (0.76, 138, 16, 3.0), (0.88, 136, 13, 0)],
}
# Veias: (lugar, ângulo) em sequência e a espessura relativa.
VEIAS_BRACO = [
    ([(0.24, 56), (0.45, 40), (0.70, 40), (0.92, 44), (1.10, 58), (1.32, 76), (1.55, 78), (1.80, 98), (1.98, 118)], 1.0),
    ([(0.60, -66), (0.82, -60), (1.02, -52), (1.24, -62), (1.46, -82), (1.70, -104), (1.92, -128)], 0.9),
    ([(0.90, 44), (0.97, 18), (1.03, -16), (1.08, -54)], 0.8),
    ([(1.06, -30), (1.22, -2), (1.38, 6), (1.56, 24), (1.74, 30), (1.90, 44)], 0.75),
    ([(1.32, 76), (1.44, 104), (1.60, 126), (1.80, 142)], 0.6),
    ([(1.46, -82), (1.58, -52), (1.74, -40)], 0.55),
]
VEIAS_PERNA = [
    ([(0.40, -58), (0.62, -84), (0.90, -106), (1.08, -112), (1.30, -92), (1.52, -72), (1.78, -52), (1.98, -44)], 0.8),
    ([(1.20, -98), (1.34, -122), (1.48, -114), (1.62, -92)], 0.7),
    ([(1.30, 118), (1.46, 100), (1.62, 108), (1.80, 126)], 0.6),
    ([(0.52, 24), (0.70, 28), (0.86, 18)], 0.5),
]


def suaviza(grupo, nomes, k):
    for n in nomes:
        grupo[n] = [(s, a, w, h * k) for s, a, w, h in grupo[n]]


# O antebraço e os posteriores são cheios de ventres vizinhos: na mesma altura dos outros pareceriam cordas.
suaviza(BRACO, ["braquiorradial", "extensor_radial", "extensor_dedos", "ulnar_dorsal", "flexor_ulnar", "flexor_radial", "palmar"], 0.74)
suaviza(PERNA, ["biceps_femoral", "semitendineo", "sartorio", "trato_iliotibial"], 0.74)
suaviza(PERNA, ["fibulares", "soleo_medial", "soleo_lateral", "tibial_anterior"], 0.82)


def u3(x):
    return x / np.maximum(np.linalg.norm(x, axis=-1, keepdims=True), 1e-12)


def volta(a):
    return (a + 180.0) % 360.0 - 180.0


def altura(musculos, s, ang):
    """Superfície dos ventres: o mais alto vale, com uma passagem estreita no sulco."""
    k = 1.0 / 0.42
    soma = np.ones_like(s)
    for pontos in musculos.values():
        p = np.array(pontos, float)
        m = (s > p[0, 0]) & (s < p[-1, 0])
        if not m.any():
            continue
        c, w, h = (PchipInterpolator(p[:, 0], np.unwrap(p[:, 1], period=360) if i == 1 else p[:, i])(s[m]) for i in (1, 2, 3))
        d = volta(ang[m] - c) / (w * 1.22)
        soma[m] += np.expm1(k * h * np.clip(1 - d * d, 0, 1) ** 0.85)
    return np.log(soma) / k * MM


def veias(lista, s, ang, comp, raio):
    out = np.zeros_like(s)
    for n, (pontos, grossa) in enumerate(lista):
        p = np.array(pontos, float)
        t = np.linspace(0, len(p) - 1, 260)
        i = np.arange(len(p))
        cs = PchipInterpolator(i, p[:, 0])(t) + 0.009 * np.sin(t * 5.3 + n)
        ca = PchipInterpolator(i, np.unwrap(p[:, 1], period=360))(t) + 4.0 * np.sin(t * 4.1 + 2 * n) + 2.0 * np.sin(t * 9.7 + n)
        perto = np.full(len(s), 9.0)
        for q in range(len(t)):
            d = np.hypot((s - cs[q]) * comp, np.radians(volta(ang - ca[q])) * raio)
            some = min(1.0, 4.0 * q / len(t), 4.0 * (len(t) - 1 - q) / len(t))
            perto = np.minimum(perto, d / (0.0021 * grossa * (0.35 + 0.65 * some)))
        out = np.maximum(out, np.exp(-perto ** 2) * (0.55 + 0.45 * grossa))
    return out


class Membro:
    """Coordenadas anatômicas de um membro na pose da malha base."""

    def __init__(self, J, lado, braco):
        d = "l" if lado > 0 else "r"
        nomes = ("shoulder", "elbow", "hand") if braco else ("upper-leg", "knee", "ankle")
        self.a, self.b, self.c = (J[d + "-" + n] for n in nomes)
        self.braco = braco
        e1, e2 = u3(self.b - self.a), u3(self.c - self.b)
        z = np.array([0, 0, 1.0])
        self.f1 = u3(z - e1 * z.dot(e1))
        fora = np.array([lado, 1.0, 0]) if braco else np.array([lado, 0, 0])
        l1 = np.cross(e1, self.f1)
        self.mao = 1.0 if l1.dot(fora) > 0 else -1.0
        self.l1 = l1 * self.mao
        self.e1, self.e2 = e1, e2
        self.f2 = u3(self.f1 - e2 * self.f1.dot(e2))
        self.l2 = np.cross(e2, self.f2) * self.mao
        self.giro = 0.0
        if braco:
            # a palma diz quanto o antebraço está virado: os músculos torcem junto, do cotovelo ao punho
            r = J[d + "-finger-2-1"] - J[d + "-finger-5-1"]
            r = u3(r - e2 * r.dot(e2))
            self.giro = np.degrees(np.arctan2(r.dot(self.f2), r.dot(self.l2)))
        self.comp = 0.5 * (np.linalg.norm(self.b - self.a) + np.linalg.norm(self.c - self.b))

    def onde(self, x, baixo):
        """baixo: quanto o ponto pertence ao segundo segmento (0 a 1)."""
        r1, r2 = x - self.a, x - self.b
        u1 = r1 @ self.e1 / np.linalg.norm(self.b - self.a)
        u2 = r2 @ self.e2 / np.linalg.norm(self.c - self.b)
        s = u1 * (1 - baixo) + (1 + u2) * baixo
        x1 = np.stack([r1 @ self.f1, r1 @ self.l1], 1)
        x2 = np.stack([r2 @ self.f2, r2 @ self.l2], 1)
        q = x1 * (1 - baixo)[:, None] + x2 * baixo[:, None]
        ang = np.degrees(np.arctan2(q[:, 1], q[:, 0]))
        ang = volta(ang + self.giro * np.clip((s - 1.02) / 0.9, 0, 1))
        return s, ang, np.hypot(q[:, 0], q[:, 1])


def campo(J, x, pesos):
    """Altura (m) e veias em pontos do corpo. pesos: (n, 60) dos ossos."""
    h, v = np.zeros(len(x)), np.zeros(len(x))
    for lado in (1, -1):
        for braco in (True, False):
            if braco:
                cima, baixo, resto = (6, 7, 5) if lado > 0 else (10, 11, 9)
            else:
                cima, baixo, resto = (13, 14, 0) if lado > 0 else (16, 17, 0)
            wc, wb = pesos[:, cima], pesos[:, baixo]
            # o ombro também carrega o deltoide; a raiz da coxa se mistura com o quadril
            wr = pesos[:, resto] * (0.8 if braco else 0.55) * (x[:, 0] * lado > (0.10 if braco else 0.02))
            m = wc + wb + wr > 0.02
            if not m.any():
                continue
            membro = Membro(J, lado, braco)
            f = np.clip(wb[m] / np.maximum(wc[m] + wb[m] + wr[m], 1e-6), 0, 1)
            s, ang, raio = membro.onde(x[m], f)
            fora = np.clip((wc[m] + wb[m] + wr[m]) * 1.15, 0, 1)
            fora = fora * fora * (3 - 2 * fora)
            grupo, vs = (BRACO, VEIAS_BRACO) if braco else (PERNA, VEIAS_PERNA)
            alto = altura(grupo, s, ang)
            # descer a base compensa o volume somado: o membro fica marcado, não inchado
            base = (1.5 if braco else 1.7) * MM * np.clip((s + 0.05) / 0.2, 0, 1) * np.clip((1.85 - s) / 0.25, 0, 1)
            h[m] += (alto - base) * fora
            v[m] = np.maximum(v[m], veias(vs, s, ang, membro.comp, np.maximum(raio, 0.02)) * fora)
    # tronco: medido a partir do umbigo e do esterno, que mudam de altura entre homem e mulher
    um, es = J["umbigo"], J["esterno"]
    s = (x[:, 1] - um[1]) / (es[1] - um[1])
    larg = 0.47 * (es[1] - um[1])
    meio = 0.5 * (um[2] + J["costas"][2])
    fundo = 0.5 * (um[2] - J["costas"][2])
    ang = np.degrees(np.arctan2(np.abs(x[:, 0]) / larg, (x[:, 2] - meio) / fundo))
    # as linhas do reto não são retas nem iguais dos dois lados
    torto = np.exp(-((ang - 12) / 14) ** 2)
    s = s + torto * (0.011 * np.sign(x[:, 0]) * np.tanh(np.abs(x[:, 0]) / 0.012) + 0.012 * np.sin(ang * 0.17 + s * 9.0) + 0.0006 * ang)
    peso = np.clip(pesos[:, 0] + pesos[:, 1] + pesos[:, 2] + 0.4 * pesos[:, 5] + 0.4 * pesos[:, 9], 0, 1)
    peso = peso * peso * (3 - 2 * peso) * np.clip((1.2 - s) / 0.2, 0, 1)
    m = (peso > 0.01) & (s > -0.7)
    h[m] += (altura(TRONCO, s[m], ang[m]) - 0.7 * MM * np.clip((s[m] + 0.6) / 0.2, 0, 1)) * peso[m]
    return h, v


def desenha(n):
    """Triângulo e pesos em cada ponto da textura."""
    px = np.stack([UV[:, 0] * n - 0.5, (1 - UV[:, 1]) * n - 0.5], 1)
    qt, qw = np.full((n, n), -1, np.int32), np.zeros((n, n, 3), np.float32)
    for i, t in enumerate(T):
        a, b, c = px[t]
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-9:
            continue
        x0, x1 = max(0, int(min(a[0], b[0], c[0]))), min(n - 1, int(max(a[0], b[0], c[0])) + 1)
        y0, y1 = max(0, int(min(a[1], b[1], c[1]))), min(n - 1, int(max(a[1], b[1], c[1])) + 1)
        x, y = np.arange(x0, x1 + 1)[None], np.arange(y0, y1 + 1)[:, None]
        w0 = ((b[1] - c[1]) * (x - c[0]) + (c[0] - b[0]) * (y - c[1])) / d
        w1 = ((c[1] - a[1]) * (x - c[0]) + (a[0] - c[0]) * (y - c[1])) / d
        w2 = 1 - w0 - w1
        m = (w0 >= -0.02) & (w1 >= -0.02) & (w2 >= -0.02)
        qt[y0:y1 + 1, x0:x1 + 1][m] = i
        qw[y0:y1 + 1, x0:x1 + 1][m] = np.stack([w0, w1, w2], -1)[m]
    return qt, qw


def corpo(sexo):
    p = ga.soma({**ga.referencia(sexo), "realista/" + sexo: 1})
    J = {k: p[np.array(v)].mean(0) for k, v in ga.malha["juntas"].items()}
    for nome, u, w in (("umbigo", 0.3786, 0.4386), ("esterno", 0.3786, 0.1857)):
        J[nome] = p[V[np.hypot(UV[:, 0] - u, 1 - UV[:, 1] - w).argsort()[:3]]].mean(0)
    perto = ga.U[(np.abs(p[ga.U][:, 1] - J["umbigo"][1]) < 0.02) & (np.abs(p[ga.U][:, 0]) < 0.03)]
    J["costas"] = p[perto][p[perto][:, 2].argmin()]
    return p, J


def pesos_ossos():
    w = np.zeros((len(ga.B), 60))
    for k in range(4):
        np.add.at(w, (np.arange(len(w)), np.clip(ga.OSSO[:, k], 0, 59)), ga.PESO[:, k])
    return w


def volume(p, J, w):
    """Deslocamento da malha: a altura dos ventres, alisada na escala dos triângulos."""
    h = np.zeros(len(p))
    h[ga.U] = campo(J, p[ga.U], w[ga.U])[0]
    ar = np.unique(np.sort(np.vstack([ga.TRI[:, [0, 1]], ga.TRI[:, [1, 2]], ga.TRI[:, [2, 0]]]), 1), axis=0)
    s, c = h * 2, np.full(len(p), 2.0)
    np.add.at(s, ar[:, 0], h[ar[:, 1]])
    np.add.at(s, ar[:, 1], h[ar[:, 0]])
    np.add.at(c, ar.ravel(), 1)
    return s / c


def main():
    w = pesos_ossos()
    novos, base = {}, {}
    for sexo in ("male", "female"):
        p, J = corpo(sexo)
        h = volume(p, J, w)
        d = ga.normais(p, ga.TRI) * h[:, None]
        # o molde da roupa justa acompanha a pele; juntas, olhos, dentes e cabelo ficam onde estavam
        fixo = np.unique(np.concatenate([np.array(x) for x in ga.malha["juntas"].values()] + [np.array(x["v"]) for k, x in ga.malha["partes"].items() if k != "pele"]))
        resto = np.setdiff1d(np.arange(len(p)), np.r_[ga.U, fixo])
        dd, ii = cKDTree(p[ga.U]).query(p[resto], k=6)
        q = np.exp(-(dd / np.maximum(dd[:, :1] * 1.5, 0.006)) ** 2) * (dd < 0.05)
        d[resto] = (d[ga.U][ii] * q[..., None]).sum(1) / np.maximum(q.sum(1), 1e-9)[:, None]
        novos["musculos/" + sexo] = d
        base[sexo] = (p, J, d)
        for lado in (1, -1):
            print(sexo, "giro do antebraço %.0f°" % Membro(J, lado, True).giro, end="  ")
        print("volume de %.1f a %.1f mm" % (h.min() / MM, h.max() / MM))

    p, J, d = base["male"]
    qt, qw = desenha(N)
    ok = qt >= 0
    t, b = T[qt[ok]], qw[ok]
    b = (b / b.sum(1, keepdims=True))[..., None]
    x = (p[V[t]] * b).sum(1)
    h, v = campo(J, x, (w[V[t]] * b).sum(1))
    H = np.zeros((N, N))
    H[ok] = h
    i = distance_transform_edt(~ok, return_distances=False, return_indices=True)
    H = H[i[0], i[1]]
    H = gaussian_filter(H, 0.9)
    gy, gx = np.gradient(H)
    du, dv = gx[ok] * N, -gy[ok] * N
    d1, d2 = p[V[t[:, 1]]] - p[V[t[:, 0]]], p[V[t[:, 2]]] - p[V[t[:, 0]]]
    u1, u2 = UV[t[:, 1]] - UV[t[:, 0]], UV[t[:, 2]] - UV[t[:, 0]]
    nb = ga.normais(p, ga.TRI)
    nm = ga.normais(p + d, ga.TRI)
    n0, n1 = u3((nb[V[t]] * b).sum(1)), u3((nm[V[t]] * b).sum(1))

    def base_uv(n):
        c2, c1 = np.cross(d2, n), np.cross(n, d1)
        det = (np.cross(d1, d2) * n).sum(1)[:, None]
        det = np.where(np.abs(det) < 1e-12, 1e-12, det)
        return (c2 * u1[:, :1] + c1 * u2[:, :1]) / det, (c2 * u1[:, 1:] + c1 * u2[:, 1:]) / det

    X, Y = base_uv(n0)
    alvo = u3(n0 - np.clip(X * du[:, None] + Y * dv[:, None], -0.9, 0.9))
    # só o que a malha deslocada ainda não mostra
    X, Y = base_uv(n1)
    m = np.maximum(np.maximum((X * X).sum(1), (Y * Y).sum(1)), 1e-24) ** -0.5
    X, Y = X * m[:, None], Y * m[:, None]
    falta = alvo / np.maximum((alvo * n1).sum(1), 0.3)[:, None] - n1
    xx, xy, yy = (X * X).sum(1), (X * Y).sum(1), (Y * Y).sum(1)
    ax, ay = (falta * X).sum(1), (falta * Y).sum(1)
    den = np.maximum(xx * yy - xy * xy, 1e-6)
    qx, qy = (ax * yy - ay * xy) / den, (ay * xx - ax * xy) / den
    vivo = np.clip(np.abs(gaussian_filter(np.abs(H), 6))[ok] / (0.25 * MM), 0, 1)
    sulco = (H - gaussian_filter(H, 9))[ok] / (1.6 * MM)
    out = np.zeros((N, N, 4))
    out[ok] = np.stack([0.5 + qx * vivo, 0.5 + qy * vivo, v, 0.5 + 0.5 * np.clip(sulco, -1, 1)], 1)
    out = out[i[0], i[1]]
    out[..., :2] = gaussian_filter(out[..., :2], (0.7, 0.7, 0))
    out = (np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(out, "RGBA").save(ga.D + "musculos.png", compress_level=9)
    print("inclinação p95 %.2f, sulco p2 %.2f" % (np.percentile(np.hypot(qx, qy)[vivo > 0.5], 95), np.percentile(sulco, 2)))
    if "--so-mapa" not in sys.argv:
        ga.guarda(novos)


if __name__ == "__main__":
    main()
