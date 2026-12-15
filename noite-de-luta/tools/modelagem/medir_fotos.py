#!/usr/bin/env python3
"""Mede as fotos de cada atleta do jeito do PhotoModel.measure do jogo (mesmo detector, mesmos
pontos, mesma fórmula de qualidade) e grava as medidas para tools/photo_model_bake.gd.
O Python só adianta o trabalho pesado; o jogo resolve os traços com o FaceGen.

    /opt/mpvenv/bin/python -I tools/modelagem/medir_fotos.py --fotos /opt/treino/fotos_elenco \\
        --pontos data/modelagem/pontos.bin --saida /opt/treino/medidas_elenco.json
Cada subpasta de --fotos tem o nome do atleta no jeito do site do UFC (alex-pereira).
"""
import argparse
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grade  # noqa: E402
import medir  # noqa: E402
import pontos_py  # noqa: E402

NET = None


def measure(model, det, path):
    from PIL import Image
    # Como o Godot (Image.convert(FORMAT_RGB8)): a transparência sai e fica a cor guardada.
    rgb = np.asarray(Image.open(path).convert("RGB"))
    if max(rgb.shape[:2]) > 1280:
        k = 1280 / max(rgb.shape[:2])
        rgb = np.asarray(Image.fromarray(rgb).resize((round(rgb.shape[1] * k), round(rgb.shape[0] * k)), Image.BILINEAR))
    gray = (0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]).astype(np.uint8)
    face, neighbors = pontos_py.find_face(det, gray)
    if face is None:
        return None
    pts = pontos_py.fit(model, gray, face)
    P = medir.P
    left, right, tip = pts[P[234]], pts[P[454]], pts[P[4]]
    span = right[0] - left[0]
    turn = float(np.clip(((tip[0] - left[0]) / span - 0.5) * 2.0, -1, 1)) if abs(span) > 0.001 else 0.0
    eye = pts[P[473]] - pts[P[468]]
    roll = abs(np.degrees(np.arctan2(eye[1], eye[0])))
    q = np.clip(1 - abs(turn) / 0.55, 0, 1) * np.clip((face[2] - 36) / 110, 0.15, 1)
    q *= np.clip(neighbors / 10, 0.35, 1) * np.clip(1 - (roll - 12) / 25, 0.2, 1)
    ratios = medir.ratios(pontos_py.frontal(model, pts))
    out = {"file": os.path.basename(path), "quality": float(q), "turn": turn,
           "ratios": {k: float(v) for k, v in ratios.items()}}
    if NET is not None and abs(turn) < 0.45:
        # 3.23: camadas da foto (cabelo, barba, pele), as mesmas do PhotoLayers do jogo.
        g, L, inside, fr, bg = grade.sample(rgb, pts, P)
        if fr[1] >= 12:
            U, V = grade.grid_uv()
            skin = grade.skin_of(L, U, V)
            d = grade.descriptors(L, grade.mlp(NET, grade.features(L, inside, skin, bg)), skin)
            def lst(v):
                v = np.asarray(v, dtype=float)
                return None if np.isnan(v).any() else np.round(v, 4).tolist()
            out["camadas"] = {"mapa": lst(d["mapa"]), "barba": lst(d["barba"]), "couro": round(d["couro"], 4),
                              "fios": round(d["fios"], 4), "contraste": round(d["contraste"], 3),
                              "cor_cabelo": lst(d["cor_cabelo"]), "cor_barba": lst(d["cor_barba"]), "pele": lst(d["pele"])}
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--fotos", required=True)
    ap.add_argument("--pontos", required=True)
    ap.add_argument("--saida", required=True)
    ap.add_argument("--camadas", help="data/modelagem/camadas.json (3.23: cabelo, barba e pele)")
    args = ap.parse_args()
    import cv2
    det = cv2.CascadeClassifier(os.path.join(cv2.data.haarcascades, "haarcascade_frontalface_alt.xml"))
    model = pontos_py.load(args.pontos)
    global NET
    if args.camadas and os.path.exists(args.camadas):
        NET = grade.load_net(args.camadas)
    out = {}
    photos = faces = 0
    for key in sorted(os.listdir(args.fotos)):
        folder = os.path.join(args.fotos, key)
        if not os.path.isdir(folder):
            continue
        rows = []
        for fn in sorted(os.listdir(folder)):
            if fn.lower().rsplit(".", 1)[-1] not in ("jpg", "jpeg", "png", "webp"):
                continue
            photos += 1
            try:
                m = measure(model, det, os.path.join(folder, fn))
            except Exception as e:  # foto quebrada
                print(key, fn, e)
                m = None
            if m:
                faces += 1
                rows.append(m)
        if rows:
            out[key] = rows
    json.dump(out, open(args.saida, "w"), separators=(",", ":"))
    print("%d atletas, %d fotos, %d com rosto → %s" % (len(out), photos, faces, args.saida))


if __name__ == "__main__":
    sys.exit(main())
