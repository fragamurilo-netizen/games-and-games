#!/usr/bin/env python3
"""Gera data/objects/pracas.json: as peças das praças do mapa (coreto, chafariz, obelisco,
escultura, luminárias, bancos, gola de árvore, brinquedão, quadra, varal de luzes).

Mesmo formato de tools/content/objetos_interiores.py (frente = +Z, tam = [x, z, altura]).
O telhado do coreto não está aqui: ele é desenhado por praca_render.gd, para poder sumir quando o
jogador entra embaixo. A água também é do praca_render.gd (material animado).
Rodar: python3 tools/content/objetos_pracas.py   (reescreve data/objects/pracas.json)
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import objetos_interiores as oi  # noqa: E402

box, rbox, cyl, sph, emit, tube, slot, r3 = oi.box, oi.rbox, oi.cyl, oi.sph, oi.emit, oi.tube, oi.slot, oi.r3
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "objects", "pracas.json")
OBJ = []
TAU = math.tau

IRON = {"p": "liso", "a": "#23382f", "r": 0.5, "m": 0.45}
DARK = {"p": "liso", "a": "#2b2e31", "r": 0.5, "m": 0.5}
STONE = {"p": "cimento", "a": "#c6bda8", "r": 0.8}
PALE = {"p": "cimento", "a": "#dcd6c8", "r": 0.7}
GRANITE = {"p": "cimento", "a": "#8b8882", "r": 0.45}
BRONZE = {"p": "liso", "a": "#6d5a34", "r": 0.4, "m": 0.75}
PATINA = {"p": "liso", "a": "#4f7a68", "r": 0.6, "m": 0.4}
WOOD = {"p": "madeira", "a": "#8a5a34", "b": "#5a3820", "s": 2.0, "r": 0.55}
CORTEN = {"p": "liso", "a": "#8a4a28", "r": 0.8, "m": 0.35, "v": 2.0}


def add(id, nome, tam, parts, massa=400, tags=None, atividades=None, slots=None, cores=None, valor=500, **kw):
    d = {"id": id, "nome": nome, "fisica": {"tipo": "fixo", "massa": massa}, "tam": r3(tam), "tags": (tags or []) + ["parque"],
         "atividades": atividades or [], "slots": slots or [], "partes": parts, "valor": valor, "monta": "chao"}
    if cores:
        d["cores"] = cores
    d.update(kw)
    OBJ.append(d)


def ngon(r, n=8, off=0.5):
    return [[round(r * math.cos((i + off) * TAU / n), 4), round(r * math.sin((i + off) * TAU / n), 4)] for i in range(n)]


def prism(y, r, h, m, n=8, top=1.0, c=None):
    p = {"f": "prisma", "t": r3((0, y, 0)), "poly": ngon(r, n), "topo": [round(top, 4), round(top, 4)], "h": round(h, 4), "m": m}
    if c:
        p["c"] = c
    return p


def ring(r, y, thick, m, n=28, seg=6, a0=0.0, a1=TAU):
    return tube([(r * math.cos(a0 + (a1 - a0) * i / n), y, r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)], [thick], m, seg)


def polar(r, a, y=0.0):
    return (r * math.cos(a), y, r * math.sin(a))


# =================================================================== CORETO
# Octógono de 6,4 m: a face da frente (+Z) tem a escada, as outras têm guarda-corpo de ferro.
R, FLOOR = 3.35, 0.9
parts = [prism(0.0, R + 0.22, 0.16, GRANITE), prism(0.16, R, FLOOR - 0.28, "$parede"), prism(FLOOR - 0.12, R + 0.14, 0.12, PALE),
         prism(FLOOR, R - 0.12, 0.012, {"p": "ladrilho_hidraulico", "a": "#d9cfb6", "b": "#8c3b2c", "s": 1.0})]
apo = R * math.cos(TAU / 16)
for k in range(8):
    a = (k + 0.5) * TAU / 8
    x, _, z = polar(R - 0.28, a)
    parts += [rbox((x, FLOOR + 0.12, z), (0.3, 0.24, 0.3), PALE, 0.02, None, (0, -math.degrees(a), 0)),
              cyl((x, FLOOR + 0.24, z), 0.085, 0.1, IRON, 0.065, 14), cyl((x, FLOOR + 0.34, z), 0.055, 2.1, IRON, 0.048, 14),
              cyl((x, FLOOR + 1.25, z), 0.075, 0.05, IRON, None, 14), cyl((x, FLOOR + 2.42, z), 0.06, 0.14, IRON, 0.12, 14)]
    # painel da base e mãos-francesas curvas de um lado e do outro da coluna
    m = k * TAU / 8 + TAU / 4
    nx, _, nz = polar(1.0, m)
    tx, tz = -nz, nx
    yaw = 90 - math.degrees(m)
    side = 2 * R * math.sin(TAU / 16)
    if k != 0:
        parts.append(rbox((nx * apo, 0.47, nz * apo), (side - 0.7, 0.34, 0.03), PALE, 0.012, None, (0, yaw, 0)))
        rail = apo - 0.27
        half = side * 0.5 - 0.22
        for y, th in ((FLOOR + 0.14, 0.018), (FLOOR + 0.78, 0.016), (FLOOR + 0.92, 0.028)):
            parts.append(tube([(nx * rail + tx * s * half, y, nz * rail + tz * s * half) for s in (-1, 1)], [th], IRON, 8))
        n = 9
        for i in range(n):
            u = (i + 0.5) / n * 2 - 1
            px, pz = nx * rail + tx * u * half, nz * rail + tz * u * half
            parts.append(tube([(px, FLOOR + 0.14, pz), (px, FLOOR + 0.78, pz)], [0.009], IRON, 5))
            q = [(px + tx * 0.07 * math.cos(t), FLOOR + 0.46 + 0.11 * math.sin(t), pz + tz * 0.07 * math.cos(t)) for t in [j * TAU / 10 for j in range(11)]]
            if i % 2 == 0:
                parts.append(tube(q, [0.007], IRON, 5))
    # lambrequim: arcos de ferro rendado entre as colunas
    top = apo - 0.27
    half = side * 0.5 - 0.12
    for s in (-1, 1):
        ex, ez = nx * top + tx * s * half, nz * top + tz * s * half
        parts.append(tube([(ex, FLOOR + 1.85, ez), (ex - tx * s * 0.1, FLOOR + 2.15, ez - tz * s * 0.1), (ex - tx * s * 0.35, FLOOR + 2.38, ez - tz * s * 0.35), (ex - tx * s * 0.7, FLOOR + 2.46, ez - tz * s * 0.7)], [0.016], IRON, 6))
        parts.append(tube([(ex - tx * s * (0.22 + 0.1 * math.cos(t)), FLOOR + 2.3 + 0.1 * math.sin(t), ez - tz * s * (0.22 + 0.1 * math.cos(t))) for t in [j * TAU / 10 for j in range(11)]], [0.008], IRON, 5))
    parts.append(rbox((nx * top, FLOOR + 2.56, nz * top), (side - 0.1, 0.12, 0.1), IRON, 0.02, None, (0, yaw, 0)))
# escada com degraus de granito e corrimão
for i in range(4):
    h = FLOOR * (4 - i) / 5
    parts.append(rbox((0, h * 0.5, apo + 0.16 + i * 0.3), (1.9, h, 0.34), GRANITE, 0.015))
for s in (-1, 1):
    parts += [rbox((s * 1.06, 0.4, apo + 0.55), (0.22, 0.8, 1.3), "$parede", 0.02), rbox((s * 1.06, 0.83, apo + 0.55), (0.3, 0.08, 1.38), PALE, 0.02),
              sph((s * 1.06, 1.05, apo + 1.05), (0.17, 0.17, 0.17), PALE), cyl((s * 1.06, 0.86, apo + 1.05), 0.12, 0.06, PALE, 0.07, 14)]
# lustre de globo no centro
parts += [tube([(0, FLOOR + 3.0, 0), (0, FLOOR + 2.3, 0)], [0.012], IRON, 6), emit((0, FLOOR + 2.2, 0), (0.22, 0.22, 0.22), "#ffe2ad", 3.0)]
add("coreto", "Coreto", (7.0, 7.0, 3.7), parts, 9000, ["marco"], ["conversar"], None,
    {"$parede": [{"p": "reboco", "a": "#e3d3a8", "s": 0.7}, {"p": "reboco", "a": "#d9b7a0", "s": 0.7}, {"p": "reboco", "a": "#c9d6cf", "s": 0.7}]}, 90000)

# =================================================================== CHAFARIZ
# Bacia de pedra em oito lóbulos, coluna e duas taças. A borda da taça de cima fica em 2,48 m:
# é de lá que saem os jatos de plaza_life.gd.
def lobes(r, amp, n=8, m=64):
    return [[round((r + amp * abs(math.cos(n * 0.5 * i * TAU / m))) * math.cos(i * TAU / m), 4), round((r + amp * abs(math.cos(n * 0.5 * i * TAU / m))) * math.sin(i * TAU / m), 4)] for i in range(m)]


rim = [(q[0], 0.62, q[1]) for q in lobes(3.55, 0.35)]
parts = [{"f": "prisma", "t": [0, 0, 0], "poly": lobes(3.95, 0.35), "topo": [1, 1], "h": 0.14, "m": GRANITE},
         {"f": "prisma", "t": [0, 0.14, 0], "poly": lobes(3.55, 0.35), "topo": [1, 1], "h": 0.34, "m": STONE},
         tube(rim + rim[:1], [0.17], PALE, 10)]
prof = [(0.75, 0.40), (0.78, 0.55), (0.5, 0.7), (0.34, 0.95), (0.42, 1.12), (0.3, 1.3)]
for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
    parts.append(cyl((0, y0, 0), r0, y1 - y0, STONE, r1, 24))
parts += [cyl((0, 1.28, 0), 0.32, 0.26, STONE, 1.75, 36), cyl((0, 1.54, 0), 1.78, 0.08, PALE, 1.78, 36), ring(1.72, 1.62, 0.06, PALE, 36, 8),
          cyl((0, 1.5, 0), 0.24, 0.35, STONE, 0.17, 20), cyl((0, 1.85, 0), 0.2, 0.38, STONE, 0.14, 20), cyl((0, 2.2, 0), 0.18, 0.2, STONE, 1.03, 30),
          cyl((0, 2.4, 0), 1.06, 0.05, PALE, 1.06, 30), ring(1.02, 2.46, 0.045, PALE, 30, 8),
          cyl((0, 2.42, 0), 0.16, 0.3, STONE, 0.1, 16), sph((0, 2.82, 0), (0.17, 0.2, 0.17), BRONZE), cyl((0, 2.98, 0), 0.05, 0.22, BRONZE, 0.0, 12)]
for k in range(8):
    x, _, z = polar(0.62, k * TAU / 8)
    parts.append(sph((x, 0.72, z), (0.13, 0.24, 0.13), PALE))
add("chafariz_pedra", "Chafariz de pedra", (7.6, 7.6, 0.8), parts, 12000, ["marco"], ["conversar"], None, None, 120000)

# =================================================================== MONUMENTOS
parts = [prism(0, 2.5, 0.18, GRANITE, 4), prism(0.18, 2.1, 0.18, GRANITE, 4), prism(0.36, 1.5, 0.12, PALE, 4), prism(0.48, 1.32, 1.45, STONE, 4, 0.94),
         prism(1.93, 1.42, 0.14, PALE, 4), prism(2.07, 1.12, 0.16, PALE, 4, 0.75), prism(2.23, 0.72, 5.2, PALE, 4, 0.62), prism(7.43, 0.445, 0.55, PALE, 4, 0.02)]
for k in range(4):
    a = k * TAU / 4
    nx, nz = math.sin(a), math.cos(a)
    parts.append(rbox((nx * 0.92, 1.2, nz * 0.92), (0.95, 0.72, 0.05), BRONZE, 0.012, None, (0, math.degrees(a), 0)))
    for i in range(4):
        parts.append(box((nx * 0.95, 1.42 - i * 0.13, nz * 0.95), (0.7 - 0.12 * (i % 2), 0.035, 0.012), PATINA, None, (0, math.degrees(a), 0)))
    wreath = [(nx * 0.56 + math.cos(t) * 0.24 * nz, 2.85 + 0.24 * math.sin(t), nz * 0.56 - math.cos(t) * 0.24 * nx) for t in [j * TAU / 18 for j in range(19)]]
    parts.append(tube(wreath, [0.045], PATINA, 6))
add("obelisco", "Obelisco da fundação", (3.0, 3.0, 8.0), parts, 15000, ["marco"], [], None, None, 60000)

parts = [prism(0, 1.7, 0.4, GRANITE, 24)]
for k, (a, tilt, rr) in enumerate([(0.0, 0.35, 1.9), (2.1, 0.5, 1.6), (4.2, 0.28, 1.35)]):
    pts = []
    for i in range(33):
        t = i / 32 * TAU * 0.82
        x, y = rr * math.cos(t - 1.2), 2.3 + k * 0.25 + rr * math.sin(t - 1.2) * 1.05
        z = math.sin(t * 1.5 + a) * tilt
        pts.append((x * math.cos(a) - z * math.sin(a), max(y, 0.4), x * math.sin(a) + z * math.cos(a)))
    parts.append(tube(pts, [0.17 - 0.03 * k], "$aco", 10))
add("escultura_aneis", "Escultura em aço", (3.2, 3.2, 4.4), parts, 3000, ["marco"], [], None,
    {"$aco": [CORTEN, {"p": "liso", "a": "#b3261e", "r": 0.35, "m": 0.2}, {"p": "liso", "a": "#1f5fa0", "r": 0.35, "m": 0.2}]}, 45000)

# =================================================================== LUZ
parts = [cyl((0, 0, 0), 0.23, 0.1, IRON, 0.2, 16), cyl((0, 0.1, 0), 0.16, 0.42, IRON, 0.085, 16), cyl((0, 0.52, 0), 0.105, 0.05, IRON, None, 16),
         cyl((0, 0.57, 0), 0.06, 2.6, IRON, 0.042, 14), cyl((0, 1.35, 0), 0.07, 0.05, IRON, None, 14), cyl((0, 3.12, 0), 0.065, 0.07, IRON, None, 14),
         tube([(0, 3.15, 0), (0, 3.62, 0)], [0.03, 0.02], IRON, 8), cyl((0, 3.56, 0), 0.05, 0.06, IRON, 0.11, 14), sph((0, 3.8, 0), (0.19, 0.19, 0.19), {"p": "liso", "a": "#fff0cf", "e": 1.6, "ec": "#ffdca0"}),
         cyl((0, 3.97, 0), 0.07, 0.09, IRON, 0.0, 12)]
for s in (-1, 1):
    parts += [tube([(0, 2.95, 0), (s * 0.2, 2.85, 0), (s * 0.44, 2.95, 0), (s * 0.5, 3.12, 0)], [0.022], IRON, 8),
              tube([(s * 0.05, 3.1, 0), (s * 0.2, 3.13, 0), (s * 0.27, 3.03, 0), (s * 0.19, 2.97, 0)], [0.012], IRON, 6),
              cyl((s * 0.5, 3.1, 0), 0.05, 0.06, IRON, 0.1, 14), sph((s * 0.5, 3.32, 0), (0.17, 0.17, 0.17), {"p": "liso", "a": "#fff0cf", "e": 1.6, "ec": "#ffdca0"}),
              cyl((s * 0.5, 3.47, 0), 0.06, 0.08, IRON, 0.0, 12)]
add("lampiao_praca", "Lampião de três globos", (0.34, 0.34, 4.0), parts, 160, ["poste"], [], None, None, 2800)

parts = [rbox((0, 0.03, 0), (0.34, 0.06, 0.34), DARK, 0.01), rbox((0, 2.1, 0), (0.13, 4.2, 0.13), DARK, 0.02), rbox((0, 4.24, 0.42), (0.15, 0.07, 1.0), DARK, 0.02),
         emit((0, 4.2, 0.5), (0.11, 0.02, 0.75), "#fff0d4", 3.5)]
add("luminaria_led", "Luminária de LED", (0.3, 0.3, 4.3), parts, 90, ["poste"], [], None, None, 2400)

parts = []
for s in (-1, 1):
    parts += [cyl((s * 5.0, 0, 0), 0.07, 4.0, "madeira_escura", 0.055, 12), cyl((s * 5.0, 0, 0), 0.16, 0.12, "cimento_liso", None, 14)]
line = [(-5 + i * 10 / 20, 3.9 - 0.75 * (1 - ((i - 10) / 10) ** 2), 0) for i in range(21)]
parts.append(tube(line, [0.012], "borracha_preta", 5))
for i in range(1, 20):
    x, y, _ = line[i]
    parts += [cyl((x, y - 0.09, 0), 0.018, 0.08, "plastico_preto", None, 8), sph((x, y - 0.14, 0), (0.05, 0.065, 0.05), {"p": "liso", "a": ["#ffd98a", "#ffc36b", "#fff0cf"][i % 3], "e": 2.4, "ec": "#ffcf80"})]
add("varal_luzes", "Varal de lâmpadas", (10.2, 0.3, 4.0), parts, 60, [], [], None, None, 700, bloqueia=False)

# =================================================================== BANCOS E GOLAS
parts = []
for s in (-1, 1):
    parts.append(rbox((s * 0.72, 0.21, 0), (0.22, 0.42, 0.46), PALE, 0.03))
for i in range(5):
    parts.append(rbox((0, 0.455, -0.19 + i * 0.095), (2.0, 0.045, 0.08), WOOD, 0.012))
add("banco_ripado", "Banco ripado sem encosto", (2.0, 0.5, 0.5), parts, 120, ["banco", "assento"], ["descansar"],
    [slot((x, 0, 0), (x, 0, 0.7), 0, "sentado", 0.47) for x in (-0.5, 0.5)], None, 1400)

# banco curvo: arco de 60 graus com raio de 4,6 m; a origem fica no meio do banco, o centro do arco em +Z
RB = 4.6
parts = []
for r, y, w, h, m in ((RB, 0.21, 0.34, 0.42, PALE), (RB, 0.455, 0.52, 0.07, "$assento")):
    n = 14
    for i in range(n):
        a = math.radians(-30 + 60 * (i + 0.5) / n)
        parts.append(box((r * math.sin(a), y, RB - r * math.cos(a)), (2 * r * math.sin(math.radians(30 / n)) + 0.03, h, w), m, None, (0, -math.degrees(a), 0)))
add("banco_curvo", "Banco curvo de concreto", (4.7, 1.0, 0.5), parts, 900, ["banco", "assento"], ["descansar", "conversar"],
    [slot((RB * math.sin(a), 0, RB - RB * math.cos(a)), (RB * math.sin(a) * 0.86, 0, RB - RB * math.cos(a) + 0.65), 0, "sentado", 0.48) for a in (-0.35, 0.0, 0.35)],
    {"$assento": [GRANITE, WOOD, {"p": "cimento", "a": "#b9886c", "r": 0.6}]}, 3800, bloqueia=False)

def tree_seat(id, nome, r, wood):
    parts = []
    n = 20
    for i in range(n):
        a = (i + 0.5) * TAU / n
        x, _, z = polar(r, a)
        w = 2 * r * math.tan(math.pi / n)
        parts += [box((x, 0.21, z), (w + 0.02, 0.42, 0.3), PALE, None, (0, 90 - math.degrees(a), 0)),
                  box((x, 0.45, z), (w + 0.05, 0.06, 0.5), WOOD if wood else GRANITE, None, (0, 90 - math.degrees(a), 0))]
    parts.append(cyl((0, 0, 0), r - 0.1, 0.3, "canteiro_terra", None, 28))
    add(id, nome, (2 * r + 0.5, 2 * r + 0.5, 0.48), parts, 1500, ["banco", "assento"], ["descansar"],
        [slot(polar(r, a), polar(r + 0.6, a), round(90 - math.degrees(a)), "sentado", 0.48) for a in (0.0, TAU / 3, 2 * TAU / 3)], None, 4500)


tree_seat("gola_banco", "Banco em volta da árvore", 1.45, True)
tree_seat("gola_banco_grande", "Banco em volta da árvore grande", 2.2, False)

W, D = 3.6, 1.5
parts = [rbox((0, 0.275, s * (D * 0.5 - 0.08)), (W, 0.55, 0.16), "$pedra", 0.02) for s in (-1, 1)] + \
        [rbox((s * (W * 0.5 - 0.08), 0.275, 0), (0.16, 0.55, D - 0.3), "$pedra", 0.02) for s in (-1, 1)] + \
        [box((0, 0.22, 0), (W - 0.3, 0.44, D - 0.3), "canteiro_terra")]
add("jardineira_granito", "Jardineira de granito", (W, D, 0.55), parts, 2200, [], [], None,
    {"$pedra": [GRANITE, PALE, {"p": "cimento", "a": "#5c5b59", "r": 0.4}]}, 3200)

parts = [cyl((0, 0, 0), 0.36, 0.06, "cimento_liso", None, 20), cyl((0, 0.06, 0), 0.16, 0.6, "cimento_liso", 0.13, 18), cyl((0, 0.66, 0), 0.62, 0.08, "granilite", None, 32)]
for k in range(4):
    x, _, z = polar(1.0, (k + 0.5) * TAU / 4)
    parts += [cyl((x, 0, z), 0.13, 0.38, "cimento_liso", 0.11, 16), cyl((x, 0.38, z), 0.21, 0.07, "granilite", None, 24)]
add("mesa_redonda_praca", "Mesa redonda com bancos", (2.4, 2.4, 0.75), parts, 700, ["mesa_cafe", "assento"], ["conversar", "descansar"],
    [slot(polar(0.95, (k + 0.5) * TAU / 4), polar(1.5, (k + 0.5) * TAU / 4), round(270 - math.degrees((k + 0.5) * TAU / 4)), "sentado_mesa", 0.45) for k in range(4)], None, 1700)

# =================================================================== CARAMANCHÃO
parts = []
for i in range(5):
    x = -3.0 + i * 1.5
    arch = [(x, 0, -1.3), (x, 1.9, -1.3), (x, 2.45, -1.0), (x, 2.75, -0.45), (x, 2.8, 0), (x, 2.75, 0.45), (x, 2.45, 1.0), (x, 1.9, 1.3), (x, 0, 1.3)]
    parts.append(tube(arch, [0.045], IRON, 8))
for z, y in ((-1.3, 1.0), (-1.3, 1.9), (-1.0, 2.45), (0, 2.8), (1.0, 2.45), (1.3, 1.9), (1.3, 1.0)):
    parts.append(tube([(-3.0, y, z), (3.0, y, z)], [0.02], IRON, 6))
rows = [(-2.6, -0.95), (-1.3, 0.95), (0.0, -0.95), (1.3, 0.95), (2.6, -0.95), (-2.6, 0.75), (2.6, 0.75), (0.0, 0.8)]
for k, (x, z) in enumerate(rows):
    parts.append({"f": "copa", "t": r3((x, 2.5, z)), "raio": 0.75, "n": 7, "semente": 11 + k, "folha": ["flor", "miuda"] if k % 3 else ["miuda", "redonda"],
                  "a": "#a8246e" if k % 3 else "#3a6428", "b": "#e25aa4" if k % 3 else "#79a03e"})
for k, (x, z) in enumerate([(-3.0, -1.35), (0.0, -1.35), (3.0, -1.35), (-1.5, 1.35), (1.5, 1.35)]):
    parts.append({"f": "copa", "t": r3((x, 1.0, z)), "raio": 0.5, "n": 6, "semente": 31 + k, "folha": ["miuda", "redonda"], "a": "#3a6428", "b": "#79a03e"})
for s in (-1, 1):
    parts += [rbox((0, 0.44, s * 0.92), (3.2, 0.06, 0.4), WOOD, 0.015)] + [rbox((x, 0.21, s * 0.92), (0.1, 0.42, 0.34), PALE, 0.015) for x in (-1.3, 0, 1.3)]
add("caramanchao", "Caramanchão com primavera", (6.2, 2.9, 2.9), parts, 700, ["banco", "assento"], ["descansar", "conversar"],
    [slot((x, 0, s * 0.92), (x, 0, s * 0.3), 180 if s > 0 else 0, "sentado", 0.47) for x in (-0.8, 0.8) for s in (-1, 1)], None, 9000, bloqueia=False)

# =================================================================== BRINQUEDOS
RED, YEL, BLU, GRN = ({"p": "liso", "a": c, "r": 0.4} for c in ("#c8372d", "#e9b02c", "#2c6cb0", "#3f8f4f"))
parts = []
for tx, h, roof in ((-1.7, 1.25, RED), (1.5, 0.95, BLU)):
    parts += [cyl((tx + sx * 0.6, 0, sz * 0.6), 0.055, h + 1.75, WOOD, None, 12) for sx in (-1, 1) for sz in (-1, 1)]
    parts += [rbox((tx, h, 0), (1.35, 0.08, 1.35), WOOD, 0.015),
              {"f": "prisma", "t": r3((tx, h + 1.7, 0)), "poly": [[-0.95, -0.95], [0.95, -0.95], [0.95, 0.95], [-0.95, 0.95]], "topo": [0.03, 0.03], "h": 0.75, "m": roof}]
    parts += [rbox((tx, h + 0.4, -0.62), (1.15, 0.62, 0.05), YEL, 0.02)]
# ponte de tábuas entre as torres
for i in range(9):
    u = i / 8
    x = -1.0 + u * 1.85
    y = 1.25 + (0.95 - 1.25) * u - 0.12 * math.sin(math.pi * u)
    parts.append(rbox((x, y, 0), (0.18, 0.05, 1.0), WOOD, 0.01))
for s in (-1, 1):
    parts.append(tube([(-1.05, 1.95, s * 0.55), (-0.1, 1.72, s * 0.55), (0.9, 1.65, s * 0.55)], [0.025], GRN, 8))
    parts.append(tube([(-1.05, 1.6, s * 0.55), (-0.1, 1.38, s * 0.55), (0.9, 1.3, s * 0.55)], [0.018], GRN, 8))
# escorregador curvo da torre alta e reto da baixa
chute = [(-1.7, 1.27, 0.65), (-1.72, 1.2, 1.0), (-1.85, 0.75, 1.75), (-2.05, 0.38, 2.4), (-2.2, 0.26, 2.9)]
for off in (-0.25, 0.25):
    parts.append(tube([(x + off, y + 0.12, z) for x, y, z in chute], [0.04], YEL, 8))
for (x0, y0, z0), (x1, y1, z1) in zip(chute, chute[1:]):
    L = math.dist((y0, z0), (y1, z1))
    parts.append(rbox(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (0.5, 0.04, L + 0.06), YEL, 0.012, None, (math.degrees(math.atan2(y0 - y1, z1 - z0)), 0, 0)))
# parede de escalada e escada
parts.append(rbox((2.35, 0.5, 0), (0.05, 1.2, 1.1), BLU, 0.015, None, (0, 0, 22)))
for i in range(7):
    parts.append(sph((2.42 - 0.04 * (i // 2), 0.2 + 0.13 * i, -0.35 + 0.35 * (i * 2 % 3)), (0.06, 0.05, 0.06), [RED, YEL, GRN][i % 3]))
for i in range(5):
    parts.append(tube([(-2.4, 0.22 + i * 0.24, -0.3), (-2.4, 0.22 + i * 0.24, 0.3)], [0.02], RED, 8))
for s in (-1, 1):
    parts.append(tube([(-2.4, 0, s * 0.3), (-2.4, 1.9, s * 0.3)], [0.025], RED, 8))
add("brinquedao", "Casa de brincar com escorregadores", (5.0, 1.6, 3.6), parts, 900, ["brinquedo"], ["brincar"],
    [slot((-1.7, 0, 1.6), (-2.2, 0, 3.2), 0, "sentado", 0.6), slot((1.5, 0, 0), (1.5, 0, 1.3), 180, "em_pe", 0.95)], None, 14000)

# =================================================================== QUADRA
# painel de alambrado de 3 m com tubo e tela
parts = [cyl((s * 1.5, 0, 0), 0.035, 3.2, GRN, None, 10) for s in (-1, 1)]
parts += [tube([(-1.5, y, 0), (1.5, y, 0)], [0.022], GRN, 8) for y in (0.12, 1.6, 3.15)]
mesh = {"p": "liso", "a": "#8f9a94", "r": 0.5, "m": 0.5}
for i in range(-6, 13):
    x0, x1 = -1.5 + i * 0.25, -1.5 + i * 0.25 + 3.0
    for flip in (1, -1):
        a = max(0.0, (-1.5 - x0) / 3.0)
        b = min(1.0, (1.5 - x0) / 3.0)
        if b - a > 0.02:
            parts.append(tube([(flip * (x0 + 3.0 * a), 0.12 + 3.03 * a, 0), (flip * (x0 + 3.0 * b), 0.12 + 3.03 * b, 0)], [0.0098], mesh, 3))
add("alambrado_quadra", "Alambrado da quadra", (3.0, 0.1, 3.2), parts, 90, [], [], None, None, 600)

parts = [rbox((-3.0, 1.1, 0), (0.22, 2.2, 0.22), PALE, 0.02), rbox((3.0, 1.1, 0), (0.22, 2.2, 0.22), PALE, 0.02), rbox((0, 1.1, 0), (6.0, 2.0, 0.16), "$base", 0.01)]
blobs = ["#e2a23a", "#2f7f8c", "#c8493a", "#f0dfb8", "#3c6b46", "#5a4a86"]
for i in range(26):
    a = i * 2.39996
    x, y = -2.6 + (i * 0.618 % 1) * 5.2, 0.45 + (i * 0.377 % 1) * 1.3
    r = 0.16 + (i * 0.713 % 1) * 0.3
    for s in (-1, 1):
        parts.append({"f": "cyl", "t": r3((x, y, s * (0.081 + 0.0006 * i))), "r": round(r, 3), "h": 0.004, "m": {"p": "reboco", "a": blobs[i % 6], "s": 0.6, "bump": 0.4}, "seg": 24 if i % 3 else 3, "rot": [90, 0, 0]})
add("mural_comunidade", "Mural pintado", (6.2, 0.24, 2.2), parts, 3500, [], [], None,
    {"$base": [{"p": "reboco", "a": "#2f5f8a", "s": 0.6}, {"p": "reboco", "a": "#a8432f", "s": 0.6}, {"p": "reboco", "a": "#d9b04a", "s": 0.6}]}, 2600)

parts = [prism(0, 0.95, 0.2, GRANITE, 4), prism(0.2, 0.72, 0.2, GRANITE, 4), prism(0.4, 0.45, 0.7, STONE, 4, 0.85), rbox((0, 2.6, 0), (0.18, 3.0, 0.18), WOOD, 0.02),
         rbox((0, 3.35, 0), (1.5, 0.17, 0.17), WOOD, 0.02), box((0, 2.95, 0.1), (0.5, 0.05, 0.02), PALE)]
add("cruzeiro_praca", "Cruzeiro de madeira", (1.4, 1.4, 4.1), parts, 700, ["marco"], [], None, None, 2500)

with open(OUT, "w", encoding="utf-8") as f:
    f.write("[\n" + ",\n".join(json.dumps(o, ensure_ascii=False) for o in OBJ) + "\n]\n")
print(len(OBJ), "objetos em", os.path.normpath(OUT))
