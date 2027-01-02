"""Octógono em camadas, com a faixa arqueada no meio (edição pessoal)."""
import math
import numpy as np
import forja as f
from forja import Campo


def placa():
    c = Campo(300, 249)
    ext = f.octogono(146, 120.5, 50.8, 29.4)
    qua = f.octogono(100, 97, 39.5, 41.0)
    dE = c.convexo(ext)
    dQ = c.convexo(qua)
    c.contorno = ext
    c.sil = c.cob(dE)
    # Em que lado do octógono cada ponto cai: reto (prata) ou inclinado (ouro).
    lados = []
    n = len(ext)
    for i in range(n):
        ax, ay = ext[i]; bx, by = ext[(i + 1) % n]
        nx, ny = by - ay, ax - bx
        L = math.hypot(nx, ny); nx /= L; ny /= L
        if -ax * nx - ay * ny < 0:
            nx, ny = -nx, -ny
        lados.append((c.X - ax) * nx + (c.Y - ay) * ny)
    lado = np.argmin(np.stack(lados), 0)
    reto = (lado % 2 == 0).astype(np.float32)
    # Aro de fora: aba polida, serrilha e rampa para o canal.
    c.soma(dE, 5.2, 1.6, "redondo")
    c.soma(dE - 3.0, 1.2, 1.1, "redondo")
    c.alt -= 1.9 * f.suave((dE - 13.2) / 1.0)
    c.alt -= 2.0 * f.reto((dE - 14.4) / 7.0)
    c.m2 = reto.copy()
    c.fosco += 0.35 * c.cob(dE - 3.6) * (1 - c.cob(dE - 12.8))
    meio = f.dentro(ext, 8.2)
    s = f.moeda(c, meio, 2.5, 6.5, 7.0, 1.35)
    c.alt -= s * (1 - reto * 0.0)
    # Emendas entre as peças do aro.
    viz = np.partition(np.stack(lados), 1, 0)
    c.alt -= 1.1 * np.clip(1 - np.abs(viz[1] - viz[0]) / 0.9, 0, 1) * (dE > 0) * (1 - c.cob(dE - 14))
    # Canal: fundo preto entre o aro e o quadro de dentro.
    canal = c.cob(dE - 21.0) * (1 - c.cob(dQ))
    c.pinta(None, esm=1.0, fosco=0.0, cob=canal)
    # Quadro de dentro em prata, recartilhado, e o anel de ouro das pedras.
    c.troca(dQ + 0.2, 2.2)
    c.soma(dQ, 6.0, 1.8, "redondo")
    c.pinta(dQ, m2=1.0, esm=0.0)
    rec = f.telhas_hex(c, 0.62, 0.30, 0.34)[0]
    faixa_q = c.cob(dQ - 2.0) * (1 - c.cob(dQ - 7.0))
    c.alt += rec * faixa_q
    c.fosco = np.maximum(c.fosco * (1 - faixa_q), 0.45 * faixa_q)
    c.alt -= 1.9 * f.suave((dQ - 8.0) / 1.2)
    c.pinta(dQ - 8.6, m2=0.0)
    anel0 = f.dentro(qua, 9.4)
    dA = c.convexo(anel0)
    c.soma(dA, 0.9, 0.8, "redondo")
    c.soma(dA - 11.0, -3.4, 1.0, "suave")
    # Campo de esmalte preto.
    c.pinta(dA - 11.6, esm=1.0, fosco=0.0)
    return c, dict(dE=dE, dQ=dQ, dA=dA, ext=ext, qua=qua, anel0=anel0, lado=lado, reto=reto)


