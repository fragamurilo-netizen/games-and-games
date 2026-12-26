#!/usr/bin/env python3
"""Corpo de cada atleta medido na foto oficial de corpo inteiro (3.82), na mesma régua para a foto e
para o desenho do jogo. Só números entram no repositório.

  medir:  corpo_medidas.py medir PASTA_PNG SAIDA.json [--pose pose.task] [--parte 0/2]
          PNG recortado, da cabeça aos pés: <atleta>_l.png e <atleta>_r.png (fotos ou corpo_desenho.gd)
  curvas: corpo_medidas.py curvas FOTOS.json[,FOTOS2.json] ficha.json [--desenho DESENHO.json]
          Largura média por altura, peso e sexo (tabelas NEW e OLD do AthleteAnatomy) e o desvio de cada
          atleta, gravado em corpo_fotos.json. Com --desenho, compara o corpo desenhado com a foto.

ficha.json sai de corpo_ficha.gd. A altura da ficha dá a escala em centímetros e a pose 3D do MediaPipe
corrige o giro do tronco. Cada desvio entra na proporção em que os dois lados do atleta concordam.
"""

import argparse
import glob
import json
import os

import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
# Ordem gravada em `mc` (milésimos de logaritmo). A mesma de AthleteAnatomy.MEASURED.
KEYS = ["shoulder", "chest", "waist", "hips", "arm", "thigh", "calf", "neck", "forearm", "leg"]
# Quanto as fotos dos dois lados do mesmo atleta concordam em cada medida.
TRUST = {"ombro": 0.36, "waist": 0.53, "arm": 0.55, "armo": 0.24, "fore": 0.58, "thigh": 0.5, "calf": 0.85, "neck": 0.64, "perna": 0.62}
SEEN = ["ombro", "chest", "waist", "arm", "armo", "fore", "thigh", "calf", "neck", "perna", "tronco", "cabeca", "deff"]


def runs(row):
    d = np.diff(np.concatenate([[0], row.astype(np.int8), [0]]))
    return list(zip(np.where(d == 1)[0], np.where(d == -1)[0]))


