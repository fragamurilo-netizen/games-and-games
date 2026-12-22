#!/usr/bin/env python3
"""Gera data/objects/*.json: móveis, eletros, utensílios e objetos de vida dos interiores.

Cada objeto segue o formato de data/objects.json (receita de partes do ObjectBuilder).
Campos novos usados pelo gerador de interiores (scripts/world/interior/):
  "monta":      "chao" (padrão) | "parede" (pendurado, não ocupa chão) | "teto" | "sobre"
                (vai em cima de outro móvel) | "janela" (cortina, na frente de uma janela)
  "superficie": [altura, largura, profundidade] do tampo onde cabem objetos "sobre"
  "descricao":  texto ao examinar (E) quando não há outra interação

Rodar:  python3 tools/content/objetos_interiores.py   (reescreve data/objects/*.json)
Frente do objeto = +Z; tam = [largura X, profundidade Z, altura].
"""
import json
import math
import os

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
OUT = os.path.join(ROOT, "data", "objects")


def r3(v):
    return [round(float(x), 4) for x in v]


# ------------------------------------------------------------------ partes
def box(t, s, m, c=None, rot=None):
    p = {"f": "box", "t": r3(t), "s": r3(s), "m": m}
    if c:
        p["c"] = c
    if rot:
        p["rot"] = r3(rot)
    return p


def rbox(t, s, m, r=0.02, c=None, rot=None):
    if isinstance(r, str):  # rbox(t, s, m, cor, raio, rot)
        r, c = (c if isinstance(c, (int, float)) else 0.02), r
    p = {"f": "rbox", "t": r3(t), "s": r3(s), "m": m, "r": round(r, 4)}
    if c:
        p["c"] = c
    if rot:
        p["rot"] = r3(rot)
    return p


def cyl(t, r, h, m, r2=None, seg=14, c=None, rot=None):
    p = {"f": "cyl", "t": r3(t), "r": round(r, 4), "h": round(h, 4), "m": m, "seg": seg}
    if r2 is not None:
        p["r2"] = round(r2, 4)
    if c:
        p["c"] = c
    if rot:
        p["rot"] = r3(rot)
    return p


def sph(t, s, m, c=None, y0=None, y1=None, rot=None):
    p = {"f": "sph", "t": r3(t), "s": r3(s), "m": m}
    if c:
        p["c"] = c
    if y0 is not None:
        p["y0"] = y0
    if y1 is not None:
        p["y1"] = y1
    if rot:
        p["rot"] = r3(rot)
    return p


def glass(t, s, tint="#cfe3ea", op=0.3, rot=None):
    p = {"f": "glass", "t": r3(t), "s": r3(s), "tint": tint, "op": op}
    if rot:
        p["rot"] = r3(rot)
    return p


def emit(t, s, cor="#fff1d6", e=2.0):
    return {"f": "emit", "t": r3(t), "s": r3(s), "cor": cor, "e": e}


def tube(pts, rs, m, seg=8, c=None):
    p = {"f": "tube", "pts": [r3(q) for q in pts], "rs": [round(x, 4) for x in rs], "m": m, "seg": seg}
    if c:
        p["c"] = c
    return p


def ref(obj, t=(0, 0, 0), rot=None, var=None):
    p = {"f": "ref", "obj": obj, "t": r3(t)}
    if rot:
        p["rot"] = r3(rot)
    if var is not None:
        p["var"] = var
    return p


# ------------------------------------------------------------------ blocos de montar
def handle_bar(x, y, z, vertical=True, length=0.12, m="inox"):
    if vertical:
        return rbox((x, y, z), (0.018, length, 0.025), m, 0.008)
    return rbox((x, y, z), (length, 0.018, 0.025), m, 0.008)


def cabinet(w, d, h, body, door=None, ndoors=2, drawers=0, y0=0.08, plinth="plastico_preto", top=None, top_th=0.03, knob="inox", handles=True):
    """Armário: caixa, rodapé recuado, portas com fresta e puxador, gavetas em cima."""
    door = door or body
    parts = [box((0, y0 * 0.5, -0.02), (w - 0.04, y0, d - 0.06), plinth),
             rbox((0, y0 + (h - y0) * 0.5, 0), (w, h - y0, d), body, 0.008)]
    if top:
        parts.append(rbox((0, h + top_th * 0.5, 0.01), (w + 0.02, top_th, d + 0.02), top, 0.006))
    zf = d * 0.5 + 0.004
    dh = h - y0
    dr_h = 0.16
    used = 0.0
    for k in range(drawers):
        yy = h - 0.02 - dr_h * (k + 0.5) - 0.005 * k
        parts.append(rbox((0, yy, zf), (w - 0.03, dr_h - 0.012, 0.018), door, 0.004))
        if handles:
            parts.append(handle_bar(0, yy + 0.03, zf + 0.012, False, min(0.3, w * 0.3), knob))
        used += dr_h + 0.005
    if ndoors > 0:
        avail = dh - used - 0.02
        cy = y0 + 0.01 + avail * 0.5
        dw = (w - 0.03) / ndoors
        for k in range(ndoors):
            x = -w * 0.5 + 0.015 + dw * (k + 0.5)
            parts.append(rbox((x, cy, zf), (dw - 0.008, avail, 0.018), door, 0.004))
            if handles:
                hx = x + (dw * 0.5 - 0.06) * (1 if k % 2 == 0 else -1)
                parts.append(handle_bar(hx, cy + avail * 0.25 if avail > 0.9 else cy, zf + 0.012, True, min(0.18, avail * 0.3), knob))
    return parts


def chair_parts(x=0.0, z=0.0, yaw=0.0, seat_m="madeira_movel", frame_m="madeira_movel", seat_h=0.46, style="madeira", c=None):
    """Cadeira simples virada para +Z (yaw em graus gira em volta do próprio centro)."""
    a = math.radians(yaw)
    def tp(px, py, pz):
        return (x + px * math.cos(a) + pz * math.sin(a), py, z - px * math.sin(a) + pz * math.cos(a))
    rot = (0, yaw, 0)
    out = []
    if style == "plastico":
        out.append(rbox(tp(0, seat_h, 0), (0.44, 0.04, 0.42), seat_m, 0.02, c, rot))
        out.append(rbox(tp(0, seat_h + 0.26, -0.2), (0.42, 0.42, 0.03), seat_m, 0.02, c, (-8, yaw, 0)))
        for sx in (-0.19, 0.19):
            for sz in (-0.18, 0.18):
                out.append(cyl(tp(sx, 0, sz), 0.018, seat_h, seat_m, 0.022, 8, c))
        return out
    out.append(rbox(tp(0, seat_h, 0), (0.42, 0.035, 0.42), seat_m, 0.01, c, rot))
    out.append(rbox(tp(0, seat_h + 0.3, -0.19), (0.4, 0.26 if style != "fita" else 0.3, 0.025), frame_m, 0.01, None, (-6, yaw, 0)))
    for sx in (-0.18, 0.18):
        for sz in (-0.18, 0.18):
            h = seat_h if sz > 0 else seat_h + 0.48
            out.append(box(tp(sx, h * 0.5, sz), (0.035, h, 0.035), frame_m, None, rot))
    return out


def books_row(x0, x1, y, z, depth=0.2, seed=1):
    out = []
    x = x0
    k = seed
    cols = ["#8c2f2f", "#2f4f8c", "#2f7a4f", "#c9a640", "#5a3a6e", "#d9d4c7", "#1f1f1f", "#a85a2a"]
    while x < x1 - 0.03:
        k = (k * 1103515245 + 12345) & 0x7FFFFFFF
        w = 0.025 + (k % 5) * 0.008
        h = 0.18 + (k % 7) * 0.02
        if x + w > x1:
            break
        tilt = 8 if k % 13 == 0 else 0
        out.append(box((x + w * 0.5, y + h * 0.5, z), (w, h, depth * (0.75 + (k % 3) * 0.1)), "tinta_branca", cols[k % len(cols)], (0, 0, tilt)))
        x += w + 0.003
    return out


def jars_row(x0, x1, y, z, seed=3, mats=None):
    out = []
    k = seed
    x = x0
    cols = mats or ["#c94a3a", "#e8c547", "#3a8fc9", "#f2f2f2", "#5aa65a", "#e07b39"]
    while x < x1 - 0.06:
        k = (k * 1103515245 + 12345) & 0x7FFFFFFF
        r = 0.03 + (k % 3) * 0.008
        h = 0.08 + (k % 4) * 0.03
        out.append(cyl((x + r, y, z + ((k % 3) - 1) * 0.03), r, h, "plastico_branco", None, 10, cols[k % len(cols)]))
        x += r * 2 + 0.012
    return out


def packs_row(x0, x1, y, z, depth, seed=5, hmin=0.12, hmax=0.3):
    out = []
    k = seed
    x = x0
    cols = ["#d9382f", "#f2c12e", "#2e6fd9", "#f4f4f4", "#2fa35a", "#e8873a", "#7a3fb5", "#1b8fa3"]
    while x < x1 - 0.05:
        k = (k * 1103515245 + 12345) & 0x7FFFFFFF
        w = 0.07 + (k % 4) * 0.025
        h = hmin + (k % 5) / 4.0 * (hmax - hmin)
        if x + w > x1:
            break
        out.append(box((x + w * 0.5, y + h * 0.5, z), (w, h, depth * 0.8), "plastico_branco", cols[k % len(cols)]))
        x += w + 0.006
    return out


def lamp_shade(x, y, z, r=0.14, h=0.18, m="tecido_bege"):
    return cyl((x, y, z), r, h, m, r * 0.65, 16)


def frame_pic(t, s, kind, rot=None, frame="madeira_escura"):
    """Quadro/porta-retrato: moldura + imagem (cor) levemente à frente."""
    w, h = s
    out = [rbox(t, (w, h, 0.025), frame, 0.004, None, rot)]
    cols = {"familia": "#c9a27a", "paisagem": "#6f9fb8", "santo": "#3d5f9e", "abstrato": "#c45a3a", "time": "#1b1b1b", "casamento": "#e8e4dc", "formatura": "#2a2a3a", "flores": "#c8798a", "mar": "#3f8fb3"}
    col = cols.get(kind, "#b0a08a")
    off = 0.014
    tt = (t[0], t[1], t[2] + off)
    out.append(box(tt, (w * 0.82, h * 0.82, 0.004), "tinta_branca", col, rot))
    return out


def clothes_pile(x, y, z, n=4, seed=2):
    out = []
    k = seed
    cols = ["#3a5f8c", "#c9c2b5", "#8c3a3a", "#2f2f2f", "#d9b23a", "#5a8c5a", "#e6e6e6"]
    for i in range(n):
        k = (k * 1103515245 + 12345) & 0x7FFFFFFF
        out.append(rbox((x + ((k % 5) - 2) * 0.02, y + 0.025 + i * 0.045, z + ((k % 3) - 1) * 0.02), (0.36 - (k % 3) * 0.03, 0.045, 0.28), "tecido_cinza", cols[k % len(cols)], 0.02, (0, (k % 30) - 15, 0)))
    return out


OBJ = []


def add(id, nome, tam, parts, fisica=None, tags=None, atividades=None, slots=None, cores=None, valor=50, **kw):
    d = {"id": id, "nome": nome, "fisica": fisica or {"tipo": "fixo", "massa": 30}, "tam": r3(tam),
         "tags": tags or [], "atividades": atividades or [], "slots": slots or [], "partes": parts, "valor": valor}
    if cores:
        d["cores"] = cores
    for k, v in kw.items():
        if v is not None:
            d[k] = v
    OBJ.append(d)
    return d


def slot(usar, chegar, rot, pose, altura=None, papel=None):
    s = {"usar": r3(usar), "chegar": r3(chegar), "rot": rot, "pose": pose}
    if altura is not None:
        s["altura"] = altura
    if papel:
        s["papel"] = papel
    return s


LEVE = lambda kg, pega=True: {"tipo": "leve", "massa": kg, **({"pegavel": True} if pega else {})}
MEDIO = lambda kg, pega=False: {"tipo": "medio", "massa": kg, **({"pegavel": True} if pega else {})}
FIXO = lambda kg: {"tipo": "fixo", "massa": kg}

MADEIRAS = ["madeira_movel", "madeira_clara", "madeira_escura", "madeira_branca", "mdf_cinza", "mdf_preto"]
TECIDOS = ["tecido_cinza", "tecido_mostarda", "tecido_verde", "tecido_azul", "tecido_grafite", "tecido_bege", "tecido_terracota", "tecido_vinho"]

# =================================================================== SALA
CAT = "sala"


def sofa(id, nome, seats, w, depth=0.92, arm=0.18, back_h=0.42, valor=1500, retratil=False, couro=False):
    parts = []
    sw = (w - arm * 2) / seats
    parts.append(rbox((0, 0.2, 0), (w, 0.26, depth - 0.04), "$estofado", 0.05))
    for i in range(seats):
        x = -w * 0.5 + arm + sw * (i + 0.5)
        zc = 0.08 if not retratil else 0.16
        dd = depth - 0.22 if not retratil else depth
        parts.append(rbox((x, 0.4, zc), (sw - 0.02, 0.17, dd), "$estofado", 0.07))
        parts.append(rbox((x, 0.68, -depth * 0.5 + 0.14), (sw - 0.03, back_h, 0.22), "$estofado", 0.09, None, (-10, 0, 0)))
        if retratil:
            parts.append(box((x, 0.32, depth * 0.5 - 0.02), (sw - 0.04, 0.012, 0.01), "plastico_preto"))
    for sx in (-1, 1):
        parts.append(rbox((sx * (w * 0.5 - arm * 0.5), 0.45, 0), (arm, 0.34, depth - 0.02), "$estofado", 0.07))
    for sx in (-1, 1):
        for sz in (-1, 1):
            parts.append(cyl((sx * (w * 0.5 - 0.08), 0, sz * (depth * 0.5 - 0.1)), 0.022, 0.07, "madeira_escura", 0.018, 6))
    parts.append(rbox((-w * 0.5 + arm + 0.22, 0.6, -0.05), (0.4, 0.38, 0.12), "$almofada", 0.07, None, (-18, -15, 4)))
    if seats > 2:
        parts.append(rbox((w * 0.5 - arm - 0.22, 0.6, -0.05), (0.4, 0.38, 0.12), "$almofada", 0.07, None, (-18, 15, -4)))
    slots = []
    for i in range(seats):
        x = -w * 0.5 + arm + sw * (i + 0.5)
        slots.append(slot((x, 0, 0.08), (x, 0, depth * 0.5 + 0.45), 0, "sentado", 0.48))
    cores = {"$estofado": (["couro_marrom", "couro_preto"] if couro else TECIDOS), "$almofada": ["tecido_terracota", "tecido_bege", "tecido_azul", "tecido_mostarda", "tecido_vinho", "tecido_verde"]}
    return add(id, nome, (w, depth, 0.9), parts, FIXO(40 + seats * 12), ["sofa", "assento"], ["assistir_tv", "descansar", "cochilar", "ler"], slots, cores, valor, monta="chao", superficie=None)


sofa("sofa_2", "Sofá de dois lugares", 2, 1.55)
sofa("sofa_retratil", "Sofá retrátil", 3, 2.3, 1.0, retratil=True, valor=2600)
sofa("sofa_couro", "Sofá de couro", 3, 2.15, 0.95, couro=True, valor=4200)
_sc = sofa("sofa_cama", "Sofá-cama", 3, 2.0, 0.95, valor=1400)
_sc["tags"] = ["sofa", "assento", "cama"]
_sc["atividades"] = ["assistir_tv", "descansar", "cochilar", "dormir"]
_sc["descricao"] = "Sofá-cama: de dia é sofá, de noite alguém da casa dorme nele."
_sc["slots"].append(slot((0, 0, 0.1), (0, 0, 0.95), 0, "deitado", 0.45))


def sofa_l():
    parts = []
    W, D = 2.7, 1.75
    parts += [rbox((0, 0.2, -0.45), (W, 0.26, 0.86), "$estofado", 0.05),
              rbox((W * 0.5 - 0.45, 0.2, 0.4), (0.9, 0.26, 0.92), "$estofado", 0.05)]
    for i in range(3):
        x = -W * 0.5 + 0.2 + 0.73 * (i + 0.5)
        parts.append(rbox((x, 0.4, -0.38), (0.71, 0.17, 0.66), "$estofado", 0.07))
        parts.append(rbox((x, 0.68, -0.8), (0.7, 0.42, 0.22), "$estofado", 0.09, None, (-10, 0, 0)))
    parts.append(rbox((W * 0.5 - 0.45, 0.4, 0.35), (0.84, 0.17, 0.98), "$estofado", 0.07))
    parts.append(rbox((W * 0.5 - 0.06, 0.68, -0.05), (0.2, 0.42, 1.7), "$estofado", 0.09))
    parts.append(rbox((-W * 0.5 + 0.09, 0.45, -0.45), (0.18, 0.34, 0.86), "$estofado", 0.07))
    parts.append(rbox((-0.6, 0.62, -0.62), (0.42, 0.38, 0.12), "$almofada", 0.07, None, (-16, -10, 3)))
    parts.append(rbox((0.9, 0.62, -0.62), (0.42, 0.38, 0.12), "$almofada", 0.07, None, (-16, 12, -3)))
    slots = [slot((-0.9, 0, -0.35), (-0.9, 0, 0.45), 0, "sentado", 0.48), slot((-0.15, 0, -0.35), (-0.15, 0, 0.45), 0, "sentado", 0.48),
             slot((W * 0.5 - 0.5, 0, 0.45), (0.3, 0, 0.6), 0, "reclinado", 0.48)]
    add("sofa_canto", "Sofá de canto com chaise", (W, D, 0.9), parts, FIXO(95), ["sofa", "assento"], ["assistir_tv", "descansar", "cochilar"], slots,
        {"$estofado": TECIDOS, "$almofada": ["tecido_terracota", "tecido_bege", "tecido_mostarda", "tecido_azul"]}, 5200, monta="chao")


sofa_l()

add("poltrona_papai", "Poltrona reclinável", (0.95, 1.0, 1.05), [
    rbox((0, 0.22, 0.02), (0.92, 0.3, 0.9), "$estofado", 0.06),
    rbox((0, 0.42, 0.1), (0.62, 0.16, 0.7), "$estofado", 0.08),
    rbox((0, 0.78, -0.33), (0.64, 0.6, 0.26), "$estofado", 0.12, None, (-12, 0, 0)),
    rbox((0, 1.02, -0.38), (0.5, 0.2, 0.2), "$estofado", 0.09, None, (-12, 0, 0)),
    rbox((-0.39, 0.5, 0.0), (0.16, 0.26, 0.86), "$estofado", 0.07),
    rbox((0.39, 0.5, 0.0), (0.16, 0.26, 0.86), "$estofado", 0.07),
    box((0.47, 0.42, 0.18), (0.02, 0.07, 0.03), "metal_escuro"),
], FIXO(40), ["poltrona", "assento"], ["assistir_tv", "descansar", "cochilar", "ler"], [slot((0, 0, 0.12), (0, 0, 0.85), 0, "reclinado", 0.48)],
    {"$estofado": ["couro_marrom", "couro_preto", "tecido_grafite", "tecido_vinho", "tecido_bege"]}, 1400, monta="chao")

add("puff", "Pufe", (0.48, 0.48, 0.42), [rbox((0, 0.21, 0), (0.46, 0.4, 0.46), "$estofado", 0.12)], MEDIO(6, True), ["assento"], ["descansar"],
    [slot((0, 0, 0), (0, 0, 0.6), 0, "sentado", 0.42)], {"$estofado": TECIDOS}, 120, monta="chao")

