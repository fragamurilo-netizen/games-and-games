"""Lugares grandes feitos à mão dentro do recorte: autódromo, aeroporto, zoológico e campings.

Cada lugar vem de `lugares` no costa_verde.json (centro em km, largura e fundo em km, giro em
radianos). O assador:
  1. nivela o chão do retângulo (`flatten`), antes dos perfis das rodovias;
  2. acrescenta as pistas como vias de classe `pista_aviao` (fora do GPS e do trânsito), com a
     largura própria (`roads`);
  3. reserva o retângulo na cidade (a malha de ruas contorna, como no cemitério) e põe os prédios e
     as áreas de dentro (`buildings`, `areas`).

Coordenadas locais: x para a direita, z para "baixo" (frente local = +z), como nos prédios; o
giro `rot` é o mesmo do Basis(Vector3.UP, rot) do jogo.
"""
import math

import numpy as np
from scipy import ndimage

from noise import smoothstep

# Autódromo: polígono do traçado (m, locais) com o raio de cada curva. Reta dos boxes embaixo
# (z = 330, sentido horário visto de cima), grampo no fim da reta, chicane, curva longa de alta,
# o "S" do miolo e a curva de baixa antes da reta.
TRACADO = [(-520, 330, 60), (480, 330, 45), (560, 220, 35), (430, 80, 30), (560, 0, 30),
           (600, -300, 90), (380, -360, 150), (0, -300, 200), (-400, -370, 120), (-590, -260, 40),
           (-300, -60, 45), (-200, 60, 60), (-480, 140, 70), (-600, 260, 40)]
PISTA_LARGURA = 15.0
BOX_LARGURA = 12.0
PISTA_POUSO = 45.0
TAXI = 23.0

# espécies dos recintos do zoológico (bichos da fauna brasileira, só adultos de exposição)
ESPECIES = ["onça-pintada", "anta", "capivara", "jacaré-de-papo-amarelo", "veado-catingueiro",
            "tamanduá-bandeira", "lobo-guará", "macaco-prego"]


def load(src):
    out = []
    for i, L in enumerate(src.get("lugares", [])):
        a = dict(L)
        a["x"] = float(L["c"][0]) * 1000.0
        a["z"] = float(L["c"][1]) * 1000.0
        a["w"] = float(L["w"]) * 1000.0
        a["d"] = float(L["d"]) * 1000.0
        a["rot"] = float(L.get("rot", 0.0))
        a["i"] = i
        out.append(a)
    return out


def to_world(a, pts):
    p = np.asarray(pts, np.float64).reshape(-1, 2)
    c, s = math.cos(a["rot"]), math.sin(a["rot"])
    return np.stack([a["x"] + p[:, 0] * c + p[:, 1] * s, a["z"] - p[:, 0] * s + p[:, 1] * c], axis=1)


def poly(a, grow=0.0):
    hw, hd = a["w"] * 0.5 + grow, a["d"] * 0.5 + grow
    return to_world(a, [(-hw, -hd), (hw, -hd), (hw, hd), (-hw, hd)])


