"""Desenhos com personagem próprio: eclipse, cume, maré, presa, barra, xerife, colar, liga e real."""
import math
import numpy as np
import cv2
import forja as f
from forja import Campo
import pecas as p
from pecas import LARGA, ROMANA, CHEIA
import couro
from casas import marca, nomes, monta, lado, barra_nome, globo_lado, escudo_pts


def solda(c, d, a=1.2):
    """Refaz a distância depois de juntar formas."""
    return c.dist((np.clip(d * c.k * 0.5 + 0.5, 0, 1) * 255).astype(np.uint8), a)


# ---------------------------------------------------------------- eclipse
def eclipse():
    """Sol tapado: disco de ônix, coroa de filamentos, anel de diamantes e lâminas dos dois lados."""
    c = Campo(314, 232)
    lam = []
    for i, (x1, y0, y1, e) in enumerate(((152, 9, 34, 0), (141, 30, 57, 0), (122, 51, 78, 0))):
        for sx in (-1, 1):
            for sy in (1, -1):
                pts = [(sx * 40, sy * (y0 - 9)), (sx * (x1 - 30), sy * (y0 - 9)), (sx * x1, sy * (y0 + 3)), (sx * (x1 - 15), sy * y1), (sx * 40, sy * (y1 + 6))]
                lam.append((c.poligono(pts), i, sx, sy))
    disco = c.circulo(106, 0, 0)
    dl = np.max(np.stack([q[0] for q in lam]), 0)
    d = solda(c, np.maximum(disco, dl), 1.0)
    c.sil = c.cob(d)
    # Lâminas: cada uma com chanfro largo e um friso de ouro.
    for q, i, sx, sy in sorted(lam, key=lambda t: t[1]):
        k = c.cob(q)
        z = 1.4 + 1.5 * (2 - i) + 2.6 * f.reto(q / 7.0) + 0.018 * (150 - np.abs(c.X))
        c.alt = c.alt * (1 - k) + z * k
        c.pinta(q, m2=1.0, fosco=0.10)
        fr = np.minimum(q - 0.0, 1.9 - q)
        c.pinta(fr, m2=0.0, fosco=0.0); c.soma(fr, 0.5, 0.7, "redondo")
        est = np.abs(((np.abs(c.X) * 0.55 + np.abs(c.Y) * 0.15) % 3.2) - 1.6) / 1.6
        c.alt -= 0.45 * np.clip((est - 0.6) / 0.4, 0, 1) * c.cob(q - 9.0)
    # Coroa: filamentos finos de comprimentos diferentes.
    r = np.hypot(c.X, c.Y); t = np.arctan2(c.Y, c.X)
    p.assenta(c, disco, 5.0, 2.0, z=2.0, m2=1.0)
    ca = disco - 3.4
    c.soma(ca, -1.2, 0.8, "suave")
    c.pinta(ca, esm=1.0, m2=0.0)
    n = 150
    i = np.round(t / (2 * np.pi) * n)
    comp = 0.5 + 0.5 * np.modf(np.abs(np.sin(i * 12.9898 + 3.1) * 43758.5453))[0]
    comp = 0.45 + 0.55 * comp * (0.72 + 0.28 * np.cos(4 * i / n * 2 * np.pi))
    u = np.abs(t / (2 * np.pi) * n - i) * 2
    l = 76 + comp * 25
    w = np.clip((l - r) / 24.0, 0, 1) ** 0.6 * 0.86
    fl = np.where((r > 74) & (r < 102.3), np.clip((w - u) * r * np.pi / n * c.k + 0.3, 0, 1), 0)
    c.alt += fl * 1.5 * np.sqrt(np.maximum(0, 1 - (u / np.maximum(w, 1e-3)) ** 2))
    c.esm *= 1 - fl; c.m2 *= 1 - fl
    # Anel de diamantes: a fileira cresce até a pedra grande e diminui.
    an = c.circulo(79, 0, 0)
    p.assenta(c, an, 3.4, 1.4, z=5.2)
    for a, rr in [(58, 7.4)] + [(58 + s * (11.0 + 6.35 * j), max(1.6, 3.6 - 0.17 * j)) for s in (1, -1) for j in range(0, 13)]:
        y = 73.2 * math.sin(math.radians(a))
        if y > 27.0 + rr * 1.2:
            p.engaste(c, 73.2 * math.cos(math.radians(a)), y, rr, 0)
    dm = c.circulo(67.5, 0, 0)
    p.rebaixa(c, dm, 1.6, 0.8)
    c.alt += 3.2 * np.sqrt(np.maximum(0, 1 - (r / 78) ** 2)) * c.cob(dm)
    for tx, ar in (("WORLD", 50.0), ("CHAMPION", -50.0)):
        p.grava_letras(c, p.letras(c, tx, LARGA, 0, 0, 9.0, 96, 0.20, ar, 0.28), 1.5, 0.8)
    # Lâmina do meio com a marca.
    bd = c.convexo([(-118, 15), (-97, 27), (97, 27), (118, 15), (118, -15), (97, -27), (-97, -27), (-118, -15)])
    p.assenta(c, bd, 13.2, 2.4, z=0.0, m2=1.0, fosco=0.05)
    fr = np.minimum(bd - 2.6, 4.9 - bd)
    c.soma(fr, 0.7, 0.8, "redondo"); c.pinta(fr, m2=0.0, fosco=0.0)
    mi = bd - 6.4
    p.rebaixa(c, mi, 1.3, 0.8)
    # Esmalte com o segundo metal é janela de bandeira: aqui é só fundo para a marca.
    c.pinta(mi, m2=0.0)
    for sx in (-1, 1):
        p.engaste(c, sx * 106.5, 0, 4.6, 0)
    la = lado("hexagono", 47, "moeda", ex=1.03)
    barra_nome(la, 47, alt=25)
    # Seis pedras nos cantos: uma muda de cor a cada defesa.
    for i, a in enumerate((60, 0, -60, -120, 180, 120)):
        t = math.radians(a)
        p.engaste(la, 42.5 * 1.03 * math.cos(t), 42.5 * 1.10 * math.sin(t), 3.5, 1)
    lb = lado("hexagono", 47, "moeda", ex=1.03)
    rr = np.hypot(lb.X, lb.Y); q = lb.circulo(27)
    p.assenta(lb, q, 2.0, 1.2); p.rebaixa(lb, lb.circulo(23.5, 2.5, 2.0), 1.4, 0.8)
    p.engaste(lb, -17.5, -15.5, 4.2, 0)
    m = [marca(w=178, h=32, z=2.4, b=1.7)] + nomes(3.6, 68, 11, -7.2, 5.6, 58)
    return monta(c, la, lb, 234, m, 262, lavor="contorno", hb=(45, 40), ponta="metal", colunas=7)


