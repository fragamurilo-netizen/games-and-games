"""Forja dos cinturões: ferramentas para desenhar uma placa de metal em relevo.

Cada peça é um `Campo`: a altura em milímetros e, ponto a ponto, qual metal, esmalte e acabamento.
Os desenhos (desenhos_*.py) montam a peça com estas funções e `assar.py` tira daqui o relevo que o
jogo usa (inclinação, sombra de contato, metais e malha). Nada vem de foto: tudo é traçado por conta.
"""
import math
import os
import numpy as np
import cv2
from numba import njit, prange
from PIL import Image, ImageDraw, ImageFont

K = 7.0      # pontos por milímetro no desenho; o atlas do celular usa cerca de metade disso
ESCALA = 1.0  # o PC assa com mais pontos (assar.py --pc)

AQUI = os.path.dirname(os.path.abspath(__file__))
FONTES_JOGO = os.path.join(AQUI, "..", "..", "assets", "fonts")
# As letras gravadas usam fontes livres (OFL) que só existem na oficina, não no jogo; os continentes são do
# Natural Earth 1:110m, de domínio público.
OFICINA = os.path.join(AQUI, "oficina")


# ---------------------------------------------------------------- perfis
def suave(t):
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def reto(t):
    return np.clip(t, 0.0, 1.0)


def redondo(t):
    """Quarto de círculo: sai na vertical e chega deitado, como borda polida."""
    t = np.clip(t, 0.0, 1.0)
    return np.sqrt(np.maximum(0.0, 1.0 - (1.0 - t) ** 2))


def concavo(t):
    t = np.clip(t, 0.0, 1.0)
    return 1.0 - np.sqrt(np.maximum(0.0, 1.0 - t * t))


def boleado(t):
    """Mistura de chanfro com canto boleado: o fundido típico das placas de zinco."""
    t = np.clip(t, 0.0, 1.0)
    return 0.55 * np.sqrt(np.maximum(0.0, 1.0 - (1.0 - t) ** 2)) + 0.45 * t


PERFIS = {"suave": suave, "reto": reto, "redondo": redondo, "concavo": concavo, "boleado": boleado}


# ---------------------------------------------------------------- laços rápidos
@njit(cache=True, parallel=True, fastmath=True)
def _tracos(alt, cob, px, py, pr, k, ox, oy, altura, perfil):
    """Traço de largura variável com corte redondo. px/py em mm, pr = raio em mm."""
    H, W = alt.shape
    n = px.shape[0]
    for i in prange(H):
        y = oy - (i + 0.5) / k
        for s in range(n - 1):
            ax = px[s]; ay = py[s]; bx = px[s + 1]; by = py[s + 1]
            ra = pr[s]; rb = pr[s + 1]
            if ra < 0.0 or rb < 0.0:
                continue
            rm = max(ra, rb) + 1.0 / k
            lo = min(ay, by) - rm; hi = max(ay, by) + rm
            if y < lo or y > hi:
                continue
            x0 = min(ax, bx) - rm; x1 = max(ax, bx) + rm
            j0 = max(0, int((x0 - ox) * k)); j1 = min(W - 1, int((x1 - ox) * k) + 1)
            dx = bx - ax; dy = by - ay
            L = dx * dx + dy * dy + 1e-9
            for j in range(j0, j1 + 1):
                x = ox + (j + 0.5) / k
                t = ((x - ax) * dx + (y - ay) * dy) / L
                t = 0.0 if t < 0.0 else (1.0 if t > 1.0 else t)
                r = ra + (rb - ra) * t
                if r <= 1e-4:
                    continue
                qx = ax + dx * t - x; qy = ay + dy * t - y
                d = math.sqrt(qx * qx + qy * qy)
                c = (r - d) * k + 0.5
                if c <= 0.0:
                    continue
                c = 1.0 if c > 1.0 else c
                u = d / r
                if u > 1.0:
                    u = 1.0
                if perfil == 0:
                    h = math.sqrt(1.0 - u * u)
                elif perfil == 1:  # telhado: duas águas
                    h = 1.0 - u
                else:  # fita: topo chato com canto boleado
                    e = (1.0 - u) / 0.45
                    e = 1.0 if e > 1.0 else e
                    h = math.sqrt(1.0 - (1.0 - e) * (1.0 - e))
                z = h * (altura if altura > 0.0 else -altura * r)
                if z > alt[i, j]:
                    alt[i, j] = z
                if c > cob[i, j]:
                    cob[i, j] = c


