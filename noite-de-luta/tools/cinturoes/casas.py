"""Desenhos originais que vestem as ligas: servem às duas edições e às organizações criadas pelo jogador."""
import math
import numpy as np
import cv2
import forja as f
from forja import Campo
import pecas as p
from pecas import LARGA, ROMANA, CHEIA
import couro


def marca(peca="placa", x=0.0, y=0.0, w=100.0, h=50.0, z=2.2, b=1.8, **mais):
    return dict({"peca": peca, "que": "marca", "x": x, "y": y, "w": w, "h": h, "z": z, "b": b}, **mais)


def nomes(y=3.0, w=70.0, h=11.0, y2=-7.5, h2=5.6, w2=58.0, peca="lado_a"):
    return [{"peca": peca, "que": "nome", "x": 0, "y": y, "w": w, "h": h}, {"peca": peca, "que": "categoria", "x": 0, "y": y2, "w": w2, "h": h2}]


def monta(placa, la, lb, pos, marcas, curva=250.0, **fx):
    pos = pos if isinstance(pos, (list, tuple)) else [pos]
    lados = []
    for i, s0 in enumerate(pos):
        lados += [(-s0, "lado_a" if i == 0 else "lado_b"), (s0, "lado_b")]
    faixa = couro.faixa(placa, [(s0, la) for s0 in pos], **fx)
    return {"placa": placa, "lado_a": la, "lado_b": lb, "lados": lados, "faixa": faixa, "marcas": marcas, "curva": curva}


# ---------------------------------------------------------------- placas de lado
def lado(forma, r=46.0, borda="corda", miolo="esmalte", globo=False, pedras=0, ex=1.0, ey=1.0, tipo=0, k=None):
    """Placa pequena com a mesma família de borda da grande."""
    c = Campo(r * 2 * ex + 6, r * 2 * ey + 6, 7.0)
    if forma == "redonda":
        d = c.circulo(r, 0, 0, ex, ey)
    elif forma == "octogono":
        a = r * math.tan(math.pi / 8)
        d = c.convexo(f.octogono(r * ex, r * ey, a * ex, a * ey))
    elif forma == "hexagono":
        d = c.convexo(f.regular(6, r * 1.02, 0.0, ex, ey * 1.10))
    elif forma == "losango":
        d = c.convexo([(0, r * ey), (r * ex, 0), (0, -r * ey), (-r * ex, 0)])
    elif forma == "escudo":
        d = c.poligono(escudo_pts(r * 0.92 * ex, r * ey))
    elif forma == "quadro":
        d = c.caixa(2 * r * ex, 2 * r * ey, 0, 0, r * 0.28)
    elif forma == "recortado":
        # Retângulo com os cantos mordidos, como as placas clássicas.
        d = c.caixa(2 * r * ex, 2 * r * ey, 0, 0, 3.0)
        for sx in (-1, 1):
            for sy in (-1, 1):
                d = np.minimum(d, -c.circulo(r * 0.24, sx * r * ex, sy * r * ey))
        d = cv2.GaussianBlur(d.astype(np.float32), (0, 0), 0.5 * c.k)
    elif forma == "lobulos":
        pts = p.polar(lambda a: r * (0.93 + 0.07 * abs(math.cos(4 * a)) ** 0.6))
        pts[:, 0] *= ex; pts[:, 1] *= ey
        d = c.poligono(pts)
    else:
        raise KeyError(forma)
    c.sil = c.cob(d)
    c.soma(d, 3.8, 1.5, "redondo")
    L = r * 0.17
    if borda in ("corda", "perolas", "ovos"):
        c.soma(d - 1.6, -0.9, 0.5, "suave")
        p.aro(c, d, 1.6 + L * 0.42, borda, L * 0.34, 1.0)
        c.soma(d - 1.6 - L * 0.84, 0.9, 0.5, "suave")
    elif borda == "moeda":
        p.aro(c, d, 1.8 + L * 0.42, "moeda", L * 0.9, 0.9)
    dm = d - (3.2 + L)
    p.rebaixa(c, dm, 1.8, 1.0, 1.0 if miolo == "esmalte" else 0.0, 0.0)
    if miolo != "esmalte":
        p.fundo(c, dm - 0.6, miolo, 0.8, 0.30, esm=0.0, tam=9.0 if miolo == "folhagem" else None)
    if pedras:
        pts = p.contorno_de(c, d - (1.6 + L * 0.42), 0.5)
        p.pedras_em(c, pts, pedras, L * 0.42, 0.5 / pedras, tipo)
    c.miolo = dm
    return c