# ---------------------------------------------------------------- cume
def cume():
    """Três picos facetados na crista do escudo, sol atrás e a faixa da casa no sopé."""
    c = Campo(276, 252)
    sky = [(-118, 34), (-84, 84), (-62, 66), (-30, 112), (0, 124), (30, 112), (62, 66), (84, 84), (118, 34)]
    corpo = [(-118, 34)] + sky[1:-1] + [(118, 34), (104, -44), (66, -92), (0, -122), (-66, -92), (-104, -44)]
    d = c.poligono(corpo)
    c.sil = c.cob(d)
    c.soma(d, 4.4, 1.8, "redondo")
    c.soma(d - 4.0, 1.0, 0.8, "redondo"); c.pinta(np.minimum(d - 4.0, 8.0 - d), m2=1.0)
    campo = d - 9.0
    p.rebaixa(c, campo, 2.2, 1.0)
    # Raios do sol.
    sx0, sy0 = 0.0, 46.0
    a = np.arctan2(c.X - sx0, c.Y - sy0); q = np.hypot(c.X - sx0, c.Y - sy0)
    n = 30
    t_ = np.abs(((a / (2 * np.pi) * n) % 1.0) - 0.5) * 2
    k = c.cob(np.minimum(campo - 1.0, (0.55 - t_) * q * np.pi / n)) * (c.Y > 0)
    c.alt += 1.1 * k * np.clip(1 - t_ / 0.55, 0, 1) ** 0.5
    c.esm *= 1 - k
    p.assenta(c, np.minimum(c.circulo(33, sx0, sy0 + 8), 99), 2.0, 1.4)
    c.soma(c.circulo(28, sx0, sy0 + 8), -0.8, 0.7, "suave")
    p.engaste(c, sx0, sy0 + 27, 8.2, 0)
    # Picos: planos inclinados, cada um com a sua crista. Neve = metal claro polido.
    def pico(px, py, larg, base, h, cris):
        esq = (px - larg, base); dir_ = (px + larg * 0.92, base)
        dd = c.poligono([esq, (px - larg * 0.52, base + (py - base) * 0.44), (px - larg * 0.40, base + (py - base) * 0.50), (px, py), (px + larg * 0.30, base + (py - base) * 0.64), (px + larg * 0.46, base + (py - base) * 0.50), dir_])
        v = np.clip((py - c.Y) / (py - base), 0, 1)
        quebra = px + cris * (py - c.Y) + 5.0 * np.abs((((py - c.Y) / 15.0) % 2.0) - 1.0) * (1 if cris >= 0 else -1)
        ld = c.X - quebra
        z = h * (1 - 0.35 * v) - np.where(ld > 0, 0.16, 0.10) * np.abs(ld)
        # Facetas menores.
        for j, (ax, ay, w) in enumerate(((0.9, 0.5, 21.0), (-0.7, 0.8, 27.0))):
            g = ((c.X * ax + c.Y * ay + j * 7 + px) / w) % 1.0
            z += 0.75 * np.abs(g - 0.5) * 2 - 0.4
        k = c.cob(np.minimum(dd, campo + 3.0))
        c.alt = c.alt * (1 - k) + np.maximum(2.8, 2.8 + z) * k * f.redondo(np.minimum(dd + 0.5, 99) / 1.4) + (1 - f.redondo((dd + 0.5) / 1.4)) * c.alt * k
        neve = np.minimum(dd, c.Y - (py - (py - base) * 0.40) + 6.0 * (np.abs(((c.X - px) / 13.0) % 1.0 - 0.5) * 2 - 0.5))
        c.esm *= 1 - k; c.velho = c.velho * (1 - k) + 0.20 * k; c.fosco = c.fosco * (1 - k) + 0.42 * k; c.m2 = c.m2 * (1 - k) + 1.0 * k
        kn = c.cob(np.minimum(neve, dd)) * k
        c.alt += 0.8 * f.redondo(np.minimum(neve, dd) / 1.0) * (kn > 0)
        c.fosco *= 1 - kn; c.velho *= 1 - kn
    pico(-66, 60, 54, -30, 6.0, 0.12)
    pico(68, 62, 56, -30, 6.0, -0.14)
    pico(0, 64, 74, -34, 8.5, 0.10)
    # Faixa da marca.
    bd = np.minimum(c.poligono([(-122, 2), (122, 2), (112, -50), (-112, -50)]), 99)
    bd = np.minimum(c.circulo(520, 0, -518 + 6), np.minimum(bd + 0.0, c.circulo(520, 0, 468)))
    p.assenta(c, bd, 11.5, 2.0, z=0.0)
    c.sil = np.maximum(c.sil, c.cob(bd))
    c.soma(bd - 3.0, -1.0, 0.7, "suave")
    c.pinta(np.minimum(bd - 3.1, 6.2 - bd), m2=1.0, fosco=0.2)
    mi = bd - 7.0
    c.soma(bd - 6.2, 1.0, 0.7, "redondo")
    p.rebaixa(c, mi, 1.4, 0.8)
    p.fundo(c, np.minimum(campo, -52.5 - c.Y), "xadrez", 0.9, 0.0, tam=6.0)
    p.fita(c, "CHAMPION", -70, 108, 17, None, CHEIA, 4.6, 0.62, False)
    p.engaste(c, 0, -97, 5.6, 0)
    for x in (-30, 30):
        p.engaste(c, x, -88, 3.2, 0)
    la = lado("escudo", 50, "fio"); barra_nome(la, 50, alt=26, y=4)
    lb = lado("escudo", 50, "fio")
    q = lb.poligono([(-30, -16), (-12, 12), (-6, 6), (6, 26), (16, 8), (20, 12), (32, -16)])
    k = lb.cob(q); lb.alt += k * (2.6 * f.redondo(q / 1.2) + 0.10 * np.where(lb.X > 5 + 0.1 * (26 - lb.Y), -1, 0.4) * np.abs(lb.X - 5)); lb.esm *= 1 - k; lb.m2 = np.maximum(lb.m2, k)
    p.engaste(lb, -14, 22, 4.6, 0)
    m = [marca(w=170, h=37, y=-22, z=2.4, b=1.8)] + nomes(7.6, 66, 11, -3.4, 5.6, 54)
    return monta(c, la, lb, 226, m, 250, lavor="losango", hb=(46, 41), colunas=7)