@njit(cache=True, parallel=True, fastmath=True)
def _oclusao(h, pxmm, raios, dirs):
    """Quanto do céu cada ponto enxerga, olhando o horizonte em várias direções."""
    H, W = h.shape
    out = np.zeros((H, W), np.float32)
    nd = dirs.shape[0]
    nr = raios.shape[0]
    for i in prange(H):
        for j in range(W):
            z = h[i, j]
            soma = 0.0
            for d in range(nd):
                mx = 0.0
                for r in range(nr):
                    a = raios[r]
                    ii = i + int(round(dirs[d, 1] * a * pxmm))
                    jj = j + int(round(dirs[d, 0] * a * pxmm))
                    if ii < 0 or jj < 0 or ii >= H or jj >= W:
                        break
                    t = (h[ii, jj] - z) / a
                    if t > mx:
                        mx = t
                s = mx / math.sqrt(1.0 + mx * mx)
                soma += 1.0 - s
            out[i, j] = soma / nd
    return out


def oclusao(h, pxmm, alcance=26.0, direcoes=24, passos=14):
    a = np.linspace(0, 2 * np.pi, direcoes, endpoint=False) + 0.13
    dirs = np.stack([np.cos(a), np.sin(a)], 1).astype(np.float32)
    raios = np.geomspace(1.0 / pxmm, alcance, passos).astype(np.float32)
    return _oclusao(h.astype(np.float32), float(pxmm), raios, dirs)