def barra_nome(c, r, ex=1.0, alt=25.0, y=0.0):
    b = np.minimum(c.caixa(4 * r, alt, 0, y, 0.4), c.miolo + 1.6)
    p.assenta(c, b, 2.4, 1.0, fosco=0.28)


def globo_lado(c, r, lon=-50, lat=10, h=1.0):
    g, dt, dg = f.globo(c, 0, 0, r, lon, lat, h_terra=1.0, bojo=0.10, fio=0.5)
    k = c.cob(np.minimum(dg, c.miolo - 0.5))
    lin = np.clip((g - cv2.GaussianBlur(g, (0, 0), 1.1 * c.k)) * 3, 0, 1)
    c.alt += k * g
    c.esm = c.esm * (1 - k * np.clip(c.cob(dt) + lin, 0, 1))


def escudo_pts(a, b, concavo=0.05):
    """Escudo de torneio: cantos de cima em orelha, lados que fecham em ponta."""
    t = []
    t += [tuple(q) for q in f.bezier((-a, b * 0.92), (-a * 0.62, b * (1.0 - concavo * 2.4)), (-a * 0.34, b * (1.0 - concavo)), (0, b), 24)]
    t += [tuple(q) for q in f.bezier((0, b), (a * 0.34, b * (1.0 - concavo)), (a * 0.62, b * (1.0 - concavo * 2.4)), (a, b * 0.92), 24)][1:]
    t += [tuple(q) for q in f.bezier((a, b * 0.92), (a * 0.93, b * 0.45), (a * 1.05, -b * 0.10), (a * 0.86, -b * 0.40), 30)][1:]
    t += [tuple(q) for q in f.bezier((a * 0.86, -b * 0.40), (a * 0.70, -b * 0.72), (a * 0.26, -b * 0.86), (0, -b), 30)][1:]
    e = [(-x, y) for x, y in t[24 + 23:]][::-1]
    return t + e[1:-1]


# ---------------------------------------------------------------- 1. Mundial
def mundial():
    """O clássico dos cinturões do mundo: folhagem de cinzel, globo, fitas, coroa e bandeiras dos lados."""
    c = Campo(300, 250)
    ov = c.circulo(112, 0, -4, 1.0, 1.0)
    # Abas das bandeiras: painéis curvos dos lados.
    ang = np.arctan2(c.Y + 4, np.abs(c.X)); q = np.hypot(c.X, c.Y + 4)
    aba = np.minimum(np.minimum(146 - q, q - 90), (0.60 - np.abs(ang)) * q)
    topo = c.poligono(f.catmull([(-58, 92), (-52, 108), (-30, 116), (0, 123), (30, 116), (52, 108), (58, 92), (0, 70)], 14))
    pe = c.poligono(f.catmull([(-46, -98), (-34, -116), (0, -122), (34, -116), (46, -98), (0, -80)], 14))
    d = np.maximum(np.maximum(couro.uniao(ov, topo, 10), pe), aba)
    d = c.dist((np.clip(d * c.k * 0.5 + 0.5, 0, 1) * 255).astype(np.uint8), 1.2)
    c.sil = c.cob(d)
    c.soma(d, 3.6, 1.5, "redondo")
    # Campo de folhagem, fundo escuro.
    ced = p.contorno_de(c, d - 4.6, 0.5)
    campo = np.minimum(d - 6.6, -(aba - 1.0))
    c.soma(campo, -1.5, 1.0, "suave")
    p.fundo(c, np.minimum(campo - 0.6, -c.circulo(72, 0, -4)), "folhagem", 1.35, 0.62, 0.9, semente=4)
    a = f.perolas(c, ced, 1.5, 3.6)
    k = np.clip(a / 0.4, 0, 1) * (1 - c.cob(aba + 1))
    c.alt += a * 0.9 * (1 - c.cob(aba + 1))
    # Bandeiras: cinco de cada lado, em janelas curvas.
    c.pinta(aba - 0.5, esm=0.0, fosco=0.0); c.velho *= 1 - c.cob(aba)
    bands = []
    for lado_ in (1, -1):
        for i in range(5):
            a0 = math.radians(25.6 - i * 12.8)
            u = np.arctan2(c.Y + 4, c.X * lado_) - a0
            j = np.minimum(np.minimum(142.0 - q, q - 116.0), (math.radians(5.6) - np.abs(u)) * q)
            j = np.where(c.X * lado_ > 0, j, -9)
            c.soma(j, -0.8, 0.4, "suave")
            c.pinta(j, esm=1.0, m2=1.0, fosco=0.0)
            bands.append((129 * math.cos(a0) * lado_, 129 * math.sin(a0) - 4, a0 * lado_))
    # Medalhão com o globo.
    dm = p.medalhao(c, 0, -4, 74, 3.4, 7.0, 1.4, 1.0, "corda")
    g, dt, dg = f.globo(c, 0, -4, 66, -46, 8, h_terra=1.3, bojo=0.075, fio=0.6)
    kg = c.cob(dg)
    c.alt += kg * g
    lin = np.clip((g - cv2.GaussianBlur(g, (0, 0), 1.3 * c.k)) * 2.4, 0, 1)
    terra = np.clip(c.cob(dt) + lin * 0.9, 0, 1) * kg
    c.esm *= 1 - terra
    c.fosco = np.maximum(c.fosco, 0.55 * terra * c.cob(dt))
    c.velho = np.maximum(c.velho, 0.42 * terra)
    # Faixa de esmalte atravessando o globo: sem ela a marca se perde nos continentes.
    bd = np.minimum(c.caixa(150, 43, 0, -4, 1.0), dm + 2.5)
    p.assenta(c, bd, 3.6, 1.4, z=3.2)
    c.alt += f.perolas(c, p.contorno_de(c, bd - 2.4, 0.5), 1.1, 2.9) * 0.8
    p.rebaixa(c, bd - 4.6, 1.3, 0.7)
    p.coroa(c, 0, 84, 62, 3.6)
    p.fita(c, "WORLD", 58, 104, 17, 84, ROMANA, 4.4, 0.60)
    p.fita(c, "CHAMPION", -66, 138, 17.5, -84, ROMANA, 4.4, 0.60)
    for x, y in ((-40, -106), (40, -106), (0, -109)):
        p.engaste(c, x, y, 3.3)
    m = [marca(w=124, h=31, y=-4, z=2.4, b=1.5)]
    for i, (x, y, a) in enumerate(bands):
        m.append({"peca": "placa", "que": "pais", "i": i, "x": round(x, 2), "y": round(y, 2), "w": 26, "h": 25, "ang": round(a, 3)})
    la = lado("recortado", 44, "perolas", "folhagem", ex=1.02, ey=0.98)
    barra_nome(la, 44, alt=27)
    lb = lado("recortado", 44, "perolas", "folhagem", ex=1.02, ey=0.98)
    dg2 = p.medalhao(lb, 0, 0, 30, 2.0, 3.0, 0.8, 1.0)
    lb.miolo = dg2
    globo_lado(lb, 26, -50, 10)
    m += nomes(4.0, 64, 11.0, -7.4, 5.6, 58)
    return monta(c, la, lb, [208, 306], m, 250, lavor="florao", hb=(50, 42), corda=True, colunas=5)


