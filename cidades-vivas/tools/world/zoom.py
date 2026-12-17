#!/usr/bin/env python3
"""Planta de perto (para conferir ruas, lotes e praças): lê o pickle de `bake_world.py --despejo`.
Uso: python3 tools/world/zoom.py despejo.pkl saida.png X_KM Z_KM LARGURA_KM [m_por_pixel]"""
import math
import pickle
import sys

from PIL import Image, ImageDraw

KCOL = {"casa": (196, 150, 120), "sobrado": (186, 128, 100), "predio": (150, 150, 160), "torre": (110, 130, 170), "comercio": (214, 170, 90),
        "barraco": (176, 112, 84), "bloco": (160, 160, 140), "galpao": (130, 140, 150), "conteineres": (160, 90, 70), "mansao": (220, 200, 170),
        "igreja": (240, 240, 250), "campus": (200, 120, 160), "posto": (230, 80, 80), "terminal": (90, 160, 200), "palafita": (150, 110, 80),
        "estadio": (120, 180, 120)}


def main():
    d = pickle.load(open(sys.argv[1], "rb"))
    cx, cz, wk = float(sys.argv[3]) * 1000, float(sys.argv[4]) * 1000, float(sys.argv[5]) * 1000
    mpp = float(sys.argv[6]) if len(sys.argv) > 6 else wk / 1400.0
    n = int(wk / mpp)
    x0, z0 = cx - wk / 2, cz - wk / 2
    im = Image.new("RGB", (n, n), (176, 204, 140))
    dr = ImageDraw.Draw(im)

    def P(pts):
        return [((x - x0) / mpp, (z - z0) / mpp) for x, z in pts]

    def near(pts):
        return ((pts[:, 0] > x0 - 300) & (pts[:, 0] < x0 + wk + 300) & (pts[:, 1] > z0 - 300) & (pts[:, 1] < z0 + wk + 300)).any()

    sea = [tuple(p) for p in P(d["coast"])]
    dr.polygon(sea + [(n + 9e4, sea[-1][1]), (n + 9e4, n + 9e4), (-9e4, n + 9e4), (-9e4, sea[0][1])], fill=(70, 140, 200))
    for il in d["islands"]:
        dr.polygon(P(il), fill=(176, 204, 140))
    for lk in d["lakes"]:
        dr.polygon(P(lk), fill=(90, 160, 220))
    for r in d["rivers"]:
        if near(r["pts"]):
            p = P(r["pts"])
            for a, b, w in zip(p[:-1], p[1:], r["w"]):
                dr.line([a, b], fill=(90, 160, 220), width=max(1, int(w / mpp)))
    for a in d["areas"]:
        hw, hd = a["w"] / 2, a["d"] / 2
        c, s = math.cos(a["rot"]), math.sin(a["rot"])
        poly = [(a["x"] + lx * c + lz * s, a["z"] - lx * s + lz * c) for lx, lz in ((-hw, -hd), (hw, -hd), (hw, hd), (-hw, hd))]
        col = {"praca": (90, 170, 90), "campo_terra": (200, 160, 110), "campo_grama": (110, 200, 110), "cemiterio": (130, 160, 130),
               "escola": (220, 200, 220), "rodoviaria": (200, 200, 210)}.get(a["tipo"], (255, 0, 255))
        dr.polygon(P(poly), fill=col)
    W = {"avenida": 17.0, "rua": 8.0, "viela": 3.2}
    for st in sorted(d["streets"], key=lambda s: W.get(s["cls"], 5)):
        if near(st["pts"]):
            p = P(st["pts"])
            dr.line(p, fill=(250, 250, 250), width=max(1, int(W.get(st["cls"], 5) / mpp)))
            if (st["flags"] & 2).any():
                for a, b, f in zip(p[:-1], p[1:], st["flags"]):
                    if f & 2:
                        dr.line([a, b], fill=(255, 120, 0), width=max(1, int(W.get(st["cls"], 5) / mpp)))
    RW = {"rodovia": 12, "rodovia_dupla": 22, "ferrovia": 4, "vicinal": 5, "estrada_terra": 7, "pista_aviao": 50}
    for rd in d["roads"]:
        if near(rd["pts"]):
            col = (60, 60, 60) if rd["cls"] == "ferrovia" else ((210, 180, 140) if rd["cls"] in ("vicinal", "estrada_terra") else (250, 190, 60))
            dr.line(P(rd["pts"]), fill=col, width=max(1, int(RW.get(rd["cls"], 6) / mpp)))
    for b in d["buildings"]:
        if not (x0 - 60 < b["x"] < x0 + wk + 60 and z0 - 60 < b["z"] < z0 + wk + 60):
            continue
        w, dd = b["w"] * 0.5, b["d"] * 0.5
        c, s = math.cos(b["rot"]), math.sin(b["rot"])
        poly = [(b["x"] + lx * c + lz * s, b["z"] - lx * s + lz * c) for lx, lz in ((-w, -dd), (w, -dd), (w, dd), (-w, dd))]
        dr.polygon(P(poly), fill=KCOL.get(d["kinds"][b["kind"]], (150, 146, 142)), outline=(70, 60, 60) if mpp < 2.5 else None)
    im.save(sys.argv[2])


main()