def _fillet_loop(V, step=8.0):
    """Polígono fechado com cada canto arredondado no raio dado: retas e arcos de verdade."""
    P = np.asarray([(v[0], v[1]) for v in V], np.float64)
    R = [v[2] for v in V]
    n = len(P)
    arcs = []
    for i in range(n):
        A, C, B = P[i - 1], P[i], P[(i + 1) % n]
        u1 = (A - C) / np.linalg.norm(A - C)
        u2 = (B - C) / np.linalg.norm(B - C)
        half = math.acos(float(np.clip(u1 @ u2, -1.0, 1.0))) * 0.5
        t = min(R[i] / math.tan(half), 0.49 * np.linalg.norm(A - C), 0.49 * np.linalg.norm(B - C))
        r = t * math.tan(half)
        bis = (u1 + u2) / np.linalg.norm(u1 + u2)
        ctr = C + bis * (r / math.sin(half))
        t1, t2 = C + u1 * t, C + u2 * t
        a1 = math.atan2(t1[1] - ctr[1], t1[0] - ctr[0])
        a2 = math.atan2(t2[1] - ctr[1], t2[0] - ctr[0])
        da = (a2 - a1 + math.pi) % (2 * math.pi) - math.pi
        m = max(2, int(abs(da) * r / step) + 1)
        arcs.append([ctr + r * np.array([math.cos(a1 + da * k / m), math.sin(a1 + da * k / m)]) for k in range(m + 1)])
    out = []
    for i in range(n):
        out.extend(arcs[i])
        a, b = arcs[i][-1], arcs[(i + 1) % n][0]
        m = int(np.linalg.norm(b - a) // step)
        for k in range(1, m):
            out.append(a + (b - a) * k / m)
    out.append(out[0])
    return np.asarray(out)


def flatten(g, h, lugares, water=None, again=False):
    """Cada lugar fica num patamar só (a mediana do chão dele), com talude suave de 90 m.
    again=True: segunda passada no fim do assado (ruas, patamares de lote e campos mexem no chão
    em volta), no mesmo nível da primeira e com talude curto."""
    for a in lugares:
        r = 0.5 * math.hypot(a["w"], a["d"]) + 140.0
        c0 = max(0, int((a["x"] - r - g.x0) / g.res))
        c1 = min(g.w, int((a["x"] + r - g.x0) / g.res) + 2)
        r0 = max(0, int((a["z"] - r - g.z0) / g.res))
        r1 = min(g.h, int((a["z"] + r - g.z0) / g.res) + 2)
        X, Z = np.meshgrid(g.xs[c0:c1], g.zs[r0:r1])
        c, s = math.cos(a["rot"]), math.sin(a["rot"])
        dx, dz = X - a["x"], Z - a["z"]
        lx = dx * c - dz * s
        lz = dx * s + dz * c
        ex = np.maximum(np.abs(lx) - a["w"] * 0.5, 0.0)
        ez = np.maximum(np.abs(lz) - a["d"] * 0.5, 0.0)
        out = np.hypot(ex, ez)
        win = h[r0:r1, c0:c1]
        inside = out <= 0.0
        if again and "nivel" in a:
            level = a["nivel"]
            wgt = 1.0 - smoothstep(4.0, 30.0, out)
        else:
            level = float(np.median(win[inside])) if inside.any() else float(win.mean())
            level = max(level, 3.0)          # nunca abaixo do mar
            a["nivel"] = level
            wgt = 1.0 - smoothstep(10.0, 100.0, out)
        if water is not None:
            wgt = np.where(water[r0:r1, c0:c1], 0.0, wgt)   # rio e mar ficam como estão
        h[r0:r1, c0:c1] = win * (1.0 - wgt) + level * wgt
    return h


def roads(a):
    """Vias de dentro do lugar (classe pista_aviao: o jogo dá a largura; o GPS e o trânsito não usam)."""
    t = a["tipo"]
    out = []
    if t == "autodromo":
        loop = to_world(a, _fillet_loop(TRACADO))
        out.append({"nome": a["nome"], "cls": "pista_aviao", "pts": loop, "largura": PISTA_LARGURA, "lugar": a["i"]})
        pit = to_world(a, [(-470, 330), (-430, 362), (-380, 372), (300, 372), (360, 362), (410, 330)])
        from geo import resample
        out.append({"nome": "Pista dos Boxes", "cls": "pista_aviao", "pts": resample(pit, 10.0), "largura": BOX_LARGURA, "lugar": a["i"]})
    elif t == "aeroporto":
        from geo import resample
        L = a["d"] * 0.5 - 70.0
        out.append({"nome": "Pista de Pouso", "cls": "pista_aviao", "pts": resample(to_world(a, [(-150, -L), (-150, L)]), 25.0),
                    "largura": PISTA_POUSO, "lugar": a["i"]})
        out.append({"nome": "Pista de Táxi", "cls": "pista_aviao", "pts": resample(to_world(a, [(40, -L + 40), (40, L - 40)]), 25.0),
                    "largura": TAXI, "lugar": a["i"]})
        for zz in (-L + 60, -L * 0.33, L * 0.33, L - 60):
            out.append({"nome": "Pista de Táxi", "cls": "pista_aviao", "pts": resample(to_world(a, [(-150, zz), (40, zz)]), 10.0),
                        "largura": TAXI, "lugar": a["i"]})
        out.append({"nome": "Pista de Táxi", "cls": "pista_aviao", "pts": resample(to_world(a, [(40, -150), (110, -150)]), 10.0),
                    "largura": TAXI, "lugar": a["i"]})
        out.append({"nome": "Pista de Táxi", "cls": "pista_aviao", "pts": resample(to_world(a, [(40, 150), (110, 150)]), 10.0),
                    "largura": TAXI, "lugar": a["i"]})
    return out


def _b(a, K, kind, lx, lz, w, d, floors, rot_off=0.0, pal=0, flags=0):
    p = to_world(a, [(lx, lz)])[0]
    return {"x": float(p[0]), "z": float(p[1]), "w": float(w), "d": float(d), "rot": float(a["rot"] + rot_off), "floors": int(floors),
            "kind": K[kind], "pal": pal, "flags": flags, "dist": a.get("dist", 0)}


def _area(a, tipo, lx, lz, w, d, rot_off=0.0, **extra):
    p = to_world(a, [(lx, lz)])[0]
    out = {"tipo": tipo, "x": float(p[0]), "z": float(p[1]), "w": float(w), "d": float(d), "rot": float(a["rot"] + rot_off),
           "dist": a.get("dist", 0)}
    out.update(extra)
    return out


def contents(a, K, FL_GLASS):
    """Prédios e áreas de dentro do lugar. A área grande (o lugar todo) leva a lista `predios`
    com o uso de cada prédio, para a frente dos interiores achar pelo centro."""
    t = a["tipo"]
    bs, areas, uses = [], [], []

    def add(use, b):
        bs.append(b)
        if use:
            uses.append({"uso": use, "c": [round(b["x"], 1), round(b["z"], 1)]})

    if t == "autodromo":
        # boxes de frente para a pista dos boxes, do lado de fora da reta; paddock atrás
        for k in range(4):
            add("boxes", _b(a, K, "galpao", -330 + k * 170, 395, 160, 22, 2, math.pi, pal=11))
        add("torre_controle", _b(a, K, "torre", 360, 410, 16, 16, 8, math.pi, pal=5, flags=FL_GLASS))
        add("centro_medico", _b(a, K, "campus", -520, 420, 36, 20, 2, math.pi, pal=9))
        areas.append(_area(a, "paddock", -40, 440, 820, 60))
        areas.append(_area(a, "largada", -50, 330, 4.0, PISTA_LARGURA))
        # arquibancadas: a de dentro da reta (frente para a reta) e as das curvas
        for k in range(3):
            areas.append(_area(a, "arquibancada", -300 + k * 250, 290, 220, 36, 0.0, coberta=(k == 1)))
        areas.append(_area(a, "arquibancada", 540, 420, 130, 30, math.pi))
        areas.append(_area(a, "arquibancada", -660, -260, 120, 30, math.pi * 0.5))
        areas.append(_area(a, "arquibancada", 0, -262, 200, 30, math.pi))   # dentro, de frente para a reta oposta
    elif t == "aeroporto":
        add("terminal", _b(a, K, "terminal", 330, 0, 320, 60, 3, -math.pi * 0.5, pal=5, flags=FL_GLASS))
        add("torre_controle", _b(a, K, "torre", 300, -400, 14, 14, 10, -math.pi * 0.5, pal=5, flags=FL_GLASS))
        for k, zz in enumerate((-760, -680, 680, 760)):
            add("hangar", _b(a, K, "hangar", 160, zz, 70, 60, 1, -math.pi * 0.5, pal=7))
        areas.append(_area(a, "patio_aviao", 190, 0, 200, 620))
        areas.append(_area(a, "estacionamento", 330, 330, 80, 200))
    elif t == "zoologico":
        add("bilheteria", _b(a, K, "comercio", 0, a["d"] * 0.5 - 14, 18, 10, 1, 0.0, pal=3))
        add("veterinaria", _b(a, K, "campus", -a["w"] * 0.5 + 40, -a["d"] * 0.5 + 30, 34, 16, 2, math.pi, pal=9))
        add("lanchonete", _b(a, K, "comercio", 0, 0, 16, 12, 1, 0.0, pal=6))
        k = 0
        for zz in (-105, 105):
            for xx in (-175, -60, 60, 175):
                areas.append(_area(a, "recinto", xx, zz, 95, 120, 0.0 if zz > 0 else math.pi, especie=ESPECIES[k % len(ESPECIES)],
                                   lago=ESPECIES[k % len(ESPECIES)] in ("anta", "capivara", "jacaré-de-papo-amarelo")))
                k += 1
    elif t == "camping":
        add("recepcao", _b(a, K, "chale", -a["w"] * 0.5 + 12, a["d"] * 0.5 - 10, 12, 8, 1, 0.0, pal=4))
        add("banheiro", _b(a, K, "casa", a["w"] * 0.5 - 12, a["d"] * 0.5 - 10, 12, 7, 1, 0.0, pal=8))
        areas.append(_area(a, "camping", 0, -8, a["w"] - 10, a["d"] - 30))
    big = {"tipo": t, "x": a["x"], "z": a["z"], "w": a["w"], "d": a["d"], "rot": a["rot"], "dist": a.get("dist", 0),
           "nome": a["nome"], "predios": uses}
    return bs, [big] + areas


def settle(g, h, a, streets, buildings, water, radius=1500.0, step=30.0, others=()):
    """Lugar fora da cidade (camping): procura perto do ponto pedido um retângulo sem rua, sem
    prédio, sem água e com pouca ladeira, e move o lugar para lá (o chão é nivelado de novo)."""
    from scipy.spatial import cKDTree
    from geo import resample
    sp = [resample(np.asarray(st["pts"], np.float64), 6.0) for st in streets]
    sp = np.vstack(sp) if sp else np.zeros((1, 2)) + 1e9
    bp = np.array([[b["x"], b["z"]] for b in buildings]) if buildings else np.zeros((1, 2)) + 1e9
    ts, tb = cKDTree(sp), cKDTree(bp)
    r = 0.5 * math.hypot(a["w"], a["d"])
    best = None
    x0, z0 = a["x"], a["z"]
    for dx in np.arange(-radius, radius + 1, step):
        for dz in np.arange(-radius, radius + 1, step):
            cx, cz = x0 + dx, z0 + dz
            dist = math.hypot(dx, dz)
            if best is not None and dist >= best[0]:
                continue
            if ts.query([cx, cz])[0] < r + 25.0 or tb.query([cx, cz])[0] < r + 15.0:
                continue
            if others and blocked(g, others, np.array([[cx, cz]]), r + 40.0)[0]:
                continue
            xs = cx + np.linspace(-r, r, 9)
            zs = cz + np.linspace(-r, r, 9)
            X, Z = np.meshgrid(xs, zs)
            if g.nearest(water.astype(np.uint8), X.ravel(), Z.ravel()).max() > 0:
                continue
            hh = g.sample(h, X.ravel(), Z.ravel())
            if hh.max() - hh.min() > 9.0 or hh.min() < 1.5:
                continue
            best = (dist, cx, cz)
    if best is not None:
        a["x"], a["z"] = float(best[1]), float(best[2])
        a.pop("nivel", None)
        flatten(g, h, [a], water)
    return best is not None


def reserve_mask(g, lugares, grow=20.0):
    m = np.zeros(g.shape(), bool)
    if not lugares:
        return m
    polys = [poly(a, grow) for a in lugares]
    return g.mask_array(polys, scale=1) > 0


def blocked(g, lugares, pts, grow=20.0):
    """Quais pontos caem dentro de algum lugar (para tirar ruas e prédios de lá)."""
    p = np.asarray(pts, np.float64).reshape(-1, 2)
    hit = np.zeros(len(p), bool)
    for a in lugares:
        c, s = math.cos(a["rot"]), math.sin(a["rot"])
        dx, dz = p[:, 0] - a["x"], p[:, 1] - a["z"]
        lx = dx * c - dz * s
        lz = dx * s + dz * c
        hit |= (np.abs(lx) < a["w"] * 0.5 + grow) & (np.abs(lz) < a["d"] * 0.5 + grow)
    return hit


_ = ndimage