# ---------------------------------------------------------------- 2. Louro
def louro():
    """Medalhão redondo: corda, coroa de louros e o esmalte da casa sobre linhas de guilhochê."""
    c = Campo(252, 250)
    ov = c.circulo(118, 0, 0)
    d = couro.uniao(ov, c.circulo(17, 0, 108), 14)
    d = c.dist((np.clip(d * c.k * 0.5 + 0.5, 0, 1) * 255).astype(np.uint8), 1.2)
    c.sil = c.cob(d)
    c.soma(d, 3.8, 1.6, "redondo")
    c.soma(ov - 3.0, -1.3, 0.8, "suave")
    a = f.corda(c, f.elipse(110.2, 110.2, 720), 3.9)
    c.alt += a
    c.soma(ov - 12.4, 1.3, 0.8, "suave")
    p.aro(c, ov, 15.6, "moeda", 4.2, 0.7)
    # Campo escuro dos louros.
    anel = ov - 19.0
    c.soma(anel, -2.0, 1.0, "suave")
    p.fundo(c, anel - 0.8, "martelado", 0.35, 0.5, 0.92, tam=3.0)
    L = np.zeros_like(c.alt)
    for lado_ in (1, -1):
        a0 = -math.pi / 2 + lado_ * 0.30; a1 = -math.pi / 2 + lado_ * 2.80
        f.louro(c, 0, 0, 81, 81, a0, a1, 15, 23.0, 10.0, 2.7, L)
    k = np.clip(L / 0.5, 0, 1)
    c.alt += L; c.velho *= 1 - k; c.fosco *= 1 - k * 0.85; c.esm *= 1 - k
    dm = p.medalhao(c, 0, 0, 67, 3.0, 6.0, 1.5, 1.0, "perolas")
    p.fundo(c, dm - 0.8, "guilhoche", 0.45, 0.0)
    c.esm = np.maximum(c.esm, c.cob(dm - 0.6))
    p.engaste(c, 0, 109, 7.2)
    p.fita(c, "WORLD CHAMPION", -97, 148, 17.5, -97, ROMANA, 4.6, 0.58)
    for a_ in np.radians([-162, -18, 90 - 62, 90 + 62]):
        p.engaste(c, 110.2 * math.cos(a_), 110.2 * math.sin(a_), 4.6)
    la = lado("redonda", 45, "corda"); barra_nome(la, 45, alt=25)
    lb = lado("redonda", 45, "corda"); globo_lado(lb, 32, 10, 20)
    m = [marca(w=98, h=70, z=2.4, b=1.9)] + nomes(3.6, 66, 11, -7.2, 5.6, 56)
    return monta(c, la, lb, [188, 290], m, 240, lavor="cesto", hb=(48, 42), colunas=5)