def legado(alto="WORLD", baixo="CHAMPION", ano="MCMXCIII", bandeiras=True):
    c, g = placa()
    dA = g["dA"]; dQ = g["dQ"]; dE = g["dE"]
    # Placas WORLD e CHAMPION: barras jateadas com letras polidas.
    for texto, cy, larg in ((alto, 49.0, 74.0 + 2.6 * max(0, len(alto) - 5)), (baixo, -49.0, 88.0)):
        d = np.minimum(c.caixa(190, 14.5, 0, cy, 0.4), dA - 11.2)
        c.soma(d, 2.6, 0.9, "redondo")
        c.pinta(d, esm=0.0, m2=0.0, fosco=0.75)
        c.alt += f.jateado(c, 0.03) * c.cob(d - 1)
        aro = np.minimum(d - 1.0, 2.0 - d)
        c.fosco = np.where(aro > 0, 0.1, c.fosco)
        c.velho = np.maximum(c.velho, 0.34 * c.cob(d - 2.4))
        t = f.letras(c, texto, "Michroma-Regular.ttf", 0, cy, 8.2, larg, 0.10) + 0.30
        c.velho *= 1 - c.cob(t)
        c.soma(t, 1.3, 0.9, "boleado")
        c.pinta(t, fosco=0.05)
    t = f.letras(c, ano, "Michroma-Regular.ttf", 0, -63.0, 4.6, 44, 0.16) + 0.15
    c.soma(t, 1.0, 0.7, "boleado"); c.pinta(t, esm=0.0, m2=0.0, fosco=0.2)
    # Faixa arqueada do meio, com as abas de ouro que a prendem ao aro.
    asa = f.octogono(122, 36.5, 116, 24)
    dW = np.minimum(c.convexo([(-97, 38), (97, 38), (128, 27), (128, -27), (97, -38), (-97, -38), (-128, -27), (-128, 27)]), dE - 13.6)
    c.troca(dW, 3.0 + 4.6 * f.reto((130 - np.abs(c.X)) / 32.0))
    c.soma(dW, 0.8, 0.9, "redondo")
    c.pinta(dW, esm=0.0, m2=0.0, fosco=0.06)
    dF = c.caixa(196, 72.0, 0, 0, 0.8)
    # O cilindro da faixa: mais alto no centro.
    arco = 15.5 - (c.X / 98.0) ** 2 * 6.2
    c.troca(dF, 0.0)
    cf = c.cob(dF)
    c.alt += cf * arco * f.redondo((dF + 0.6) / 2.4)
    c.alt -= cf * 0.75 * f.suave((dF - 3.2) / 0.5) * (1 - f.suave((dF - 4.0) / 0.5))
    c.pinta(dF, esm=0.0, m2=0.0, fosco=0.0)
    miolo = dF - 4.6
    tel, _ = f.telhas_hex(c, 9.0, 0.5, 0.42, 0.0)
    c.alt += (tel - 0.42 + f.cacos_hex(c, 9.0, 0.045)) * c.cob(miolo)
    c.fosco = np.maximum(c.fosco, 0.42 * c.cob(miolo))
    c.velho = np.maximum(c.velho, 0.34 * c.cob(miolo))
    c.marca = dict(x=0, y=0, w=150, h=46, z=2.3, chanfro=2.2, liso=1)
    # Pedras e bandeiras em volta: 25 pedras, 8 bandeiras.
    q, d, t = f.reamostra(f.dentro(g["anel0"], 5.6), 0.5)
    L = t[-1]
    itens = []
    ang = np.degrees(np.arctan2(q[:, 1], q[:, 0]))
    for alvo, tipo in [(90, "p"), (84, "p"), (96, "p"), (76, "b"), (104, "b"), (67.5, "p"), (112.5, "p"), (61.5, "p"), (118.5, "p"), (52.5, "b"), (127.5, "b"), (43.5, "p"), (136.5, "p"), (37.5, "p"), (142.5, "p"), (31.5, "p"), (148.5, "p"),
                       (-94, "p"), (-86, "p"), (-76, "b"), (-104, "b"), (-67, "p"), (-113, "p"), (-61, "p"), (-119, "p"), (-52.5, "b"), (-127.5, "b"), (-43.5, "p"), (-136.5, "p"), (-37.5, "p"), (-142.5, "p"), (-31.5, "p"), (-148.5, "p")]:
        i = int(np.argmin(np.abs(ang - alvo)))
        itens.append((q[i][0], q[i][1], math.atan2(d[i][1], d[i][0]), tipo))
    c.bandeiras = []
    for x, y, a, tipo in itens:
        if tipo == "p" or not bandeiras:
            engaste(c, x, y, 3.0)
        else:
            jn = c.janela(x, y, 9)
            u = (c.X[jn] - x) * math.cos(a) + (c.Y[jn] - y) * math.sin(a)
            v = -(c.X[jn] - x) * math.sin(a) + (c.Y[jn] - y) * math.cos(a)
            dd = np.minimum(6.2 - np.abs(u + v * 0.45), 3.3 - np.abs(v))
            k = np.clip(dd * c.k + 0.5, 0, 1)
            c.alt[jn] += 0.5 * f.redondo((dd + 0.7) / 0.7) - 0.45 * f.suave(dd / 0.3)
            c.esm[jn] = np.maximum(c.esm[jn], k)
            c.m2[jn] = np.maximum(c.m2[jn], k)
            c.bandeiras.append((x, y, a))
    return c


def engaste(c, x, y, r, garras=4, tipo=0):
    """Assento da pedra: aro de metal com garras; a pedra em si é malha."""
    jn = c.janela(x, y, r * 1.6)
    u = c.X[jn] - x; v = c.Y[jn] - y
    q = np.hypot(u, v)
    aro = np.sqrt(np.maximum(0, 1 - ((q - r * 1.12) / (r * 0.24)) ** 2)) * r * 0.30
    fundo = np.clip((r * 1.05 - q) / (r * 0.3), 0, 1) * r * 0.25
    c.alt[jn] += aro - fundo
    c.pedras.append((x, y, r, tipo))


