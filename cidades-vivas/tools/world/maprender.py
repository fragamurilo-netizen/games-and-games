"""Desenha o mapa do estado (estilo mapa de GPS de jogo): mar com degradê de profundidade, relevo
sombreado, vegetação, rios, lagos, rodovias, ruas e quarteirões. Sai como PNG (o jogo usa na tela
de mapa e no minimapa) e, com nomes, para conferir."""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]

BIOME_COL = {
    0: (40, 110, 180), 1: (240, 226, 178), 2: (170, 200, 120), 3: (92, 150, 80), 4: (196, 182, 124),
    5: (178, 206, 108), 6: (214, 204, 140), 7: (168, 160, 148), 8: (110, 146, 96), 9: (222, 214, 202),
    10: (100, 170, 220), 11: (74, 134, 70), 12: (186, 202, 146), 13: (140, 196, 118), 14: (186, 186, 140),
    15: (196, 156, 114), 16: (124, 164, 92), 17: (142, 186, 96),
}
WATER = (98, 176, 226)
SS = 4  # super-amostragem


def hillshade(h, res):
    gz, gx = np.gradient(h, res)
    nx, nz = -gx, -gz
    ny = np.ones_like(h) * 1.0
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    L = np.array([-0.6, 0.65, -0.45])
    L /= np.linalg.norm(L)
    return (nx * L[0] + ny * L[1] + nz * L[2]) / ln