# ---------------------------------------------------------------- 3. Asas
def asas():
    """Águia de asas abertas com o brasão no peito."""
    c = Campo(312, 226)
    W = np.zeros_like(c.alt); K = np.zeros_like(c.alt)
    for lado_ in (1, -1):
        a, k = p.asa(c, lado_, 46, 14, 112, 150, 3.2, 10)
        W = np.maximum(W, a); K = np.maximum(K, k)
    dw = c.dist((np.clip(K, 0, 1) * 255).astype(np.uint8), 0.8)
    base = cv2.GaussianBlur(dw, (0, 0), 1.0 * c.k) + 3.0
    disco = c.circulo(74, 0, 2)
    rabo = c.poligono([(-44, -62), (44, -62), (30, -108), (0, -112), (-30, -108)])
    d = np.maximum(np.maximum(base, disco), rabo)
    d = c.dist((np.clip(d * c.k * 0.5 + 0.5, 0, 1) * 255).astype(np.uint8), 1.2)
    c.sil = c.cob(d)
    c.soma(d, 2.4, 1.3, "redondo")
    c.velho = 0.55 * c.cob(d - 1.6)
    c.fosco = 0.6 * c.cob(d - 1.6)
    k = np.clip(W / 0.6, 0, 1)
    c.alt += W; c.velho *= 1 - k * 0.92; c.fosco *= 1 - k
    # Penas da cauda.
    T = np.zeros_like(c.alt)
    for i, x in enumerate((-26, 26, -15, 15, -5, 5)):
        ang = -math.pi / 2 + x * 0.008
        def pena(u, v, n=i):
            t = np.clip((u + 28) / 56, 0, 1)
            w = 6.6 * np.sqrt(np.clip((1 - t) / 0.2, 0, 1)) * (0.7 + 0.3 * t)
            e = np.abs(v) / np.maximum(w, 1e-3)
            z = 2.0 + 1.5 * np.sqrt(np.maximum(0, 1 - e * e)) + 0.5 * np.exp(-(v / 0.8) ** 2) + 0.12 * np.sin((u - np.abs(v) * 1.2) * 3.4) + n * 0.25
            return np.where((e < 1) & (np.abs(u) < 28), z, 0)
        c.carimbo(x * 1.02, -80, ang, 32, pena, T)
    k = np.clip(T / 0.6, 0, 1)
    c.alt = c.alt * (1 - k) + (2.4 + T * 0.8) * k; c.velho *= 1 - k; c.fosco *= 1 - k
    disco = c.circulo(70, 0, 4)
    p.assenta(c, disco, 7.4, 2.0, z=2.4)
    c.soma(disco - 2.6, -1.0, 0.6, "suave")
    a = f.corda(c, f.elipse(65.0, 65.0, 600, 0, 4), 2.7)
    c.alt += a
    c.soma(disco - 8.2, 1.0, 0.6, "suave")
    dm = disco - 12.0
    p.rebaixa(c, dm, 1.5, 1.0)
    f_ = p.fundo(c, dm - 0.8, "guilhoche", 0.5, 0.0); c.esm = np.maximum(c.esm, c.cob(dm - 0.6))
    for i in range(12):
        a_ = math.radians(15 + i * 30)
        if math.sin(a_) > -0.9:
            p.engaste(c, 65 * math.cos(a_), 4 + 65 * math.sin(a_), 3.0)
    p.fita(c, "WORLD CHAMPION", -66, 138, 17.0, -140, CHEIA, 9.6, 0.60, sobra=True)
    # Estrela no alto.
    de, z = p.estrela(c, 0, 82, 19, 5, 0.42, 4.2)
    k = c.cob(de)
    c.alt = c.alt * (1 - k) + (5.0 + z) * k; c.esm *= 1 - k; c.velho *= 1 - k; c.fosco *= 1 - k; c.sil = np.maximum(c.sil, k)
    la = lado("escudo", 48, "perolas"); barra_nome(la, 48, alt=25, y=4)
    lb = lado("escudo", 48, "perolas"); globo_lado(lb, 30, -95, 35)
    m = [marca(w=96, h=62, y=6, z=2.4, b=1.8)] + nomes(7.4, 62, 10.5, -3.2, 5.4, 52)
    return monta(c, la, lb, 232, m, 262, lavor="losango", hb=(46, 41), colunas=7)