add("cadeira_balanco", "Cadeira de balanço", (0.6, 0.9, 1.05), [
    tube([(-0.27, 0.0, 0.42), (-0.27, 0.06, 0.0), (-0.27, 0.02, -0.38), (-0.27, 0.12, -0.5)], [0.02], "$madeira"),
    tube([(0.27, 0.0, 0.42), (0.27, 0.06, 0.0), (0.27, 0.02, -0.38), (0.27, 0.12, -0.5)], [0.02], "$madeira"),
    rbox((0, 0.45, 0.02), (0.52, 0.04, 0.5), "palha", 0.01),
    rbox((0, 0.82, -0.24), (0.5, 0.6, 0.03), "palha", 0.01, None, (-14, 0, 0)),
    box((-0.25, 0.25, 0.2), (0.03, 0.45, 0.03), "$madeira"), box((0.25, 0.25, 0.2), (0.03, 0.45, 0.03), "$madeira"),
    box((-0.25, 0.6, -0.2), (0.03, 1.0, 0.03), "$madeira", None, (-12, 0, 0)), box((0.25, 0.6, -0.2), (0.03, 1.0, 0.03), "$madeira", None, (-12, 0, 0)),
    rbox((-0.27, 0.66, 0.02), (0.05, 0.03, 0.5), "$madeira", 0.01), rbox((0.27, 0.66, 0.02), (0.05, 0.03, 0.5), "$madeira", 0.01),
], MEDIO(12), ["assento", "poltrona"], ["descansar", "ler", "cochilar"], [slot((0, 0, 0.05), (0, 0, 0.75), 0, "sentado", 0.47)],
    {"$madeira": ["madeira_escura", "madeira_movel"]}, 450, monta="chao", descricao="Cadeira de balanço de madeira, com palhinha gasta no assento.")


def rack(id, nome, w, tv=None, valor=700):
    h = 0.55
    parts = cabinet(w, 0.42, h, "$madeira", "$madeira", ndoors=2, drawers=0, y0=0.06)
    parts.append(box((0, 0.3, 0.212), (w * 0.34, 0.16, 0.004), "plastico_preto"))
    parts.append(box((-w * 0.25, h + 0.04, 0.05), (0.3, 0.07, 0.24), "plastico_preto"))
    parts.append(emit((-w * 0.25 + 0.1, h + 0.05, 0.172), (0.02, 0.01, 0.004), "#3aff6a", 1.5))
    if tv == "lcd":
        parts += [box((0, h + 0.01, -0.02), (0.36, 0.02, 0.2), "plastico_preto"),
                  box((0, h + 0.12, -0.04), (0.06, 0.2, 0.04), "plastico_preto"),
                  rbox((0, h + 0.5, -0.04), (1.12, 0.66, 0.04), "plastico_preto", 0.01),
                  box((0, h + 0.5, -0.017), (1.08, 0.62, 0.004), "tela_desligada")]
    elif tv == "tubo":
        parts += [rbox((0, h + 0.27, -0.02), (0.62, 0.52, 0.5), "$tubo", 0.06),
                  box((0, h + 0.29, 0.232), (0.5, 0.38, 0.01), "tela_desligada"),
                  cyl((0.22, h + 0.1, 0.236), 0.012, 0.01, "metal_escuro", None, 8, None, (90, 0, 0)),
                  tube([(-0.05, h + 0.54, -0.1), (-0.18, h + 0.86, -0.12)], [0.004], "inox"),
                  tube([(0.05, h + 0.54, -0.1), (0.2, h + 0.84, -0.12)], [0.004], "inox")]
    parts.append(box((w * 0.34, h + 0.008, 0.08), (0.17, 0.015, 0.05), "plastico_preto"))
    return add(id, nome, (w, 0.45, h + (0.9 if tv else 0.1)), parts, FIXO(30), ["tv"] if tv else ["rack"], ["assistir_tv"] if tv else [], [],
               {"$madeira": MADEIRAS, "$tubo": ["plastico_preto", "mdf_cinza", "plastico_branco"]}, valor, monta="chao", superficie=[h, w - 0.1, 0.38], recipiente="eletronico")


rack("rack_tv_lcd", "Rack com TV de tela plana", 1.8, "lcd", 2400)
rack("rack_tv_tubo", "Rack com TV de tubo", 1.2, "tubo", 650)
rack("rack_baixo", "Rack baixo", 1.6, None, 600)


def estante(id, nome, w, h, d=0.35, shelves=4, items="livros", valor=500, base_doors=True):
    parts = [rbox((0, h * 0.5, -d * 0.5 + 0.01), (w, h, 0.02), "$madeira", 0.004)]
    for sx in (-1, 1):
        parts.append(rbox((sx * (w * 0.5 - 0.01), h * 0.5, 0), (0.025, h, d), "$madeira", 0.004))
    parts.append(rbox((0, h - 0.012, 0), (w, 0.025, d), "$madeira", 0.004))
    y0 = 0.05
    if base_doors:
        parts += cabinet(w - 0.05, d - 0.02, 0.72, "$madeira", "$madeira", ndoors=2, y0=0.06)[1:]
        y0 = 0.74
    sh_h = (h - y0) / shelves
    seed = 11
    for i in range(shelves):
        y = y0 + sh_h * i
        parts.append(box((0, y, 0), (w - 0.05, 0.022, d - 0.02), "$madeira"))
        if items == "livros":
            parts += books_row(-w * 0.5 + 0.05, w * 0.5 - 0.05 - (0.25 if i % 2 else 0), y + 0.012, 0.0, d - 0.04, seed + i * 7)
            if i % 2:
                parts.append(sph((w * 0.5 - 0.17, y + 0.08, 0), (0.06, 0.08, 0.06), "loucas", "#3a7f8c"))
        elif items == "trofeus":
            for k in range(int(w / 0.22)):
                x = -w * 0.5 + 0.14 + k * 0.22
                parts += [box((x, y + 0.03, 0), (0.08, 0.05, 0.08), "granito_preto"), cyl((x, y + 0.06, 0), 0.008, 0.09, "metal_amarelo", None, 6),
                          sph((x, y + 0.19, 0), (0.05, 0.06, 0.05), "metal_amarelo", None, -1.0, 0.3)]
        elif items == "louca":
            for k in range(int(w / 0.16)):
                x = -w * 0.5 + 0.1 + k * 0.16
                parts.append(cyl((x, y + 0.012, 0.03), 0.04, 0.12 + (k % 3) * 0.04, "loucas", 0.03))
                parts.append(cyl((x + 0.06, y + 0.012, -0.08), 0.1, 0.012, "loucas", None, 16, None, (75, 0, 0)))
    return add(id, nome, (w, d, h), parts, FIXO(45), ["estante", "livros"] if items == "livros" else ["estante"], ["ler"] if items == "livros" else [], [],
               {"$madeira": MADEIRAS}, valor, monta="chao", superficie=[h, w, d], recipiente="armario")


estante("estante_sala", "Estante com livros", 1.6, 1.9)
estante("estante_trofeus", "Estante de troféus", 1.2, 1.8, items="trofeus", valor=700)


def cristaleira():
    w, d, h = 1.1, 0.42, 1.85
    parts = cabinet(w, d, 0.8, "$madeira", "$madeira", ndoors=2, drawers=1, y0=0.08)
    parts.append(rbox((0, 0.8 + (h - 0.8) * 0.5, -0.02), (w - 0.02, h - 0.8, d - 0.08), "$madeira", 0.01))
    parts.append(box((0, h - 0.02, 0), (w + 0.04, 0.05, d), "$madeira"))
    for y in (1.12, 1.45):
        parts.append(glass((0, y, -0.02), (w - 0.08, 0.012, d - 0.12), "#e6f0f2", 0.25))
    parts.append(glass((0, 1.3, d * 0.5 - 0.05), (w - 0.06, h - 0.86, 0.01), "#e6f0f2", 0.18))
    for y in (0.82, 1.13, 1.46):
        for k in range(6):
            x = -w * 0.5 + 0.12 + k * 0.17
            if k % 2:
                parts.append(cyl((x, y, 0.02), 0.03, 0.14, "loucas", 0.025, 10))
                parts.append(cyl((x, y + 0.14, 0.02), 0.04, 0.03, "loucas", 0.03, 10))
            else:
                parts.append(cyl((x, y + 0.11, -0.09), 0.11, 0.012, "loucas", None, 18, "#f2efe6", (75, 0, 0)))
    add("cristaleira", "Cristaleira", (w, d, h), parts, FIXO(70), ["armario"], [], [], {"$madeira": ["madeira_escura", "madeira_movel"]}, 900,
        monta="chao", recipiente="joias", descricao="Cristaleira antiga com as taças e a louça de festa, que quase nunca saem dali.")


cristaleira()

add("aparador", "Aparador", (1.2, 0.38, 0.8), cabinet(1.2, 0.38, 0.78, "$madeira", "$madeira", ndoors=0, drawers=2, y0=0.12) +
    [box((sx * 0.55, 0.06, sz * 0.15), (0.04, 0.12, 0.04), "$madeira") for sx in (-1, 1) for sz in (-1, 1)],
    FIXO(25), ["armario"], [], [], {"$madeira": MADEIRAS}, 450, monta="chao", superficie=[0.8, 1.1, 0.34], recipiente="papelada")

add("mesa_centro_vidro", "Mesa de centro de vidro", (1.0, 0.6, 0.42), [
    glass((0, 0.41, 0), (1.0, 0.012, 0.6), "#d8e8ea", 0.35),
    box((0, 0.12, 0), (0.9, 0.02, 0.5), "$madeira")] + [cyl((sx * 0.45, 0, sz * 0.25), 0.02, 0.41, "inox", None, 8) for sx in (-1, 1) for sz in (-1, 1)],
    FIXO(18), [], [], [], {"$madeira": MADEIRAS}, 380, monta="chao", superficie=[0.42, 0.9, 0.5])

add("ventilador_chao", "Ventilador de coluna", (0.45, 0.45, 1.3), [
    cyl((0, 0, 0), 0.2, 0.04, "$plast", 0.18, 18), cyl((0, 0.04, 0), 0.02, 0.85, "$plast", None, 8),
    rbox((0, 0.95, -0.08), (0.12, 0.14, 0.18), "$plast", 0.05),
    cyl((0, 1.0, 0.04), 0.23, 0.11, "$plast", 0.23, 20, None, (90, 0, 0)),
    sph((0, 1.0, 0.1), (0.05, 0.05, 0.03), "$plast")] +
    [box((math.cos(a) * 0.1, 1.0 + math.sin(a) * 0.1, 0.06), (0.18, 0.08, 0.01), "$plast", "#e8f0f0", (0, 0, math.degrees(a))) for a in (0.3, 2.4, 4.5)],
    MEDIO(4, True), ["ventilador"], [], [], {"$plast": ["plastico_branco", "plastico_preto", "plastico_azul"]}, 160, monta="chao")

add("ventilador_teto", "Ventilador de teto", (1.1, 1.1, 0.5), [
    cyl((0, 2.62, 0), 0.03, 0.25, "$corpo", None, 8), cyl((0, 2.5, 0), 0.13, 0.14, "$corpo", 0.11, 16),
    emit((0, 2.44, 0), (0.18, 0.05, 0.18), "#fff4dc", 1.2)] +
    [box((math.cos(a) * 0.36, 2.54, math.sin(a) * 0.36), (0.6, 0.012, 0.14), "$pas", None, (0, -math.degrees(a), 4)) for a in (0, 2.094, 4.189)],
    FIXO(5), ["ventilador"], [], [], {"$corpo": ["plastico_branco", "metal_escuro", "madeira_escura"], "$pas": ["madeira_clara", "plastico_branco", "madeira_escura"]}, 280,
    monta="teto", bloqueia=False, luz={"t": [0, 2.4, 0], "cor": "#fff0d6", "energia": 0.8, "alcance": 4.5})

add("ar_condicionado", "Ar-condicionado split", (0.9, 0.24, 0.3), [
    rbox((0, 2.3, 0.12), (0.9, 0.29, 0.22), "plastico_branco", 0.05),
    box((0, 2.2, 0.232), (0.8, 0.02, 0.004), "plastico_preto"),
    emit((0.33, 2.35, 0.232), (0.05, 0.015, 0.004), "#4ad6ff", 1.0),
    tube([(0.4, 2.18, 0.05), (0.42, 1.9, 0.04), (0.42, 1.6, 0.04)], [0.012], "plastico_branco")],
    FIXO(10), ["ar_condicionado"], [], [], None, 1900, monta="parede", bloqueia=False)

add("aquecedor", "Aquecedor a óleo", (0.6, 0.25, 0.65), [rbox((-0.25 + i * 0.07, 0.36, 0), (0.05, 0.56, 0.22), "plastico_branco", 0.02) for i in range(8)] +
    [box((0, 0.05, 0), (0.5, 0.04, 0.3), "plastico_preto"), cyl((0.3, 0.55, 0), 0.025, 0.04, "plastico_preto", None, 10, None, (0, 0, 90))],
    MEDIO(9, True), ["aquecedor"], [], [], None, 380, monta="chao")


def lareira():
    parts = [rbox((0, 0.55, -0.1), (1.4, 1.1, 0.55), "tijolo_aparente", 0.02), box((0, 0.42, 0.06), (0.8, 0.6, 0.3), "metal_escuro"),
             rbox((0, 1.15, -0.02), (1.55, 0.08, 0.6), "granito_cinza", 0.01), rbox((0, 1.85, -0.2), (0.7, 1.3, 0.4), "tijolo_aparente", 0.02),
             box((0, 0.08, 0.35), (1.5, 0.06, 0.4), "granito_cinza")]
    for k in range(4):
        parts.append(cyl((-0.25 + k * 0.17, 0.22, 0.05), 0.05, 0.5, "tronco", None, 8, None, (0, 20 * k - 30, 90)))
    parts.append(emit((0, 0.3, 0.06), (0.5, 0.12, 0.15), "#ff7a2a", 2.5))
    add("lareira", "Lareira de tijolo", (1.55, 0.7, 2.5), parts, FIXO(800), ["lareira"], ["descansar"], [slot((0, 0, 0.8), (0, 0, 1.1), 180, "em_pe_usando")], None, 3000,
        monta="chao", luz={"t": [0, 0.5, 0.4], "cor": "#ff9a4a", "energia": 1.2, "alcance": 4.0})


lareira()


def hammock():
    parts = [tube([(-1.5, 1.7, 0), (-1.1, 1.05, 0), (-0.5, 0.68, 0), (0, 0.6, 0), (0.5, 0.68, 0), (1.1, 1.05, 0), (1.5, 1.7, 0)], [0.012, 0.03, 0.35, 0.42, 0.35, 0.03, 0.012], "$tecido", 10),
             cyl((-1.55, 1.72, 0), 0.02, 0.08, "metal_escuro", None, 6, None, (0, 0, 90)), cyl((1.55, 1.72, 0), 0.02, 0.08, "metal_escuro", None, 6, None, (0, 0, 90))]
    add("rede_dormir", "Rede de dormir", (3.1, 0.9, 1.8), parts, FIXO(3), ["rede", "assento"], ["descansar", "cochilar"], [slot((0, 0, 0), (0, 0, 0.9), 90, "deitado", 0.62)],
        {"$tecido": ["lencol_estampado", "tecido_terracota", "tecido_mostarda", "lencol_azul"]}, 120, monta="chao", bloqueia=False,
        descricao="Rede armada de parede a parede, de algodão, que balança com o vento da janela.")


hammock()

add("aquario", "Aquário", (0.8, 0.35, 1.25), cabinet(0.82, 0.37, 0.75, "mdf_preto", "mdf_preto", ndoors=2, y0=0.05) + [
    glass((0, 1.0, 0), (0.8, 0.46, 0.35), "#7fc4d8", 0.35), box((0, 0.79, 0), (0.78, 0.04, 0.33), "areia"),
    rbox((0, 1.25, 0), (0.82, 0.04, 0.37), "plastico_preto", 0.01), sph((-0.2, 0.88, -0.05), (0.06, 0.08, 0.05), "rocha"),
    box((0.2, 0.95, -0.08), (0.02, 0.28, 0.02), "folha_verde", None, (0, 0, 8)), box((0.25, 0.92, -0.05), (0.02, 0.22, 0.02), "folha_verde", None, (0, 0, -10)),
    sph((0.05, 1.02, 0.05), (0.03, 0.02, 0.01), "plastico_amarelo", "#ff8a2a"), sph((-0.1, 1.08, -0.02), (0.025, 0.018, 0.01), "plastico_azul"),
    emit((0, 1.22, 0), (0.7, 0.01, 0.05), "#cfefff", 1.5)], FIXO(60), ["aquario"], ["descansar"], [slot((0, 0, 0.6), (0, 0, 0.65), 180, "em_pe_usando")], None, 650,
    monta="chao", descricao="Aquário com peixes coloridos, pedras e uma planta de plástico.")

add("aparelho_som", "Aparelho de som", (0.55, 0.3, 0.32), [
    rbox((0, 0.15, 0), (0.24, 0.28, 0.28), "plastico_preto", 0.02), cyl((-0.2, 0.15, 0.1), 0.06, 0.02, "metal_escuro", None, 14, None, (90, 0, 0)),
    rbox((-0.2, 0.15, 0), (0.14, 0.26, 0.2), "plastico_preto", 0.02), rbox((0.2, 0.15, 0), (0.14, 0.26, 0.2), "plastico_preto", 0.02),
    cyl((0.2, 0.15, 0.1), 0.06, 0.02, "metal_escuro", None, 14, None, (90, 0, 0)), emit((0, 0.22, 0.141), (0.12, 0.03, 0.004), "#4aff9a", 1.0)],
    MEDIO(5, True), ["som"], [], [], None, 400, monta="sobre")

add("tv_quarto", "TV pequena", (0.6, 0.2, 0.42), [box((0, 0.01, 0), (0.2, 0.02, 0.12), "plastico_preto"), box((0, 0.06, 0), (0.04, 0.1, 0.03), "plastico_preto"),
    rbox((0, 0.24, 0), (0.6, 0.36, 0.04), "plastico_preto", 0.01), box((0, 0.24, 0.022), (0.57, 0.33, 0.004), "tela_desligada")],
    MEDIO(5, True), ["tv"], ["assistir_tv"], [], None, 900, monta="sobre")

add("videogame", "Videogame com controle", (0.4, 0.3, 0.1), [rbox((0, 0.04, 0), (0.3, 0.07, 0.22), "plastico_preto", 0.02), emit((0.1, 0.075, 0.08), (0.04, 0.004, 0.01), "#4a9aff", 1.0),
    rbox((0.12, 0.02, 0.2), (0.13, 0.03, 0.08), "plastico_preto", 0.015, None, (0, 20, 0))], LEVE(2.5), ["videogame"], [], [], None, 2800, monta="sobre")

# ---------------------------------------------------------- parede (decoração)
for kind, nome, s in (("familia", "Porta-retratos da família", (0.5, 0.4)), ("paisagem", "Quadro de paisagem", (0.9, 0.6)), ("abstrato", "Quadro abstrato", (0.7, 0.9)),
                      ("casamento", "Foto do casamento", (0.45, 0.6)), ("formatura", "Foto de formatura", (0.4, 0.5)), ("flores", "Quadro de flores", (0.6, 0.45)),
                      ("mar", "Quadro do mar", (1.0, 0.5))):
    add("quadro_" + kind, nome, (s[0], 0.04, s[1]), frame_pic((0, 1.6, 0.02), s, kind), FIXO(2), ["quadro", "decoracao"], [], [], {"$m": ["madeira_escura"]}, 120,
        monta="parede", bloqueia=False, descricao={"familia": "Fotos da família em várias épocas, algumas já desbotadas.", "casamento": "A foto do casamento, emoldurada em dourado.",
                                                    "formatura": "Foto de formatura com beca e canudo.", "paisagem": "Uma serra com cachoeira, comprada numa feira.",
                                                    "abstrato": "Quadro de manchas coloridas, comprado numa loja de decoração.", "flores": "Vaso de flores pintado à mão.",
                                                    "mar": "O mar de Porto Aurora visto do mirante."}[kind])

add("imagem_santo", "Imagem de santo", (0.3, 0.1, 0.6), [box((0, 1.55, 0.03), (0.28, 0.02, 0.18), "madeira_escura"),
    cyl((0, 1.57, 0.04), 0.05, 0.28, "loucas", 0.035, 12, "#3d6fbf"), sph((0, 1.89, 0.04), (0.045, 0.055, 0.045), "loucas", "#e8c9a8"),
    cyl((0, 1.86, 0.04), 0.07, 0.01, "metal_amarelo", None, 16, None, (90, 0, 0)), cyl((0.08, 1.57, 0.06), 0.015, 0.06, "plastico_branco", None, 8),
    emit((0.08, 1.64, 0.06), (0.01, 0.02, 0.01), "#ffb04a", 3.0)], FIXO(2), ["religiao", "decoracao"], [], [], None, 60, monta="parede", bloqueia=False,
    descricao="Nossa Senhora Aparecida numa prateleira, com uma vela acesa e um terço pendurado.")

