#!/usr/bin/env python3
"""Cor dos olhos, expressão, sobrancelha e lábio de cada atleta, da foto (3.82) -> rosto_fotos.json.

  rosto_medidas.py tracos --fotos PASTA_P478 --imagens /opt/ref
  rosto_medidas.py tons   --fotos PASTA_P478 --imagens /opt/ref --retratos PASTA   (depois de molde.py medir)

Só a foto oficial de estúdio (mesma luz para todos) serve para cor. `tons` compara com o retrato do
jogo e grava o que falta: força da sobrancelha (%), claridade e vermelho do lábio (décimos de Lab), cor do
cabelo e da barba (pm) e da pele (ps).
As fotos ficam fora do repositório; entram no jogo só essas escolhas e números.
"""
import argparse
import glob
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import medir  # noqa: E402
import molde  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "rosto_fotos.json")
IRIS = ((468, (469, 470, 471, 472)), (473, (474, 475, 476, 477)))
CHEEK, BROW, FOREHEAD = [50, 280, 101, 330, 205, 425], [105, 334, 66, 296, 63, 293], [151, 108, 337, 69, 299]
LOWER_LIP = [15, 86, 316, 85, 315]  # meio do lábio: a borda de baixo some debaixo da barba


def lab(rgb):
    c = np.asarray(rgb, float) / 255
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    x = c @ np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]]).T / [0.9505, 1, 1.089]
    f = np.where(x > 0.008856, np.cbrt(x), 7.787 * x + 0.137931)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def tone(img, p, idx, rad):
    out = []
    for i in idx:
        x, y = p[i][:2].astype(int)
        q = img[max(0, y - rad):y + rad + 1, max(0, x - rad):x + rad + 1].reshape(-1, 3)
        if len(q):
            out.append(np.median(lab(q), 0))
    return np.median(out, 0) if out else np.full(3, np.nan)


def iris(img, p):
    got = []
    for c, ring in IRIS:
        r = np.mean([np.linalg.norm(p[i, :2] - p[c, :2]) for i in ring])
        x0, x1, y0, y1 = int(p[c][0] - r), int(p[c][0] + r) + 1, int(p[c][1] - r), int(p[c][1] + r) + 1
        if r < 2.2 or min(x0, y0) < 0 or y1 >= img.shape[0] or x1 >= img.shape[1]:
            continue
        yy, xx = np.mgrid[y0:y1, x0:x1]
        dx, dy = (xx - p[c][0]) / r, (yy - p[c][1]) / r
        q = np.hypot(dx, dy)
        v = lab(img[y0:y1, x0:x1][(q > 0.45) & (q < 0.85) & (dy > -0.25) & (dy < 0.7)])
        if len(v) > 3:
            v = v[np.argsort(v[:, 0])][:max(3, int(len(v) * 0.7))]  # sem o reflexo do painel
            got.append(np.median(v, 0))
    return np.mean(got, 0) if got else None


def eye_color(v, skin):
    """Índice de FaceGen.EYE_COLORS. A foto de estúdio deixa a íris escura: valem o matiz e a ordem."""
    light, red, yellow = v
    cool = yellow - 0.35 * red
    if red > 14:
        return None  # pálpebra no lugar da íris
    if light >= 5 and cool < 0.2:
        return 5 if light >= 24 and yellow > -3 else 9 if light >= 20 else 4 if yellow < -4 else 10
    if light >= 13:
        return 11 if red < 6 and yellow < 8 else 8 if red < 9 else 2
    if light >= 8.5:
        return 1
    return 0 if skin[0] > 55 else 6


def shots(folder):
    out = {}
    for f in glob.glob(os.path.join(folder, "f*.npy")):
        for k, v in np.load(f, allow_pickle=True).item().items():
            slug, src = k.split("|")
            out.setdefault(slug, {})[src] = v
    return out


def official(args, slug):
    return medir.read_rgb(os.path.join(args.imagens, "fotos/rosto/%s.png" % slug))


def traits(args):
    out = json.load(open(OUT)) if os.path.exists(OUT) else {}
    for slug, by in shots(args.fotos).items():
        row = out.setdefault(slug, {})
        src = "espn" if "espn" in by else "sherdog"
        d = by[src]
        q = molde.frontal(d["p"], d["m"])
        wide = q[291, 0] - q[61, 0]
        lift = ((q[13, 1] + q[14, 1]) / 2 - (q[61, 1] + q[291, 1]) / 2) / wide
        gap = (q[14, 1] - q[13, 1]) / wide
        # Pose de ficha: quase todos sérios. Sorriso só de quem sorri na foto.
        row["ex"] = 0
        if src == "espn":
            row["ex"] = 2 if gap > 0.1 and lift > 0.05 else 1 if lift > 0.055 else 3 if lift < -0.045 else 0
            img = official(args, slug)
            rad = max(1, int(d["ipd"] * 0.04))
            v = iris(img, d["p"])
            pick = None if v is None or abs(medir.euler(d["m"])[0]) > 20 else eye_color(v, tone(img, d["p"], CHEEK, rad))
            if pick is not None:
                row["ey"] = pick
    return out