# ---------------------------------------------------------------- 4. Brasão
def brasao():
    """Escudo de torneio: cravos na borda, campo em losangos e o chefe com a letra."""
    c = Campo(238, 254)
    d = c.poligono(escudo_pts(108, 122))
    c.sil = c.cob(d)
    c.soma(d, 4.6, 1.8, "redondo")
    c.soma(d - 3.4, -1.2, 0.7, "suave")
    pts = p.contorno_de(c, d - 7.4, 0.5)
    c.fosco = 0.5 * c.cob(d - 3.8) * (1 - c.cob(d - 11))
    c.velho = 0.30 * c.cob(d - 3.8) * (1 - c.cob(d - 11))
    a = f.perolas(c, pts, 2.7, 9.6); c.alt += a * 0.9
    k = np.clip(a / 0.5, 0, 1); c.fosco *= 1 - k; c.velho *= 1 - k
    c.soma(d - 11.4, 1.9, 1.2, "redondo")
    c.pinta(d - 11.4, m2=1.0, fosco=0.0); 
    c.pinta(d - 15.6, m2=0.0)
    campo = d - 16.0
    p.rebaixa(c, campo, 2.3, 1.0)
    # Diapreado: losangos com uma florzinha em cada um.
    P = 15.0
    u = (c.X / P + c.Y / (P * 1.25)); v = (c.X / P - c.Y / (P * 1.25))
    fu = np.abs(u - np.round(u)); fv = np.abs(v - np.round(v))
    linha = np.clip(1 - np.minimum(fu, fv) * P * 0.62 / 0.62, 0, 1)
    flor = np.clip(1 - np.hypot((u % 1.0) - 0.5, (v % 1.0) - 0.5) * P * 0.62 / 2.0, 0, 1)
    kc = c.cob(campo - 0.6)
    c.alt += (0.55 * f.redondo(linha) + 0.75 * f.redondo(flor)) * kc
    c.esm *= 1 - kc * np.clip(linha * 2.2 + flor * 3.0, 0, 1)
    # Chefe: a faixa de cima.
    ch = np.minimum(campo + 2.0, c.Y - 62.0)
    p.assenta(c, ch, 3.0, 1.2, fosco=0.5)
    c.velho = np.maximum(c.velho, 0.25 * c.cob(ch - 2))
    p.grava_letras(c, p.letras(c, "CHAMPION", ROMANA, 0, 78.5, 13.5, 150, 0.07, None, 0.25), 1.5, 1.0)
    # Banda do meio onde vai a marca.
    bd = np.minimum(c.caixa(400, 62, 0, 4, 0.5), d - 2.0)
    bd = np.minimum(c.circulo(430, 0, -395), np.minimum(c.circulo(430, 0, 403), bd + 2.0))
    p.assenta(c, bd, 8.4, 1.8, z=0.0)
    c.soma(bd - 2.8, -1.1, 0.7, "suave")
    c.soma(bd - 5.4, 0.0, 0.5)
    c.pinta(bd - 3.2, esm=1.0)
    p.fundo(c, bd - 3.4, "guilhoche", 0.4, 0.0); c.esm = np.maximum(c.esm, c.cob(bd - 3.2))
    de, z = p.estrela(c, 0, -66, 27, 5, 0.44, 5.0)
    k = c.cob(de); c.alt = c.alt * (1 - k) + (3.4 + z) * k; c.esm *= 1 - k; c.velho *= 1 - k
    for x, y in ((-74, 78), (74, 78), (-50, -52), (50, -52), (0, -101)):
        p.engaste(c, x, y, 4.0)
    la = lado("escudo", 50, "perolas"); barra_nome(la, 50, alt=26, y=4)
    lb = lado("escudo", 50, "perolas")
    de, z = p.estrela(lb, 0, 4, 27, 5, 0.44, 4.5)
    k = lb.cob(de); lb.alt = lb.alt * (1 - k) + (2.4 + z) * k; lb.esm *= 1 - k
    m = [marca(w=168, h=44, y=4, z=2.4, b=1.8)] + nomes(7.6, 66, 11, -3.4, 5.6, 54)
    return monta(c, la, lb, [184, 292], m, 240, lavor="cesto", hb=(46, 40), colunas=5)