# ---------------------------------------------------------------- campo
class Campo:
    def __init__(s, w, h, k=None):
        k = (k or K) * ESCALA
        s.w = float(w); s.h = float(h); s.k = float(k)
        s.pw = int(round(w * k)); s.ph = int(round(h * k))
        x = (np.arange(s.pw) + 0.5) / k - w / 2
        y = h / 2 - (np.arange(s.ph) + 0.5) / k
        s.X, s.Y = np.meshgrid(x.astype(np.float32), y.astype(np.float32))
        z = lambda: np.zeros((s.ph, s.pw), np.float32)
        s.alt = z()      # altura em mm
        s.m2 = z()       # 0 = metal da placa, 1 = segundo metal
        s.esm = z()      # esmalte (a cor de fundo da casa)
        s.fosco = z()    # 0 = espelhado, 1 = jateado
        s.sil = z()      # silhueta da peça
        s.velho = z()    # banho envelhecido: escurece o fundo para a marca saltar
        s.pedras = []    # x, y, raio, tipo, z
        s.marca = None   # onde entra a marca da liga
        s.nomes = []     # linhas que o jogo grava (campeão, categoria)
        s.contorno = None

    # ---- distâncias (mm, positivas para dentro)
    def circulo(s, r, cx=0.0, cy=0.0, ex=1.0, ey=1.0):
        q = np.sqrt(((s.X - cx) / ex) ** 2 + ((s.Y - cy) / ey) ** 2)
        if ex == 1.0 and ey == 1.0:
            return r - q
        g = np.sqrt(((s.X - cx) / ex ** 2) ** 2 + ((s.Y - cy) / ey ** 2) ** 2) + 1e-6
        return (r - q) * q / g

    def convexo(s, pts):
        """Polígono convexo, com a quina viva que um serralheiro daria em meia-esquadria."""
        d = None
        n = len(pts)
        cx = sum(p[0] for p in pts) / n; cy = sum(p[1] for p in pts) / n
        for i in range(n):
            ax, ay = pts[i]; bx, by = pts[(i + 1) % n]
            nx, ny = by - ay, ax - bx
            L = math.hypot(nx, ny)
            nx /= L; ny /= L
            if (cx - ax) * nx + (cy - ay) * ny < 0:
                nx, ny = -nx, -ny
            e = (s.X - ax) * nx + (s.Y - ay) * ny
            d = e if d is None else np.minimum(d, e)
        return d

    def caixa(s, w, h, cx=0.0, cy=0.0, r=0.0):
        qx = np.abs(s.X - cx) - w / 2 + r
        qy = np.abs(s.Y - cy) - h / 2 + r
        f = np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2)
        return r - f - np.minimum(np.maximum(qx, qy), 0)

    def mascara(s, pts_list, fator=2):
        """Preenche polígonos (mm) numa máscara fina. Aceita vários contornos."""
        W, H = s.pw * fator, s.ph * fator
        m = np.zeros((H, W), np.uint8)
        for pts in pts_list:
            p = np.asarray(pts, np.float64)
            q = np.stack([(p[:, 0] + s.w / 2) * s.k * fator, (s.h / 2 - p[:, 1]) * s.k * fator], 1)
            cv2.fillPoly(m, [np.round(q * 256).astype(np.int32)], 255, cv2.LINE_AA, 8)
        return m

    def dist(s, m, alisa=0.8):
        """Distância em mm até a borda da máscara (positiva dentro), já no tamanho do campo."""
        f = m.shape[1] / s.pw
        b = (m > 127).astype(np.uint8)
        d = cv2.distanceTransform(b, cv2.DIST_L2, cv2.DIST_MASK_PRECISE)
        e = cv2.distanceTransform(1 - b, cv2.DIST_L2, cv2.DIST_MASK_PRECISE)
        d = (d - e).astype(np.float32)
        if f != 1:
            d = cv2.resize(d, (s.pw, s.ph), interpolation=cv2.INTER_AREA)
        d = d / (s.k * f)
        if alisa > 0:
            d = cv2.GaussianBlur(d, (0, 0), alisa)
        return d

    def poligono(s, pts, alisa=0.8):
        return s.dist(s.mascara([pts]), alisa)

    def cob(s, d):
        """Cobertura 0..1 a partir de uma distância."""
        return np.clip(d * s.k + 0.5, 0.0, 1.0)

    # ---- montar
    def soma(s, d, h, w, perfil="boleado", onde=None):
        """Levanta (ou afunda, h < 0) tudo dentro de `d` com uma borda de largura `w`."""
        z = h * PERFIS[perfil](d / max(w, 1e-3))
        s.alt += z if onde is None else z * onde

    def troca(s, d, z):
        """Dentro de `d` a altura passa a ser `z` (número ou campo)."""
        c = s.cob(d)
        s.alt = s.alt * (1.0 - c) + z * c

    def pinta(s, d, m2=None, esm=None, fosco=None, cob=None):
        c = s.cob(d) if cob is None else cob
        if m2 is not None:
            s.m2 = s.m2 * (1 - c) + m2 * c
        if esm is not None:
            s.esm = s.esm * (1 - c) + esm * c
        if fosco is not None:
            s.fosco = s.fosco * (1 - c) + fosco * c

    def traco(s, pts, raios, altura=-1.0, perfil=0, alvo=None):
        """Desenha um traço em relevo num campo à parte. Devolve (altura, cobertura)."""
        p = np.asarray(pts, np.float64)
        r = np.full(len(p), float(raios)) if np.isscalar(raios) else np.asarray(raios, np.float64)
        a, c = alvo if alvo is not None else (np.zeros_like(s.alt), np.zeros_like(s.alt))
        _tracos(a, c, p[:, 0], p[:, 1], r, s.k, -s.w / 2, s.h / 2, float(altura), int(perfil))
        return a, c

    def janela(s, cx, cy, r):
        j0 = max(0, int((cx - r + s.w / 2) * s.k)); j1 = min(s.pw, int((cx + r + s.w / 2) * s.k) + 2)
        i0 = max(0, int((s.h / 2 - cy - r) * s.k)); i1 = min(s.ph, int((s.h / 2 - cy + r) * s.k) + 2)
        return slice(i0, i1), slice(j0, j1)

    def conta(s, cx, cy, r, h=None, alvo=None):
        """Uma esfera pequena encostada na placa."""
        jn = s.janela(cx, cy, r + 1)
        q = np.hypot(s.X[jn] - cx, s.Y[jn] - cy) / r
        z = np.sqrt(np.maximum(0, 1 - q * q)) * (r if h is None else h)
        a = s.alt if alvo is None else alvo
        a[jn] = np.maximum(a[jn], z) if alvo is not None else a[jn] + z

    def carimbo(s, cx, cy, ang, raio, func, alvo, cobalvo=None):
        """func(u, v) -> altura, em coordenadas locais giradas. Fica o mais alto."""
        jn = s.janela(cx, cy, raio)
        x = s.X[jn] - cx; y = s.Y[jn] - cy
        ca, sa = math.cos(ang), math.sin(ang)
        u = x * ca + y * sa; v = -x * sa + y * ca
        z = func(u, v)
        alvo[jn] = np.maximum(alvo[jn], z)
        if cobalvo is not None:
            cobalvo[jn] = np.maximum(cobalvo[jn], (z > 0.02).astype(np.float32))

    # ---- acabamento
    def normais(s, tam, alisa=0.75):
        """Inclinação da superfície em cada ponto, no tamanho final (largura, altura)."""
        h = cv2.GaussianBlur(s.alt.astype(np.float32), (0, 0), alisa * max(1.0, ESCALA * 0.8))
        gx = cv2.Scharr(h, cv2.CV_32F, 1, 0) / 32.0 * s.k
        gy = -cv2.Scharr(h, cv2.CV_32F, 0, 1) / 32.0 * s.k
        n = 1.0 / np.sqrt(1 + gx * gx + gy * gy)
        nx = cv2.resize(-gx * n, tam, interpolation=cv2.INTER_AREA)
        ny = cv2.resize(-gy * n, tam, interpolation=cv2.INTER_AREA)
        return nx, ny


