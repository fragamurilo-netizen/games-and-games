#!/usr/bin/env python3
"""Tabela de cortes, barbas, cores do cabelo e tons de pele do jogo (3.23), medida em retratos do
próprio jogo com a mesma grade e a mesma rede do aparelho (grade.py / PhotoLayers).

Os retratos saem de tools/modelagem/render_retratos.gd com a lista gerada aqui (--lista). Cada item
da lista leva "tab" (hs, bd, hc ou sk) e "v" (o valor). Grava data/modelagem/cabelos.json.

    python3 tabela_cabelos.py --lista /opt/treino/tabela/looks.json
    (renderizar com render_retratos.gd --looks=...; a lista pode ir em partes, ver --partes)
    /opt/mpvenv/bin/python -I tabela_cabelos.py --medir --lista /opt/treino/tabela/looks.json \\
        --partes /opt/treino/tabela:0 /opt/treino/tabela2:432 --rede data/modelagem/camadas.json \\
        --pontos data/modelagem/pontos.bin --saida data/modelagem/cabelos.json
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


def make_list(path):
    items = []
    faces_m = [(1001, 3, 28), (2002, 9, 30)]
    face_f = (3003, 1, 27)
    for hs in range(448):
        for i, (s, e, a) in enumerate(faces_m):
            items.append({"seed": s, "eth": e, "age": a, "look": {"hs": hs, "bd": 0, "hc": [1, 0][i], "sk": [2.5, 6.5][i], "ex": 0}, "tab": "hs", "v": hs})
        s, e, a = face_f
        items.append({"seed": s, "eth": e, "age": a, "look": {"fem": 1, "hs": hs, "hc": 2, "sk": 3.0, "ex": 0}, "tab": "hs", "v": hs, "fem": 1})
    for bd in range(276):
        for i, (s, e, a) in enumerate(faces_m):
            items.append({"seed": s, "eth": e, "age": a, "look": {"hs": 1, "bd": bd, "hc": [1, 0][i], "sk": [2.5, 6.5][i], "ex": 0}, "tab": "bd", "v": bd})
    for hc in range(22):
        for i, (s, e, a) in enumerate(faces_m):
            items.append({"seed": s, "eth": e, "age": a, "look": {"hs": 19, "bd": 3, "hc": hc, "sk": [2.5, 6.5][i], "ex": 0}, "tab": "hc", "v": hc})
    for k in range(25):
        sk = -1 + k * 0.5
        s, e, a = faces_m[k % 2]
        items.append({"seed": s, "eth": e, "age": a, "look": {"hs": 1, "bd": 0, "hc": 1, "sk": sk, "ex": 0}, "tab": "sk", "v": sk})
    json.dump(items, open(path, "w"))
    print(len(items), "retratos na lista", path)


def analyze(model, det, net, path):
    from treinar_camadas import load_rgb, points_of
    rgb = load_rgb(path)
    pts = points_of(model, det, rgb)
    if pts is None:
        return None
    g, L, inside, fr, bg = grade.sample(rgb, pts, medir.P)
    U, V = grade.grid_uv()
    skin = grade.skin_of(L, U, V)
    prob = grade.mlp(net, grade.features(L, inside, skin, bg))
    return grade.descriptors(L, prob, skin)


def measure(args):
    import cv2
    det = cv2.CascadeClassifier(os.path.join(cv2.data.haarcascades, "haarcascade_frontalface_alt.xml"))
    model = pontos_py.load(args.pontos)
    net = grade.load_net(args.rede)
    items = json.load(open(args.lista))
    files = {}
    for part in args.partes:
        d, off = part.rsplit(":", 1)
        for fn in os.listdir(d):
            if fn.endswith(".png"):
                files[int(off) + int(fn[:-4])] = os.path.join(d, fn)
    acc = {"hs": {}, "bd": {}, "hc": {}, "sk": []}
    miss = 0
    for i, it in enumerate(items):
        if i not in files:
            miss += 1
            continue
        dsc = analyze(model, det, net, files[i])
        if dsc is None:
            miss += 1
            continue
        tab, v = it["tab"], it["v"]
        if tab == "sk":
            acc["sk"].append([v] + dsc["pele"].tolist())
            continue
        key = str(v)
        acc[tab].setdefault(key, []).append((bool(it.get("fem") or it["look"].get("fem")), dsc))
    out = {"_doc": "Cortes (hs), barbas (bd), cores do cabelo (hc) e tons de pele (sk) do jogo medidos em "
                   "retratos do próprio jogo pela grade da foto (tools/modelagem/tabela_cabelos.py).",
           "hs": {}, "bd": {}, "hc": {}, "sk": sorted(acc["sk"])}
    for key, rows in acc["hs"].items():
        e = {}
        for fem, tag in ((False, "m"), (True, "f")):
            sel = [d for f, d in rows if f == fem]
            if not sel:
                continue
            e[tag] = np.round(np.mean([d["mapa"] for d in sel], 0), 3).tolist()
            e[tag + "_couro"] = round(float(np.mean([d["couro"] for d in sel])), 3)
            e[tag + "_fios"] = round(float(np.mean([d["fios"] for d in sel])), 3)
            e[tag + "_contraste"] = round(float(np.mean([d["contraste"] for d in sel])), 2)
        out["hs"][key] = e
    for key, rows in acc["bd"].items():
        out["bd"][key] = np.round(np.mean([d["barba"] for _, d in rows], 0), 3).tolist()
    for key, rows in acc["hc"].items():
        cols = [d["cor_cabelo"] for _, d in rows if not np.isnan(d["cor_cabelo"]).any()]
        if cols:
            out["hc"][key] = np.round(np.mean(cols, 0), 2).tolist()
    if args.luz_medidas and args.estudo:
        out["luz"] = light_fit(out["sk"], args.luz_medidas, args.estudo)
        out["ajuste"] = biases(out, args.luz_medidas, args.estudo)
    json.dump(out, open(args.saida, "w"), separators=(",", ":"))
    print("tabela: %d cortes, %d barbas, %d cores, %d tons (%d sem rosto) → %s" % (
        len(out["hs"]), len(out["bd"]), len(out["hc"]), len(out["sk"]), miss, args.saida))


def outer_weight(mapa):
    """Foto com "cabelo" na borda da grade (fundo escuro confundido): pesa menos (igual ao jogo)."""
    m = np.asarray(mapa).reshape(9, 12)
    outer = np.r_[m[:, 0], m[:, 11], m[0, 1:11]].mean()
    return float(np.clip(1 - outer * 4, 0.05, 1))


def robust(rows):
    rs = [r for r in rows if r.get("camadas") and r["camadas"].get("mapa") and r["camadas"].get("barba")]
    if not rs:
        return None
    w = np.array([r["quality"] * outer_weight(r["camadas"]["mapa"]) for r in rs])
    return (np.average([r["camadas"]["mapa"] for r in rs], 0, w), np.average([r["camadas"]["barba"] for r in rs], 0, w))


def biases(table, medidas, estudo):
    """Diferença média entre a foto e o retrato do mesmo corte/barba (luz, sombra do queixo,
    fundo), pelos atletas com corte e barba escolhidos à mão no estudo."""
    study = json.load(open(estudo))
    meas = json.load(open(medidas))
    dh, db = [], []
    for key, rows in meas.items():
        st = study.get(key, {})
        rb = robust(rows)
        if rb is None:
            continue
        if "hs" in st and str(st["hs"]) in table["hs"] and "m" in table["hs"][str(st["hs"])]:
            dh.append(rb[0] - np.array(table["hs"][str(st["hs"])]["m"]))
        if "bd" in st and str(st["bd"]) in table["bd"]:
            db.append(rb[1] - np.array(table["bd"][str(st["bd"])]))
    print("vieses: %d cortes e %d barbas do estudo" % (len(dh), len(db)))
    return {"vies_cabelo": np.round(np.mean(dh, 0), 3).tolist() if dh else [],
            "vies_barba": np.round(np.mean(db, 0), 3).tolist() if db else []}


def light_fit(tones, medidas, estudo):
    """Luz das fotos → luz dos retratos: L do jogo ≈ a · L da foto + b, pelos atletas cujo tom de
    pele foi escolhido à mão no estudo (retratos_reais.json)."""
    tones = np.array(sorted(tones))
    if tones.ndim != 2 or tones.shape[0] < 4:
        return [1.0, 0.0]
    study = json.load(open(estudo))
    meas = json.load(open(medidas))
    xs, ys = [], []
    for key, rows in meas.items():
        st = study.get(key, {})
        if "sk" not in st:
            continue
        ls = [r["camadas"]["pele"][0] for r in rows if r.get("camadas") and r["camadas"].get("pele")]
        if not ls:
            continue
        xs.append(float(np.median(ls)))
        ys.append(float(np.interp(float(st["sk"]), tones[:, 0], tones[:, 1])))
    xs, ys = np.array(xs), np.array(ys)
    if xs.size < 8:
        return [1.0, 0.0]
    a, b = np.polyfit(xs, ys, 1)
    for _ in range(2):
        res = ys - (a * xs + b)
        keep = np.abs(res) < 2.5 * np.median(np.abs(res)) + 1e-6
        a, b = np.polyfit(xs[keep], ys[keep], 1)
    print("luz: %d atletas com tom à mão, L_jogo = %.3f · L_foto + %.2f (erro mediano %.1f)" % (
        xs.size, a, b, float(np.median(np.abs(ys - (a * xs + b))))))
    return [round(float(a), 4), round(float(b), 3)]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--lista", required=True)
    ap.add_argument("--medir", action="store_true")
    ap.add_argument("--partes", nargs="*", default=[])
    ap.add_argument("--rede")
    ap.add_argument("--pontos")
    ap.add_argument("--saida")
    ap.add_argument("--luz-medidas", dest="luz_medidas")
    ap.add_argument("--estudo")
    args = ap.parse_args()
    if args.medir:
        measure(args)
    else:
        make_list(args.lista)


if __name__ == "__main__":
    main()