# ---------------------------------------------------------------- 5. Sol
def sol():
    """Disco solar: raios facetados que passam da borda e pedras nas pontas."""
    c = Campo(252, 252)
    n = 24
    r = np.hypot(c.X, c.Y); t = np.arctan2(c.X, c.Y)
    w = np.abs(((t / (2 * np.pi) * n) % 1.0) - 0.5) * 2        # 0 no meio do raio
    w = 1 - w
    longo = (np.round(t / (2 * np.pi) * n) % 2 == 0)
    ponta = np.where(longo, 122.0, 111.0) - (1 - np.abs(((t / (2 * np.pi) * n + 0.5) % 1.0) - 0.5) * 0.0 * 2) 
    f0 = np.abs(((t / (2 * np.pi) * n + 0.5) % 1.0) - 0.5) * 2  # 0 no eixo, 1 no vale
    borda = ponta - 13.0 * f0 ** 1.5
    d = c.dist((np.clip((borda - r) * c.k * 0.5 + 0.5, 0, 1) * 255).astype(np.uint8), 1.2)
    c.sil = c.cob(d)
    c.soma(d, 3.0, 1.4, "redondo")
    crista = (1 - f0) * (2.0 + 1.8 * np.clip((r - 60) / 60, 0, 1))
    c.alt += crista * c.cob(d - 1.2) * np.clip((d - 1.2) / 3, 0, 1)
    c.m2 = np.where(longo, 0.0, 1.0) * c.cob(d)
    c.fosco = np.where(longo, 0.0, 0.25) * c.cob(d)
    an = 82 - r
    p.assenta(c, an, 6.0, 1.8, z=2.0)
    c.soma(an - 2.4, -0.9, 0.6, "suave")
    a = f.perolas(c, f.elipse(76.6, 76.6, 600), 2.1, 5.0); c.alt += a
    c.soma(an - 8.2, 0.9, 0.6, "suave")
    # Anel com a letra.
    lt = an - 11.0
    c.soma(lt, -1.1, 0.7, "suave")
    c.pinta(lt - 0.2, esm=1.0)
    p.grava_letras(c, p.letras(c, "WORLD CHAMPION", ROMANA, 0, 0, 8.4, 150, 0.16, 62.5, 0.25), 1.5, 0.8)
    p.grava_letras(c, p.letras(c, "MIXED MARTIAL ARTS", ROMANA, 0, 0, 8.4, 170, 0.16, -62.5, 0.25), 1.5, 0.8)
    for sg in (-1, 1):
        de, z = p.estrela(c, 62.5 * sg, 0, 6.5, 5, 0.42, 2.0)
        k = c.cob(de); c.alt += (z + 0.6) * k; c.esm *= 1 - k
    dm = 54 - r
    p.assenta(c, dm, 2.6, 1.2)
    dm = dm - 3.4
    p.rebaixa(c, dm, 1.4, 0.9)
    p.fundo(c, dm - 0.6, "guilhoche", 0.5, 0.0); c.esm = np.maximum(c.esm, c.cob(dm - 0.5))
    for i in range(12):
        a_ = math.pi / 2 + i * math.pi / 6
        p.engaste(c, 106 * math.cos(a_), 106 * math.sin(a_), 3.6)
    la = lado("lobulos", 46, "perolas"); barra_nome(la, 46, alt=25)
    lb = lado("lobulos", 46, "perolas")
    rr = np.hypot(lb.X, lb.Y); tt = np.arctan2(lb.X, lb.Y)
    g = np.abs(((tt / (2 * np.pi) * 16 + 0.5) % 1.0) - 0.5) * 2
    k = lb.cob(28 - rr - 9 * g); lb.alt += (1.2 + 2.2 * (1 - g)) * k; lb.esm *= 1 - k
    p.medalhao(lb, 0, 0, 11, 2.0, 2.4, 0.8, 1.0)
    m = [marca(w=88, h=60, z=2.2, b=1.7)] + nomes(3.6, 66, 11, -7.2, 5.6, 56)
    return monta(c, la, lb, [188, 290], m, 240, lavor="raiado", hb=(48, 42), colunas=5)