# ---------------------------------------------------------------- caminhos
def octogono(a, b, tx, ty):
    return [(-tx, b), (tx, b), (a, ty), (a, -ty), (tx, -b), (-tx, -b), (-a, -ty), (-a, ty)]


def regular(n, r, giro=0.0, ex=1.0, ey=1.0):
    return [(r * ex * math.cos(giro + 2 * math.pi * i / n), r * ey * math.sin(giro + 2 * math.pi * i / n)) for i in range(n)]


def reamostra(pts, passo, fechado=True):
    """Pontos a cada `passo` mm. Devolve pontos, tangentes e a distância percorrida."""
    p = np.asarray(pts, np.float64)
    if fechado:
        p = np.vstack([p, p[:1]])
    seg = np.hypot(*np.diff(p, axis=0).T)
    ac = np.concatenate([[0], np.cumsum(seg)])
    n = max(2, int(round(ac[-1] / passo)))
    t = np.linspace(0, ac[-1], n, endpoint=not fechado)
    q = np.stack([np.interp(t, ac, p[:, 0]), np.interp(t, ac, p[:, 1])], 1)
    i = np.clip(np.searchsorted(ac, t, side="right") - 1, 0, len(seg) - 1)
    d = np.diff(p, axis=0)[i]
    d /= np.maximum(1e-9, np.hypot(d[:, 0], d[:, 1]))[:, None]
    return q, d, t


def dentro(pts, d):
    """Contorno convexo encolhido em `d` mm (meia-esquadria)."""
    n = len(pts); out = []
    cx = sum(p[0] for p in pts) / n; cy = sum(p[1] for p in pts) / n
    lin = []
    for i in range(n):
        ax, ay = pts[i]; bx, by = pts[(i + 1) % n]
        nx, ny = by - ay, ax - bx
        L = math.hypot(nx, ny); nx /= L; ny /= L
        if (cx - ax) * nx + (cy - ay) * ny < 0:
            nx, ny = -nx, -ny
        lin.append((nx, ny, nx * ax + ny * ay + d))
    for i in range(n):
        a, b, c = lin[i - 1]; e, f, g = lin[i]
        D = a * f - b * e
        out.append(((c * f - b * g) / D, (a * g - c * e) / D))
    return out


def elipse(rx, ry, n=256, cx=0.0, cy=0.0, a0=0.0, a1=2 * math.pi):
    t = np.linspace(a0, a1, n, endpoint=False)
    return np.stack([cx + rx * np.cos(t), cy + ry * np.sin(t)], 1)


def bezier(p0, p1, p2, p3, n=24):
    t = np.linspace(0, 1, n)[:, None]
    p0, p1, p2, p3 = (np.asarray(p, float) for p in (p0, p1, p2, p3))
    return (1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t * t * p2 + t ** 3 * p3


def catmull(pts, n=12, fechado=True):
    p = np.asarray(pts, float); m = len(p); out = []
    rng = range(m if fechado else m - 1)
    for i in rng:
        a = p[(i - 1) % m] if fechado or i > 0 else p[i]
        b = p[i]; c = p[(i + 1) % m]
        d = p[(i + 2) % m] if fechado or i + 2 < m else c
        for j in range(n):
            t = j / n
            out.append(0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t ** 3))
    if not fechado:
        out.append(p[-1])
    return np.array(out)


# ---------------------------------------------------------------- enfeites
def corda(c, pts, r, passo=None, torcao=1.0, alvo=None):
    """Borda de corda torcida ao longo de um contorno fechado."""
    passo = passo or r * 2.1
    q, d, t = reamostra(pts, 0.35)
    n = max(8, int(round(t[-1] / passo)))
    passo = t[-1] / n
    a = np.zeros_like(c.alt) if alvo is None else alvo
    for i in range(n):
        s0 = i * passo
        k = int(s0 / 0.35) % len(q)
        x, y = q[k]; ang = math.atan2(d[k][1], d[k][0]) + 0.72 * torcao
        L = r * 1.28; w = r * 0.74

        def gomo(u, v, L=L, w=w):
            e = (u / L) ** 2 + (v / w) ** 2
            return np.sqrt(np.maximum(0, 1 - e)) * r
        c.carimbo(x, y, ang, L + 1, gomo, a)
    return a