# ---------------------------------------------------------------- maré
def mare():
    """Lótus de oito pétalas com ondas em escama e duas cristas que abraçam o medalhão."""
    c = Campo(268, 252)
    pts = p.polar(lambda a: 112 + 9 * abs(math.cos(4 * a)) ** 0.7)
    pts[:, 0] *= 1.07
    d = c.poligono(pts, 1.0)
    c.sil = c.cob(d)
    c.soma(d, 4.2, 1.7, "redondo")
    c.soma(d - 3.2, -1.1, 0.7, "suave")
    a = f.perolas(c, p.contorno_de(c, d - 7.0, 0.5), 2.9, 6.6); c.alt += a
    c.soma(d - 10.8, 1.5, 0.9, "redondo")
    campo = d - 14.0
    p.rebaixa(c, campo, 2.4, 1.0)
    p.fundo(c, campo - 0.5, "escama", 1.5, 0.15, tam=15.0)
    r0 = 15.0
    c.esm = c.esm * (1 - c.cob(campo - 0.5))
    # Esmalte só nos sulcos das ondas.
    sulco = np.clip((cv2.GaussianBlur(c.alt, (0, 0), 2.2 * c.k) - c.alt) * 1.6, 0, 1) * c.cob(campo - 0.5)
    c.esm = np.maximum(c.esm, sulco)
    # Cristas: volutas grandes encaixadas.
    A = (np.zeros_like(c.alt), np.zeros_like(c.alt))
    for lado_ in (1, -1):
        for (x, y, r, ang, mao, w) in ((74, 46, 31, -130, -1, 7.5), (92, 10, 21, -120, -1, 5.0), (52, 76, 20, -150, -1, 4.6), (70, -50, 28, 130, 1, 6.6), (42, -76, 18, 150, 1, 4.2), (92, -22, 16, 120, 1, 3.8)):
            q = f.voluta(x, y, r, math.radians(ang), mao, 1.35, 90, 0.10)
            q[:, 0] *= lado_
            ww = np.linspace(w, w * 0.30, len(q)); ww[:14] *= np.linspace(0.30, 1, 14)
            c.traco(q, ww, -0.85, 0, A)
            # Espuma: dedos na crista.
            for j in range(5):
                i0 = 12 + j * 7
                px, py = q[i0]; tx, ty = q[i0 + 2] - q[i0]
                L = math.hypot(tx, ty); tx /= L; ty /= L
                ox, oy = px - x * lado_, py - y; lo = math.hypot(ox, oy); ox /= lo; oy /= lo
                l = r * (0.34 - 0.03 * j)
                b1 = np.array([px, py]) + np.array([ox, oy]) * w * 0.5
                b2 = b1 + np.array([ox * 0.9 + tx * 0.55, oy * 0.9 + ty * 0.55]) * l * 0.6
                b3 = b2 + np.array([ox * 0.1 + tx * 0.9, oy * 0.1 + ty * 0.9]) * l * 0.5
                c.traco([b1, b2, b3], [w * 0.42, w * 0.36, w * 0.10], -0.85, 0, A)
    k = A[1] * c.cob(campo + 2)
    base = cv2.GaussianBlur(c.alt, (0, 0), 3 * c.k)
    c.alt = c.alt * (1 - k) + (base + 0.8 + A[0]) * k
    c.esm *= 1 - k; c.velho *= 1 - k; c.fosco *= 1 - k
    c.m2 = np.maximum(c.m2, 0.0)
    ov = c.circulo(1.0, 0, 0, 92, 50)
    p.assenta(c, ov, 7.0, 2.0, z=3.0)
    c.soma(ov - 2.6, -1.0, 0.6, "suave")
    c.alt += f.corda(c, p.contorno_de(c, ov - 5.2, 0.5), 2.2)
    c.soma(ov - 7.8, 1.0, 0.6, "suave")
    mi = ov - 10.6
    p.rebaixa(c, mi, 1.5, 0.9)
    p.engaste(c, 0, 84, 8.0, 0)
    for x in (-20, 20):
        p.engaste(c, x, 81, 3.6, 0)
    p.fita(c, "WORLD CHAMPION", -74, 138, 17.0, -150, ROMANA, 5.4, 0.60)
    la = lado("lobulos", 46, "perolas"); barra_nome(la, 46, alt=25)
    lb = lado("lobulos", 46, "perolas")
    p.fundo(lb, lb.miolo - 0.6, "escama", 1.3, 0.1, tam=12.0)
    s2 = np.clip((cv2.GaussianBlur(lb.alt, (0, 0), 2.0 * lb.k) - lb.alt) * 1.6, 0, 1) * lb.cob(lb.miolo - 0.6)
    lb.esm = lb.esm * (1 - lb.cob(lb.miolo - 0.6)) + s2
    p.medalhao(lb, 0, 0, 15, 2.4, 2.6, 0.9, 1.0); p.engaste(lb, 0, 0, 8.0, 0)
    m = [marca(w=144, h=54, z=2.4, b=1.9)] + nomes(3.6, 66, 11, -7.2, 5.6, 56)
    return monta(c, la, lb, [196, 298], m, 245, lavor="escama", hb=(47, 41), colunas=5)