# ---------------------------------------------------------------- 6. Jaula
def jaula():
    """A grade vista de cima: oito postes acolchoados, alambrado e o centro da lona."""
    c = Campo(290, 250)
    R = 120.0; ex = 1.17
    pts = f.regular(8, R / math.cos(math.pi / 8), math.pi / 8, ex, 1.0)
    d = c.convexo(pts)
    dd = d
    for x, y in pts:
        dd = np.maximum(dd, c.circulo(10.5, x * 0.955, y * 0.955))
    d = c.dist((np.clip(dd * c.k * 0.5 + 0.5, 0, 1) * 255).astype(np.uint8), 1.0)
    c.sil = c.cob(d)
    c.soma(d, 3.2, 1.5, "redondo")
    o = c.convexo(pts)
    # Trave de cima: dois tubos.
    for e, r_ in ((6.0, 3.4), (14.0, 2.4)):
        z = np.sqrt(np.maximum(0, 1 - ((o - e) / r_) ** 2)) * r_
        c.alt += z
        c.m2 = np.where(z > 0, 1.0 if e < 10 else 0.0, c.m2)
    campo = o - 17.5
    p.rebaixa(c, campo, 2.0, 1.0)
    g = f.malha_grade(c, 10.5, 0.95, 1.5)
    kc = c.cob(campo - 0.6)
    c.alt += g * kc
    c.esm *= 1 - kc * np.clip(g / 0.35, 0, 1)
    c.m2 = np.where(kc > 0.5, 1.0, c.m2)
    for x, y in pts:
        a = math.atan2(y, x)
        u = (c.X - x * 0.955) * math.cos(a) + (c.Y - y * 0.955) * math.sin(a); v = -(c.X - x * 0.955) * math.sin(a) + (c.Y - y * 0.955) * math.cos(a)
        dp = c.circulo(10.0, x * 0.955, y * 0.955)
        p.assenta(c, dp, 7.0, 3.2)
        p.assenta(c, dp - 3.4, 1.0, 0.7, m2=1.0)
        p.engaste(c, x * 0.955, y * 0.955, 3.6)
    dm = c.caixa(190, 84, 0, 0, 42.0)
    p.assenta(c, dm, 6.2, 2.0, z=2.0)
    c.soma(dm - 2.8, -1.0, 0.6, "suave")
    a = f.corda(c, p.contorno_de(c, dm - 5.4, 0.5), 2.2); c.alt += a
    c.soma(dm - 8.0, 1.0, 0.6, "suave")
    mi = dm - 11.0
    p.rebaixa(c, mi, 1.5, 0.9)
    p.fundo(c, mi - 0.6, "hex", 0.45, 0.0, tam=5.0); c.esm = np.maximum(c.esm, c.cob(mi - 0.5))
    p.fita(c, "WORLD", 71, 104, 18.5, None, CHEIA, 5.2, 0.62, False)
    p.fita(c, "CHAMPION", -71, 132, 18.5, None, CHEIA, 5.2, 0.62, False)
    la = lado("octogono", 47, "corda", pedras=0); barra_nome(la, 47, alt=26)
    lb = lado("octogono", 47, "corda"); globo_lado(lb, 33, -50, 5)
    m = [marca(w=150, h=52, z=2.4, b=1.8)] + nomes(3.8, 70, 11.5, -7.4, 5.8, 60)
    return monta(c, la, lb, 232, m, 255, lavor="octo", hb=(46, 41), colunas=7)