def perolas(c, pts, r, passo=None, alvo=None, h=None):
    passo = passo or r * 2.3
    L = reamostra(pts, 0.5)[2][-1]
    n = max(3, int(round(L / passo)))
    q, _, _ = reamostra(pts, L / n)
    a = np.zeros_like(c.alt) if alvo is None else alvo
    for x, y in q:
        c.conta(x, y, r, h, a)
    return a


def moeda(c, pts, larg, passo, comp, h, gota=True):
    """Serrilha de moeda: entalhes em gota atravessando o aro. `pts` = meio do aro."""
    L = reamostra(pts, 0.5)[2][-1]
    n = max(6, int(round(L / passo)))
    q, d, _ = reamostra(pts, L / n)
    a = np.zeros_like(c.alt)
    for (x, y), t in zip(q, d):
        ang = math.atan2(t[1], t[0]) + math.pi / 2

        def f(u, v):
            k = np.clip((u + comp / 2) / comp, 0, 1)
            w = larg * ((0.45 + 0.55 * k) if gota else 1.0) / 2
            e = (np.maximum(0, np.abs(u) - comp / 2 + w) / w) ** 2 + (v / w) ** 2
            return np.sqrt(np.maximum(0, 1 - e)) * h
        c.carimbo(x, y, ang, comp / 2 + 1.5, f, a)
    return a


def folha(u, v, L, W, h):
    """Folha de louro: duas curvas, nervura no meio e as metades inclinadas."""
    t = np.clip((u + L / 2) / L, 0, 1)
    w = W * np.maximum(0, np.sin(np.pi * np.clip(t, 0, 1) ** 0.82)) ** 0.9 * 0.5 + 1e-4
    e = np.abs(v) / w
    den = (np.abs(u) < L / 2) & (e < 1)
    veia = 1.0 - 0.42 * np.exp(-(v / (0.085 * W)) ** 2)
    z = h * np.sqrt(np.maximum(0, 1 - e ** 2.2)) * veia * (0.72 + 0.28 * np.sin(np.pi * t))
    return np.where(den, z, 0)


def louro(c, cx, cy, rx, ry, a0, a1, n, L, W, h, alvo, abre=0.62):
    """Ramo de louro em arco: pares de folhas e uma no fim, sobre um galho."""
    t = np.linspace(a0, a1, 60)
    galho = np.stack([cx + rx * np.cos(t), cy + ry * np.sin(t)], 1)
    a, cc = c.traco(galho, np.linspace(W * 0.16, W * 0.07, 60), -0.9)
    np.maximum(alvo, a, out=alvo)
    sg = 1 if a1 > a0 else -1
    for i in range(n):
        k = i / (n - 1)
        ang = a0 + (a1 - a0) * (0.03 + 0.95 * k)
        x = cx + rx * math.cos(ang); y = cy + ry * math.sin(ang)
        tx = -rx * math.sin(ang) * sg; ty = ry * math.cos(ang) * sg
        dir_ = math.atan2(ty, tx)
        esc = 1.0 - 0.28 * k
        lados = (-1, 1) if i < n - 1 else (0,)
        for lado in lados:
            da = dir_ + lado * abre
            l = L * esc; w = W * esc
            px = x + math.cos(da) * l * 0.46; py = y + math.sin(da) * l * 0.46
            c.carimbo(px, py, da, l * 0.6, lambda u, v, l=l, w=w: folha(u, v, l, w, h * (0.92 + 0.08 * (lado > 0))), alvo)


def voluta(cx, cy, r, ang, mao, voltas=1.55, n=70, fim=0.16):
    """Espiral que entra num círculo: pontos da borda para dentro."""
    t = np.linspace(0, 1, n)
    rr = r * (1 - (1 - fim) * t ** 0.86)
    a = ang + mao * voltas * 2 * np.pi * t
    return np.stack([cx + rr * np.cos(a), cy + rr * np.sin(a)], 1)