def hair_tone(img, d, beard):
    """Cor do cabelo (acima da testa) ou da barba (queixo e maxilar), pela máscara de cabelo."""
    p = d["p"].astype(float)
    a, b = p[468, :2], p[473, :2]
    size = np.linalg.norm(b - a)
    ax = (b - a) / size
    down = np.array([-ax[1], ax[0]])
    st = molde.SEG_SPAN * size / molde.SEG_W
    gx, gy = np.meshgrid(np.arange(molde.SEG_W) + 0.5 - molde.SEG_W * 0.5, np.arange(molde.SEG_H) + 0.5 - molde.SEG_H * molde.SEG_EYE)
    q = ((a + b) / 2 + (gx[..., None] * ax + gy[..., None] * down) * st).astype(int)
    ok = (q[..., 0] >= 0) & (q[..., 1] >= 0) & (q[..., 0] < img.shape[1]) & (q[..., 1] < img.shape[0])
    x, y = gx * molde.SEG_SPAN / molde.SEG_W, gy * molde.SEG_SPAN / molde.SEG_W
    if beard:
        chin = (p[152, :2] - (a + b) / 2) @ down / size
        lip = (p[17, :2] - (a + b) / 2) @ down / size
        area = ok & (np.abs(x) < 0.6) & (y > lip + 0.12) & (y < chin + 0.02) & np.isin(d["seg"], (1, 3))
    else:
        area = ok & (y < -0.55) & (np.abs(x) < 0.9) & (d["seg"] == 1)
    if area.sum() < 60:
        return None
    v = lab(img[q[area][:, 1], q[area][:, 0]])
    if beard:
        skin = tone(img, d["p"], CHEEK, max(1, int(size * 0.04)))
        v = v[v[:, 0] < skin[0] - 14]  # só pelo, sem a pele entre os fios
        if len(v) < 0.25 * area.sum():
            return None
    v = v[np.argsort(v[:, 0])]
    return np.median(v[len(v) // 4:], 0)


def tones(args):
    out = json.load(open(OUT))
    colors = {}
    for f in glob.glob(os.path.join(args.retratos, "retratos_*.json")):
        colors.update({k[:-2]: v[4] for k, v in json.load(open(f)).items() if k.endswith("_c")})
    game = {}
    for f in glob.glob(os.path.join(args.retratos, "medidas_*.npy")):
        game.update(np.load(f, allow_pickle=True).item())
    for slug, by in shots(args.fotos).items():
        if "espn" not in by or slug + "_c" not in game:
            continue
        val = []
        pair = [(official(args, slug), by["espn"]), (medir.read_rgb(os.path.join(args.retratos, slug + "_c.png")), game[slug + "_c"])]
        for img, d in pair:
            p = d["p"]
            rad = max(1, int(np.linalg.norm(p[473, :2] - p[468, :2]) * 0.02))
            val.append((tone(img, p, FOREHEAD, 2 * rad)[0] - tone(img, p, BROW, rad)[0], tone(img, p, LOWER_LIP, max(1, rad // 2)) - tone(img, p, CHEEK, 2 * rad)))
        if slug in colors:
            old = out.setdefault(slug, {}).get("pm", [0] * 7)
            row = [colors[slug]]
            for beard in (0, 1):
                a, b = (hair_tone(img, d, beard) for img, d in pair)
                gap = np.zeros(3) if a is None or b is None or colors[slug] in (7, 13, 19, 20, 21) and not beard else np.clip((a - b) * [0.8, 0.9, 0.9], -30, 30)
                row += [int(n) for n in np.clip(np.round(np.array(old[1 + 3 * beard:4 + 3 * beard]) + gap), -45, 45)]
            out[slug]["pm"] = row
        skin = [tone(img, d["p"], CHEEK + FOREHEAD[:3] + [4], max(1, int(np.linalg.norm(d["p"][473, :2] - d["p"][468, :2]) * 0.05))) for img, d in pair]
        if np.isfinite(skin).all():
            old = out.setdefault(slug, {}).get("ps", [0, 0, 0])
            out[slug]["ps"] = [int(n) for n in np.clip(np.round(old + (skin[0] - skin[1]) * [0.45, 0.8, 0.8]), [-10, -9, -11], [10, 9, 11])]
        (brow, lip), (brow0, lip0) = val
        if not np.isfinite([brow, brow0, *lip, *lip0]).all():
            continue
        old = out.setdefault(slug, {}).get("tm", [100, 0, 0])
        gain = old[0] * np.clip(max(brow, 3) / max(brow0, 6), 0.45, 1.8) ** 0.8
        gap = np.clip((lip - lip0)[:2] * [8, 7], [-90, -45], [90, 45])
        out[slug]["tm"] = [int(np.clip(gain, 25, 200)), int(np.clip(old[1] + gap[0], -120, 120)), int(np.clip(old[2] + gap[1], -60, 60))]
    return out


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("acao", choices=["tracos", "tons"])
    ap.add_argument("--fotos", required=True)
    ap.add_argument("--imagens", required=True)
    ap.add_argument("--retratos")
    a = ap.parse_args()
    rows = traits(a) if a.acao == "tracos" else tones(a)
    with open(OUT, "w") as fh:
        fh.write("{\n" + ",\n".join('"%s": %s' % (s, json.dumps(rows[s], separators=(",", ":"))) for s in sorted(rows) if rows[s]) + "\n}\n")
    print(len(rows), {k: sum(k in r for r in rows.values()) for k in ("ex", "ey", "tm", "pm", "ps")})