# ---------------------------------------------------------------- 7. Déco
def deco():
    """Losango em degraus, leques e raios retos: letreiro de ginásio dos anos 1930."""
    c = Campo(310, 214)
    def los(a, b, e=0.0):
        return f.octogono(a, b, a * 0.20, b * 0.30)
    d = c.convexo(los(150, 102))
    c.sil = c.cob(d)
    for i, (e, h, m2) in enumerate(((0, 3.0, 0.0), (5.0, 1.3, 1.0), (8.5, 1.3, 0.0), (14.0, 1.2, 1.0), (17.0, 1.1, 0.0))):
        c.soma(d - e, h, 1.1, "redondo")
        c.pinta(d - e, m2=m2)
    c.fosco = 0.0 * c.fosco
    campo = d - 21.0
    c.soma(campo, -3.2, 1.0, "suave")
    c.pinta(campo - 0.2, esm=1.0, m2=0.0)
    # Raios retos que nascem do meio de baixo e de cima.
    for sg in (1, -1):
        yy = (c.Y * sg - 8.0); a = np.arctan2(c.X, yy)
        q = np.hypot(c.X, yy)
        n = 9
        t = np.abs(((a / math.radians(150) * n + 0.5) % 1.0) - 0.5) * 2
        k = np.minimum(np.minimum(campo - 1.2, yy - 20), (0.62 - t) * q * 0.14)
        kk = c.cob(k)
        c.alt += f.redondo(k / 1.4) * 2.0 * (k > 0)
        c.esm *= 1 - kk
        c.m2 = c.m2 * (1 - kk) + kk * (np.round(a / math.radians(150) * n) % 2 != 0)
        for j, r_ in enumerate((34, 27, 20)):
            dl = np.minimum(c.circulo(r_, 0, sg * 30), c.Y * sg - 28)
            p.assenta(c, dl, 1.6, 0.9, z=2.0 + j * 1.5 if j == 0 else None, m2=float(j % 2))
    bd = np.minimum(c.convexo(f.octogono(152, 33, 128, 14)), 99)
    bd = np.minimum(bd, d + 0.0)
    p.assenta(c, bd, 8.6, 1.8, z=0.0)
    c.soma(bd - 3.0, -1.0, 0.6, "suave"); c.soma(bd - 5.0, 1.0, 0.6, "suave")
    c.pinta(np.minimum(bd - 3.1, 5.1 - bd), m2=1.0)
    mi = bd - 8.0
    p.rebaixa(c, mi, 1.5, 0.8)
    for y_, tx in ((74, "WORLD"), (-74, "CHAMPION")):
        p.fita(c, tx, y_, 74 if y_ > 0 else 84, 13.0, None, LARGA, 6.0, 0.60, False)
    for x, y in ((-112, 46), (112, 46), (-112, -46), (112, -46)):
        p.engaste(c, x, y, 4.4)
    la = lado("losango", 54, "fio", ex=1.06, ey=0.98); barra_nome(la, 54, alt=22)
    lb = lado("losango", 54, "fio", ex=1.06, ey=0.98); globo_lado(lb, 24, 0, 30)
    m = [marca(w=226, h=40, z=2.4, b=1.8)] + nomes(3.0, 62, 9.6, -6.4, 5.0, 50)
    return monta(c, la, lb, 240, m, 262, lavor="raiado", hb=(44, 39), colunas=7)


# ---------------------------------------------------------------- 8. Colmeia
def colmeia():
    """Hexágono de oficina: moldura grossa com parafusos e células de colmeia no fundo."""
    c = Campo(282, 244)
    pts = f.regular(6, 136, 0, 1.0, 1.0)
    d = c.convexo(pts)
    c.sil = c.cob(d)
    c.soma(d, 5.0, 2.0, "redondo")
    c.soma(d - 4.0, 1.2, 1.0, "redondo")
    c.pinta(d - 4.0, m2=1.0, fosco=0.35)
    c.soma(d - 15.5, -1.4, 0.8, "suave"); c.pinta(d - 15.5, m2=0.0, fosco=0.0)
    campo = d - 19.5
    p.rebaixa(c, campo, 3.4, 1.0)
    t, dd = f.telhas_hex(c, 11.0, 1.8, 1.0, math.pi / 6)
    kc = c.cob(campo - 0.5)
    c.alt += (1.0 - t) * 1.5 * kc
    c.esm *= 1 - kc * np.clip((1.1 - dd) * 1.4, 0, 1)
    for x, y in pts:
        p.parafuso(c, x * 0.885, y * 0.885, 7.6, 3.2)
    bd = c.convexo(f.octogono(133, 40, 110, 1.0))
    bd = np.minimum(bd, d - 1.0)
    p.assenta(c, bd, 10.0, 2.0, z=0.0)
    c.soma(bd - 3.2, -1.2, 0.7, "suave")
    c.pinta(np.minimum(bd - 3.3, 7.6 - bd), m2=1.0, fosco=0.3)
    c.soma(bd - 7.6, 1.2, 0.8, "redondo")
    mi = bd - 10.4
    p.rebaixa(c, mi, 1.6, 0.9)
    for y_, tx in ((68, "WORLD"), (-68, "CHAMPION")):
        b = np.minimum(c.caixa(140, 18, 0, y_, 1.0), 99)
        p.assenta(c, b, 3.6, 1.1, z=2.6, fosco=0.5)
        c.velho = np.maximum(c.velho, 0.30 * c.cob(b - 2))
        p.grava_letras(c, p.letras(c, tx, CHEIA, 0, y_, 10.5, 110, 0.16, None, 0.1), 1.4, 0.8)
    for i in range(6):
        a = math.radians(30 + 60 * i)
        p.engaste(c, 106.5 * math.cos(a), 106.5 * math.sin(a), 4.0)
    la = lado("hexagono", 47, "moeda"); barra_nome(la, 47, alt=25)
    lb = lado("hexagono", 47, "moeda"); globo_lado(lb, 30, 20, 20)
    m = [marca(w=184, h=44, z=2.4, b=1.8)] + nomes(3.6, 68, 11, -7.2, 5.6, 58)
    return monta(c, la, lb, 232, m, 250, lavor="octo", hb=(46, 41), colunas=7)