def arabesco(c, regiao, rmax, rmin, h, semente=1, simetria=True, folga=0.5):
    """Folhagem de cinzel: círculos que se encostam dentro da região, cada um com a sua voluta e as
    folhas do lado de fora. `regiao` = distância em mm. Devolve altura e cobertura."""
    rng = np.random.default_rng(semente)
    fk = 2.0
    esc = fk / c.k
    d = cv2.resize(regiao, None, fx=esc, fy=esc, interpolation=cv2.INTER_AREA).astype(np.float32)
    H, W = d.shape
    X = (np.arange(W) + 0.5) / fk - c.w / 2
    Y = c.h / 2 - (np.arange(H) + 0.5) / fk
    X, Y = np.meshgrid(X, Y)
    livre = d.copy() - folga
    if simetria:
        livre = np.where(X < 0, -1, livre)
        livre = np.minimum(livre, X + rmax * 0.0 + 0.2)
    alvo = (np.zeros_like(c.alt), np.zeros_like(c.alt))
    circ = []
    for _ in range(900):
        m = float(livre.max())
        if m < rmin:
            break
        r = min(m, rmax) * (1.0 if m < rmax else rng.uniform(0.82, 1.0))
        cand = np.argwhere(livre >= r * 0.985)
        # Encosta nos vizinhos: fica o ponto mais perto de já ter dono.
        if len(cand) > 1:
            v = livre[cand[:, 0], cand[:, 1]]
            i, j = cand[int(np.argmin(v + rng.random(len(v)) * 0.05))]
        else:
            i, j = cand[0]
        x = X[i, j]; y = Y[i, j]
        circ.append((x, y, r))
        q = np.hypot(X - x, Y - y) - r
        livre = np.minimum(livre, q)
    for n, (x, y, r) in enumerate(circ):
        mao = 1 if (n + int(r * 7)) % 2 == 0 else -1
        # A voluta nasce virada para o vizinho maior mais próximo.
        ang = rng.uniform(0, 2 * np.pi)
        viz = [(math.hypot(x - a, y - b) - r - s, a, b) for (a, b, s) in circ if (a, b, s) != (x, y, r) and s >= r * 0.8]
        if viz:
            _, a, b = min(viz)
            ang = math.atan2(b - y, a - x)
        for lado in ((1, -1) if simetria else (1,)):
            p = voluta(x, y, r * 0.84, ang, mao, voltas=1.45 if r > 6 else 1.1)
            w = np.linspace(r * 0.15, r * 0.075, len(p))
            w[:6] *= np.linspace(0.35, 1, 6)
            p = p.copy(); p[:, 0] *= lado
            c.traco(p, w, -1.05 * h, 0, alvo)
            fx, fy = p[-1]
            c.traco([(fx, fy), (fx + 1e-3, fy)], [r * 0.17, r * 0.17], -1.0 * h, 0, alvo)
            # Folhas: gomos que saem da curva para fora.
            k = 9 if r > 7 else (7 if r > 4 else 5)
            for f in range(k):
                t = 0.06 + 0.50 * f / k
                i0 = int(t * (len(p) - 1))
                px, py = p[i0]
                tx, ty = p[min(i0 + 2, len(p) - 1)] - p[i0]
                L = math.hypot(tx, ty) + 1e-9
                tx /= L; ty /= L
                ox, oy = px - x * lado, py - y
                lo = math.hypot(ox, oy) + 1e-9
                ox /= lo; oy /= lo
                l = r * (0.36 - 0.17 * f / k)
                a1 = np.array([px, py]); a2 = a1 + np.array([ox * 0.55 - tx * 0.55, oy * 0.55 - ty * 0.55]) * l
                a3 = a2 + np.array([ox * 0.12 - tx * 0.75, oy * 0.12 - ty * 0.75]) * l
                c.traco([a1, a2, a3], [r * 0.065, r * 0.095, r * 0.02], -1.0 * h, 0, alvo)
    return alvo


def raios(c, cx, cy, n, r0, r1, h, giro=0.0):
    """Sol facetado: cunhas que sobem até uma crista no meio."""
    a = np.arctan2(c.Y - cy, c.X - cx) + giro
    t = (a / (2 * np.pi) * n) % 1.0
    crista = 1.0 - np.abs(t * 2 - 1)
    return h * crista


def malha_grade(c, passo, fio, h):
    """Alambrado da grade: fios em losango, um passando por cima do outro."""
    u = (c.X + c.Y) / passo; v = (c.X - c.Y) / passo
    a = np.zeros_like(c.alt)
    for q, o in ((u, v), (v, u)):
        d = np.abs(q - np.round(q)) * passo / math.sqrt(2)
        onda = 0.5 + 0.5 * np.cos(np.pi * (o - 0.0) + np.pi * np.round(q))
        z = np.sqrt(np.maximum(0, 1 - (d / fio) ** 2)) * h * (0.55 + 0.45 * onda)
        a = np.maximum(a, z)
    return a