def lado_nome(r=52.0):
    """Placa do campeão: oito pedras, a bandeira em cima, a barra com o nome e a marca embaixo."""
    c = Campo(r * 2 + 4, r * 2 + 4, 7.0)
    a = r * math.tan(math.pi / 8)
    ext = f.octogono(r, r, a, a)
    d = c.convexo(ext)
    c.contorno = ext; c.sil = c.cob(d)
    c.soma(d, 4.2, 1.5, "redondo")
    c.soma(d - 11.5, -2.2, 0.9, "suave")
    c.pinta(d - 12.0, esm=1.0)
    c.fosco += 0.10 * c.cob(d - 2) * (1 - c.cob(d - 11.5))
    for i in range(8):
        t = math.pi / 8 + i * math.pi / 4
        rr = r / math.cos(math.pi / 8) - 8.2
        engaste_(c, rr * math.cos(t), rr * math.sin(t), 3.1, i)
    b = np.minimum(c.caixa(2 * r, 27, 0, 0, 0.3), d - 9.0)
    c.soma(b, 3.4, 1.1, "redondo")
    c.pinta(b, esm=0.0, fosco=0.32)
    janela_bandeira(c, 0, 25.5, 25, 14.5)
    return c


def janela_bandeira(c, x, y, w, h, inclina=0.28):
    """Janela de esmalte em paralelogramo com aro de metal: o jogo pinta a bandeira dentro."""
    u = c.X - x; v = c.Y - y
    d = np.minimum((w / 2 - np.abs(u - v * inclina)) / math.hypot(1, inclina), h / 2 - np.abs(v))
    c.soma(d + 1.5, 1.6, 0.8, "redondo")
    c.pinta(d + 1.5, esm=0.0, m2=0.0)
    c.soma(d, -0.6, 0.3, "suave")
    c.pinta(d, esm=1.0, m2=1.0, fosco=0.0)


def lado_mundo(r=52.0):
    """Placa do outro lado: a marca, WORLD CHAMPION e o globo em linhas."""
    c = Campo(r * 2 + 4, r * 2 + 4, 7.0)
    a = r * math.tan(math.pi / 8)
    ext = f.octogono(r, r, a, a)
    d = c.convexo(ext)
    c.contorno = ext; c.sil = c.cob(d)
    c.soma(d, 4.2, 1.5, "redondo")
    c.soma(d - 11.5, -2.2, 0.9, "suave")
    c.pinta(d - 12.0, esm=1.0)
    for i in range(8):
        t = math.pi / 8 + i * math.pi / 4
        rr = r / math.cos(math.pi / 8) - 8.2
        engaste_(c, rr * math.cos(t), rr * math.sin(t), 3.1, i)
    g, dt, dg = f.globo(c, 0, -27.5, 24, -50, 12, h_terra=1.1, bojo=0.10, fio=0.5)
    k = c.cob(np.minimum(dg, d - 12.5))
    terra_ = np.clip(g - 0.10 * 28 * 0.0 - 0.9, 0, 9)
    c.alt += k * (g * 0.9)
    lin = np.clip((g - f.cv2.GaussianBlur(g, (0, 0), 8)) * 3, 0, 1)
    c.esm = c.esm * (1 - k * np.clip(c.cob(dt) + lin, 0, 1))
    for texto, cy in (("WORLD", 11.5), ("CHAMPION", 2.8)):
        t = f.letras(c, texto, "Michroma-Regular.ttf", 0, cy, 6.0, 60, 0.06) + 0.2
        c.soma(t, 1.3, 0.7, "boleado")
        c.pinta(t, esm=0.0, fosco=0.05)
    return c


def engaste_(c, x, y, r, i):
    engaste(c, x, y, r, tipo=1)


def pesado_completo():
    """A variação do desafio BMF: a mesma ferragem, sem bandeiras, para vestir em cromo escuro."""
    return legado_completo(legado("BADDEST", "CHAMPION", "MMXIX", False))


def legado_completo(c=None):
    import couro
    c = c or legado()
    la = lado_nome(); lb = lado_mundo()
    fx = couro.faixa(c, [(262.0, la)], lavor="contorno", ponta="metal", chevron=True)
    marcas = [
        {"peca": "placa", "que": "marca", "x": 0, "y": 0, "w": 150, "h": 48, "z": 2.4, "b": 2.0},
        {"peca": "lado_a", "que": "nome", "x": 0, "y": 3.6, "w": 78, "h": 12.5},
        {"peca": "lado_a", "que": "categoria", "x": 0, "y": -7.6, "w": 66, "h": 5.8},
        {"peca": "lado_a", "que": "bandeira", "x": 0, "y": 26, "w": 27, "h": 15},
        {"peca": "lado_a", "que": "marca", "x": 0, "y": -25.5, "w": 42, "h": 14, "z": 1.2, "b": 0.8},
        {"peca": "lado_b", "que": "marca", "x": 0, "y": 26, "w": 46, "h": 15, "z": 1.2, "b": 0.8},
    ]
    for i, (x, y, a) in enumerate(c.bandeiras):
        marcas.append({"peca": "placa", "que": "pais", "i": i, "x": round(x, 2), "y": round(y, 2), "w": 11.6, "h": 6.4, "ang": round(a, 3)})
    return {"placa": c, "lado_a": la, "lado_b": lb, "lados": [(-262.0, "lado_a"), (262.0, "lado_b")], "faixa": fx, "marcas": marcas, "curva": 255.0}