# ---------------------------------------------------------------- presa
def _giro(r0, r1, a0, varre, n=18):
    """Eixo de uma garra que sai do disco e dobra no sentido do giro."""
    t = np.linspace(0, 1, n)
    r = r0 + (r1 - r0) * t ** 0.92
    a = math.radians(a0) + math.radians(varre) * t ** 1.5
    return np.stack([r * np.cos(a) * 1.13, r * np.sin(a)], 1)


def presa():
    """Dezesseis garras girando em volta do medalhão, afiadas em duas águas."""
    c = Campo(296, 262)
    G = Campo(296, 262)
    for par, (r1, larg, m2, sobe) in enumerate(((114, 13.0, 0.0, 0.8), (128, 15.0, 1.0, 1.6))):
        for i in range(8):
            a0 = i * 45 + (22.5 if par == 0 else 0) + 4
            k = p.garra(G, _giro(70, r1, a0, 21), larg, 0.95, m2, sobe)
            G.sil = np.maximum(G.sil, k)
    disco = c.circulo(85, 0, 0, 1.13, 1.0)
    dk = c.dist((np.clip(G.sil, 0, 1) * 255).astype(np.uint8), 0.8)
    d = solda(c, np.maximum(disco, dk + 0.6), 1.0)
    c.sil = c.cob(d)
    c.soma(d, 1.4, 1.0, "redondo")
    c.alt = c.alt * (1 - G.sil) + (1.0 + G.alt) * G.sil; c.m2 = G.m2 * G.sil
    p.assenta(c, disco, 7.2, 2.0, z=2.0)
    c.soma(disco - 2.8, -1.2, 0.7, "suave")
    c.alt += f.corda(c, p.contorno_de(c, disco - 6.0, 0.5), 2.9)
    c.soma(disco - 9.2, 1.2, 0.7, "suave")
    mi = disco - 12.4
    p.rebaixa(c, mi, 1.8, 0.9)
    # Arranhões de garra no esmalte do fundo.
    for sg in (1, -1):
        for j in range(3):
            x0 = sg * (46 - j * 11.0)
            q = f.bezier((x0 + sg * 10, sg * 64), (x0 + sg * 2, sg * 55), (x0 - sg * 6, sg * 44), (x0 - sg * 10, sg * 30), 30)
            a, k = c.traco(q, np.interp(np.linspace(0, 1, len(q)), [0, 0.35, 1], [0.2, 2.1, 1.4]), -0.9, 0)
            k = k * c.cob(mi - 1)
    p.grava_letras(c, p.letras(c, "WORLD", CHEIA, 0, 47, 13.0, 76, 0.14, None, 0.1), 2.0, 1.0)
    p.grava_letras(c, p.letras(c, "CHAMPION", CHEIA, 0, -47, 13.0, 94, 0.10, None, 0.1), 2.0, 1.0)
    bd = c.convexo([(-120, 0), (-100, 31), (100, 31), (120, 0), (100, -31), (-100, -31)])
    p.assenta(c, bd, 12.0, 2.2, z=0.0)
    c.sil = np.maximum(c.sil, c.cob(bd))
    c.soma(bd - 3.0, -1.0, 0.7, "suave"); c.pinta(np.minimum(bd - 3.1, 6.0 - bd), m2=1.0, fosco=0.25)
    c.soma(bd - 6.0, 1.0, 0.7, "redondo")
    p.rebaixa(c, bd - 8.0, 1.5, 0.8)
    for sx in (-1, 1):
        p.engaste(c, sx * 109, 0, 4.4, 0)
    for a_ in (64, 90, 116, -64, -90, -116):
        p.engaste(c, 79 * 1.13 * math.cos(math.radians(a_)), 79 * math.sin(math.radians(a_)), 3.9, 0)
    la = lado("losango", 54, "moeda", ex=1.04, ey=0.98); barra_nome(la, 54, alt=22)
    lb = lado("losango", 54, "moeda", ex=1.04, ey=0.98)
    for j in (-1, 0, 1):
        q = f.bezier((j * 11 + 7, 19 - abs(j) * 7), (j * 11 + 3, 8), (j * 11 - 2, -6), (j * 11 - 8, -20 + abs(j) * 6), 24)
        p.garra(lb, q, 4.0, 0.95, 0.0, 0.4)
    m = [marca(w=166, h=42, z=2.4, b=1.8)] + nomes(3.0, 62, 9.6, -6.4, 5.0, 50)
    return monta(c, la, lb, 238, m, 252, lavor="trama", hb=(46, 41), colunas=7)