def telhas_hex(c, r, junta, h, giro=0.0):
    """Hexágonos encostados com uma junta entre eles (distância até a borda de cada um)."""
    ca, sa = math.cos(giro), math.sin(giro)
    x = c.X * ca + c.Y * sa; y = -c.X * sa + c.Y * ca
    q = (math.sqrt(3) / 3 * x - y / 3) / r
    t = (2 * y / 3) / r
    s_ = -q - t
    rq, rt, rs = np.round(q), np.round(t), np.round(s_)
    dq, dt, ds = np.abs(rq - q), np.abs(rt - t), np.abs(rs - s_)
    m1 = (dq > dt) & (dq > ds)
    rq = np.where(m1, -rt - rs, rq)
    rt = np.where(~m1 & (dt > ds), -rq - rs, rt)
    cx = r * math.sqrt(3) * (rq + rt / 2); cy = r * 1.5 * rt
    px = np.abs(x - cx); py = np.abs(y - cy)
    d = r * math.sqrt(3) / 2 - np.maximum(px, px * 0.5 + py * math.sqrt(3) / 2)
    return h * boleado((d - junta / 2) / max(0.3, junta)), d


def cacos_hex(c, r, tilt, semente=9):
    """Cada hexágono um pouco torto, como peça assentada à mão: cada um pega a luz de um jeito."""
    q = (math.sqrt(3) / 3 * c.X - c.Y / 3) / r; t = (2 * c.Y / 3) / r; s_ = -q - t
    rq, rt, rs = np.round(q), np.round(t), np.round(s_)
    dq, dt, ds = np.abs(rq - q), np.abs(rt - t), np.abs(rs - s_)
    m1 = (dq > dt) & (dq > ds)
    rq = np.where(m1, -rt - rs, rq); rt = np.where(~m1 & (dt > ds), -rq - rs, rt)
    cx = r * math.sqrt(3) * (rq + rt / 2); cy = r * 1.5 * rt
    h1 = np.modf(np.abs(np.sin(rq * 127.1 + rt * 311.7 + semente) * 43758.5453))[0] * 2 - 1
    h2 = np.modf(np.abs(np.sin(rq * 269.5 + rt * 183.3 + semente) * 24634.6345))[0] * 2 - 1
    return ((c.X - cx) * h1 + (c.Y - cy) * h2) * tilt


def martelado(c, passo, h, semente=3):
    """Fundo batido a martelo: covinhas vizinhas de tamanhos diferentes."""
    rng = np.random.default_rng(semente)
    n = int(c.w * c.h / (passo * passo))
    pw, ph = c.pw // 3, c.ph // 3
    img = np.ones((ph, pw), np.uint8)
    px = (rng.random(n) * pw).astype(int); py = (rng.random(n) * ph).astype(int)
    img[py, px] = 0
    d = cv2.distanceTransform(img, cv2.DIST_L2, cv2.DIST_MASK_PRECISE) * 3 / c.k
    d = cv2.resize(d, (c.pw, c.ph), interpolation=cv2.INTER_CUBIC)
    return h * np.clip((d / (passo * 0.55)) ** 2, 0, 1.4)


def jateado(c, h=0.05, grao=0.45, semente=5):
    """Grão fino do metal jateado com areia."""
    rng = np.random.default_rng(semente)
    n = rng.standard_normal((c.ph, c.pw)).astype(np.float32)
    n = cv2.GaussianBlur(n, (0, 0), max(0.5, grao * c.k * 0.5))
    return n / max(1e-6, float(n.std())) * h


# ---------------------------------------------------------------- letras
def fonte(nome, tam, peso=None, largura=None):
    for p in (OFICINA, FONTES_JOGO):
        a = os.path.join(p, nome)
        if os.path.exists(a):
            f = ImageFont.truetype(a, tam)
            if peso or largura:
                try:
                    eixos = f.get_variation_axes()
                    v = []
                    for e in eixos:
                        nm = e["name"].decode() if isinstance(e["name"], bytes) else str(e["name"])
                        v.append(peso if "eight" in nm and peso else (largura if "idth" in nm and largura else e["default"]))
                    f.set_variation_by_axes(v)
                except OSError:
                    pass
            return f
    raise FileNotFoundError(nome)


def tira(texto, nome, px=220, espaco=0.0, peso=None, largura=None):
    """O texto deitado numa imagem apertada, em tons de cinza. `espaco` em frações do corpo."""
    f = fonte(nome, px, peso, largura)
    x = px * 0.2
    pos = []
    for ch in texto:
        pos.append(x)
        x += f.getlength(ch) + espaco * px
    im = Image.new("L", (int(x + px * 0.3), int(px * 1.7)), 0)
    d = ImageDraw.Draw(im)
    for ch, p in zip(texto, pos):
        d.text((p, px * 0.25), ch, font=f, fill=255)
    a = np.asarray(im)
    ys = np.where(a.max(1) > 8)[0]; xs = np.where(a.max(0) > 8)[0]
    return a[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1]