def measure(args):
    import mediapipe as mp
    from mediapipe.tasks import python as P
    from mediapipe.tasks.python import vision as V
    from PIL import Image

    det = V.PoseLandmarker.create_from_options(V.PoseLandmarkerOptions(base_options=P.BaseOptions(model_asset_path=args.pose), num_poses=1))
    part, n = map(int, args.parte.split("/"))
    out = {}
    for p in sorted(glob.glob(os.path.join(args.pasta, "*.png")))[part::n]:
        k = os.path.basename(p)[:-4]
        im = Image.open(p).convert('RGBA')
        a = np.array(im)
        w, H = im.size
        m = a[..., 3] > 128
        ys = np.where(m.sum(1) > 3)[0]
        if len(ys) < 200:
            continue
        S = max(w, 700)
        pad = Image.new('RGBA', (S, H), (120, 125, 132, 255))
        ox = (S - w) // 2
        pad.alpha_composite(im, (ox, 0))
        r = det.detect(mp.Image(image_format=mp.ImageFormat.SRGB, data=np.array(pad.convert('RGB'))))
        if not r.pose_landmarks:
            continue
        L = r.pose_landmarks[0]
        W3 = r.pose_world_landmarks[0]
        J = np.array([[l.x * S - ox, l.y * H, l.visibility] for l in L])
        W = np.array([[l.x, l.y, l.z] for l in W3])

        def q(i):
            return J[i, :2]

        def perp(A, B, t, lim):
            """larguras de cada lado do eixo A→B no ponto t, pela silhueta; borda = até onde é fundo"""
            d = B - A
            ln = np.hypot(*d) + 1e-6
            nrm = np.array([-d[1], d[0]]) / ln
            c = A + d * t
            res = []
            for sg in (1, -1):
                v = None
                for i in np.arange(0, lim, 0.5):
                    x, y = c + nrm * sg * i
                    if not (0 <= x < w and 0 <= y < H) or not m[int(y), int(x)]:
                        v = float(i)
                        break
                res.append(v)
            return res

        o = {'H': H, 'top': int(ys[0]), 'bottom': int(ys[-1]), 'J': J.round(1).tolist(), 'W': W.round(4).tolist()}
        sh = np.hypot(*(q(11) - q(12)))
        limbs = {}
        for nm, A, B, ts in (
            ('up_l', 11, 13, (0.45, 0.55, 0.65, 0.75)),
            ('up_r', 12, 14, (0.45, 0.55, 0.65, 0.75)),
            ('fo_l', 13, 15, (0.2, 0.3, 0.4)),
            ('fo_r', 14, 16, (0.2, 0.3, 0.4)),
            ('th_l', 23, 25, (0.6, 0.7, 0.8)),
            ('th_r', 24, 26, (0.6, 0.7, 0.8)),
            ('ca_l', 25, 27, (0.2, 0.3, 0.4)),
            ('ca_r', 26, 28, (0.2, 0.3, 0.4)),
        ):
            limbs[nm] = [perp(q(A), q(B), t, sh * 0.7) for t in ts]
        o['limbs'] = limbs
        ms, mh = (q(11) + q(12)) / 2, (q(23) + q(24)) / 2
        T = mh[1] - ms[1]
        o['T'] = float(T)
        tor = []
        for t in np.arange(-0.1, 1.25, 0.05):
            c = ms + (mh - ms) * t
            y = int(c[1])
            if not 0 <= y < H:
                tor.append(None)
                continue
            rr = [(int(s), int(e)) for s, e in runs(m[y])]
            hit = [x for x in rr if x[0] <= c[0] < x[1]]
            tor.append([float(t), float(c[0]), hit[0] if hit else None, len(rr)])
        o['tor'] = tor
        mo = (q(9) + q(10)) / 2
        nk = []
        for y in range(int(mo[1] + (ms[1] - mo[1]) * 0.2), int(ms[1] - (ms[1] - mo[1]) * 0.12)):
            h = [e - s for s, e in runs(m[y]) if s <= mo[0] < e]
            nk += [int(h[0])] if h else []
        o['neck'] = min(nk) if nk else 0
        # definição: textura média da barriga (claro/escuro local sobre a claridade)
        x0, x1 = sorted((q(23)[0], q(24)[0]))
        y0, y1 = int(ms[1] + T * 0.42), int(ms[1] + T * 0.85)
        g = np.asarray(im.convert('L'), float)[y0:y1, int(x0) : int(x1)]
        if g.size > 400:
            G = np.asarray(Image.fromarray(g.astype(np.uint8)).resize((40, 60), Image.BOX), float)
            B = np.asarray(Image.fromarray(g.astype(np.uint8)).resize((10, 15), Image.BOX).resize((40, 60), Image.BICUBIC), float)
            o['def'] = float(np.std(G - B) / max(20, G.mean()))
        out[k] = o
    json.dump(out, open(args.saida, "w"))
    print("medidos", len(out))