def render(g, h, biome, flags, info, rivers, lakes, roads, streets, buildings, plan, src, meta):
    sea = src["nivel_mar"]
    b = biome & 31
    pal = np.zeros((32, 3), np.float32)
    for k, c in BIOME_COL.items():
        pal[k] = c
    col = pal[b]
    # mar: raso turquesa, fundo azul
    depth = np.clip(sea - h, 0, 60)
    shallow = np.array([118, 214, 224], np.float32)
    mid = np.array([52, 150, 210], np.float32)
    deep = np.array([28, 84, 160], np.float32)
    t1 = np.clip(depth / 6.0, 0, 1)[..., None]
    t2 = np.clip((depth - 6.0) / 30.0, 0, 1)[..., None]
    sea_col = shallow * (1 - t1) + mid * t1
    sea_col = sea_col * (1 - t2) + deep * t2
    ocean = info["ocean"]
    col = np.where(ocean[..., None], sea_col, col)
    water_lr = (flags & 64) > 0
    col = np.where(water_lr[..., None], np.array(WATER, np.float32), col)
    # relevo sombreado (só em terra), mais forte na montanha
    hs = hillshade(np.where(ocean, sea, h), g.res)
    shade = 0.62 + 0.5 * np.clip(hs, 0, 1)
    elev = np.clip(h / 1400.0, 0, 1)
    tint = 1.0 + 0.10 * elev - 0.04
    land = ~ocean & ~water_lr
    col = np.where(land[..., None], col * (shade * tint)[..., None], col)
    # espuma clara na beira do mar
    coast_band = ocean & (info["d_sea"] < 50)
    col = np.where(coast_band[..., None], col * 0.6 + np.array([230, 245, 245]) * 0.4, col)
    # fora do estado: paisagem apagada (não jogável)
    out = ~info["state"] & ~ocean
    grey = col.mean(axis=2, keepdims=True)
    col = np.where(out[..., None], (col * 0.35 + grey * 0.65) * 0.62 + 30, col)
    img = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8), "RGB")
    img = img.resize((g.w * SS, g.h * SS), Image.BICUBIC)
    d = ImageDraw.Draw(img, "RGBA")

    def P(pts):
        return [((x - g.x0) / g.res * SS, (z - g.z0) / g.res * SS) for x, z in pts]

    # prédios (no mapa viram a textura dos quarteirões)
    kcol = {5: (188, 150, 128, 255), 23: (170, 140, 116, 255), 3: (150, 160, 178, 255), 2: (176, 174, 176, 255), 7: (164, 164, 172, 255),
            8: (170, 150, 140, 255), 20: (176, 150, 120, 255), 21: (176, 150, 120, 255), 9: (214, 204, 190, 255), 12: (236, 232, 222, 255)}
    for bd in buildings:
        w, dd = bd["w"] * 0.5, bd["d"] * 0.5
        c, s = math.cos(bd["rot"]), math.sin(bd["rot"])
        corners = []
        for lx, lz in ((-w, -dd), (w, -dd), (w, dd), (-w, dd)):
            corners.append((bd["x"] + lx * c + lz * s, bd["z"] - lx * s + lz * c))
        d.polygon(P(corners), fill=kcol.get(bd["kind"], (196, 182, 166, 255)))
    # ruas: avenida branca, rua clara e fina, beco quase some
    for st in streets:
        cls = st["cls"]
        if cls == "rua":
            d.line(P(st["pts"]), fill=(250, 248, 244, 185), width=max(1, SS // 2))
    for st in streets:
        if st["cls"] == "avenida":
            d.line(P(st["pts"]), fill=(255, 255, 255, 255), width=SS + 1)
    # rodovias por cima
    order = {"vicinal": 0, "estrada_terra": 1, "ferrovia": 2, "pista_aviao": 3, "rodovia": 4, "rodovia_dupla": 5}
    for rd in sorted(roads, key=lambda r: order.get(r["cls"], 0)):
        pts = P(rd["pts"])
        cls = rd["cls"]
        if cls == "vicinal":
            d.line(pts, fill=(214, 196, 160, 255), width=SS)
        elif cls == "estrada_terra":
            d.line(pts, fill=(120, 96, 70, 255), width=3 * SS)
            d.line(pts, fill=(226, 200, 150, 255), width=2 * SS)
        elif cls == "ferrovia":
            d.line(pts, fill=(90, 84, 80, 255), width=SS + 1)
            for i in range(0, len(pts) - 1, 6):
                d.line(pts[i:i + 3], fill=(240, 240, 240, 255), width=SS - 1 if SS > 1 else 1)
        elif cls == "pista_aviao":
            d.line(pts, fill=(96, 98, 104, 255), width=max(3, int(rd.get("largura", 50) / g.res * SS)))
        else:
            wd = 4 * SS if cls == "rodovia_dupla" else 3 * SS
            d.line(pts, fill=(150, 96, 30, 255), width=wd + 2)
            d.line(pts, fill=(250, 196, 70, 255) if cls == "rodovia" else (252, 160, 60, 255), width=wd)
    # divisa do estado (tracejada)
    bp = P(info["border"])
    for i in range(0, len(bp) - 1, 2):
        d.line(bp[i:i + 2], fill=(250, 250, 250, 230), width=SS * 2)
    img = img.resize((g.w, g.h), Image.LANCZOS)
    return img


def _font(size, bold=True):
    name = "BarlowCondensed-SemiBold.ttf" if bold else "Barlow-Medium.ttf"
    try:
        return ImageFont.truetype(str(ROOT / "assets/fonts" / name), size)
    except OSError:
        return ImageFont.load_default()


def render_labeled(img, g, plan, src, meta):
    """Mapa com nomes (para conferir e mostrar): cidades, bairros, rios, ilhas, rodovias."""
    out = img.convert("RGBA").copy()
    d = ImageDraw.Draw(out)

    def px(x, z):
        return ((x - g.x0) / g.res, (z - g.z0) / g.res)

    def label(x, z, text, size, fill=(255, 255, 255), stroke=(30, 34, 40), sw=3, bold=True):
        f = _font(size, bold)
        p = px(x, z)
        d.text(p, text, font=f, fill=fill, anchor="mm", stroke_width=sw, stroke_fill=stroke)

    for dd in meta["bairros"]:
        if dd["cidade"] == dd["nome"]:
            continue
        label(dd["c"][0], dd["c"][1], dd["nome"], 13, fill=(250, 250, 250), sw=2, bold=False)
    for il in meta["ilhas"]:
        label(il["c"][0], il["c"][1], il["nome"], 15, fill=(255, 250, 230))
    for r in meta["rios"]:
        p = r["pts"][len(r["pts"]) // 2]
        label(p[0], p[1] - 120, r["nome"], 15, fill=(210, 236, 255), stroke=(20, 60, 110))
    for lk in meta["lagos"]:
        c = np.mean(np.array(lk["pts"]), axis=0)
        label(c[0], c[1], lk["nome"], 14, fill=(210, 236, 255), stroke=(20, 60, 110))
    seen = set()
    for rd in meta["rodovias"]:
        if not rd["id"] or rd["id"] in seen:
            continue
        seen.add(rd["id"])
        x, z = rd["c"]
        p = px(x, z)
        f = _font(14)
        tw = d.textlength(rd["id"], font=f)
        d.rounded_rectangle([p[0] - tw / 2 - 5, p[1] - 10, p[0] + tw / 2 + 5, p[1] + 10], radius=4, fill=(40, 90, 60), outline=(255, 255, 255), width=2)
        d.text(p, rd["id"], font=f, fill=(255, 255, 255), anchor="mm")
    for c in meta["cidades"]:
        if c["vila"]:
            label(c["c"][0], c["c"][1] - 420, c["nome"], 17, fill=(255, 246, 220))
    for c in meta["cidades"]:
        if not c["vila"]:
            label(c["c"][0], c["c"][1], c["nome"].upper(), 40, sw=5)
    for m in meta["marcos"]:
        p = px(*m["c"])
        d.ellipse([p[0] - 4, p[1] - 4, p[0] + 4, p[1] + 4], fill=(255, 107, 74), outline=(255, 255, 255), width=2)
        label(m["c"][0], m["c"][1] + 140, m["nome"], 12, fill=(255, 225, 200), sw=2, bold=False)
    # título e escala
    f = _font(46)
    d.text((40, 30), "ESTADO DE COSTA VERDE", font=f, fill=(255, 255, 255), stroke_width=5, stroke_fill=(20, 40, 70))
    km5 = 5000 / g.res
    y = out.height - 60
    d.rectangle([40, y, 40 + km5, y + 8], fill=(255, 255, 255), outline=(20, 30, 40))
    d.text((40 + km5 / 2, y - 16), "5 km", font=_font(20), fill=(255, 255, 255), anchor="mm", stroke_width=3, stroke_fill=(20, 30, 40))
    return out