# ---------------------------------------------------------------- barra
def barra():
    """Chapa pesada de oficina: piso xadrez, parafusos e uma placa larga para marcas compridas."""
    c = Campo(312, 200)
    d = c.convexo(f.octogono(151, 95, 124, 62))
    c.sil = c.cob(d)
    c.soma(d, 5.0, 2.0, "redondo")
    c.soma(d - 4.0, 1.0, 1.0, "redondo"); c.pinta(d - 4.0, m2=1.0, fosco=0.15)
    c.soma(d - 9.0, -2.0, 1.0, "suave")
    c.pinta(d - 9.0, m2=1.0)
    p.fundo(c, d - 9.8, "piso", 1.2, 0.42, tam=9.5); c.fosco = np.maximum(c.fosco, 0.4 * c.cob(d - 9.8))
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.parafuso(c, sx * 124, sy * 66, 7.4, 3.2)
    bd = c.convexo(f.octogono(143, 41, 128, 26))
    p.assenta(c, bd, 9.4, 2.0, z=0.0)
    c.soma(bd - 3.0, -1.1, 0.7, "suave")
    c.pinta(np.minimum(bd - 3.1, 7.0 - bd), m2=1.0, fosco=0.3)
    c.soma(bd - 7.0, 1.1, 0.8, "redondo")
    mi = bd - 9.6
    p.rebaixa(c, mi, 1.5, 0.9)
    for y_, tx in ((64, "WORLD"), (-64, "CHAMPION")):
        b = c.caixa(150, 21, 0, y_, 2.0)
        p.assenta(c, b, 3.8, 1.2, fosco=0.45)
        c.velho = np.maximum(c.velho, 0.25 * c.cob(b - 2))
        p.grava_letras(c, p.letras(c, tx, CHEIA, 0, y_, 12.0, 128, 0.18, None, 0.1), 1.6, 0.9)
    for sx in (-1, 1):
        p.engaste(c, sx * 96, 64, 4.4, 0); p.engaste(c, sx * 96, -64, 4.4, 0)
    la = lado("quadro", 44, "moeda", ex=1.10, ey=0.98); barra_nome(la, 44, alt=27)
    lb = lado("quadro", 44, "moeda", ex=1.10, ey=0.98); globo_lado(lb, 31, -50, 15)
    m = [marca(w=228, h=46, z=2.4, b=1.9)] + nomes(4.0, 74, 11.6, -7.6, 5.8, 62)
    return monta(c, la, lb, 236, m, 262, lavor="trama", hb=(46, 41), colunas=7)


# ---------------------------------------------------------------- xerife
def xerife():
    """Estrela facetada por cima de um anel de corda, com bolinhas nas pontas."""
    c = Campo(262, 252)
    R = 116
    de, z = p.estrela(c, 0, -4, R, 5, 0.50, 11.0)
    an = c.circulo(97, 0, -4)
    bol = np.full_like(de, -1e3)
    tips = [(R * 1.0 * math.cos(math.pi / 2 + i * 2 * math.pi / 5), -4 + R * math.sin(math.pi / 2 + i * 2 * math.pi / 5)) for i in range(5)]
    for x, y in tips:
        bol = np.maximum(bol, c.circulo(8.6, x, y))
    d = solda(c, np.maximum(np.maximum(de, an), bol), 1.0)
    c.sil = c.cob(d)
    k = c.cob(an)
    c.soma(an, 3.4, 1.6, "redondo")
    c.soma(an - 2.6, -1.0, 0.6, "suave")
    c.alt += f.corda(c, f.elipse(91.0, 91.0, 600, 0, -4), 3.0)
    c.soma(an - 9.2, 1.0, 0.6, "suave")
    cp = an - 12.6
    p.rebaixa(c, cp, 2.0, 0.9)
    p.fundo(c, cp - 0.5, "folhagem", 1.1, 0.4, 0.95, semente=3, tam=12.0)
    k = c.cob(de)
    c.alt = c.alt * (1 - k) + (3.2 * f.redondo((de + 0.4) / 1.4) + z) * k
    c.pinta(de, esm=0.0, m2=1.0, fosco=0.0); c.velho *= 1 - k
    fr = np.minimum(de - 0.0, 2.2 - de); c.pinta(fr, m2=0.0)
    for x, y in tips:
        b = c.circulo(8.2, x, y); k = c.cob(b)
        q = np.hypot(c.X - x, c.Y - y) / 8.2
        c.alt = c.alt * (1 - k) + (2.0 + 7.5 * np.sqrt(np.maximum(0, 1 - q * q))) * k
        c.pinta(b, m2=0.0, esm=0.0)
    dm = p.medalhao(c, 0, -4, 50, 8.0, 6.0, 1.5, 1.0, "perolas")
    p.fundo(c, dm - 0.6, "guilhoche", 0.4, 0.0); c.esm = np.maximum(c.esm, c.cob(dm - 0.5))
    p.fita(c, "CHAMPION", -71, 124, 18, -150, ROMANA, 10.0, 0.60)
    la = lado("redonda", 45, "corda"); barra_nome(la, 45, alt=25)
    lb = lado("redonda", 45, "corda")
    e2, z2 = p.estrela(lb, 0, 0, 31, 5, 0.44, 5.0); k = lb.cob(e2); lb.alt += (1.0 + z2) * k; lb.esm *= 1 - k
    m = [marca(w=76, h=54, y=-4, z=2.2, b=1.6)] + nomes(3.6, 66, 11, -7.2, 5.6, 56)
    return monta(c, la, lb, [190, 292], m, 240, lavor="florao", hb=(47, 41), corda=True, colunas=5)


# ---------------------------------------------------------------- colar (boxe)
def _luva(c, x, y, s_):
    """Luva de boxe vista de lado: o volume dos dedos, o polegar solto e o punho com a costura."""
    def eli(cx, cy, ex, ey, r=1.0):
        return c.circulo(r, x + cx * s_, y + cy, ex, ey)
    dedos = np.maximum(c.caixa(13.0, 11.5, x + 1.2 * s_, y + 4.2, 5.2), c.caixa(9.4, 9.0, x + 1.4 * s_, y - 2.0, 2.0))
    k = c.cob(dedos); c.alt = c.alt + 3.0 * f.redondo(dedos / 4.6) * k; c.esm *= 1 - k
    vinco = np.abs(np.hypot(c.X - (x - 6.2 * s_), c.Y - (y + 9.0)) - 8.6)
    c.alt -= 0.9 * np.clip(1 - vinco / 0.55, 0, 1) * c.cob(dedos - 0.8) * (c.Y > y - 1.5)
    pol, kp = c.traco([(x - 2.6 * s_, y - 4.6), (x - 5.6 * s_, y - 0.6), (x - 5.8 * s_, y + 3.6)], [2.0, 2.5, 2.3], -1.0, 0)
    c.alt = c.alt * (1 - kp) + (float(c.alt[c.janela(x, y, 2)].max()) * 0.62 + pol * 0.9) * kp; c.esm *= 1 - kp
    punho = c.caixa(11.4, 4.6, x + 1.4 * s_, y - 9.2, 1.0)
    k = c.cob(punho); c.alt += 2.2 * f.redondo(punho / 1.0) * k; c.esm *= 1 - k
    c.alt -= 0.9 * np.clip(1 - np.abs(c.Y - (y - 9.2)) / 0.45, 0, 1) * c.cob(punho - 0.6)