def features(d, F):
    rows = []
    for k, o in d.items():
        s, side = k[:-2], k[-1]
        if s not in F:
            continue
        f = F[s]
        J = np.array(o['J'])
        W = np.array(o['W'])
        eye = (J[2, 1] + J[5, 1]) / 2
        mo = (J[9, 1] + J[10, 1]) / 2
        crown = max(o['top'], eye - 1.75 * (mo - eye))
        an = abs(J[27, 1] - J[28, 1])
        sole = o['bottom'] - 0.4 * min(an, 60)
        c = f['cm'] / (sole - crown)
        yaw = np.arctan2(W[11, 2] - W[12, 2], W[11, 0] - W[12, 0])
        yh = np.arctan2(W[23, 2] - W[24, 2], W[23, 0] - W[24, 0])

        def corr(y, r):
            return np.sqrt(np.cos(y) ** 2 + (r * np.sin(y)) ** 2)

        T = [t for t in o['tor'] if t and t[2]]
        g = {round(t[0], 2): t for t in T}

        def wd(t):
            return (g[t][2][1] - g[t][2][0]) * c if t in g else np.nan

        def sep(t):
            return t in g and g[t][3] >= 3

        sh = np.nanmax([wd(t) for t in (0.05, 0.1, 0.15, 0.2)]) if any(t in g for t in (0.05, 0.1, 0.15, 0.2)) else np.nan
        wa = [wd(t) for t in (0.5, 0.55, 0.6, 0.65, 0.7, 0.75, 0.8) if sep(t)]
        wa = min(wa) if wa else np.nan
        ch = [wd(t) for t in (0.25, 0.3, 0.35, 0.4) if t in g and g[t][3] >= 3]
        ch = max(ch) if ch else np.nan

        def limb(ns, ts):
            full = []
            half = []
            for n in ns:
                for t in ts:
                    a, b = o['limbs'][n][t]
                    if a is not None and b is not None:
                        full.append((a + b) * c / 2)
                    elif (a or b) is not None:
                        half.append((a if a is not None else b) * c)
            return (np.median(full) if full else np.nan, np.median(half) if half else np.nan)

        arm = limb(('up_l', 'up_r'), (0, 1, 2))
        fo = limb(('fo_l', 'fo_r'), (0, 1))
        th = limb(('th_l', 'th_r'), (1, 2))
        ca = limb(('ca_l', 'ca_r'), (0, 1, 2))
        if np.isfinite(arm[0]) and arm[0] > 11:
            arm = (np.nan, arm[1])
        hip = (J[23, 1] + J[24, 1]) / 2
        shy = (J[11, 1] + J[12, 1]) / 2
        rows.append(
            dict(
                s=s,
                side=side,
                cm=f['cm'],
                kg=f['kg'],
                fem=f['fem'],
                yaw=yaw,
                ombro=sh / 2 / corr(yaw, 0.45),
                chest=ch / 2 / corr(yaw, 0.68),
                waist=wa / 2 / corr((yaw + yh) / 2, 0.72),
                arm=arm[0],
                armo=arm[1],
                fore=fo[0],
                thigh=th[0],
                calf=ca[0],
                neck=o['neck'] * c / 2,
                perna=(sole - hip) * c,
                tronco=(hip - shy) * c,
                cabeca=(mo - eye) * c,
                deff=o.get('def', np.nan),
            )
        )
    return rows


def table(rows, camera=True):
    """Altura, peso e sexo de cada linha; com `camera`, também o lado e o giro do tronco."""
    base = [[1, np.log(r["cm"] / 178), np.log(r["kg"] / 77), r["fem"]] for r in rows]
    if camera:
        base = [b + [r["side"] == "l", abs(r["yaw"]), r["yaw"] ** 2, r["yaw"] * (1 if r["side"] == "l" else -1)] for b, r in zip(base, rows)]
    return np.array(base, float)


def robust(x, y):
    ok = np.isfinite(y)
    for _ in range(4):
        c = np.linalg.lstsq(x[ok], y[ok], rcond=None)[0]
        e = y - x @ c
        ok = np.isfinite(y) & (abs(e) < 3 * np.nanstd(e[ok]))
    return c, np.where(ok, e, np.nan)