add("oratorio", "Oratório", (0.5, 0.25, 0.7), [rbox((0, 1.4, 0.06), (0.5, 0.7, 0.24), "madeira_escura", 0.01), box((0, 1.4, 0.15), (0.4, 0.55, 0.06), "tinta_azul_claro"),
    cyl((0, 1.18, 0.12), 0.05, 0.22, "loucas", 0.03, 12, "#f2efe6"), sph((0, 1.44, 0.12), (0.04, 0.05, 0.04), "loucas", "#e8c9a8"),
    cyl((-0.13, 1.08, 0.16), 0.015, 0.05, "plastico_branco", None, 8), emit((-0.13, 1.14, 0.16), (0.01, 0.02, 0.01), "#ffb04a", 3.0)],
    FIXO(6), ["religiao", "decoracao"], [], [], None, 300, monta="parede", bloqueia=False, descricao="Oratório de madeira com imagens de santos, fitas e flores de plástico.")

add("altar_umbanda", "Altar com imagens", (0.9, 0.4, 1.2), [rbox((0, 0.45, 0), (0.9, 0.9, 0.4), "tecido_bege", 0.02, "#ffffff"),
    box((0, 0.92, 0), (0.92, 0.02, 0.42), "tecido_bege", "#ffffff"),
    cyl((-0.25, 0.92, 0), 0.05, 0.28, "loucas", 0.03, 12, "#2f6fbf"), sph((-0.25, 1.24, 0), (0.04, 0.05, 0.04), "loucas", "#7a4a2a"),
    cyl((0.0, 0.92, -0.05), 0.06, 0.34, "loucas", 0.035, 12, "#f2f2f2"), sph((0.0, 1.3, -0.05), (0.045, 0.055, 0.045), "loucas", "#3a2a1a"),
    cyl((0.25, 0.92, 0), 0.05, 0.26, "loucas", 0.03, 12, "#c94a3a"), sph((0.25, 1.22, 0), (0.04, 0.05, 0.04), "loucas", "#7a4a2a"),
    cyl((0.35, 0.92, 0.12), 0.015, 0.08, "plastico_branco", None, 8), emit((0.35, 1.01, 0.12), (0.01, 0.02, 0.01), "#ffb04a", 3.0),
    cyl((-0.35, 0.92, 0.12), 0.04, 0.1, "loucas", 0.03, 10, "#e8e0c8"), sph((-0.35, 1.04, 0.12), (0.05, 0.03, 0.05), "folha_verde", "#c84a5a")],
    FIXO(30), ["religiao"], [], [], None, 200, monta="chao", descricao="Altar com imagens de orixás, velas, flores e guias de contas.")

add("biblia_aberta", "Bíblia aberta", (0.32, 0.24, 0.06), [box((-0.08, 0.02, 0), (0.15, 0.03, 0.22), "loucas", "#f2ead8", (0, 0, 4)),
    box((0.08, 0.02, 0), (0.15, 0.03, 0.22), "loucas", "#f2ead8", (0, 0, -4)), box((0, 0.004, 0), (0.32, 0.008, 0.24), "couro_preto"),
    box((0, 0.036, 0.0), (0.004, 0.001, 0.2), "tecido_vinho")], LEVE(0.8), ["religiao"], [], [], None, 40, monta="sobre",
    descricao="Bíblia aberta nos Salmos, com versículos sublinhados a caneta.")

# variante = time (mesma ordem de HouseholdPlan.TEAMS): Aurora FC, Paulânia EC, Ferroviário Paulano,
# Serrano EC, Rio Negro dos Barqueiros, Planalto Capital
add("bandeira_time", "Bandeira de time", (1.1, 0.02, 0.75), [box((0, 1.7, 0.01), (1.1, 0.75, 0.005), "$pano"),
    box((0, 1.7, 0.0135), (1.1, 0.2, 0.004), "$faixa"), cyl((0, 1.7, 0.017), 0.15, 0.004, "$faixa", None, 20, None, (90, 0, 0)),
    cyl((0, 1.7, 0.02), 0.11, 0.004, "$pano", None, 20, None, (90, 0, 0)),
    box((-0.53, 2.06, 0.016), (0.06, 0.03, 0.003), "plastico_branco"), box((0.53, 2.06, 0.016), (0.06, 0.03, 0.003), "plastico_branco")],
    FIXO(0.5), ["time", "decoracao"], [], [], {"$pano": ["#1b1b1b", "#a01e1e", "#1e7a3a", "#1e4fa0", "#2a2a2a", "#e8c21e"],
    "$faixa": ["#f2f2f2", "#1b1b1b", "#f2f2f2", "#f2f2f2", "#f2f2f2", "#1e4fa0"]}, 60, monta="parede", bloqueia=False,
    descricao="Bandeira do time do coração, presa com fita na parede.")

add("relogio_parede", "Relógio de parede", (0.32, 0.05, 0.32), [cyl((0, 1.95, 0.02), 0.16, 0.04, "$aro", None, 24, None, (90, 0, 0)),
    cyl((0, 1.95, 0.042), 0.145, 0.004, "loucas", None, 24, "#f4f2ea", (90, 0, 0)), box((0, 1.99, 0.046), (0.008, 0.09, 0.003), "plastico_preto"),
    box((0.03, 1.95, 0.046), (0.07, 0.008, 0.003), "plastico_preto", None, (0, 0, 20))], FIXO(1), ["decoracao"], [], [], {"$aro": ["madeira_escura", "plastico_preto", "metal_amarelo", "plastico_branco"]}, 50,
    monta="parede", bloqueia=False)

add("calendario_parede", "Calendário de loja", (0.3, 0.02, 0.45), [box((0, 1.55, 0.006), (0.3, 0.45, 0.006), "tinta_branca", "#f4f4ee"),
    box((0, 1.7, 0.01), (0.28, 0.14, 0.003), "tinta_branca", "#c94a3a"), box((0, 1.47, 0.01), (0.26, 0.22, 0.002), "tinta_branca", "#d8d8d0")],
    FIXO(0.2), ["decoracao"], [], [], None, 0, monta="parede", bloqueia=False, descricao="Calendário de brinde da farmácia do bairro, com os dias de pagar marcados a caneta.")

add("espelho_parede", "Espelho", (0.6, 0.03, 0.9), [rbox((0, 1.5, 0.012), (0.6, 0.9, 0.02), "$moldura", 0.01), box((0, 1.5, 0.024), (0.54, 0.84, 0.004), "inox")],
    FIXO(6), ["espelho"], [], [], {"$moldura": ["madeira_escura", "metal_amarelo", "plastico_branco", "madeira_clara"]}, 200, monta="parede", bloqueia=False)

add("poster", "Pôster", (0.6, 0.01, 0.85), [box((0, 1.6, 0.004), (0.6, 0.85, 0.004), "tinta_branca", "$cor")], FIXO(0.1), ["decoracao"], [], [], {"$cor": ["#2a2a4a", "#c94a3a", "#3a8c6a", "#e8c547", "#1b1b1b"]}, 15,
    monta="parede", bloqueia=False)

add("cortina", "Cortina", (1.4, 0.1, 2.3), [cyl((0, 2.3, 0.06), 0.012, 1.6, "metal_escuro", None, 8, None, (0, 0, 90))] +
    [box((-0.62 + 0.08 * k, 1.2, 0.06 + (0.02 if k % 2 else 0)), (0.085, 2.2, 0.02), "$pano") for k in range(4)] +
    [box((0.38 + 0.08 * k, 1.2, 0.06 + (0.02 if k % 2 else 0)), (0.085, 2.2, 0.02), "$pano") for k in range(4)],
    FIXO(2), ["cortina"], [], [], {"$pano": ["tecido_bege", "tecido_azul", "tecido_verde", "tecido_vinho", "lencol_branco", "tecido_mostarda", "lencol_estampado"]}, 90,
    monta="janela", bloqueia=False)

add("persiana", "Persiana", (1.3, 0.08, 1.4), [box((0, 2.2, 0.04), (1.3, 0.05, 0.05), "plastico_branco")] +
    [box((0, 2.15 - 0.06 * k, 0.04), (1.28, 0.004, 0.05), "$cor", None, (30, 0, 0)) for k in range(16)], FIXO(2), ["cortina"], [], [],
    {"$cor": ["plastico_branco", "madeira_clara", "mdf_cinza"]}, 160, monta="janela", bloqueia=False)

# =================================================================== COZINHA
CAT = "cozinha"

add("armario_cozinha", "Balcão de cozinha", (1.2, 0.58, 0.92), cabinet(1.2, 0.56, 0.88, "$corpo", "$porta", ndoors=2, drawers=1, top="$tampo"),
    FIXO(40), ["bancada", "armario"], ["cozinhar"], [slot((0, 0, 0.62), (0, 0, 0.7), 180, "em_pe_usando")],
    {"$corpo": ["madeira_branca", "mdf_cinza", "madeira_movel", "plastico_branco"], "$porta": ["madeira_branca", "metal_vermelho", "mdf_cinza", "madeira_movel", "plastico_azul"],
     "$tampo": ["granito_preto", "granito_cinza", "marmore_branco", "plastico_branco"]}, 700, monta="chao", superficie=[0.92, 1.1, 0.5], recipiente="armario")

add("armario_aco", "Armário de aço de cozinha", (1.2, 0.5, 1.9), cabinet(1.2, 0.48, 0.85, "$cor", "$cor", ndoors=2, drawers=1, top="granito_cinza") +
    [rbox((0, 1.55, -0.08), (1.2, 0.7, 0.33), "$cor", 0.01)] + [rbox((sx * 0.3, 1.55, 0.09), (0.58, 0.66, 0.015), "$cor", 0.005) for sx in (-1, 1)],
    FIXO(45), ["armario"], [], [], {"$cor": ["plastico_branco", "metal_vermelho", "plastico_azul", "plastico_amarelo"]}, 550, monta="chao", recipiente="armario",
    descricao="Armário de aço com portas de vidro canelado, comprado há muitos anos e ainda firme.")

add("geladeira_duplex", "Geladeira duplex", (0.72, 0.74, 1.88), [rbox((0, 0.94, 0), (0.7, 1.86, 0.7), "$cor", 0.04),
    box((0, 1.42, 0.352), (0.66, 0.008, 0.01), "plastico_preto"), handle_bar(0.28, 1.6, 0.37, True, 0.25, "inox"), handle_bar(0.28, 1.0, 0.37, True, 0.4, "inox"),
    box((0, 0.02, 0), (0.62, 0.04, 0.6), "plastico_preto")] +
    [box((-0.1 + 0.11 * k, 1.2 + 0.07 * (k % 3), 0.357), (0.06, 0.05, 0.004), "tinta_branca", c) for k, c in enumerate(["#e8c547", "#c94a3a", "#3a8fc9", "#5aa65a"])] +
    [box((-0.15, 0.9, 0.357), (0.14, 0.2, 0.003), "tinta_branca", "#f4f4ee")],
    FIXO(75), ["geladeira", "recipiente"], ["lanchar"], [slot((0, 0, 0.75), (0, 0, 0.8), 180, "em_pe_usando")], {"$cor": ["plastico_branco", "inox", "plastico_preto"]}, 3600,
    monta="chao", recipiente="geladeira", descricao="Geladeira coberta de ímãs de pizzaria e de lugares visitados, com a lista de compras presa na porta.")

add("freezer_horizontal", "Freezer horizontal", (1.1, 0.65, 0.88), [rbox((0, 0.44, 0), (1.1, 0.86, 0.64), "plastico_branco", 0.04),
    rbox((0, 0.87, 0), (1.08, 0.04, 0.62), "plastico_branco", 0.02), box((0, 0.84, 0.32), (0.3, 0.03, 0.02), "plastico_preto"),
    emit((0.45, 0.7, 0.322), (0.04, 0.02, 0.004), "#4aff6a", 1.0)], FIXO(60), ["recipiente"], [], [], None, 2200, monta="chao", recipiente="geladeira", superficie=[0.89, 1.0, 0.55])


def fogao_lenha():
    parts = [rbox((0, 0.4, 0), (1.3, 0.8, 0.7), "tijolo_aparente", 0.02), box((0, 0.82, 0), (1.32, 0.06, 0.72), "metal_escuro"),
             cyl((-0.3, 0.86, 0), 0.12, 0.01, "metal_escuro", None, 16), cyl((0.15, 0.86, 0), 0.1, 0.01, "metal_escuro", None, 16),
             box((-0.15, 0.3, 0.352), (0.35, 0.28, 0.01), "metal_escuro"), cyl((0.5, 0.82, -0.22), 0.08, 1.6, "metal_escuro", None, 10),
             cyl((-0.3, 0.87, 0), 0.13, 0.2, "inox", 0.12, 14), emit((-0.15, 0.24, 0.355), (0.25, 0.1, 0.004), "#ff7a2a", 2.0)]
    for k in range(5):
        parts.append(cyl((0.45 - k * 0.04, 0.05, 0.45), 0.04, 0.5, "tronco", None, 8, None, (0, 90, 90)))
    add("fogao_lenha", "Fogão a lenha", (1.3, 0.9, 2.4), parts, FIXO(400), ["fogao"], ["cozinhar"], [slot((0, 0, 0.62), (0, 0, 0.7), 180, "cozinhar")], None, 1800,
        monta="chao", luz={"t": [0, 0.3, 0.5], "cor": "#ff8a3a", "energia": 0.8, "alcance": 3.0}, descricao="Fogão a lenha de tijolo, com a panela de feijão sempre por cima.")


fogao_lenha()

add("botijao_gas", "Botijão de gás", (0.36, 0.36, 0.48), [cyl((0, 0.02, 0), 0.17, 0.38, "metal_vermelho", 0.17, 18), sph((0, 0.4, 0), (0.17, 0.06, 0.17), "metal_vermelho"),
    cyl((0, 0.43, 0), 0.04, 0.05, "inox", None, 10), tube([(0.0, 0.46, 0), (0.15, 0.45, -0.1), (0.25, 0.3, -0.2)], [0.008], "plastico_preto"),
    cyl((0, 0.0, 0), 0.16, 0.03, "metal_vermelho", None, 18)], MEDIO(30), ["botijao"], [], [], None, 120, monta="chao")

add("micro_ondas", "Micro-ondas", (0.48, 0.36, 0.28), [rbox((0, 0.14, 0), (0.48, 0.27, 0.36), "$cor", 0.015), box((-0.05, 0.14, 0.182), (0.32, 0.2, 0.004), "tela_desligada"),
    box((0.17, 0.14, 0.182), (0.1, 0.22, 0.004), "plastico_preto"), emit((0.17, 0.22, 0.186), (0.06, 0.02, 0.002), "#7aff7a", 1.0)],
    LEVE(11), ["micro_ondas"], ["lanchar"], [slot((0, 0, 0.5), (0, 0, 0.55), 180, "em_pe_usando")], {"$cor": ["plastico_branco", "inox", "plastico_preto"]}, 550, monta="sobre")

add("liquidificador", "Liquidificador", (0.2, 0.2, 0.42), [rbox((0, 0.07, 0), (0.18, 0.14, 0.18), "$cor", 0.03), cyl((0, 0.14, 0), 0.07, 0.24, "plastico_branco", 0.08, 12, "#dfeaf0"),
    cyl((0, 0.38, 0), 0.085, 0.03, "plastico_preto", None, 12)], LEVE(1.8), ["eletro"], [], [], {"$cor": ["plastico_branco", "plastico_preto", "plastico_vermelho"]}, 150, monta="sobre")

add("cafeteira", "Cafeteira elétrica", (0.24, 0.22, 0.32), [rbox((0, 0.16, -0.04), (0.2, 0.32, 0.14), "$cor", 0.02), rbox((0, 0.02, 0.04), (0.2, 0.04, 0.16), "$cor", 0.01),
    cyl((0, 0.04, 0.05), 0.06, 0.13, "plastico_branco", 0.055, 12, "#3a2418"), emit((0.07, 0.03, 0.12), (0.02, 0.01, 0.005), "#ff3a2a", 1.0)],
    LEVE(1.5), ["cafe"], ["tomar_cafe"], [slot((0, 0, 0.45), (0, 0, 0.5), 180, "em_pe_usando")], {"$cor": ["plastico_preto", "plastico_branco", "inox"]}, 120, monta="sobre")

add("garrafa_termica", "Garrafa térmica de café", (0.14, 0.14, 0.32), [cyl((0, 0, 0), 0.065, 0.26, "$cor", 0.06, 14), cyl((0, 0.26, 0), 0.05, 0.06, "plastico_preto", 0.04, 12),
    box((0.07, 0.16, 0), (0.02, 0.14, 0.03), "$cor")], LEVE(0.9), ["cafe"], ["tomar_cafe"], [], {"$cor": ["plastico_vermelho", "plastico_azul", "inox", "plastico_verde", "plastico_amarelo"]}, 45,
    monta="sobre", descricao="Garrafa térmica com o café passado de manhã, ainda morno.")

add("filtro_barro", "Filtro de barro", (0.3, 0.3, 0.55), [cyl((0, 0.0, 0), 0.13, 0.25, "telha_ceramica", 0.15, 16), cyl((0, 0.25, 0), 0.15, 0.25, "telha_ceramica", 0.13, 16),
    sph((0, 0.52, 0), (0.12, 0.05, 0.12), "telha_ceramica"), cyl((0.14, 0.08, 0), 0.012, 0.05, "plastico_branco", None, 8, None, (0, 0, 90))],
    MEDIO(8), ["agua"], ["beber_agua"], [slot((0, 0, 0.45), (0, 0, 0.5), 180, "em_pe_usando")], None, 90, monta="sobre",
    descricao="Filtro de barro com velas de cerâmica: a água sai sempre fresquinha.")

add("purificador_agua", "Purificador de água", (0.26, 0.2, 0.42), [rbox((0, 1.35, 0.1), (0.26, 0.42, 0.18), "plastico_branco", 0.03),
    box((0, 1.22, 0.2), (0.04, 0.04, 0.04), "plastico_preto"), emit((0.07, 1.5, 0.192), (0.04, 0.02, 0.003), "#4ad6ff", 1.0)],
    FIXO(3), ["agua"], ["beber_agua"], [slot((0, 0, 0.45), (0, 0, 0.5), 180, "em_pe_usando")], None, 600, monta="parede", bloqueia=False)

add("escorredor_louca", "Escorredor com louça", (0.45, 0.32, 0.28), [box((0, 0.02, 0), (0.44, 0.03, 0.3), "plastico_branco", "#dfe8ec")] +
    [cyl((-0.15 + 0.05 * k, 0.02, -0.02), 0.11, 0.01, "loucas", None, 16, "#f4f2ea", (80, 0, 0)) for k in range(5)] +
    [cyl((0.13, 0.03, 0.06), 0.04, 0.1, "loucas", 0.035, 10, "#e8e0c8"), cyl((0.15, 0.03, -0.06), 0.035, 0.12, "plastico_azul", 0.03, 10)],
    LEVE(1.5), ["louca"], [], [], None, 40, monta="sobre")

add("louca_suja", "Louça suja na pia", (0.5, 0.4, 0.2), [cyl((-0.1 + 0.03 * k, 0.01 + 0.015 * k, 0.0), 0.12, 0.012, "loucas", None, 16, "#ece6d8") for k in range(4)] +
    [cyl((0.15, 0.01, 0.08), 0.12, 0.12, "inox", 0.11, 14), cyl((0.12, 0.01, -0.1), 0.04, 0.1, "loucas", 0.035, 10, "#d8d0c0"),
     box((0.0, 0.08, 0.05), (0.2, 0.01, 0.02), "inox", None, (0, 30, 20))], LEVE(3), ["louca", "bagunca"], ["lavar_louca"], [], None, 0, monta="sobre",
    descricao="Pratos e panela do jantar de ontem esperando alguém lavar.")