def colar():
    """Cinturão de boxe: medalhas em volta do disco e a marca da entidade no centro."""
    c = Campo(260, 258)
    n = 16; RR = 104.0; rm = 17.6
    d = c.circulo(104, 0, 0)
    cen = [(RR * math.cos(math.pi / 2 + i * 2 * math.pi / n), RR * math.sin(math.pi / 2 + i * 2 * math.pi / n)) for i in range(n)]
    for x, y in cen:
        d = np.maximum(d, c.circulo(rm + 1.6, x, y))
    d = solda(c, d, 1.0)
    c.sil = c.cob(d)
    c.soma(d, 3.0, 1.5, "redondo")
    c.velho = 0.45 * c.cob(d - 2); c.fosco = 0.5 * c.cob(d - 2)
    for i, (x, y) in enumerate(cen):
        q = c.circulo(rm, x, y)
        p.assenta(c, q, 2.6, 1.2, z=3.0)
        p.rebaixa(c, q - 2.4, 0.9, 0.6, 1.0)
        if i % 2 == 0:
            e, z = p.estrela(c, x, y, 11.5, 5, 0.42, 2.6); k = c.cob(e)
            c.alt += (0.5 + z) * k; c.esm *= 1 - k
        else:
            _luva(c, x, y, 1 if x >= 0 else -1)
    an = c.circulo(88, 0, 0)
    p.assenta(c, an, 5.4, 1.8, z=2.0)
    c.soma(an - 2.6, -1.0, 0.6, "suave")
    c.alt += f.corda(c, f.elipse(82.2, 82.2, 600), 2.7)
    c.soma(an - 8.8, 1.0, 0.6, "suave")
    lt = an - 11.4
    p.rebaixa(c, lt, 1.2, 0.7)
    p.grava_letras(c, p.letras(c, "WORLD CHAMPION", ROMANA, 0, 0, 9.4, 150, 0.14, 67.0, 0.25), 1.6, 0.8)
    p.grava_letras(c, p.letras(c, "PROFESSIONAL BOXING", ROMANA, 0, 0, 9.4, 176, 0.10, -67.0, 0.25), 1.6, 0.8)
    for sg in (-1, 1):
        p.engaste(c, 67 * sg, 0, 4.4, 0)
    dm = p.medalhao(c, 0, 0, 57, 2.4, 3.6, 1.4, 1.0)
    p.fundo(c, dm - 0.6, "guilhoche", 0.45, 0.0); c.esm = np.maximum(c.esm, c.cob(dm - 0.5))
    la = lado("redonda", 46, "perolas"); barra_nome(la, 46, alt=25)
    lb = lado("redonda", 46, "perolas"); globo_lado(lb, 33, -50, 15)
    m = [marca(w=92, h=62, z=2.4, b=1.8)] + nomes(3.6, 66, 11, -7.2, 5.6, 56)
    return monta(c, la, lb, [190, 294], m, 240, lavor="cesto", hb=(50, 44), colunas=5)


# ---------------------------------------------------------------- liga
def liga():
    """Temporada inteira num cinturão: cinco estrelas em cima, frisos retos e a faixa da liga."""
    c = Campo(308, 232)
    d = c.convexo(f.octogono(149, 110, 62, 44))
    c.sil = c.cob(d)
    c.soma(d, 4.8, 1.9, "redondo")
    c.soma(d - 4.4, -1.4, 0.8, "suave")
    c.pinta(np.minimum(d - 4.5, 9.5 - d), m2=1.0, fosco=0.3)
    c.soma(d - 9.5, 2.0, 1.0, "redondo")
    cp = d - 13.5
    p.rebaixa(c, cp, 2.8, 1.0)
    u = np.abs(((c.X / 6.2 + 0.5) % 1.0) - 0.5) * 6.2
    fr = np.minimum(1.5 - u, cp - 1.0); k = c.cob(fr)
    c.alt += 1.3 * f.redondo(fr / 1.1) * (fr > 0); c.esm *= 1 - k; c.velho = np.maximum(c.velho, 0.25 * k)
    for i in range(5):
        x = (i - 2) * 25.0; y = 72 - abs(i - 2) * 2.5
        r = 13.5 - abs(i - 2) * 1.2
        bg = c.circulo(r + 2.2, x, y); p.assenta(c, bg, 1.0, 0.8, z=2.2); c.pinta(bg, esm=1.0)
        e, z = p.estrela(c, x, y, r, 5, 0.42, 3.2); k = c.cob(e)
        c.alt += (1.0 + z) * k; c.pinta(e, esm=0.0)
    bd = c.convexo([(-150, 24), (-132, 44), (132, 44), (150, 24), (150, -24), (132, -44), (-132, -44), (-150, -24)])
    p.assenta(c, bd, 10.0, 2.2, z=0.0); c.sil = np.maximum(c.sil, c.cob(bd))
    c.soma(bd - 3.0, -1.0, 0.7, "suave"); c.pinta(np.minimum(bd - 3.1, 6.6 - bd), m2=1.0, fosco=0.25)
    c.soma(bd - 6.6, 1.0, 0.8, "redondo")
    p.rebaixa(c, bd - 9.2, 1.6, 0.9)
    p.fundo(c, bd - 9.8, "xadrez", 0.45, 0.0, tam=7.0); c.esm = np.maximum(c.esm, c.cob(bd - 9.6))
    b = c.caixa(150, 20, 0, -68, 2.0)
    p.assenta(c, b, 4.4, 1.2, fosco=0.45); c.velho = np.maximum(c.velho, 0.25 * c.cob(b - 2))
    p.grava_letras(c, p.letras(c, "WORLD CHAMPION", LARGA, 0, -68, 8.6, 136, 0.06, None, 0.3), 1.6, 0.9)
    for sx in (-1, 1):
        p.engaste(c, sx * 138.5, 0, 4.2, 0)
        for j in range(3):
            p.engaste(c, sx * (88 + j * 9.0), -68 + j * 7.5, 3.0, 0)
    la = lado("octogono", 47, "fio"); barra_nome(la, 47, alt=26)
    lb = lado("octogono", 47, "fio"); globo_lado(lb, 33, -95, 30)
    m = [marca(w=200, h=56, z=2.6, b=2.0)] + nomes(3.8, 70, 11.5, -7.4, 5.8, 60)
    return monta(c, la, lb, 236, m, 262, lavor="contorno", hb=(46, 41), ponta="metal", colunas=7)