def curves(args):
    photos = {}
    for f in args.fotos.split(","):
        photos.update(json.load(open(f)))
    sheet = json.load(open(args.ficha))
    rows = features(photos, sheet)
    x = table(rows)
    x[:, 4:] -= x[:, 4:].mean(0)
    seen, gap = {}, {}
    for k in SEEN:
        seen[k], e = robust(x, np.log([r[k] for r in rows]))
        for r, v in zip(rows, e):
            if np.isfinite(v):
                gap.setdefault(r["s"], {}).setdefault(k, []).append(v)
    if args.desenho:
        drawn = features(json.load(open(args.desenho)), sheet)
        xd = table(drawn, False)
        for k in SEEN:
            r = np.log([q[k] for q in drawn]) - xd @ seen[k][:4]
            fem = xd[:, 3] > 0
            print(
                "%-7s desenho/foto homem %.3f mulher %.3f  desvio %.3f"
                % (k, np.exp(np.nanmedian(r[~fem])), np.exp(np.nanmedian(r[fem])) if fem.any() else 0, np.nanstd(r))
            )
        return
    # O que o jogo desenhava, por altura e peso, em cada sexo.
    fields = {"shoulder": "ombro", "chest": "chest", "waist": "waist", "hips": "hips", "arm": "arm", "thigh": "thigh", "calf": "calf", "neck": "neck"}
    old = {}
    for sex, fem in (("m", False), ("f", True)):
        some = [v for v in sheet.values() if v["fem"] == fem]
        xs = np.array([[1, np.log(v["cm"] / 178), np.log(v["kg"] / 77)] for v in some])
        for k, name in fields.items():
            old[sex, k] = robust(xs, np.log([v[name] for v in some]))[0]
    mean = lambda *names: np.mean([seen[n] for n in names], 0)
    # Inclinação das fotos, em cabeças (a unidade cresce com a altura).
    src = {
        "shoulder": seen["ombro"],
        "chest": mean("ombro", "waist"),
        "waist": seen["waist"],
        "hips": mean("waist", "thigh"),
        "arm": mean("arm", "fore"),
        "thigh": seen["thigh"],
        "calf": seen["calf"],
        "neck": seen["neck"],
    }
    fem_k = {
        "shoulder": seen["ombro"][3] + 0.011,
        "chest": -0.05,
        "waist": seen["waist"][3],
        "hips": 0.07,
        "arm": -0.05,
        "thigh": seen["thigh"][3],
        "calf": seen["calf"][3],
        "neck": -0.09,
    }
    print("const NEW := {")
    for sex in "mf":
        print(
            '\t"%s": {' % sex
            + ", ".join(
                '"%s": [%.4f, %.3f, %.3f]' % (k, old["m", k][0] + np.log(FIX[k]) + (fem_k[k] if sex == "f" else 0), src[k][1] - 1, src[k][2]) for k in fields
            )
            + "},"
        )
    print("}\nconst OLD := {")
    for sex in "mf":
        print('\t"%s": {' % sex + ", ".join('"%s": [%.4f, %.3f, %.3f]' % (k, *old[sex, k]) for k in fields) + "},")
    print("}")
    out = {}
    for s, g in gap.items():

        def dev(k):
            v = g.get(k)
            if not v:
                return None
            r = TRUST[k]
            return float(np.mean(v)) * min(1.0, 1.25 * len(v) * r / (1 + (len(v) - 1) * r))

        first = lambda *v: next((q for q in v if q is not None), 0.0)
        sh, wa, fo, th, ca = (first(dev(k)) for k in ("ombro", "waist", "fore", "thigh", "calf"))
        half = dev("armo")
        arm = first(dev("arm"), None if half is None else 0.5 * half + 0.5 * fo, fo)
        neck = 0.0 if sheet[s]["fem"] else first(dev("neck"))
        got = [sh, 0.6 * sh + 0.4 * wa, wa, 0.5 * wa + 0.4 * th, arm, th, ca, neck, fo, first(dev("perna"))]
        out[s] = [int(round(1000 * max(-0.3, min(0.3, v)))) for v in got]
    path = os.path.join(AQUI, "corpo_fotos.json")
    with open(path, "w") as f:
        f.write("{\n" + ",\n".join('"%s": %s' % (s, json.dumps(out[s])) for s in sorted(out)) + "\n}\n")
    print(len(out), "atletas em", path)
    print("desvio (milésimos)", dict(zip(KEYS, np.std(list(out.values()), 0).round())))


# Correção da média desenhada até a 3.76, lida com `curvas --desenho` (foto dividida pelo desenho).
FIX = {"shoulder": 0.875, "chest": 1.0, "waist": 1.06, "hips": 1.0, "arm": 1.04, "thigh": 1.045, "calf": 1.0, "neck": 1.18}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="acao", required=True)
    a = sub.add_parser("medir")
    a.add_argument("pasta")
    a.add_argument("saida")
    a.add_argument("--pose", default="/opt/ref/modelos/pose.task")
    a.add_argument("--parte", default="0/1")
    a = sub.add_parser("curvas")
    a.add_argument("fotos")
    a.add_argument("ficha")
    a.add_argument("--desenho")
    a = ap.parse_args()
    measure(a) if a.acao == "medir" else curves(a)