def letras(c, texto, nome, cx, cy, alt, larg=None, espaco=0.0, arco=None, peso=None, largura=None, fator=2):
    """Distância em mm até a borda das letras. `alt` = altura das maiúsculas; com `arco` = raio, o
    texto acompanha um círculo centrado em (cx, cy): positivo em cima, negativo embaixo."""
    t = tira(texto, nome, 260, espaco, peso, largura)
    h, w = t.shape
    lw = alt * w / h if larg is None else min(larg, alt * w / h)
    W, H = c.pw * fator, c.ph * fator
    x = (np.arange(W, dtype=np.float32) + 0.5) / (c.k * fator) - c.w / 2
    y = c.h / 2 - (np.arange(H, dtype=np.float32) + 0.5) / (c.k * fator)
    X, Y = np.meshgrid(x, y)
    if arco is None:
        u = (X - cx) / lw + 0.5
        v = 0.5 - (Y - cy) / alt
    else:
        R = abs(arco)
        r = np.hypot(X - cx, Y - cy)
        if arco > 0:
            a = np.arctan2(X - cx, Y - cy)
            u = a * R / lw + 0.5
            v = 0.5 - (r - R) / alt
        else:
            a = np.arctan2(X - cx, -(Y - cy))
            u = a * R / lw + 0.5
            v = 0.5 + (r - R) / alt
    m = cv2.remap(t, (u * w - 0.5).astype(np.float32), (v * h - 0.5).astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT, borderValue=0)
    return c.dist(m, 0.55)


# ---------------------------------------------------------------- terra
_TERRA = None


def terra():
    """Continentes (Natural Earth 1:110 milhões, domínio público) num mapa plano."""
    global _TERRA
    if _TERRA is None:
        import json
        j = json.load(open(os.path.join(OFICINA, "land.geojson")))
        W, H = 4096, 2048
        m = np.zeros((H, W), np.uint8)
        for f in j["features"]:
            g = f["geometry"]
            ps = [g["coordinates"]] if g["type"] == "Polygon" else g["coordinates"]
            for p in ps:
                q = np.array(p[0], float)
                xy = np.stack([(q[:, 0] + 180) / 360 * W, (90 - q[:, 1]) / 180 * H], 1)
                cv2.fillPoly(m, [np.round(xy * 16).astype(np.int32)], 255, cv2.LINE_AA, 4)
        _TERRA = m
    return _TERRA


def globo(c, cx, cy, r, lon, lat, h_mar=0.0, h_terra=0.9, bojo=0.22, linhas=True, fio=0.35):
    """Globo em relevo: bojo, continentes e a grade de paralelos e meridianos."""
    m = terra()
    x = (c.X - cx) / r; y = (c.Y - cy) / r
    q = x * x + y * y
    z = np.sqrt(np.maximum(0, 1 - q))
    la = math.radians(lat); lo = math.radians(lon)
    yy = y * math.cos(la) + z * math.sin(la)
    zz = -y * math.sin(la) + z * math.cos(la)
    LA = np.arcsin(np.clip(yy, -1, 1)); LO = np.arctan2(x, zz) + lo
    u = ((LO / (2 * np.pi) + 0.5) % 1.0) * m.shape[1]; v = (0.5 - LA / np.pi) * m.shape[0]
    t = cv2.remap(m, u.astype(np.float32), v.astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_WRAP)
    d = c.circulo(r, cx, cy)
    t = np.where(d > 0.4, t, 0).astype(np.uint8)
    dt = c.dist(t, 0.8)
    a = bojo * r * z + h_terra * boleado(dt / 1.1)
    if linhas:
        g = np.zeros_like(a)
        for passo, ang in ((np.pi / 6, LO), (np.pi / 6, LA)):
            e = np.abs(((ang / passo + 0.5) % 1.0) - 0.5) * passo
            esc = r * (np.cos(LA) * np.maximum(0.12, zz / np.maximum(0.05, np.cos(LA))) if ang is LO else np.maximum(0.12, z))
            g = np.maximum(g, np.clip(1 - (e * esc / fio) ** 2, 0, 1))
        a += np.where(dt < 0.1, g * 0.5, 0)
    return np.where(d > 0, a, 0), dt, d