# ---------------------------------------------------------------- real
def real():
    """Disco de prata jateada numa moldura barroca de folhas, com dois pares de olhos de rubi."""
    c = Campo(276, 268)
    A = (np.zeros_like(c.alt), np.zeros_like(c.alt))
    vol = [(66, 78, 25, -70, 1, 7.0), (98, 48, 23, -110, 1, 6.6), (112, 6, 19, -90, -1, 5.4), (98, -46, 23, 110, -1, 6.6), (66, -78, 25, 70, -1, 7.0), (30, 103, 19, -60, 1, 5.4), (30, -103, 19, 60, -1, 5.4)]
    for lado_ in (1, -1):
        for x, y, r, ang, mao, w in vol:
            q = f.voluta(x, y, r, math.radians(ang), mao, 1.35, 90, 0.12); q[:, 0] *= lado_
            ww = np.linspace(w, w * 0.34, len(q)); ww[:16] *= np.linspace(0.35, 1, 16)
            c.traco(q, ww, -0.95, 0, A)
            fx, fy = q[-1]; c.traco([(fx, fy), (fx + 1e-3, fy)], [w * 0.62, w * 0.62], -1.0, 0, A)
            for j in range(7):
                i0 = 8 + j * 6
                px, py = q[i0]; tx, ty = q[i0 + 2] - q[i0]; L = math.hypot(tx, ty); tx /= L; ty /= L
                ox, oy = px - x * lado_, py - y; lo = math.hypot(ox, oy); ox /= lo; oy /= lo
                l = r * (0.62 - 0.05 * j)
                b1 = np.array([px, py]) + np.array([ox, oy]) * w * 0.4
                b2 = b1 + np.array([ox * 0.85 - tx * 0.5, oy * 0.85 - ty * 0.5]) * l * 0.6
                b3 = b2 + np.array([ox * 0.25 - tx * 0.9, oy * 0.25 - ty * 0.9]) * l * 0.55
                c.traco([b1, b2, b3], [w * 0.46, w * 0.44, w * 0.10], -0.95, 0, A)
    # Palmeta no alto e no pé.
    for sg in (1, -1):
        for a_ in np.radians([-56, -36, -18, 0, 18, 36, 56]):
            L = 32 - abs(math.degrees(a_)) * 0.16
            ang = sg * (math.pi / 2) + a_
            b = np.array([0, sg * 92.0])
            e = b + np.array([math.cos(ang), math.sin(ang)]) * L
            c.traco([b, (b + e) / 2, e], [1.6, 4.6, 2.2], -1.0, 0, A)
    solido = cv2.GaussianBlur(A[1], (0, 0), 1.6 * c.k)
    d = solda(c, np.maximum(c.circulo(100, 0, 0), (solido - 0.28) * 8), 1.0)
    c.sil = c.cob(d)
    c.soma(d, 2.2, 1.2, "redondo")
    c.velho = 0.72 * c.cob(d - 1.2); c.fosco = 0.5 * c.cob(d - 1.2)
    k = A[1]
    c.alt = c.alt * (1 - k) + (2.2 + A[0]) * k; c.velho *= 1 - k; c.fosco *= 1 - k
    an = c.circulo(92, 0, 0)
    p.assenta(c, an, 7.0, 2.2, z=2.0)
    c.soma(an - 3.0, -1.2, 0.7, "suave")
    c.alt += f.perolas(c, f.elipse(85.2, 85.2, 600), 3.0, 6.7)
    c.soma(an - 10.4, 1.2, 0.7, "suave")
    lt = an - 12.8
    p.rebaixa(c, lt, 1.2, 0.7)
    p.grava_letras(c, p.letras(c, "WORLD CHAMPION", ROMANA, 0, 0, 8.2, 140, 0.18, 73.4, 0.25), 1.5, 0.8)
    p.grava_letras(c, p.letras(c, "WORLD CHAMPION", ROMANA, 0, 0, 8.2, 140, 0.18, -73.4, 0.25), 1.5, 0.8)
    for sg in (-1, 1):
        for y in (-8, 8):
            p.engaste(c, sg * 72.8, y, 3.2, 1)
    dm = c.circulo(66, 0, 0)
    p.assenta(c, dm, 2.2, 1.2)
    c.soma(dm - 3.0, -1.0, 0.7, "suave")
    c.pinta(dm - 3.2, m2=1.0, esm=0.0)
    p.fundo(c, dm - 3.6, "martelado", 0.20, 0.10, tam=1.9); c.fosco = np.maximum(c.fosco, 0.45 * c.cob(dm - 3.6))
    la = lado("redonda", 45, "perolas"); barra_nome(la, 45, alt=25)
    lb = lado("redonda", 45, "perolas")
    lb.pinta(lb.miolo - 0.6, m2=1.0, esm=0.0)
    p.fundo(lb, lb.miolo - 0.8, "martelado", 0.20, 0.10, tam=1.9); lb.fosco = np.maximum(lb.fosco, 0.45 * lb.cob(lb.miolo - 0.8))
    m = [marca(w=112, h=66, z=2.2, b=1.7, tinta=1), {"peca": "lado_b", "que": "marca", "x": 0, "y": 0, "w": 56, "h": 36, "tinta": 1}] + nomes(3.6, 66, 11, -7.2, 5.6, 56)
    return monta(c, la, lb, 214, m, 240, lavor="liso", hb=(52, 46), colunas=7)