add("panela_pressao", "Panela de pressão", (0.36, 0.26, 0.26), [cyl((0, 0, 0), 0.12, 0.17, "inox", 0.12, 16), cyl((0, 0.17, 0), 0.125, 0.02, "inox", None, 16),
    cyl((0, 0.19, 0), 0.02, 0.05, "plastico_preto", None, 8), box((0.2, 0.17, 0), (0.16, 0.025, 0.035), "plastico_preto"), box((-0.2, 0.15, 0), (0.12, 0.025, 0.035), "plastico_preto")],
    LEVE(2.5), ["panela"], [], [], None, 90, monta="sobre")

add("fruteira", "Fruteira", (0.32, 0.32, 0.18), [cyl((0, 0.0, 0), 0.08, 0.04, "$cor", 0.15, 16)] +
    [sph((math.cos(a) * 0.07, 0.07, math.sin(a) * 0.07), (0.045, 0.045, 0.045), "plastico_vermelho", c) for a, c in ((0, "#d83a2a"), (2.1, "#f2c12e"), (4.2, "#e8873a"))] +
    [sph((0.0, 0.1, 0.0), (0.12, 0.03, 0.035), "plastico_amarelo", "#f0d23a", None, None, (0, 30, 20))],
    LEVE(1.5), ["comida"], ["lanchar"], [], {"$cor": ["loucas", "madeira_clara", "inox"]}, 30, monta="sobre")

add("potes_mantimentos", "Potes de mantimento", (0.5, 0.15, 0.25), [cyl((-0.17 + 0.11 * k, 0, 0), 0.05, 0.16 + 0.03 * (k % 2), "plastico_branco", None, 12, "#e8e6e0") for k in range(4)] +
    [cyl((-0.17 + 0.11 * k, 0.16 + 0.03 * (k % 2), 0), 0.052, 0.025, "$tampa", None, 12) for k in range(4)],
    LEVE(2), ["comida"], [], [], {"$tampa": ["plastico_vermelho", "plastico_azul", "plastico_verde", "madeira_clara"]}, 40, monta="sobre",
    descricao="Potes de arroz, feijão, açúcar e café, com o nome escrito em fita crepe.")

add("lixeira_cozinha", "Lixeira de pedal", (0.3, 0.3, 0.45), [cyl((0, 0, 0), 0.13, 0.42, "$cor", 0.14, 14), cyl((0, 0.42, 0), 0.142, 0.03, "$cor", None, 14),
    box((0, 0.03, 0.15), (0.1, 0.02, 0.06), "plastico_preto")], MEDIO(2, True), ["lixeira"], [], [], {"$cor": ["inox", "plastico_branco", "plastico_vermelho"]}, 60, monta="chao")