# ---------------------------------------------------------------- corrente
def _estilhaco(c, regiao, n=46, semente=7, h=2.4):
    """Chapa partida por um soco: lascas que irradiam do centro, cada uma com a sua inclinação."""
    rng = np.random.default_rng(semente)
    pts = []
    for anel, (r, m) in enumerate(((16, 7), (40, 11), (68, 15), (100, 19))):
        for i in range(m):
            a = 2 * math.pi * (i + 0.5 * (anel % 2)) / m + rng.normal(0, 0.10)
            q = r * (1 + rng.normal(0, 0.10))
            pts.append((q * math.cos(a) * 1.08, q * math.sin(a)))
    pts = np.array(pts)
    menor = np.full_like(c.alt, 1e9); segundo = np.full_like(c.alt, 1e9); dono = np.zeros(c.alt.shape, np.int32)
    ang = np.arctan2(c.Y, c.X); R = np.hypot(c.X, c.Y)
    for i, (x, y) in enumerate(pts):
        # Métrica esticada no sentido do raio: as lascas ficam compridas.
        aa = math.atan2(y, x); u = (c.X - x) * math.cos(aa) + (c.Y - y) * math.sin(aa); v = -(c.X - x) * math.sin(aa) + (c.Y - y) * math.cos(aa)
        q = np.hypot(u * 0.72, v)
        troca = q < menor
        segundo = np.where(troca, menor, np.minimum(segundo, q))
        dono = np.where(troca, i, dono); menor = np.where(troca, q, menor)
    fresta = (segundo - menor) * 0.5
    tx = rng.normal(0, 0.075, len(pts)); ty = rng.normal(0, 0.075, len(pts)); tz = rng.uniform(0, 1.0, len(pts))
    z = (c.X - pts[dono, 0]) * tx[dono] + (c.Y - pts[dono, 1]) * ty[dono] + tz[dono]
    k = c.cob(regiao)
    dentro = np.clip(fresta / 0.9, 0, 1)
    c.alt += (z * np.clip(fresta / 1.6, 0, 1) + h * f.redondo((fresta - 0.25) / 0.8)) * k
    c.velho = np.maximum(c.velho, (1 - dentro) * 0.9 * k)
    c.esm = np.maximum(c.esm, np.clip(1 - fresta / 0.55, 0, 1) * k)
    c.fosco = np.maximum(c.fosco * (1 - k), 0.30 * k)


def bravura():
    """O desafio do mais duro da casa na edição da loja."""
    return corrente("TOUGHEST", "IN THE CAGE")


def corrente(alto="WORLD", baixo="CHAMPION"):
    """Chapa estilhaçada por dentro e uma corrente soldada na volta."""
    c = Campo(284, 246)
    d0 = c.circulo(104, 0, 0, 1.16, 1.0)
    borda = p.contorno_de(c, d0 - 1.5, 0.5)
    elos, ke = p.corrente(c, borda, 15.0, 2.9, 25.0)
    de = c.dist((np.clip(cv2.GaussianBlur(ke, (0, 0), 0.8 * c.k) * 2.4, 0, 1) * 255).astype(np.uint8), 0.8)
    d = solda(c, np.maximum(d0, de + 0.3), 1.0)
    c.sil = c.cob(d)
    c.soma(d, 2.6, 1.3, "redondo")
    c.velho = 0.75 * c.cob(d - 1.0); c.fosco = 0.5 * c.cob(d - 1.0); c.m2 = c.cob(d)
    c.alt = c.alt * (1 - ke) + (2.4 + elos * 1.1) * ke; c.velho *= 1 - ke; c.fosco *= 1 - ke
    an = d0 - 11.5
    p.assenta(c, an, 6.0, 2.0, z=2.0)
    c.soma(an - 3.0, -1.0, 0.7, "suave"); c.pinta(np.minimum(an - 3.1, 6.2 - an), m2=1.0, fosco=0.3)
    c.soma(an - 6.2, 1.0, 0.8, "redondo")
    cp = an - 9.0
    p.rebaixa(c, cp, 4.4, 1.2, 0.0)
    c.pinta(cp - 0.2, m2=1.0)
    _estilhaco(c, cp - 0.4)
    for tx, y_, l in ((alto, 52.0, 84 + 4.2 * max(0, len(alto) - 5)), (baixo, -52.0, 84 + 4.2 * max(0, len(baixo) - 5))):
        b = np.minimum(c.caixa(l + 16, 19.5, 0, y_, 1.0), cp + 1.5)
        p.assenta(c, b, 4.2, 1.2, fosco=0.5); c.velho = np.maximum(c.velho, 0.30 * c.cob(b - 2))
        p.grava_letras(c, p.letras(c, tx, CHEIA, 0, y_, 11.5, l, 0.12, None, 0.1), 1.6, 0.9)
    bd = c.convexo(f.octogono(134, 33, 116, 15))
    p.assenta(c, bd, 13.0, 2.2, z=0.0); c.sil = np.maximum(c.sil, c.cob(bd))
    c.soma(bd - 3.2, -1.1, 0.7, "suave"); c.pinta(np.minimum(bd - 3.3, 7.0 - bd), m2=1.0, fosco=0.25)
    c.soma(bd - 7.0, 1.1, 0.8, "redondo")
    p.rebaixa(c, bd - 9.4, 1.7, 0.9)
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.parafuso(c, sx * 84, sy * 52, 5.4, 2.4)
    la = lado("octogono", 47, "moeda"); barra_nome(la, 47, alt=25)
    lb = lado("octogono", 47, "moeda")
    b, kb = p.corrente(lb, f.elipse(17, 17, 200), 9.0, 1.9, 15.5)
    lb.alt += b * kb; lb.esm *= 1 - kb
    m = [marca(w=190, h=42, z=2.6, b=2.0)] + nomes(3.6, 68, 11, -7.2, 5.6, 58)
    return monta(c, la, lb, 236, m, 252, lavor="liso", hb=(48, 42), ponta="metal", colunas=7)