def mesa_cozinha(id, nome, w, d, seats, top, valor, cadeira="madeira"):
    parts = [rbox((0, 0.76, 0), (w, 0.035, d), top, 0.01)]
    for sx in (-1, 1):
        for sz in (-1, 1):
            parts.append(box((sx * (w * 0.5 - 0.06), 0.38, sz * (d * 0.5 - 0.06)), (0.045, 0.76, 0.045), "$pe"))
    slots = []
    pos = []
    per_side = max(1, seats // 2)
    for side in (-1, 1):
        for k in range(per_side):
            x = -w * 0.5 + w * (k + 0.5) / per_side
            pos.append((x, side))
    for (x, side) in pos:
        z = side * (d * 0.5 + 0.18)
        parts += chair_parts(x, z, 180 if side > 0 else 0, "$assento", "$pe", style=cadeira)
        slots.append(slot((x, 0, side * (d * 0.5 + 0.12)), (x, 0, side * (d * 0.5 + 0.65)), 180 if side > 0 else 0, "sentado_mesa", 0.47))
    return add(id, nome, (w, d + 0.9, 0.9), parts, FIXO(30), ["mesa_refeicao"], ["comer", "lanchar", "tomar_cafe", "estudar"], slots,
               {"$pe": ["inox", "madeira_movel", "madeira_escura", "plastico_branco"], "$assento": ["couro_marrom", "tecido_vinho", "plastico_vermelho", "madeira_movel", "couro_preto"]}, valor,
               monta="chao", superficie=[0.78, w - 0.1, d - 0.1])


mesa_cozinha("mesa_cozinha_formica", "Mesa de fórmica com cadeiras", 1.1, 0.7, 4, "plastico_branco", 450)
mesa_cozinha("mesa_jantar_6", "Mesa de jantar de seis lugares", 1.8, 0.95, 6, "$tampo", 2400)
OBJ[-1]["cores"]["$tampo"] = ["madeira_escura", "madeira_movel", "marmore_branco", "madeira_clara"]
OBJ[-1]["partes"][0]["m"] = "$tampo"
mesa_cozinha("mesa_redonda_2", "Mesa pequena de dois lugares", 0.75, 0.75, 2, "$tampo", 380)
OBJ[-1]["cores"]["$tampo"] = ["madeira_clara", "marmore_branco", "plastico_branco"]
OBJ[-1]["partes"][0]["m"] = "$tampo"

add("ilha_cozinha", "Ilha de cozinha com banquetas", (1.8, 1.3, 0.95), cabinet(1.8, 0.8, 0.9, "$corpo", "$corpo", ndoors=3, drawers=0, top="$tampo") +
    [p for x in (-0.55, 0.0, 0.55) for p in (cyl((x, 0, 0.6), 0.02, 0.65, "inox", None, 8), cyl((x, 0.65, 0.6), 0.17, 0.05, "couro_preto", None, 14), cyl((x, 0.0, 0.6), 0.18, 0.02, "inox", None, 14))],
    FIXO(120), ["bancada", "mesa_refeicao"], ["lanchar", "tomar_cafe", "comer"],
    [slot((x, 0, 0.6), (x, 0, 1.05), 180, "sentado_alto", 0.7) for x in (-0.55, 0.0, 0.55)],
    {"$corpo": ["madeira_branca", "mdf_preto", "mdf_cinza", "madeira_clara"], "$tampo": ["marmore_branco", "granito_preto", "porcelanato"]}, 6500, monta="chao", superficie=[0.94, 1.7, 0.7])

add("coifa", "Coifa", (0.9, 0.5, 0.8), [rbox((0, 1.8, 0.12), (0.9, 0.12, 0.5), "inox", 0.02), cyl((0, 1.86, 0.0), 0.12, 0.9, "inox", 0.12, 4)],
    FIXO(12), [], [], [], None, 900, monta="parede", bloqueia=False)

# =================================================================== BANHEIRO
add("gabinete_banheiro", "Gabinete com pia e espelho", (0.8, 0.45, 1.9), cabinet(0.8, 0.44, 0.82, "$corpo", "$corpo", ndoors=2, top="$tampo") +
    [cyl((0, 0.84, 0.04), 0.17, 0.06, "loucas", 0.14, 18), cyl((0, 0.9, -0.16), 0.015, 0.14, "inox", None, 8), box((0, 1.03, -0.1), (0.02, 0.02, 0.13), "inox"),
     rbox((0, 1.45, -0.2), (0.6, 0.62, 0.04), "$corpo", 0.01), box((0, 1.45, -0.178), (0.56, 0.58, 0.004), "inox"),
     cyl((-0.28, 0.85, 0.1), 0.025, 0.12, "plastico_azul", None, 10), cyl((-0.22, 0.85, 0.12), 0.03, 0.08, "plastico_branco", None, 10, "#f2c8d8"),
     cyl((0.27, 0.85, 0.12), 0.03, 0.1, "plastico_branco", None, 10, "#dfeaf0")],
    FIXO(30), ["pia"], ["lavar_maos", "usar_banheiro"], [slot((0, 0, 0.6), (0, 0, 0.65), 180, "em_pe_usando")],
    {"$corpo": ["madeira_branca", "mdf_cinza", "madeira_movel"], "$tampo": ["granito_preto", "marmore_branco", "granito_cinza"]}, 650, monta="chao", recipiente="remedios")

add("banheira", "Banheira", (1.7, 0.8, 0.6), [rbox((0, 0.28, 0), (1.7, 0.56, 0.8), "loucas", 0.08), rbox((0, 0.4, 0), (1.5, 0.4, 0.6), "azulejo_azul", 0.12, "#dff2f8"),
    cyl((0.7, 0.58, -0.32), 0.015, 0.14, "inox", None, 8)], FIXO(90), ["banheira", "chuveiro"], ["banho"], [slot((0, 0, 0), (0, 0, 0.75), 90, "deitado", 0.3)], None, 3500, monta="chao")

add("toalheiro", "Toalheiro com toalha", (0.6, 0.12, 0.6), [cyl((0, 1.3, 0.06), 0.012, 0.6, "inox", None, 8, None, (0, 0, 90)),
    box((0, 1.1, 0.07), (0.5, 0.42, 0.03), "$toalha"), box((0, 1.31, 0.07), (0.5, 0.02, 0.05), "$toalha")],
    FIXO(1), ["toalha"], [], [], {"$toalha": ["lencol_branco", "lencol_azul", "lencol_rosa", "lencol_verde", "tecido_mostarda"]}, 40, monta="parede", bloqueia=False)

add("cesto_roupa", "Cesto de roupa suja", (0.42, 0.42, 0.6), [cyl((0, 0, 0), 0.18, 0.55, "$cor", 0.2, 14), cyl((0, 0.55, 0), 0.21, 0.04, "$cor", None, 14),
    box((0.05, 0.58, 0.05), (0.2, 0.05, 0.12), "tecido_azul", None, (0, 20, 15))], MEDIO(2, True), ["roupa"], [], [], {"$cor": ["palha", "plastico_branco", "plastico_azul"]}, 50, monta="chao")

add("tapete_banheiro", "Tapete de banheiro", (0.7, 0.45, 0.02), [rbox((0, 0.006, 0), (0.7, 0.012, 0.45), "$cor", 0.05)], LEVE(0.4), ["tapete"], [], [],
    {"$cor": ["tecido_azul", "tecido_terracota", "tecido_verde", "lencol_rosa"]}, 25, monta="chao", bloqueia=False)

add("prateleira_banho", "Prateleira de xampu", (0.4, 0.15, 0.3), [box((0, 1.25, 0.07), (0.4, 0.015, 0.14), "inox")] + jars_row(-0.18, 0.18, 1.26, 0.07, 9) +
    [box((0, 1.5, 0.07), (0.4, 0.015, 0.14), "inox")] + jars_row(-0.18, 0.18, 1.51, 0.07, 4), FIXO(1), [], [], [], None, 30, monta="parede", bloqueia=False)

add("chuveiro_eletrico", "Chuveiro elétrico", (0.25, 0.3, 0.3), [box((0, 2.12, 0.05), (0.04, 0.04, 0.12), "plastico_branco"), rbox((0, 2.05, 0.16), (0.16, 0.14, 0.12), "plastico_branco", 0.03),
    cyl((0, 1.97, 0.18), 0.07, 0.02, "plastico_branco", None, 14), tube([(0.02, 2.14, 0.0), (0.1, 2.3, 0.0), (0.2, 2.5, 0.0)], [0.004], "plastico_preto")],
    FIXO(1), [], [], [], None, 90, monta="parede", bloqueia=False, descricao="Chuveiro elétrico com o fio aparente subindo pela parede.")

add("bide", "Bidê", (0.38, 0.55, 0.4), [cyl((0, 0, 0.0), 0.15, 0.32, "loucas", 0.18, 16), rbox((0, 0.36, 0.05), (0.34, 0.06, 0.48), "loucas", 0.06)],
    FIXO(18), ["vaso"], [], [], None, 300, monta="chao")

# =================================================================== QUARTOS
CAT = "quarto"


def cama(id, nome, w, l, h_head, tags, double, box_base=True, valor=900, wood="$madeira"):
    parts = []
    if box_base:
        parts.append(rbox((0, 0.18, 0), (w, 0.3, l), "$base", 0.03))
    else:
        parts.append(rbox((0, 0.28, 0), (w, 0.08, l), wood, 0.01))
        for sx in (-1, 1):
            for sz in (-1, 1):
                parts.append(box((sx * (w * 0.5 - 0.04), 0.14, sz * (l * 0.5 - 0.04)), (0.06, 0.28, 0.06), wood))
    parts.append(rbox((0, 0.44, 0.02), (w - 0.04, 0.22, l - 0.06), "colchao", 0.06))
    parts.append(rbox((0, 0.56, 0.18), (w - 0.02, 0.04, l - 0.38), "$lencol", 0.02))
    parts.append(rbox((0, 0.5, l * 0.5 - 0.3), (w + 0.02, 0.14, 0.5), "$lencol", 0.03, None, (6, 0, 0)))
    pw = (w - 0.12) / (2 if double else 1)
    for k in range(2 if double else 1):
        x = -w * 0.5 + 0.06 + pw * (k + 0.5)
        parts.append(rbox((x, 0.62, -l * 0.5 + 0.28), (pw - 0.06, 0.12, 0.38), "lencol_branco", 0.06, None, (-12, 0, 0)))
    parts.append(rbox((0, h_head * 0.5, -l * 0.5 - 0.03), (w + 0.06, h_head, 0.06), wood, 0.02))
    slots = []
    if double:
        slots = [slot((-0.4, 0, 0.05), (-w * 0.5 - 0.45, 0, 0.3), 0, "deitado", 0.58), slot((0.4, 0, 0.05), (w * 0.5 + 0.45, 0, 0.3), 0, "deitado", 0.58)]
    else:
        slots = [slot((0, 0, 0.05), (w * 0.5 + 0.45, 0, 0.2), 0, "deitado", 0.58)]
    cores = {"$lencol": ["lencol_branco", "lencol_azul", "lencol_rosa", "lencol_verde", "lencol_estampado", "tecido_mostarda", "tecido_grafite"], "$base": ["tecido_bege", "tecido_grafite", "tecido_cinza", "couro_marrom"], "$madeira": MADEIRAS}
    return add(id, nome, (w, l, max(h_head, 0.7)), parts, FIXO(45), tags, ["dormir", "cochilar"] + (["intimidade"] if double else []), slots, cores, valor, monta="chao")


cama("cama_casal_box", "Cama box de casal", 1.4, 1.9, 1.15, ["cama", "cama_casal"], True, True, 1600)
cama("cama_queen", "Cama queen com cabeceira estofada", 1.6, 2.0, 1.3, ["cama", "cama_casal"], True, True, 3200)
cama("cama_casal_madeira", "Cama de casal de madeira", 1.42, 1.95, 1.05, ["cama", "cama_casal"], True, False, 1100)
cama("cama_solteiro_box", "Cama box de solteiro", 0.9, 1.9, 0.95, ["cama"], False, True, 700)
cama("cama_solteiro_madeira", "Cama de solteiro de madeira", 0.9, 1.92, 0.9, ["cama"], False, False, 500)


def beliche():
    w, l = 0.95, 1.95
    parts = []
    for sx in (-1, 1):
        for sz in (-1, 1):
            parts.append(box((sx * (w * 0.5), 0.85, sz * (l * 0.5)), (0.06, 1.7, 0.06), "$madeira"))
    for y in (0.25, 1.2):
        parts.append(rbox((0, y, 0), (w, 0.06, l), "$madeira", 0.01))
        parts.append(rbox((0, y + 0.12, 0.02), (w - 0.06, 0.16, l - 0.06), "colchao", 0.05))
        parts.append(rbox((0, y + 0.21, 0.2), (w - 0.04, 0.03, l - 0.4), "$lencol", 0.02))
        parts.append(rbox((0, y + 0.26, -l * 0.5 + 0.25), (w - 0.2, 0.1, 0.32), "lencol_branco", 0.05))
    parts.append(box((0, 1.55, l * 0.5 - 0.02), (w, 0.04, 0.04), "$madeira"))
    parts.append(box((0, 1.55, -l * 0.5 + 0.02), (w, 0.04, 0.04), "$madeira"))
    parts.append(box((w * 0.5 + 0.02, 1.55, 0), (0.04, 0.04, l), "$madeira"))
    for k in range(4):
        parts.append(box((w * 0.5 + 0.05, 0.35 + k * 0.3, l * 0.5 - 0.35), (0.04, 0.035, 0.32), "$madeira"))
    add("beliche", "Beliche", (w + 0.1, l, 1.75), parts, FIXO(60), ["cama"], ["dormir", "cochilar"],
        [slot((0, 0, 0.05), (w * 0.5 + 0.45, 0, 0.2), 0, "deitado", 0.45), slot((0, 0, 0.05), (w * 0.5 + 0.45, 0, -0.2), 0, "deitado", 1.4)],
        {"$madeira": ["madeira_clara", "madeira_branca", "metal_verde", "plastico_azul"], "$lencol": ["lencol_azul", "lencol_estampado", "lencol_rosa", "lencol_verde"]}, 900, monta="chao")


beliche()

add("berco", "Berço", (0.7, 1.25, 1.0), [rbox((0, 0.35, 0), (0.66, 0.1, 1.2), "colchao", 0.03), rbox((0, 0.42, 0.1), (0.62, 0.03, 0.9), "$lencol", 0.02)] +
    [box((sx * 0.34, 0.5, 0), (0.05, 1.0, 1.25), "madeira_branca", None) for sx in (-1, 1)][:0] +
    [box((0, 0.5, sz * 0.62), (0.7, 1.0, 0.04), "madeira_branca") for sz in (-1, 1)] +
    [box((sx * 0.34, 0.25 + 0.6, 0), (0.04, 0.04, 1.25), "madeira_branca") for sx in (-1, 1)] +
    [box((sx * 0.34, 0.6, -0.55 + 0.11 * k), (0.025, 0.5, 0.025), "madeira_branca") for sx in (-1, 1) for k in range(11)] +
    [sph((0.15, 0.5, -0.4), (0.07, 0.08, 0.06), "tecido_bege", "#c89a6a")],
    FIXO(25), ["cama", "berco"], ["dormir"], [slot((0, 0, 0.05), (0.75, 0, 0.0), 0, "deitado", 0.42)], {"$lencol": ["lencol_azul", "lencol_rosa", "lencol_branco", "lencol_estampado"]}, 700,
    monta="chao", descricao="Berço com móbile de bichinhos e uma fralda de pano dobrada no canto.")


add("colchao_chao", "Colchão no chão", (0.88, 1.88, 0.3), [rbox((0, 0.07, 0), (0.88, 0.14, 1.88), "colchao", 0.05),
    rbox((0, 0.15, 0.25), (0.86, 0.03, 1.3), "$lencol", 0.02, None, (0, 3, 0)), rbox((0, 0.19, -0.68), (0.55, 0.1, 0.34), "lencol_branco", 0.05, None, (-8, 4, 0)),
    rbox((0.1, 0.17, 0.62), (0.7, 0.06, 0.5), "$coberta", 0.04, None, (0, -6, 0))],
    FIXO(8), ["cama"], ["dormir", "cochilar"], [slot((0, 0, 0.05), (0.8, 0, 0.2), 0, "deitado", 0.2)],
    {"$lencol": ["lencol_azul", "lencol_estampado", "lencol_branco", "lencol_rosa"], "$coberta": ["tecido_mostarda", "tecido_grafite", "tecido_vinho", "tecido_verde"]}, 150,
    monta="chao", descricao="Colchão de solteiro no chão da sala, arrumado de manhã e desfeito à noite.")


def guarda_roupa(id, nome, w, doors, h=2.1, d=0.58, valor=1200, espelho=False):
    parts = cabinet(w, d, h, "$madeira", "$madeira", ndoors=doors, drawers=0, y0=0.08)
    if espelho:
        parts.append(box((0, 1.1, d * 0.5 + 0.016), (w / doors - 0.06, 1.6, 0.004), "inox"))
    parts.append(rbox((0, h + 0.15, -0.02), (w * 0.4, 0.28, d * 0.7), "$mala", 0.04))
    return add(id, nome, (w, d, h), parts, FIXO(80 + 15 * doors), ["guarda_roupa", "armario"], ["trocar_roupa"], [slot((0, 0, d * 0.5 + 0.45), (0, 0, d * 0.5 + 0.5), 180, "em_pe_usando")],
               {"$madeira": MADEIRAS, "$mala": ["couro_preto", "tecido_azul", "plastico_vermelho", "couro_marrom"]}, valor, monta="chao", recipiente="armario")


guarda_roupa("guarda_roupa_6p", "Guarda-roupa de seis portas", 2.2, 6, valor=1600)
guarda_roupa("guarda_roupa_2p", "Guarda-roupa de duas portas", 1.0, 2, 1.9, 0.52, 450)
guarda_roupa("guarda_roupa_espelho", "Guarda-roupa com espelho", 1.8, 3, valor=1400, espelho=True)

add("penteadeira", "Penteadeira", (1.0, 0.45, 1.5), cabinet(1.0, 0.44, 0.78, "$madeira", "$madeira", ndoors=0, drawers=2, y0=0.3) +
    [box((sx * 0.46, 0.15, sz * 0.18), (0.04, 0.3, 0.04), "$madeira") for sx in (-1, 1) for sz in (-1, 1)] +
    [rbox((0, 1.2, -0.2), (0.7, 0.75, 0.03), "$madeira", 0.02), box((0, 1.2, -0.183), (0.64, 0.69, 0.004), "inox")] +
    jars_row(-0.4, -0.05, 0.79, 0.05, 21, ["#f2c8d8", "#e8d8b8", "#c94a6a", "#2a2a2a", "#f2f2f2"]) + chair_parts(0, 0.55, 180, "tecido_bege", "madeira_branca"),
    FIXO(35), ["penteadeira"], ["trocar_roupa"], [slot((0, 0, 0.45), (0, 0, 0.9), 180, "sentado", 0.46)], {"$madeira": ["madeira_branca", "madeira_movel", "madeira_clara"]}, 800,
    monta="chao", recipiente="joias")

add("sapateira", "Sapateira", (0.8, 0.32, 0.9), cabinet(0.8, 0.32, 0.9, "$madeira", "$madeira", ndoors=2, y0=0.05) +
    [rbox((-0.2 + 0.13 * k, 0.04, 0.3), (0.1, 0.07, 0.26), "couro_preto" if k % 2 else "tecido_azul", 0.02) for k in range(3)],
    FIXO(18), ["armario"], [], [], {"$madeira": MADEIRAS}, 220, monta="chao", superficie=[0.9, 0.7, 0.28])

add("cabideiro", "Cabideiro com roupas", (0.5, 0.5, 1.75), [cyl((0, 0, 0), 0.2, 0.03, "metal_escuro", None, 14), cyl((0, 0.03, 0), 0.018, 1.7, "$cor", None, 8),
    box((0.08, 1.4, 0), (0.08, 0.6, 0.2), "tecido_azul", None, (0, 0, 6)), box((-0.07, 1.45, 0.05), (0.06, 0.5, 0.25), "couro_preto", None, (0, 40, -8)),
    sph((0.0, 1.68, 0.12), (0.1, 0.05, 0.1), "tecido_grafite")], MEDIO(6), ["roupa"], ["trocar_roupa"], [slot((0, 0, 0.45), (0, 0, 0.5), 180, "em_pe_usando")],
    {"$cor": ["madeira_escura", "metal_escuro"]}, 120, monta="chao")

add("escrivaninha_estudo", "Escrivaninha de estudo", (1.1, 0.55, 1.2), [rbox((0, 0.74, 0), (1.1, 0.03, 0.55), "$madeira", 0.005),
    box((-0.53, 0.37, 0), (0.03, 0.74, 0.53), "$madeira"), box((0.53, 0.37, 0), (0.03, 0.74, 0.53), "$madeira"), box((0, 0.6, -0.26), (1.06, 0.26, 0.02), "$madeira"),
    box((0, 1.05, -0.2), (1.1, 0.02, 0.22), "$madeira")] + books_row(-0.5, 0.2, 1.06, -0.2, 0.18, 31) +
    [box((0.1, 0.76, 0.05), (0.3, 0.012, 0.22), "tinta_branca", "#f4f4ee", (0, 8, 0)), box((-0.25, 0.77, 0.02), (0.17, 0.03, 0.24), "tinta_branca", "#3a6fb0"),
     cyl((0.4, 0.755, -0.1), 0.04, 0.1, "plastico_branco", None, 10, "#e8c547")] + chair_parts(0, 0.5, 180, "plastico_preto", "plastico_preto", 0.47, "madeira"),
    FIXO(25), ["mesa_trabalho", "livros"], ["estudar", "ler", "usar_computador"], [slot((0, 0, 0.42), (0, 0, 0.9), 180, "sentado_mesa", 0.47)],
    {"$madeira": ["madeira_branca", "madeira_clara", "mdf_cinza"]}, 400, monta="chao", superficie=[0.76, 1.0, 0.45], recipiente="papelada")

add("cadeira_escritorio", "Cadeira de escritório", (0.62, 0.62, 1.05), [cyl((0, 0.08, 0), 0.03, 0.35, "metal_escuro", None, 8),
    rbox((0, 0.46, 0), (0.5, 0.08, 0.48), "$estofado", 0.03), rbox((0, 0.8, -0.22), (0.46, 0.55, 0.06), "$estofado", 0.04, None, (-8, 0, 0))] +
    [box((math.cos(a) * 0.15, 0.05, math.sin(a) * 0.15), (0.3, 0.03, 0.04), "plastico_preto", None, (0, -math.degrees(a), 0)) for a in (0.0, 1.257, 2.513, 3.77, 5.027)],
    MEDIO(9), ["assento"], ["usar_computador", "estudar"], [slot((0, 0, 0.02), (0, 0, 0.6), 0, "sentado", 0.48)], {"$estofado": ["tecido_grafite", "couro_preto", "tecido_azul"]}, 450, monta="chao")

add("bau", "Baú", (0.9, 0.5, 0.5), [rbox((0, 0.23, 0), (0.9, 0.46, 0.5), "$madeira", 0.02), rbox((0, 0.48, 0), (0.92, 0.06, 0.52), "$madeira", 0.02),
    box((0, 0.38, 0.256), (0.08, 0.08, 0.01), "metal_amarelo")], FIXO(25), ["bau"], [], [], {"$madeira": ["madeira_escura", "madeira_movel"]}, 300, monta="chao",
    recipiente="joias", superficie=[0.51, 0.85, 0.45])

add("mala_viagem", "Mala de viagem", (0.45, 0.28, 0.68), [rbox((0, 0.36, 0), (0.45, 0.66, 0.26), "$cor", 0.04), cyl((0, 0.7, 0), 0.01, 0.06, "metal_escuro", None, 6)] +
    [cyl((sx * 0.18, 0.02, -0.1), 0.025, 0.03, "plastico_preto", None, 8, None, (0, 0, 90)) for sx in (-1, 1)],
    MEDIO(8, True), ["mala"], [], [], {"$cor": ["plastico_preto", "plastico_vermelho", "plastico_azul", "tecido_grafite"]}, 250, monta="chao", recipiente="armario")

add("roupa_cadeira", "Cadeira com roupa jogada", (0.5, 0.5, 0.95), chair_parts(0, 0, 0, "madeira_movel", "madeira_movel") + clothes_pile(0, 0.48, 0, 3, 7) +
    [box((0.05, 0.75, -0.18), (0.3, 0.4, 0.04), "tecido_azul", None, (-10, 5, 0))], MEDIO(6), ["assento", "bagunca"], [], [], None, 60, monta="chao")

add("roupa_chao", "Roupa no chão", (0.6, 0.5, 0.1), clothes_pile(0, 0, 0, 3, 13) + [rbox((0.2, 0.02, 0.15), (0.12, 0.05, 0.26), "couro_preto", 0.02, None, (0, 30, 0))],
    LEVE(1), ["bagunca", "roupa"], [], [], None, 0, monta="chao", bloqueia=False)

add("brinquedos", "Brinquedos espalhados", (0.8, 0.6, 0.3), [
    rbox((-0.25, 0.06, 0.1), (0.22, 0.1, 0.12), "plastico_vermelho", 0.03), cyl((-0.33, 0.03, 0.17), 0.03, 0.02, "plastico_preto", None, 10, None, (0, 0, 90)),
    cyl((-0.17, 0.03, 0.17), 0.03, 0.02, "plastico_preto", None, 10, None, (0, 0, 90)), sph((0.2, 0.1, 0.0), (0.1, 0.1, 0.1), "plastico_azul", "#3a8fc9"),
    rbox((0.0, 0.05, -0.15), (0.1, 0.1, 0.1), "plastico_amarelo", 0.01), rbox((0.12, 0.05, -0.2), (0.1, 0.1, 0.1), "plastico_verde", 0.01),
    rbox((0.06, 0.15, -0.17), (0.1, 0.1, 0.1), "plastico_vermelho", 0.01), sph((-0.05, 0.08, 0.2), (0.07, 0.09, 0.06), "tecido_bege", "#c89a6a")],
    LEVE(2), ["brinquedo", "crianca"], ["brincar"], [slot((0, 0, 0.3), (0, 0, 0.55), 180, "agachado")], None, 120, monta="chao", bloqueia=False)

add("caixa_brinquedos", "Caixa de brinquedos", (0.6, 0.4, 0.45), [rbox((0, 0.2, 0), (0.6, 0.4, 0.4), "$cor", 0.03), sph((0.1, 0.42, 0.0), (0.09, 0.09, 0.09), "plastico_vermelho"),
    sph((-0.15, 0.42, 0.05), (0.07, 0.09, 0.06), "tecido_bege", "#a87a4a"), rbox((-0.05, 0.43, -0.08), (0.12, 0.08, 0.08), "plastico_verde", 0.01)],
    MEDIO(5), ["brinquedo", "crianca"], ["brincar"], [slot((0, 0, 0.45), (0, 0, 0.55), 180, "agachado")], {"$cor": ["plastico_azul", "plastico_amarelo", "plastico_verde", "madeira_branca"]}, 150,
    monta="chao", recipiente="brinquedos")

add("mochila_escolar", "Mochila escolar", (0.32, 0.18, 0.42), [rbox((0, 0.2, 0), (0.32, 0.4, 0.16), "$cor", 0.06), rbox((0, 0.15, 0.09), (0.24, 0.18, 0.05), "$cor", 0.03)],
    LEVE(2), ["escola", "crianca"], [], [], {"$cor": ["tecido_azul", "lencol_rosa", "tecido_grafite", "tecido_verde", "plastico_vermelho"]}, 80, monta="chao",
    recipiente="papelada", descricao="Mochila da escola com cadernos encapados e o estojo aberto.")

add("carrinho_bebe", "Carrinho de bebê", (0.6, 0.85, 1.05), [rbox((0, 0.62, -0.05), (0.5, 0.35, 0.65), "$cor", 0.1), sph((0, 0.82, -0.28), (0.26, 0.25, 0.2), "$cor", None, 0.0, 1.0),
    tube([(-0.22, 0.5, 0.3), (-0.22, 1.0, 0.45)], [0.012], "metal_escuro"), tube([(0.22, 0.5, 0.3), (0.22, 1.0, 0.45)], [0.012], "metal_escuro"),
    cyl((0, 1.0, 0.45), 0.015, 0.44, "plastico_preto", None, 8, None, (0, 0, 90))] +
    [cyl((sx * 0.24, 0.08, sz * 0.3), 0.08, 0.04, "plastico_preto", None, 12, None, (0, 0, 90)) for sx in (-1, 1) for sz in (-1, 1)] +
    [tube([(sx * 0.22, 0.45, 0.25), (sx * 0.24, 0.08, 0.3)], [0.01], "metal_escuro") for sx in (-1, 1)] + [tube([(sx * 0.22, 0.45, -0.3), (sx * 0.24, 0.08, -0.3)], [0.01], "metal_escuro") for sx in (-1, 1)],
    MEDIO(9), ["bebe"], [], [], {"$cor": ["tecido_azul", "tecido_grafite", "lencol_rosa", "tecido_bege"]}, 600, monta="chao")

add("andador", "Andador de idoso", (0.6, 0.5, 0.85), [tube([(sx * 0.26, 0, sz * 0.2), (sx * 0.26, 0.82, sz * 0.15)], [0.014], "aluminio") for sx in (-1, 1) for sz in (-1, 1)] +
    [tube([(-0.26, 0.82, 0.15), (-0.26, 0.82, -0.15)], [0.016], "plastico_preto"), tube([(0.26, 0.82, 0.15), (0.26, 0.82, -0.15)], [0.016], "plastico_preto"),
     tube([(-0.26, 0.55, -0.2), (0.26, 0.55, -0.2)], [0.012], "aluminio")], MEDIO(3, True), ["idoso"], [], [], None, 250, monta="chao")

add("cadeira_rodas", "Cadeira de rodas", (0.65, 0.95, 0.95), [rbox((0, 0.5, 0), (0.45, 0.06, 0.45), "couro_preto", 0.02), rbox((0, 0.78, -0.22), (0.45, 0.5, 0.04), "couro_preto", 0.02)] +
    [cyl((sx * 0.3, 0.3, -0.05), 0.3, 0.03, "aluminio", None, 20, None, (0, 0, 90)) for sx in (-1, 1)] +
    [cyl((sx * 0.2, 0.06, 0.3), 0.06, 0.03, "plastico_preto", None, 12, None, (0, 0, 90)) for sx in (-1, 1)] +
    [tube([(sx * 0.24, 0.5, -0.22), (sx * 0.24, 1.0, -0.28), (sx * 0.24, 1.0, -0.36)], [0.012], "aluminio") for sx in (-1, 1)],
    MEDIO(14), ["idoso", "assento"], ["descansar"], [slot((0, 0, 0.0), (0, 0, 0.7), 0, "sentado", 0.52)], None, 900, monta="chao")

add("remedios_mesa", "Remédios organizados", (0.3, 0.2, 0.15), [rbox((0, 0.03, 0), (0.28, 0.05, 0.16), "plastico_branco", 0.01, "#e8f0f2")] +
    [box((-0.11 + 0.037 * k, 0.06, 0.0), (0.03, 0.02, 0.06), "plastico_branco", ["#c94a3a", "#3a8fc9", "#e8c547", "#5aa65a", "#f2f2f2", "#c94a6a", "#7a5ab5"][k]) for k in range(7)] +
    [cyl((0.1, 0.0, -0.05), 0.022, 0.08, "plastico_branco", None, 10, "#e8873a"), cyl((0.05, 0.0, -0.06), 0.02, 0.07, "plastico_branco", None, 10)],
    LEVE(0.3), ["remedio", "idoso"], [], [], None, 60, monta="sobre", recipiente="remedios",
    descricao="Caixinha de remédios separados por dia da semana, com a receita dobrada embaixo.")

# =================================================================== ÁREA DE SERVIÇO
CAT = "servico"

add("tanque", "Tanque de lavar roupa", (0.65, 0.55, 0.9), [rbox((0, 0.8, 0), (0.65, 0.2, 0.55), "$cor", 0.03), rbox((0, 0.84, 0.04), (0.52, 0.14, 0.38), "$cor", 0.03, "#d0d0c8"),
    box((0, 0.4, -0.05), (0.15, 0.8, 0.15), "$cor"), cyl((0, 0.92, -0.22), 0.015, 0.2, "inox", None, 8), box((0, 1.08, -0.15), (0.02, 0.02, 0.12), "inox"),
    box((0.15, 0.91, 0.18), (0.16, 0.012, 0.18), "$cor", None, (8, 0, 0)), rbox((0.2, 0.92, 0.08), (0.08, 0.04, 0.06), "plastico_azul", 0.02)],
    FIXO(60), ["pia", "tanque"], ["lavar_roupa", "lavar_maos"], [slot((0, 0, 0.6), (0, 0, 0.65), 180, "em_pe_usando")], {"$cor": ["cimento_liso", "loucas", "plastico_branco"]}, 180, monta="chao")

add("tanquinho", "Tanquinho", (0.5, 0.55, 0.9), [rbox((0, 0.45, 0), (0.5, 0.88, 0.55), "plastico_branco", 0.06), cyl((0, 0.89, 0), 0.2, 0.02, "plastico_azul", None, 16)],
    FIXO(12), ["maquina_lavar"], [], [], None, 400, monta="chao")

add("varal_chao", "Varal de chão com roupa", (1.4, 0.6, 1.1), [tube([(-0.65, 0, -0.25), (0, 1.0, 0), (0.65, 0, -0.25)], [0.01], "aluminio"),
    tube([(-0.65, 0, 0.25), (0, 1.0, 0), (0.65, 0, 0.25)], [0.01], "aluminio")] +
    [tube([(-0.6, 0.95 - 0.12 * k, 0.04 * k - 0.1), (0.6, 0.95 - 0.12 * k, 0.04 * k - 0.1)], [0.004], "aluminio") for k in range(3)] +
    [box((-0.45 + 0.3 * k, 0.75, 0.0), (0.26, 0.4, 0.015), "tecido_cinza", c) for k, c in enumerate(["#3a5f8c", "#f2f2f2", "#c94a3a", "#e8c547"])],
    MEDIO(3), ["varal", "roupa"], ["lavar_roupa"], [slot((0, 0, 0.55), (0, 0, 0.7), 180, "em_pe_usando")], None, 80, monta="chao")

add("varal_teto", "Varal de teto com roupa", (1.2, 0.6, 0.6), [box((0, 2.6, sz * 0.25), (1.2, 0.04, 0.04), "aluminio") for sz in (-1, 1)] +
    [tube([(-0.55, 2.5, 0.25 - 0.1 * k), (0.55, 2.5, 0.25 - 0.1 * k)], [0.004], "aluminio") for k in range(6)] +
    [box((-0.4 + 0.25 * k, 2.25, 0.25 - 0.12 * k), (0.22, 0.5, 0.01), "tecido_cinza", c) for k, c in enumerate(["#ffffff", "#2f6f9f", "#d84a4a", "#3a3a3a"])],
    FIXO(3), ["varal", "roupa"], [], [], None, 120, monta="teto", bloqueia=False)

add("tabua_passar", "Tábua de passar com ferro", (1.2, 0.4, 0.9), [rbox((0, 0.86, 0), (1.2, 0.03, 0.36), "lencol_estampado", 0.04),
    tube([(-0.4, 0.85, -0.12), (0.3, 0, 0.12)], [0.012], "metal_escuro"), tube([(-0.4, 0.85, 0.12), (0.3, 0, -0.12)], [0.012], "metal_escuro"),
    rbox((0.42, 0.92, 0), (0.24, 0.1, 0.12), "plastico_azul", 0.03), box((0.0, 0.88, 0.05), (0.4, 0.02, 0.3), "tecido_azul", None, (0, 15, 0))],
    MEDIO(5, True), ["roupa"], [], [], None, 160, monta="chao")

add("balde_rodo", "Balde, rodo e vassoura", (0.5, 0.35, 1.3), [cyl((-0.1, 0, 0), 0.13, 0.28, "$cor", 0.15, 14), cyl((-0.1, 0.27, 0), 0.15, 0.015, "$cor", None, 14),
    tube([(0.12, 0.0, -0.1), (0.15, 1.3, -0.14)], [0.012], "madeira_clara"), box((0.12, 0.03, -0.1), (0.4, 0.06, 0.05), "plastico_preto"),
    tube([(0.2, 0.0, 0.05), (0.22, 1.25, -0.12)], [0.012], "plastico_vermelho"), box((0.2, 0.08, 0.05), (0.25, 0.14, 0.05), "palha")],
    MEDIO(3, True), ["limpeza"], [], [], {"$cor": ["plastico_azul", "plastico_vermelho", "plastico_amarelo", "plastico_verde"]}, 40, monta="chao")

add("aspirador", "Aspirador de pó", (0.4, 0.35, 0.4), [rbox((0, 0.15, 0), (0.32, 0.28, 0.4), "$cor", 0.08), tube([(0, 0.25, 0.2), (0.1, 0.35, 0.45), (0.15, 0.1, 0.6)], [0.02], "plastico_preto")],
    MEDIO(5, True), ["limpeza"], [], [], {"$cor": ["plastico_vermelho", "plastico_azul", "plastico_preto"]}, 350, monta="chao")

# =================================================================== QUINTAL E LAJE
CAT = "quintal"

add("churrasqueira", "Churrasqueira de tijolo", (1.4, 0.8, 2.4), [rbox((0, 0.45, 0), (1.4, 0.9, 0.8), "tijolo_aparente", 0.02), box((0, 0.92, 0.05), (1.3, 0.04, 0.7), "granito_cinza"),
    rbox((0, 1.25, -0.15), (1.2, 0.6, 0.5), "tijolo_aparente", 0.02), box((0, 1.15, 0.1), (0.9, 0.3, 0.02), "metal_escuro"),
    cyl((0, 1.55, -0.15), 0.2, 0.9, "tijolo_aparente", 0.12, 4), box((0, 1.05, 0.12), (0.8, 0.01, 0.4), "inox"),
    box((-0.2, 1.08, 0.12), (0.2, 0.03, 0.05), "comida", "#9a4a2a"), box((0.15, 1.08, 0.18), (0.18, 0.03, 0.05), "comida", "#a85a3a")],
    FIXO(900), ["churrasqueira"], ["cozinhar"], [slot((0, 0, 0.7), (0, 0, 0.8), 180, "cozinhar")], None, 2500, monta="chao")

add("cadeira_plastico", "Cadeira de plástico", (0.55, 0.55, 0.85), chair_parts(0, 0, 0, "$cor", "$cor", 0.44, "plastico"), MEDIO(3, True), ["assento"], ["descansar", "conversar"],
    [slot((0, 0, 0.02), (0, 0, 0.6), 0, "sentado", 0.44)], {"$cor": ["plastico_branco", "plastico_vermelho", "plastico_amarelo", "plastico_azul", "plastico_verde"]}, 35, monta="chao")

add("mesa_plastico", "Mesa de plástico com cadeiras", (0.8, 2.0, 0.85), [rbox((0, 0.72, 0), (0.8, 0.04, 0.8), "$cor", 0.03)] +
    [cyl((sx * 0.33, 0, sz * 0.33), 0.025, 0.72, "$cor", 0.03, 8) for sx in (-1, 1) for sz in (-1, 1)] +
    chair_parts(0, 0.62, 180, "$cor", "$cor", 0.44, "plastico") + chair_parts(0, -0.62, 0, "$cor", "$cor", 0.44, "plastico") +
    [cyl((0.15, 0.74, 0.1), 0.035, 0.24, "plastico_verde", None, 10, "#2f6f3a"), cyl((-0.1, 0.74, -0.1), 0.03, 0.1, "plastico_branco", None, 10, "#dfeaf0")],
    MEDIO(7), ["mesa_refeicao", "assento"], ["comer", "conversar", "beber"],
    [slot((0, 0, 0.55), (0, 0, 1.05), 180, "sentado_mesa", 0.44), slot((0, 0, -0.55), (0, 0, -1.05), 0, "sentado_mesa", 0.44)],
    {"$cor": ["plastico_branco", "plastico_vermelho", "plastico_amarelo"]}, 120, monta="chao", superficie=[0.74, 0.7, 0.7])

add("caixa_dagua", "Caixa d'água", (1.3, 1.3, 1.0), [cyl((0, 0, 0), 0.62, 0.85, "plastico_azul", 0.66, 24), cyl((0, 0.85, 0), 0.67, 0.1, "plastico_azul", 0.5, 24),
    tube([(0.6, 0.6, 0), (1.0, 0.6, 0), (1.0, -0.2, 0)], [0.025], "plastico_branco")], FIXO(1000), ["caixa_dagua"], [], [], None, 400, monta="chao")

add("piscina_plastico", "Piscina de plástico", (2.0, 1.4, 0.55), [rbox((0, 0.26, 0), (2.0, 0.52, 1.4), "plastico_azul", 0.1), rbox((0, 0.3, 0), (1.85, 0.48, 1.25), "azulejo_azul", 0.08, "#9fdcf0")],
    FIXO(40), ["piscina"], [], [], None, 300, monta="chao")

add("casinha_cachorro", "Casinha de cachorro", (0.8, 1.0, 0.85), [rbox((0, 0.35, 0), (0.8, 0.7, 1.0), "$madeira", 0.02), box((0, 0.28, 0.5), (0.36, 0.5, 0.02), "plastico_preto"),
    box((-0.22, 0.82, 0), (0.5, 0.03, 1.1), "telha_ceramica", None, (0, 0, 32)), box((0.22, 0.82, 0), (0.5, 0.03, 1.1), "telha_ceramica", None, (0, 0, -32))],
    FIXO(30), ["cachorro"], [], [], {"$madeira": ["madeira_movel", "madeira_clara", "plastico_azul"]}, 200, monta="chao")

add("pote_racao", "Potes de ração e água", (0.4, 0.2, 0.08), [cyl((-0.1, 0, 0), 0.08, 0.06, "$cor", 0.06, 14), cyl((0.1, 0, 0), 0.08, 0.06, "$cor", 0.06, 14),
    cyl((-0.1, 0.045, 0), 0.06, 0.01, "comida", None, 12, "#8a5a2a"), cyl((0.1, 0.045, 0), 0.06, 0.005, "azulejo_azul", None, 12, "#bfe6f2")],
    LEVE(0.6), ["animal"], [], [], {"$cor": ["inox", "plastico_vermelho", "plastico_azul"]}, 25, monta="chao", bloqueia=False)

add("cama_cachorro", "Caminha de bicho", (0.7, 0.55, 0.2), [rbox((0, 0.08, 0), (0.7, 0.16, 0.55), "$cor", 0.07), rbox((0, 0.1, 0.03), (0.52, 0.06, 0.4), "lencol_estampado", 0.05)],
    LEVE(1.2), ["animal"], [], [], {"$cor": ["tecido_grafite", "tecido_terracota", "tecido_azul"]}, 90, monta="chao")

add("planta_lata", "Plantas em latas", (0.7, 0.3, 0.6), [p for k, (x, r, h) in enumerate(((-0.22, 0.09, 0.22), (0.0, 0.1, 0.28), (0.22, 0.08, 0.2))) for p in
    (cyl((x, 0, 0), r, h, "inox", None, 12, "#d8d0c0"), sph((x, h + 0.1, 0), (r + 0.05, 0.15, r + 0.05), "folha_verde", ["#4a8a3a", "#6aa64a", "#3a7a5a"][k]))],
    MEDIO(8), ["planta"], [], [], None, 30, monta="chao", descricao="Espada-de-são-jorge, comigo-ninguém-pode e arruda plantadas em latas de tinta.")

add("vaso_planta_grande", "Vaso com palmeira", (0.6, 0.6, 1.6), [cyl((0, 0, 0), 0.22, 0.45, "$vaso", 0.26, 16), cyl((0, 0.44, 0), 0.24, 0.02, "terra_vaso", None, 16)] +
    [box((math.cos(a) * 0.25, 1.0 + 0.1 * (k % 2), math.sin(a) * 0.25), (0.5, 0.02, 0.12), "folha_verde", "#3a7a3a", (0, -math.degrees(a), 35)) for k, a in enumerate([i * 0.9 for i in range(7)])] +
    [cyl((0, 0.45, 0), 0.02, 0.6, "tronco", None, 6)], MEDIO(15), ["planta"], [], [], {"$vaso": ["loucas", "cimento_liso", "telha_ceramica", "plastico_preto"]}, 160, monta="chao")

add("bicicleta_parada", "Bicicleta encostada", (0.5, 1.7, 1.0), [cyl((0, 0.34, sz * 0.52), 0.33, 0.03, "plastico_preto", None, 22, None, (0, 0, 90)) for sz in (-1, 1)] +
    [tube([(0, 0.34, -0.52), (0, 0.55, -0.05), (0, 0.34, 0.52)], [0.015], "$cor"), tube([(0, 0.55, -0.05), (0, 0.82, 0.38), (0, 0.34, 0.52)], [0.015], "$cor"),
     tube([(0, 0.82, 0.38), (0, 0.95, 0.45)], [0.015], "$cor"), tube([(-0.24, 0.95, 0.45), (0.24, 0.95, 0.45)], [0.012], "metal_escuro"),
     tube([(0, 0.55, -0.05), (0, 0.85, -0.12)], [0.014], "$cor"), rbox((0, 0.88, -0.14), (0.12, 0.05, 0.24), "couro_preto", 0.02)],
    MEDIO(13), ["bicicleta"], [], [], {"$cor": ["metal_vermelho", "metal_verde", "metal_escuro", "plastico_azul"]}, 600, monta="chao")

add("carrinho_mao", "Carrinho de mão", (0.6, 1.4, 0.7), [rbox((0, 0.45, -0.1), (0.55, 0.3, 0.75), "metal_verde", 0.04), cyl((0, 0.17, 0.4), 0.17, 0.08, "plastico_preto", None, 14, None, (0, 0, 90)),
    tube([(-0.2, 0.4, 0.3), (-0.25, 0.6, -0.65)], [0.016], "metal_escuro"), tube([(0.2, 0.4, 0.3), (0.25, 0.6, -0.65)], [0.016], "metal_escuro"),
    box((0, 0.58, -0.1), (0.5, 0.06, 0.6), "cimento", "#8a8478")], MEDIO(18), ["obra"], [], [], None, 180, monta="chao")

add("saco_cimento", "Sacos de cimento", (0.9, 0.5, 0.5), [rbox((-0.2 + 0.4 * (k % 2), 0.08 + 0.15 * (k // 2), 0.0), (0.42, 0.14, 0.45), "tecido_bege", 0.05, "#c9c2a8", (0, 6 * k, 0)) for k in range(5)],
    MEDIO(50), ["obra", "reforma"], [], [], None, 160, monta="chao")

add("pilha_tijolos", "Pilha de tijolos", (1.0, 0.6, 0.7), [box((-0.4 + 0.2 * (k % 5), 0.05 + 0.1 * (k // 5), -0.15 + 0.3 * ((k // 5) % 2)), (0.19, 0.09, 0.28), "tijolo_aparente") for k in range(30)],
    FIXO(300), ["obra", "reforma"], [], [], None, 200, monta="chao")

add("entulho", "Entulho de reforma", (1.2, 1.0, 0.5), [sph((math.cos(k) * 0.3, 0.05 + (k % 3) * 0.06, math.sin(k * 1.7) * 0.3), (0.12 + (k % 3) * 0.05, 0.08, 0.1), "cimento", "#9a948a" if k % 2 else "#b5653f") for k in range(12)],
    FIXO(200), ["obra", "reforma", "bagunca"], [], [], None, 0, monta="chao")

add("caixa_ferramentas", "Caixa de ferramentas", (0.5, 0.25, 0.25), [rbox((0, 0.1, 0), (0.5, 0.2, 0.24), "metal_vermelho", 0.02), tube([(-0.15, 0.2, 0), (-0.15, 0.27, 0), (0.15, 0.27, 0), (0.15, 0.2, 0)], [0.012], "plastico_preto")],
    LEVE(7), ["ferramenta"], [], [], None, 250, monta="chao", recipiente="ferramentas", descricao="Caixa de ferramentas cheia: martelo, alicate, chaves e um rolo de fita isolante.")

add("caixas_mudanca", "Caixas de mudança", (1.0, 0.7, 0.9), [rbox((-0.2, 0.22, 0.05), (0.5, 0.44, 0.45), "tecido_bege", 0.01, "#c8a878"), rbox((0.25, 0.2, -0.1), (0.45, 0.4, 0.4), "tecido_bege", 0.01, "#c8a878", (0, 12, 0)),
    rbox((-0.15, 0.6, 0.0), (0.4, 0.35, 0.38), "tecido_bege", 0.01, "#bf9f70", (0, -8, 0)), box((-0.2, 0.45, 0.05), (0.5, 0.005, 0.06), "plastico_branco", "#c8b890")],
    MEDIO(20), ["mudanca"], [], [], None, 0, monta="chao", recipiente="armario", descricao="Caixas fechadas com fita, escritas 'cozinha' e 'quarto' a pincel.")

add("sacolas_mercado", "Sacolas de mercado", (0.6, 0.35, 0.4), [rbox((-0.15, 0.17, 0), (0.28, 0.34, 0.2), "plastico_branco", 0.05, "#f0f0ea"), rbox((0.15, 0.15, 0.03), (0.26, 0.3, 0.2), "plastico_branco", 0.05, "#f0f0ea"),
    cyl((-0.15, 0.3, 0.0), 0.04, 0.12, "plastico_verde", None, 10), box((0.15, 0.28, 0.03), (0.12, 0.08, 0.08), "plastico_vermelho")],
    LEVE(4), ["comida", "bagunca"], [], [], None, 0, monta="chao", bloqueia=False, recipiente="geladeira")

# =================================================================== vida, mesa e bagunça
CAT = "vida"

add("caixa_pizza", "Caixa de pizza vazia", (0.38, 0.38, 0.05), [rbox((0, 0.02, 0), (0.38, 0.04, 0.38), "tecido_bege", 0.005, "#d8c098"), box((0, 0.042, 0), (0.2, 0.002, 0.12), "tinta_branca", "#c94a3a")],
    LEVE(0.3), ["bagunca", "comida"], [], [], None, 0, monta="sobre")

add("garrafas_vazias", "Garrafas vazias", (0.35, 0.2, 0.3), [cyl((-0.1 + 0.07 * k, 0, 0.0), 0.03, 0.24, "plastico_verde", 0.015, 10, ["#2a5a2a", "#6a4a1a", "#2a5a2a", "#f2f2f2"][k]) for k in range(4)],
    LEVE(1.5), ["bagunca", "bebida"], [], [], None, 0, monta="sobre", descricao="Garrafas de cerveja vazias e uma de cachaça pela metade.")

add("cinzeiro", "Cinzeiro cheio", (0.14, 0.14, 0.05), [cyl((0, 0, 0), 0.07, 0.03, "loucas", 0.06, 14, "#9a9a9a"), cyl((0, 0.025, 0), 0.055, 0.005, "cimento", None, 12, "#6a6a6a")] +
    [box((math.cos(k) * 0.03, 0.035, math.sin(k) * 0.03), (0.04, 0.008, 0.008), "tinta_branca", "#e8e0c8", (0, k * 50, 0)) for k in range(4)],
    LEVE(0.3), ["vicio"], [], [], None, 0, monta="sobre")

add("contas_mesa", "Contas e papéis", (0.35, 0.28, 0.03), [box((0.02 * k - 0.02, 0.003 + 0.003 * k, 0.01 * k), (0.21, 0.002, 0.29), "tinta_branca", c, (0, k * 9 - 9, 0)) for k, c in enumerate(["#f4f4ee", "#e8eef4", "#f8f0d8", "#f4f4ee"])] +
    [box((0.12, 0.016, 0.08), (0.13, 0.006, 0.02), "plastico_azul", None, (0, 35, 0))], LEVE(0.2), ["papelada"], [], [], None, 0, monta="sobre", recipiente="papelada",
    descricao="Conta de luz, boleto do cartão e uma carta do banco, algumas já vencidas.")

add("bilhete_aposta", "Bilhetes de aposta", (0.2, 0.15, 0.02), [box((0.01 * k, 0.002 * k, 0), (0.09, 0.001, 0.07), "tinta_branca", "#f4f2e0", (0, k * 25, 0)) for k in range(4)],
    LEVE(0.05), ["vicio", "papelada"], [], [], None, 0, monta="sobre", descricao="Bilhetes do jogo do bicho e da loteria, com os números da sorte rabiscados.")

add("notebook", "Notebook", (0.36, 0.26, 0.25), [rbox((0, 0.01, 0.02), (0.34, 0.018, 0.24), "$cor", 0.01), box((0, 0.012, 0.04), (0.3, 0.002, 0.12), "plastico_preto"),
    rbox((0, 0.13, -0.1), (0.34, 0.24, 0.012), "$cor", 0.01, None, (-15, 0, 0)), box((0, 0.13, -0.093), (0.31, 0.2, 0.002), "tela_azul", None, (-15, 0, 0))],
    LEVE(1.8), ["computador", "eletronico"], ["usar_computador"], [], {"$cor": ["inox", "plastico_preto", "mdf_cinza"]}, 3200, monta="sobre", recipiente="eletronico")

add("computador_mesa", "Computador de mesa", (0.6, 0.45, 0.5), [rbox((0.25, 0.22, -0.05), (0.18, 0.42, 0.4), "plastico_preto", 0.01), emit((0.25, 0.4, 0.152), (0.01, 0.01, 0.003), "#4aff6a", 2.0),
    box((-0.08, 0.01, 0.0), (0.2, 0.015, 0.15), "plastico_preto"), box((-0.08, 0.1, -0.02), (0.04, 0.18, 0.03), "plastico_preto"),
    rbox((-0.08, 0.32, -0.04), (0.52, 0.32, 0.03), "plastico_preto", 0.008), box((-0.08, 0.32, -0.023), (0.49, 0.29, 0.003), "tela_azul"),
    rbox((-0.08, 0.012, 0.18), (0.42, 0.018, 0.14), "plastico_preto", 0.006), rbox((0.2, 0.012, 0.2), (0.06, 0.02, 0.1), "plastico_preto", 0.02)],
    MEDIO(9), ["computador", "eletronico"], ["usar_computador"], [], None, 2500, monta="sobre", recipiente="eletronico")

add("impressora", "Impressora", (0.42, 0.36, 0.2), [rbox((0, 0.09, 0), (0.42, 0.18, 0.34), "plastico_preto", 0.02), box((0, 0.18, -0.08), (0.3, 0.004, 0.18), "tinta_branca", "#f4f4ee", (20, 0, 0))],
    LEVE(5), ["eletronico"], [], [], None, 700, monta="sobre")

add("caneca_cafe", "Caneca de café", (0.12, 0.1, 0.1), [cyl((0, 0, 0), 0.04, 0.09, "loucas", None, 12, "$cor"), cyl((0, 0.08, 0), 0.034, 0.004, "comida", None, 12, "#3a2418"),
    tube([(0.04, 0.07, 0), (0.065, 0.045, 0), (0.04, 0.02, 0)], [0.008], "loucas")], LEVE(0.3), ["cafe"], [], [], {"$cor": ["#f2f2f2", "#c94a3a", "#2f4f8c", "#2a2a2a"]}, 15, monta="sobre")

add("jornal", "Jornal dobrado", (0.3, 0.4, 0.02), [box((0, 0.004, 0), (0.3, 0.008, 0.4), "tinta_branca", "#e8e6dc"), box((0, 0.009, -0.1), (0.26, 0.001, 0.12), "tinta_branca", "#2a2a2a")],
    LEVE(0.2), ["leitura"], [], [], None, 3, monta="sobre", descricao="O jornal de hoje, aberto na página policial.")

add("livro_aberto", "Livro aberto", (0.3, 0.22, 0.04), [box((-0.075, 0.012, 0), (0.14, 0.02, 0.2), "loucas", "#f2ead8", (0, 0, 5)), box((0.075, 0.012, 0), (0.14, 0.02, 0.2), "loucas", "#f2ead8", (0, 0, -5)),
    box((0, 0.002, 0), (0.3, 0.004, 0.21), "tinta_branca", "$capa")], LEVE(0.4), ["livros"], ["ler"], [], {"$capa": ["#2f4f8c", "#8c2f2f", "#2f7a4f", "#1f1f1f"]}, 40, monta="sobre")

add("controle_remoto", "Controle remoto", (0.06, 0.2, 0.03), [rbox((0, 0.012, 0), (0.05, 0.02, 0.19), "plastico_preto", 0.008), box((0, 0.023, -0.06), (0.012, 0.003, 0.012), "plastico_vermelho")],
    LEVE(0.1), ["tv"], [], [], None, 30, monta="sobre")

add("vaso_flores", "Vaso de flores", (0.2, 0.2, 0.45), [cyl((0, 0, 0), 0.05, 0.22, "$vaso", 0.07, 12)] +
    [sph((math.cos(k) * 0.06, 0.32 + 0.04 * (k % 2), math.sin(k) * 0.06), (0.04, 0.035, 0.04), "folha_verde", ["#d83a5a", "#f2c12e", "#f2f2f2", "#c84ab0", "#e8873a"][k % 5]) for k in range(6)] +
    [tube([(0, 0.2, 0), (math.cos(k) * 0.06, 0.32, math.sin(k) * 0.06)], [0.004], "folha_verde") for k in range(6)],
    LEVE(1.2), ["planta", "decoracao"], [], [], {"$vaso": ["loucas", "plastico_azul", "inox"]}, 40, monta="sobre")

add("porta_retrato", "Porta-retrato", (0.18, 0.08, 0.22), [rbox((0, 0.11, 0), (0.18, 0.22, 0.02), "$moldura", 0.004, None, (-10, 0, 0)), box((0, 0.11, 0.012), (0.14, 0.17, 0.003), "tinta_branca", "#c9a27a", (-10, 0, 0))],
    LEVE(0.3), ["decoracao", "foto"], [], [], {"$moldura": ["madeira_escura", "metal_amarelo", "inox", "plastico_branco"]}, 30, monta="sobre")

add("abajur", "Abajur", (0.3, 0.3, 0.5), [cyl((0, 0, 0), 0.08, 0.03, "$base", None, 14), cyl((0, 0.03, 0), 0.012, 0.3, "metal_amarelo", None, 6), lamp_shade(0, 0.3, 0, 0.14, 0.18)],
    LEVE(1.5), ["luz"], [], [], {"$base": ["loucas", "metal_escuro", "madeira_escura"]}, 90, monta="sobre", luz={"t": [0, 0.38, 0], "cor": "#ffcf8a", "energia": 0.6, "alcance": 2.8})

add("chinelos_porta", "Chinelos e sapatos na porta", (0.6, 0.4, 0.1), [rbox((-0.2 + 0.1 * k, 0.012, 0.02 * (k % 2)), (0.09, 0.02, 0.25), "plastico_branco", 0.02, c, (0, (k * 13) % 25 - 12, 0)) for k, c in enumerate(["#2f6f9f", "#2f6f9f", "#e8c547", "#e8c547"])] +
    [rbox((0.22, 0.04, 0.0), (0.1, 0.08, 0.27), "couro_preto", 0.03), rbox((0.12, 0.04, 0.05), (0.1, 0.08, 0.27), "couro_preto", 0.03)],
    LEVE(1.5), ["calcado"], [], [], None, 30, monta="chao", bloqueia=False)

add("dinheiro_escondido", "Lata de biscoito", (0.22, 0.22, 0.15), [cyl((0, 0, 0), 0.1, 0.12, "inox", None, 16, "#2f4f8c"), cyl((0, 0.12, 0), 0.103, 0.02, "inox", None, 16, "#c94a3a")],
    LEVE(0.8), ["esconderijo"], [], [], None, 0, monta="sobre", recipiente="esconderijo", descricao="Lata de biscoito que já não tem biscoito faz tempo.")

add("violao", "Violão", (0.4, 0.15, 1.0), [sph((0, 0.25, 0), (0.18, 0.2, 0.05), "madeira_clara"), sph((0, 0.48, 0), (0.14, 0.15, 0.05), "madeira_clara"),
    cyl((0, 0.38, 0.05), 0.045, 0.005, "plastico_preto", None, 14, None, (90, 0, 0)), box((0, 0.8, 0.0), (0.05, 0.5, 0.025), "madeira_escura"), box((0, 1.05, 0.0), (0.07, 0.12, 0.02), "madeira_escura")],
    MEDIO(2.5, True), ["musica"], ["descansar"], [], None, 450, monta="chao", rot_extra=[-12, 0, 0], descricao="Violão com uma corda trocada recentemente e a capa no chão.")

add("vara_pesca", "Varas de pesca", (0.3, 0.2, 1.9), [tube([(-0.05, 0.02, 0), (-0.08, 1.85, -0.05)], [0.012, 0.004], "metal_escuro"), tube([(0.05, 0.02, 0), (0.06, 1.8, -0.05)], [0.012, 0.004], "plastico_amarelo"),
    cyl((-0.06, 0.35, 0.03), 0.04, 0.05, "plastico_preto", None, 10, None, (0, 0, 90)), cyl((0.1, 0.05, 0.05), 0.1, 0.18, "plastico_azul", None, 12)],
    MEDIO(3, True), ["pesca", "hobby"], [], [], None, 300, monta="chao")

add("halteres", "Halteres e colchonete", (1.0, 0.6, 0.15), [rbox((0, 0.01, 0), (0.6, 0.02, 1.0), "piso_borracha", 0.01, "#3a6f9f", (0, 90, 0))] +
    [p for x in (0.32, 0.42) for p in (cyl((x, 0.06, 0.0), 0.012, 0.3, "metal_escuro", None, 8, None, (90, 0, 0)), cyl((x, 0.06, -0.12), 0.06, 0.04, "plastico_preto", None, 12, None, (90, 0, 0)), cyl((x, 0.06, 0.12), 0.06, 0.04, "plastico_preto", None, 12, None, (90, 0, 0)))],
    MEDIO(12), ["exercicio"], ["malhar"], [slot((0, 0, 0), (0, 0, 0.6), 0, "exercicio")], None, 200, monta="chao", bloqueia=False)

add("maquina_costura", "Máquina de costura", (1.0, 0.5, 1.0), [rbox((0, 0.75, 0), (1.0, 0.04, 0.5), "madeira_movel", 0.01), box((0, 0.36, -0.2), (0.9, 0.04, 0.04), "metal_escuro"),
    box((-0.45, 0.37, 0), (0.04, 0.74, 0.46), "metal_escuro"), box((0.45, 0.37, 0), (0.04, 0.74, 0.46), "metal_escuro"),
    rbox((0.0, 0.88, 0), (0.42, 0.22, 0.18), "plastico_preto", 0.04), rbox((-0.18, 0.95, 0), (0.1, 0.12, 0.16), "plastico_preto", 0.02),
    box((0.15, 0.79, 0.12), (0.3, 0.01, 0.2), "tecido_azul", None, (0, 15, 0))] + chair_parts(0, 0.5, 180),
    FIXO(30), ["costura"], ["descansar"], [slot((0, 0, 0.45), (0, 0, 0.9), 180, "sentado_mesa", 0.46)], None, 600, monta="chao",
    descricao="Máquina de costura de pedal, com retalhos e uma fita métrica em cima.")

# =================================================================== COMÉRCIO E SERVIÇOS
CAT = "comercio"


def gondola(id, nome, w, h, d, kind, valor, tags, ativ, papel_cli=True):
    parts = [box((0, h * 0.5, 0), (w, h, 0.04), "metal_escuro" if kind != "farmacia" else "plastico_branco"),
             box((0, 0.05, 0), (w, 0.1, d), "plastico_branco")]
    n = 5 if h > 1.6 else 4
    for i in range(n):
        y = 0.12 + (h - 0.2) * i / (n - 0.6)
        for side in (1, -1) if d > 0.7 else (1,):
            z = side * d * 0.25 if d > 0.7 else d * 0.15
            parts.append(box((0, y, z), (w - 0.02, 0.02, d * 0.45 if d > 0.7 else d * 0.7), "inox"))
            if kind == "farmacia":
                parts += packs_row(-w * 0.5 + 0.03, w * 0.5 - 0.03, y + 0.012, z + 0.02, 0.12, 3 + i * 5 + side, 0.05, 0.12)
            elif kind == "roupa":
                pass
            else:
                parts += packs_row(-w * 0.5 + 0.03, w * 0.5 - 0.03, y + 0.012, z, d * 0.4 if d > 0.7 else d * 0.6, 7 + i * 3 + side, 0.12, 0.28)
    slots = [slot((0, 0, d * 0.5 + 0.3), (0, 0, d * 0.5 + 0.35), 180, "em_pe_usando", None, "cliente" if papel_cli else None),
             slot((w * 0.3, 0, d * 0.5 + 0.3), (w * 0.3, 0, d * 0.5 + 0.35), 180, "em_pe_usando", None, "funcionario")]
    return add(id, nome, (w, d, h), parts, FIXO(70), tags, ativ, slots, None, valor, monta="chao")


gondola("prateleira_farmacia", "Prateleira de farmácia", 1.6, 2.0, 0.4, "farmacia", 900, ["prateleira", "farmacia"], ["fazer_compras", "repor_prateleira"])
gondola("gondola_dupla", "Gôndola de mercadinho", 1.8, 1.6, 0.9, "mercado", 1200, ["prateleira"], ["fazer_compras", "repor_prateleira"])

add("expositor_bebidas", "Geladeira expositora de bebidas", (0.75, 0.7, 2.0), [rbox((0, 1.0, 0), (0.75, 2.0, 0.7), "$cor", 0.02), glass((0, 1.0, 0.352), (0.66, 1.75, 0.01), "#dff0f6", 0.2),
    emit((0, 1.92, 0.33), (0.6, 0.04, 0.02), "#e8f8ff", 2.0), handle_bar(0.3, 1.1, 0.37, True, 0.4)] +
    [p for i in range(5) for p in ([box((0, 0.25 + i * 0.36, 0.0), (0.66, 0.012, 0.6), "inox")] + jars_row(-0.3, 0.3, 0.26 + i * 0.36, 0.08, 40 + i, ["#d83a2a", "#2f6fd9", "#f2c12e", "#2a2a2a", "#2fa35a"]))],
    FIXO(110), ["geladeira", "prateleira"], ["fazer_compras", "comprar_bebida"], [slot((0, 0, 0.75), (0, 0, 0.8), 180, "em_pe_usando", None, "cliente")],
    {"$cor": ["plastico_vermelho", "plastico_branco", "metal_escuro"]}, 4200, monta="chao", recipiente="geladeira", luz={"t": [0, 1.9, 0.4], "cor": "#e8f8ff", "energia": 0.5, "alcance": 2.0})

add("balcao_farmacia", "Balcão de farmácia", (2.0, 0.6, 1.0), cabinet(2.0, 0.6, 0.98, "plastico_branco", "plastico_branco", ndoors=0, drawers=0, y0=0.06, top="granito_cinza") +
    [glass((0, 0.6, 0.28), (1.9, 0.6, 0.01), "#e6f0f2", 0.2), box((0.6, 1.02, 0.0), (0.3, 0.04, 0.25), "plastico_preto"), rbox((0.6, 1.2, -0.05), (0.32, 0.25, 0.04), "plastico_preto", 0.01)] +
    packs_row(-0.9, 0.0, 0.4, 0.1, 0.2, 77, 0.05, 0.1),
    FIXO(90), ["balcao", "caixa"], ["trabalhar_caixa", "pagar"], [slot((0, 0, -0.6), (0, 0, -0.65), 0, "em_pe_usando", None, "funcionario"), slot((0, 0, 0.6), (0, 0, 0.7), 180, "em_pe_usando", None, "cliente")],
    None, 2600, monta="chao", recipiente="caixa_registradora")

add("cadeira_cabeleireiro", "Cadeira de cabeleireiro com espelho", (0.9, 1.3, 2.0), [cyl((0, 0, 0.2), 0.28, 0.04, "inox", None, 18), cyl((0, 0.04, 0.2), 0.05, 0.4, "inox", None, 10),
    rbox((0, 0.52, 0.2), (0.52, 0.12, 0.5), "couro_preto", 0.04), rbox((0, 0.9, -0.02), (0.5, 0.6, 0.1), "couro_preto", 0.05),
    rbox((0, 1.5, -0.6), (0.9, 1.0, 0.04), "$moldura", 0.01), box((0, 1.5, -0.578), (0.84, 0.94, 0.004), "inox"),
    box((0, 0.85, -0.5), (0.9, 0.03, 0.22), "$moldura")] + jars_row(-0.4, 0.3, 0.87, -0.5, 61, ["#f2c8d8", "#2a2a2a", "#e8d8b8", "#3a8fc9"]) +
    [rbox((0.35, 0.92, -0.5), (0.08, 0.14, 0.06), "plastico_preto", 0.02)],
    FIXO(60), ["salao", "assento"], ["descansar"], [slot((0, 0, 0.25), (0, 0, 0.9), 0, "sentado", 0.6, "cliente"), slot((0.0, 0, 0.75), (0.5, 0, 0.8), 180, "em_pe_usando", None, "funcionario")],
    {"$moldura": ["madeira_branca", "mdf_preto", "metal_amarelo"]}, 2200, monta="chao")
OBJ[-1]["partes"] += [rbox((sx * 0.3, 0.66, 0.2), (0.08, 0.06, 0.45), "couro_preto", 0.02) for sx in (-1, 1)]

add("lavatorio_cabelo", "Lavatório de cabelo", (0.7, 1.3, 1.1), [rbox((0, 0.3, 0.2), (0.6, 0.6, 0.7), "couro_preto", 0.05), rbox((0, 0.6, 0.15), (0.55, 0.1, 0.55), "couro_preto", 0.04),
    rbox((0, 0.75, -0.25), (0.5, 0.35, 0.1), "couro_preto", 0.04, None, (20, 0, 0)), rbox((0, 0.8, -0.5), (0.55, 0.3, 0.35), "loucas", 0.08, "#2a2a2a"),
    cyl((0, 1.0, -0.6), 0.012, 0.15, "inox", None, 8)], FIXO(50), ["salao", "assento"], ["descansar"],
    [slot((0, 0, 0.15), (0, 0, 0.9), 0, "reclinado", 0.6, "cliente")], None, 1800, monta="chao")

add("cadeira_barbeiro", "Cadeira de barbeiro antiga", (0.75, 1.1, 1.3), [cyl((0, 0, 0), 0.3, 0.06, "inox", None, 18), cyl((0, 0.06, 0), 0.08, 0.35, "inox", None, 12),
    rbox((0, 0.52, 0.05), (0.56, 0.14, 0.55), "couro_marrom", 0.05), rbox((0, 0.95, -0.25), (0.54, 0.7, 0.12), "couro_marrom", 0.05, None, (-12, 0, 0)),
    rbox((0, 1.35, -0.32), (0.28, 0.14, 0.1), "couro_marrom", 0.04), box((0, 0.3, 0.42), (0.4, 0.03, 0.2), "inox", None, (30, 0, 0))] +
    [rbox((sx * 0.33, 0.72, 0.05), (0.08, 0.06, 0.5), "inox", 0.02) for sx in (-1, 1)],
    FIXO(80), ["barbearia", "assento"], ["descansar"], [slot((0, 0, 0.1), (0, 0, 0.8), 0, "sentado", 0.6, "cliente"), slot((0.45, 0, 0.2), (0.6, 0, 0.3), 270, "em_pe_usando", None, "funcionario")],
    None, 3500, monta="chao", descricao="Cadeira de barbeiro de ferro fundido e couro, herdada do pai do dono.")

add("chapa_lanchonete", "Chapa e fritadeira", (1.6, 0.7, 1.0), cabinet(1.6, 0.7, 0.88, "inox", "inox", ndoors=3, y0=0.08, top="inox") +
    [box((-0.4, 0.93, 0.0), (0.7, 0.04, 0.5), "metal_escuro"), rbox((0.45, 1.0, 0.0), (0.5, 0.22, 0.45), "inox", 0.02), box((0.45, 1.1, 0.0), (0.38, 0.01, 0.32), "comida", "#c8a040"),
     box((-0.55, 0.96, 0.05), (0.12, 0.03, 0.12), "comida", "#7a3a1a"), box((-0.3, 0.96, -0.05), (0.12, 0.03, 0.12), "comida", "#7a3a1a")],
    FIXO(120), ["fogao", "cozinha_industrial"], ["trabalhar_forno"], [slot((0, 0, -0.6), (0, 0, -0.65), 0, "cozinhar", None, "funcionario")], None, 4800, monta="chao")

add("estufa_salgados", "Estufa de salgados", (0.8, 0.5, 0.55), [rbox((0, 0.04, 0), (0.8, 0.08, 0.5), "inox", 0.01), glass((0, 0.3, 0), (0.78, 0.42, 0.48), "#fff4d8", 0.2),
    rbox((0, 0.53, 0), (0.8, 0.04, 0.5), "inox", 0.01), emit((0, 0.5, 0), (0.7, 0.01, 0.04), "#ffd08a", 2.0)] +
    [sph((-0.3 + 0.12 * k, 0.12, -0.1 + 0.18 * (k % 2)), (0.05, 0.035, 0.035), "pao", "#d89a4a") for k in range(6)] +
    [sph((-0.3 + 0.12 * k, 0.28, -0.05), (0.045, 0.04, 0.04), "pao", "#c87a3a") for k in range(6)],
    MEDIO(15), ["balcao", "comida"], [], [], None, 900, monta="sobre")

add("balcao_refrigerado", "Balcão refrigerado de carnes", (2.0, 0.9, 1.25), [rbox((0, 0.45, 0), (2.0, 0.9, 0.9), "inox", 0.02), glass((0, 1.05, 0.35), (1.96, 0.36, 0.01), "#e6f4f8", 0.2, (-20, 0, 0)),
    box((0, 0.9, 0.0), (1.9, 0.02, 0.8), "inox"), emit((0, 1.2, -0.1), (1.8, 0.01, 0.05), "#f0faff", 2.0)] +
    [rbox((-0.8 + 0.27 * k, 0.94, 0.05), (0.22, 0.06, 0.3), "comida", ["#b03a3a", "#c84a4a", "#d8a890", "#a02a2a", "#c87a6a", "#e8c8a8", "#902a2a"][k], 0.02) for k in range(7)],
    FIXO(160), ["balcao", "acougue"], ["trabalhar_balcao", "fazer_compras"],
    [slot((0, 0, -0.7), (0, 0, -0.75), 0, "em_pe_usando", None, "funcionario"), slot((-0.5, 0, 0.7), (-0.5, 0, 0.8), 180, "em_pe_usando", None, "cliente")],
    None, 7000, monta="chao")

add("arara_roupa", "Arara de roupas", (1.4, 0.55, 1.6), [tube([(-0.65, 0, 0), (-0.65, 1.5, 0), (0.65, 1.5, 0), (0.65, 0, 0)], [0.015], "inox"),
    box((-0.65, 0.01, 0), (0.05, 0.02, 0.5), "inox"), box((0.65, 0.01, 0), (0.05, 0.02, 0.5), "inox")] +
    [box((-0.55 + 0.09 * k, 1.12, 0.0), (0.04, 0.72, 0.42), "tecido_cinza", ["#2f4f8c", "#c94a3a", "#f2f2f2", "#2a2a2a", "#e8c547", "#5a8c5a", "#c86a9a", "#8a6a4a", "#3a3a5a", "#d8d8d0", "#a83a3a", "#2a6a8a", "#e8a87c"][k], (0, 0, 0)) for k in range(13)],
    MEDIO(25), ["loja_roupa", "prateleira"], ["fazer_compras"], [slot((0, 0, 0.6), (0, 0, 0.65), 180, "em_pe_usando", None, "cliente")], None, 1500, monta="chao")

add("manequim", "Manequim", (0.45, 0.35, 1.75), [cyl((0, 0, 0), 0.18, 0.02, "inox", None, 14), cyl((0, 0.02, 0), 0.012, 0.85, "inox", None, 6),
    sph((0, 1.15, 0), (0.17, 0.32, 0.11), "plastico_branco", "$roupa"), sph((0, 1.55, 0), (0.07, 0.09, 0.08), "plastico_branco"),
    sph((0, 0.92, 0), (0.15, 0.12, 0.1), "plastico_branco", "#2a3a5a")], MEDIO(8), ["loja_roupa"], [], [], {"$roupa": ["#c94a3a", "#f2f2f2", "#2f4f8c", "#e8c547", "#2a2a2a"]}, 400, monta="chao")

add("provador", "Provador", (1.0, 1.0, 2.1), [box((-0.49, 1.05, 0), (0.03, 2.1, 1.0), "madeira_branca"), box((0.49, 1.05, 0), (0.03, 2.1, 1.0), "madeira_branca"),
    box((0, 1.05, -0.49), (1.0, 2.1, 0.03), "madeira_branca"), box((0, 1.2, -0.47), (0.5, 1.4, 0.004), "inox"),
    cyl((0, 2.05, 0.48), 0.012, 1.0, "inox", None, 8, None, (0, 0, 90)), box((-0.3, 1.1, 0.48), (0.4, 1.9, 0.03), "tecido_vinho")],
    FIXO(40), ["loja_roupa"], ["trocar_roupa"], [slot((0, 0, 0), (0, 0, 0.8), 0, "em_pe_usando", None, "cliente")], None, 600, monta="chao")

add("guiche_loterica", "Guichê de lotérica", (1.4, 0.8, 2.2), [rbox((0, 0.55, 0), (1.4, 1.1, 0.7), "plastico_branco", 0.02, "#2f6fb0"), box((0, 1.12, 0.05), (1.42, 0.04, 0.75), "granito_cinza"),
    glass((0, 1.65, 0.2), (1.36, 1.0, 0.012), "#e6f0f2", 0.25), box((0, 1.15, 0.32), (0.3, 0.02, 0.12), "inox"), rbox((0.3, 1.25, -0.15), (0.3, 0.22, 0.04), "plastico_preto", 0.01),
    box((0, 2.18, 0.0), (1.4, 0.08, 0.7), "plastico_branco", "#f2c12e")],
    FIXO(120), ["caixa", "balcao"], ["trabalhar_caixa", "pagar"], [slot((0, 0, -0.6), (0, 0, -0.65), 0, "sentado_alto", 0.7, "funcionario"), slot((0, 0, 0.65), (0, 0, 0.75), 180, "em_pe_usando", None, "cliente")],
    None, 5000, monta="chao", recipiente="caixa_registradora")

add("banco_igreja", "Banco de igreja", (2.4, 0.6, 0.95), [rbox((0, 0.45, 0.05), (2.4, 0.05, 0.42), "$madeira", 0.01), rbox((0, 0.75, -0.18), (2.4, 0.5, 0.04), "$madeira", 0.01, None, (-8, 0, 0)),
    box((-1.18, 0.45, 0), (0.05, 0.9, 0.55), "$madeira"), box((1.18, 0.45, 0), (0.05, 0.9, 0.55), "$madeira"), box((0, 0.12, -0.15), (2.3, 0.04, 0.2), "$madeira")],
    FIXO(60), ["assento", "igreja"], ["descansar"], [slot((x, 0, 0.05), (x, 0, 0.6), 0, "sentado", 0.47) for x in (-0.8, 0.0, 0.8)], {"$madeira": ["madeira_escura", "madeira_movel", "madeira_clara"]}, 900,
    monta="chao")

add("pulpito", "Púlpito", (0.8, 0.6, 1.25), [rbox((0, 0.55, 0), (0.7, 1.1, 0.5), "madeira_escura", 0.02), rbox((0, 1.15, -0.02), (0.8, 0.06, 0.55), "madeira_escura", 0.02, None, (15, 0, 0)),
    box((0, 1.2, 0.0), (0.3, 0.02, 0.22), "loucas", "#f2ead8", (15, 0, 0)), cyl((0.25, 1.15, -0.1), 0.008, 0.3, "metal_escuro", None, 6, None, (20, 0, 0))],
    FIXO(40), ["igreja"], [], [slot((0, 0, -0.5), (0, 0, -0.55), 0, "em_pe_falando", None, "funcionario")], None, 800, monta="chao")

add("bancada_ferramentas", "Bancada de oficina", (2.0, 0.7, 1.9), [rbox((0, 0.9, 0), (2.0, 0.05, 0.7), "madeira_escura", 0.01, "#6a5a4a")] +
    [box((sx * 0.95, 0.45, sz * 0.3), (0.06, 0.9, 0.06), "metal_escuro") for sx in (-1, 1) for sz in (-1, 1)] +
    [box((0, 1.4, -0.33), (2.0, 1.0, 0.03), "metal_escuro", "#5a6a5a")] +
    [box((-0.8 + 0.15 * k, 1.35 + 0.15 * (k % 3), -0.3), (0.03, 0.22, 0.02), "metal_escuro", "#c8c8c8", (0, 0, (k * 17) % 40 - 20)) for k in range(11)] +
    [rbox((0.7, 1.0, 0.0), (0.3, 0.15, 0.2), "metal_azul" if False else "metal_vermelho", 0.02), cyl((-0.5, 0.92, 0.1), 0.06, 0.12, "metal_escuro", None, 10)],
    FIXO(150), ["oficina", "mesa_trabalho"], ["trabalhar_balcao"], [slot((0, 0, 0.6), (0, 0, 0.65), 180, "em_pe_usando", None, "funcionario")], None, 2500, monta="chao", recipiente="ferramentas")

add("pilha_pneus", "Pilha de pneus", (0.7, 0.7, 1.1), [cyl((0.02 * (k % 2), 0.11 * k, 0.02 * ((k + 1) % 2)), 0.32, 0.2, "plastico_preto", None, 18, "#2a2a2a") for k in range(5)],
    FIXO(60), ["oficina"], [], [], None, 600, monta="chao")

add("compressor_ar", "Compressor de ar", (0.9, 0.4, 0.75), [cyl((0, 0.3, 0), 0.2, 0.8, "metal_vermelho", None, 16, None, (0, 0, 90)), rbox((0.1, 0.6, 0), (0.35, 0.2, 0.25), "metal_escuro", 0.02),
    cyl((-0.25, 0.65, 0), 0.05, 0.02, "loucas", None, 12, None, (90, 0, 0))] + [cyl((sx * 0.3, 0.0, 0.12), 0.06, 0.04, "plastico_preto", None, 10, None, (0, 0, 90)) for sx in (-1, 1)],
    FIXO(70), ["oficina"], [], [], None, 1800, monta="chao")

add("baia_escritorio", "Baia de escritório", (1.6, 1.5, 1.3), [rbox((0, 0.74, -0.1), (1.6, 0.03, 0.75), "$tampo", 0.005), box((0, 0.65, -0.72), (1.6, 1.3, 0.05), "tecido_grafite"),
    box((-0.78, 0.65, -0.1), (0.05, 1.3, 1.25), "tecido_grafite"), box((0.75, 0.37, -0.2), (0.05, 0.74, 0.55), "$tampo"),
    rbox((0.6, 0.3, -0.25), (0.35, 0.6, 0.5), "metal_escuro", 0.01)] + chair_parts(0, 0.5, 180, "tecido_grafite", "plastico_preto") +
    [ref("computador_mesa", (0, 0.76, -0.35)), box((-0.5, 0.76, -0.25), (0.21, 0.04, 0.29), "tinta_branca", "#f4f4ee"), ref("caneca_cafe", (-0.3, 0.76, -0.1))],
    FIXO(60), ["mesa_trabalho", "computador"], ["usar_computador", "trabalhar_mesa"], [slot((0, 0, 0.45), (0, 0, 0.95), 180, "sentado_mesa", 0.47, "funcionario")],
    {"$tampo": ["madeira_clara", "plastico_branco", "mdf_cinza"]}, 2800, monta="chao", recipiente="papelada")

add("mesa_reuniao", "Mesa de reunião", (2.6, 2.4, 0.9), [rbox((0, 0.74, 0), (2.6, 0.04, 1.1), "$tampo", 0.02), box((-0.9, 0.37, 0), (0.08, 0.74, 0.7), "metal_escuro"), box((0.9, 0.37, 0), (0.08, 0.74, 0.7), "metal_escuro")] +
    [p for x in (-0.8, 0.0, 0.8) for p in chair_parts(x, 0.82, 180, "couro_preto", "plastico_preto") + chair_parts(x, -0.82, 0, "couro_preto", "plastico_preto")],
    FIXO(120), ["mesa_trabalho", "assento"], ["trabalhar_mesa", "conversar"],
    [slot((x, 0, s * 0.72), (x, 0, s * 1.2), 180 if s > 0 else 0, "sentado_mesa", 0.47) for x in (-0.8, 0.0, 0.8) for s in (1, -1)],
    {"$tampo": ["madeira_escura", "granito_preto", "madeira_clara"]}, 5500, monta="chao", superficie=[0.76, 2.5, 1.0])

add("copiadora", "Copiadora", (0.65, 0.6, 1.15), [rbox((0, 0.55, 0), (0.62, 1.1, 0.58), "plastico_branco", 0.02, "#e8e8e2"), box((0, 1.1, 0.0), (0.6, 0.04, 0.56), "plastico_preto"),
    emit((0.2, 1.0, 0.292), (0.1, 0.05, 0.004), "#4a9aff", 1.0), box((0.35, 0.8, 0), (0.1, 0.02, 0.3), "tinta_branca", "#f4f4ee")],
    FIXO(70), ["eletronico"], [], [], None, 6000, monta="chao")

add("esteira", "Esteira ergométrica", (0.8, 1.8, 1.4), [rbox((0, 0.1, 0.1), (0.75, 0.2, 1.7), "plastico_preto", 0.03), box((0, 0.21, 0.1), (0.5, 0.01, 1.5), "piso_borracha"),
    tube([(-0.33, 0.2, -0.65), (-0.33, 1.3, -0.75)], [0.03], "metal_escuro"), tube([(0.33, 0.2, -0.65), (0.33, 1.3, -0.75)], [0.03], "metal_escuro"),
    rbox((0, 1.35, -0.78), (0.7, 0.22, 0.25), "plastico_preto", 0.04), emit((0, 1.38, -0.65), (0.3, 0.1, 0.004), "#4aff9a", 1.0)],
    FIXO(90), ["academia", "barra"], ["malhar"], [slot((0, 0, 0.1), (0, 0, 1.2), 180, "exercicio")], None, 4500, monta="chao")

add("supino", "Banco de supino", (1.4, 1.6, 1.3), [rbox((0, 0.45, 0.3), (0.3, 0.08, 1.2), "couro_preto", 0.03), box((0, 0.22, 0.3), (0.08, 0.45, 1.0), "metal_escuro"),
    tube([(-0.55, 0, -0.35), (-0.55, 1.2, -0.35)], [0.03], "metal_escuro"), tube([(0.55, 0, -0.35), (0.55, 1.2, -0.35)], [0.03], "metal_escuro"),
    cyl((0, 1.05, -0.3), 0.015, 1.6, "inox", None, 8, None, (0, 0, 90))] + [cyl((sx * 0.68, 1.05, -0.3), 0.2, 0.05, "plastico_preto", None, 16, None, (0, 0, 90)) for sx in (-1, 1)],
    FIXO(90), ["academia", "barra"], ["malhar"], [slot((0, 0, 0.3), (0.6, 0, 0.4), 180, "exercicio")], None, 2500, monta="chao")

add("bicicleta_ergometrica", "Bicicleta ergométrica", (0.6, 1.2, 1.3), [rbox((0, 0.25, 0.0), (0.2, 0.35, 0.8), "plastico_preto", 0.05), tube([(0, 0.4, 0.2), (0, 1.1, 0.45)], [0.03], "metal_escuro"),
    tube([(0, 0.4, -0.15), (0, 0.85, -0.2)], [0.025], "metal_escuro"), rbox((0, 0.9, -0.22), (0.25, 0.06, 0.3), "couro_preto", 0.03), box((0, 1.12, 0.47), (0.5, 0.04, 0.04), "plastico_preto")],
    FIXO(45), ["academia", "barra"], ["malhar"], [slot((0, 0, -0.2), (0.5, 0, -0.2), 0, "sentado_alto", 0.85)], None, 2200, monta="chao")

add("paleteira_caixas", "Palete com caixas", (1.2, 1.0, 1.4), [box((0, 0.07, 0), (1.2, 0.14, 1.0), "madeira_clara", "#c8a878")] +
    [rbox((-0.3 + 0.6 * (k % 2), 0.3 + 0.4 * (k // 4), -0.25 + 0.5 * ((k // 2) % 2)), (0.56, 0.38, 0.46), "tecido_bege", 0.01, "#bf9f70") for k in range(10)],
    FIXO(300), ["estoque"], ["repor_prateleira"], [slot((0, 0, 0.75), (0, 0, 0.8), 180, "em_pe_usando", None, "funcionario")], None, 1500, monta="chao")

add("estante_aco", "Estante de aço com caixas", (1.0, 0.45, 2.0), [box((sx * 0.48, 1.0, sz * 0.2), (0.035, 2.0, 0.035), "metal_escuro") for sx in (-1, 1) for sz in (-1, 1)] +
    [p for i in range(5) for p in ([box((0, 0.1 + 0.45 * i, 0), (0.98, 0.02, 0.44), "metal_escuro", "#8a8a8a")] + packs_row(-0.45, 0.45, 0.11 + 0.45 * i, 0, 0.38, 91 + i, 0.15, 0.32))],
    FIXO(50), ["estoque", "prateleira"], [], [], None, 400, monta="chao", recipiente="armario")

add("extintor", "Extintor", (0.25, 0.2, 0.7), [cyl((0, 0.65, 0.1), 0.08, 0.5, "metal_vermelho", None, 14), cyl((0, 1.15, 0.1), 0.03, 0.08, "metal_escuro", None, 8),
    tube([(0.03, 1.2, 0.1), (0.1, 1.1, 0.15), (0.1, 0.7, 0.18)], [0.01], "plastico_preto"), box((0, 1.6, 0.012), (0.3, 0.3, 0.004), "tinta_branca", "#c93a2a")],
    FIXO(6), ["seguranca"], [], [], None, 180, monta="parede", bloqueia=False)

add("quadro_alvara", "Alvará na parede", (0.35, 0.02, 0.45), frame_pic((0, 1.7, 0.012), (0.32, 0.44), "abstrato", None, "plastico_preto"), FIXO(0.5), ["papelada", "decoracao"], [], [], None, 0,
    monta="parede", bloqueia=False, descricao="Alvará de funcionamento e licença da vigilância sanitária, emoldurados.")

add("camera_seguranca", "Câmera de segurança", (0.15, 0.2, 0.15), [box((0, 2.5, 0.03), (0.06, 0.06, 0.06), "plastico_branco"), rbox((0, 2.45, 0.12), (0.08, 0.08, 0.16), "plastico_branco", 0.02, None, (20, 0, 0)),
    emit((0.02, 2.42, 0.2), (0.01, 0.01, 0.004), "#ff2a2a", 2.0)], FIXO(0.5), ["seguranca"], [], [], None, 300, monta="parede", bloqueia=False)

add("relogio_ponto", "Relógio de ponto", (0.25, 0.12, 0.3), [rbox((0, 1.4, 0.06), (0.25, 0.3, 0.1), "plastico_preto", 0.02), emit((0, 1.48, 0.112), (0.15, 0.05, 0.004), "#4aff6a", 1.0)],
    FIXO(3), ["trabalho"], [], [], None, 900, monta="parede", bloqueia=False)

add("foto_fundador", "Foto do fundador", (0.4, 0.02, 0.5), frame_pic((0, 1.9, 0.012), (0.36, 0.48), "familia"), FIXO(0.5), ["decoracao", "foto"], [], [], None, 0,
    monta="parede", bloqueia=False, descricao="Foto em preto e branco do fundador na porta da loja, no dia da inauguração.")

add("luminaria_tubo", "Luminária fluorescente", (1.3, 0.3, 0.1), [box((0, 2.82, 0), (1.3, 0.05, 0.25), "plastico_branco"), emit((0, 2.79, 0), (1.2, 0.02, 0.18), "#f2f8ff", 1.5)],
    FIXO(3), ["luz"], [], [], None, 60, monta="teto", bloqueia=False, luz={"t": [0, 2.7, 0], "cor": "#eef6ff", "energia": 0.9, "alcance": 4.5})

add("mesa_lanchonete", "Mesa de lanchonete", (0.7, 1.9, 0.9), [rbox((0, 0.74, 0), (0.7, 0.03, 0.7), "$tampo", 0.01), cyl((0, 0, 0), 0.25, 0.02, "inox", None, 14), cyl((0, 0.02, 0), 0.03, 0.72, "inox", None, 8)] +
    chair_parts(0, 0.58, 180, "plastico_vermelho", "inox") + chair_parts(0, -0.58, 0, "plastico_vermelho", "inox") +
    [box((0.18, 0.76, 0.0), (0.12, 0.08, 0.06), "plastico_branco", "#e8e8e2"), cyl((-0.2, 0.755, 0.1), 0.025, 0.12, "plastico_vermelho", None, 10), cyl((-0.15, 0.755, 0.1), 0.025, 0.12, "plastico_amarelo", None, 10)],
    FIXO(30), ["mesa_refeicao", "mesa_cafe"], ["comer_fora", "tomar_cafe", "lanchar"],
    [slot((0, 0, 0.5), (0, 0, 0.95), 180, "sentado_mesa", 0.47, "cliente"), slot((0, 0, -0.5), (0, 0, -0.95), 0, "sentado_mesa", 0.47, "cliente")],
    {"$tampo": ["granito_cinza", "plastico_branco", "madeira_clara", "plastico_vermelho"]}, 600, monta="chao")

add("cadeira_espera", "Cadeiras de espera", (1.6, 0.6, 0.85), [box((0, 0.42, 0.0), (1.6, 0.03, 0.05), "metal_escuro")] +
    [p for x in (-0.55, 0.0, 0.55) for p in (rbox((x, 0.45, 0.05), (0.48, 0.05, 0.45), "plastico_azul", 0.02), rbox((x, 0.72, -0.17), (0.46, 0.42, 0.04), "plastico_azul", 0.02, None, (-8, 0, 0)))] +
    [box((sx * 0.75, 0.21, 0.0), (0.05, 0.42, 0.45), "metal_escuro") for sx in (-1, 1)],
    FIXO(25), ["assento", "espera"], ["esperar", "descansar"], [slot((x, 0, 0.05), (x, 0, 0.6), 0, "sentado", 0.46, "cliente") for x in (-0.55, 0.0, 0.55)], None, 450, monta="chao")

add("maca_consultorio", "Maca de consultório", (0.7, 1.9, 0.85), [rbox((0, 0.75, 0), (0.65, 0.1, 1.85), "couro_preto", 0.03, "#3a5a7a"), box((0, 0.81, 0.0), (0.6, 0.002, 1.7), "tinta_branca", "#f4f4ee"),
    rbox((0, 0.85, -0.75), (0.6, 0.1, 0.4), "couro_preto", 0.03, "#3a5a7a", (15, 0, 0))] + [box((sx * 0.28, 0.35, sz * 0.8), (0.04, 0.7, 0.04), "inox") for sx in (-1, 1) for sz in (-1, 1)],
    FIXO(40), ["saude", "cama"], ["descansar"], [slot((0, 0, 0), (0.6, 0, 0), 0, "deitado", 0.82, "cliente")], None, 1500, monta="chao")

add("caixa_registradora", "Caixa registradora no balcão", (1.4, 0.6, 1.05), cabinet(1.4, 0.6, 0.95, "$frente", "$frente", ndoors=2, y0=0.06, top="granito_preto") +
    [rbox((0.3, 1.02, -0.05), (0.35, 0.12, 0.3), "plastico_preto", 0.02), rbox((0.3, 1.18, -0.12), (0.3, 0.2, 0.04), "plastico_preto", 0.01, None, (-10, 0, 0)),
     box((-0.35, 1.0, 0.05), (0.2, 0.08, 0.14), "plastico_branco", "#e8c547"), box((-0.1, 0.98, 0.2), (0.3, 0.03, 0.15), "plastico_branco", "#c94a3a")],
    FIXO(70), ["balcao", "caixa"], ["trabalhar_caixa", "pagar"], [slot((0, 0, -0.6), (0, 0, -0.65), 0, "em_pe_usando", None, "funcionario"), slot((0, 0, 0.6), (0, 0, 0.7), 180, "em_pe_usando", None, "cliente")],
    {"$frente": ["madeira_movel", "pastilha_bege", "plastico_branco", "mdf_preto"]}, 2200, monta="chao", recipiente="caixa_registradora")


def main():
    os.makedirs(OUT, exist_ok=True)
    seen = set()
    for o in OBJ:
        assert o["id"] not in seen, o["id"]
        seen.add(o["id"])
        o.pop("rot_extra", None)
        for part in o["partes"]:
            # cor por variante: "c" não aceita "$", então a variante vira o material (cor lisa)
            if isinstance(part.get("c"), str) and part["c"].startswith("$"):
                part["m"] = part.pop("c")
        if o.get("superficie") is None:
            o.pop("superficie", None)
    path = os.path.join(OUT, "interiores.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(OBJ, f, ensure_ascii=False, indent=1)
    print("%d objetos em %s" % (len(OBJ), os.path.relpath(path, ROOT)))


if __name__ == "__main__":
    main()
