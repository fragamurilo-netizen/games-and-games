#!/usr/bin/env python3
"""Mede o cabelo de cada homem do banco de pessoas (data/retratos/gente.json) para o boneco 3D usar o mesmo.

O nome do corte no banco é o que foi pedido ao gerar a foto, e a foto nem sempre obedeceu: "curto" vai da máquina 2
à franja de três dedos. Aqui a silhueta manda. O crânio sai dos marcos do rosto, com a régua tirada dos 137 carecas
(erro de 3 mm no alto e 2 mm nos lados); o que passa dele é fio. A franja sai da altura em que o cabelo começa na testa.

Grava em cada pessoa:
  "pelo": [alto, lado, franja]  alto e lado em raios da cabeça (11,5 cm), franja de 0 a 1
  "visto": corte que se vê, só quando é outro
    python3 tools/retratos_hd/22_cabelo.py [pasta de conferência]
"""
import collections, io, json, os, sys
import numpy as np
from PIL import Image, ImageDraw

AQUI = os.path.dirname(os.path.abspath(__file__))
R = os.path.join(AQUI, "../../data/retratos/")
LISO = ("curto", "franja", "topete", "social", "raspado", "ralo")
CACHO = ("crespo", "afro", "cacho", "cacho_medio")
ROSTO_CM, FACE_CM, RAIO_CM = 11.8, 7.1, 11.5
ALTURAS = (.45, .60, .72)

banco = json.load(open(R + "gente.json"))
gente = banco["pessoas"]
bins = {}
formas = np.frombuffer(open(R + "gente_formas.bin", "rb").read(), dtype="<i2").reshape(len(gente), -1, 2) / 16.0


def foto(p):
    b, o, n = p["foto"]
    if b not in bins: bins[b] = open(R + f"gente_{b}.bin", "rb").read()
    return Image.open(io.BytesIO(bins[b][o:o + n])).convert("RGBA")


def luz(c): return c @ np.array([.3, .59, .11], np.float32)


def medir(p, pt):
    a = np.asarray(foto(p)).astype(np.float32) / 255; pt = pt * a.shape[0] / 1024.0
    olho = (pt[468] + pt[473]) / 2; D = pt[152][1] - olho[1]
    larg = (pt[454][0] - pt[234][0]) / 2; cx = (pt[454][0] + pt[234][0]) / 2
    cols = slice(int(cx - .35 * larg), int(cx + .35 * larg) + 1)
    linhas = np.where((a[:, cols, 3] > .5).mean(1) > .35)[0]; topo = linhas[0]
    lados = []
    for k in ALTURAS:
        xs = np.where(a[max(0, int(olho[1] - k * D)), :, 3] > .5)[0]
        lados.append((xs[-1] - xs[0]) / 2 / larg if len(xs) else 0.)
    testa = min(pt[i][1] for i in (105, 334, 66, 296))
    pele = np.median(a[int(testa - .14 * D):int(testa - .05 * D), int(cx - .3 * larg):int(cx + .3 * larg), :3].reshape(-1, 3), 0)
    fio = np.median(a[topo + int(.05 * D):topo + int(.14 * D), cols, :3].reshape(-1, 3), 0)
    inicio = []
    for f in (-.25, 0., .25):
        x = int(cx + f * larg); col = a[:, x - 2:x + 3, :3].mean(1); seguidos = 0; y0 = topo
        for y in range(int(testa - .02 * D), topo, -1):
            seguidos = seguidos + 1 if np.abs(col[y] - fio).sum() < .9 * np.abs(col[y] - pele).sum() else 0
            if seguidos >= max(4, int(.035 * D)): y0 = y + seguidos; break
        inicio.append((testa - y0) / D)
    return [(olho[1] - topo) / D] + lados + [float(np.median(inicio))]


homens = [i for i, p in enumerate(gente) if not p["fem"]]
M = np.zeros((len(gente), 5)); M[homens] = [medir(gente[i], formas[i]) for i in homens]

# O crânio de cada um, pelos marcos do alto do rosto, aprendido em quem não tem cabelo.
olho = (formas[:, 468] + formas[:, 473]) / 2; D = formas[:, 152, 1] - olho[:, 1]
larg = (formas[:, 454, 0] - formas[:, 234, 0]) / 2; cx = (formas[:, 454, 0] + formas[:, 234, 0]) / 2
X = []
for i in (10, 338, 297, 332, 284, 251, 389, 356, 454, 109, 67, 103, 54, 21, 162, 127, 234, 9, 151, 172, 397, 136, 365):
    X += [(formas[:, i, 0] - cx) / larg, (olho[:, 1] - formas[:, i, 1]) / D]
X = np.array(X + [larg / D]).T
careca = np.array([not p["fem"] and p["corte"] == "careca" for p in gente])
Z = (X - X[careca].mean(0)) / (X[careca].std(0) + 1e-6)
P = Z @ np.linalg.svd(Z[careca], full_matrices=False)[2][:8].T; P = np.c_[np.ones(len(P)), P]
REG = np.eye(9) * 12.; REG[0, 0] = 0
osso = np.array([P @ np.linalg.solve(P[careca].T @ P[careca] + REG, P[careca].T @ M[careca, c]) for c in range(4)]).T
alto_s, lado, meio = (M[:, 0] - osso[:, 0]) * ROSTO_CM, (M[:, 1] - osso[:, 1]) * FACE_CM, (M[:, 2] - osso[:, 2]) * FACE_CM
alto = .62 * alto_s + .38 * 1.12 * meio  # o alto e a quina concordam quase sempre: a média erra menos
franja = np.clip((.47 - M[:, 4]) / .15, 0, 1)


def visto(i):
    c = gente[i]["corte"]
    if c not in LISO: return c
    if alto[i] < (.95 if c == "raspado" else .5) and lado[i] < .6: return "raspado"
    if M[i, 4] < .385 and alto[i] > .6: return "franja"
    if c == "ralo": return c
    if alto[i] >= 1.75 or (c == "topete" and alto[i] >= 1.2): return "topete"
    return "social" if c == "social" else "curto"


conta = collections.Counter()
for i, p in enumerate(gente):
    p.pop("pelo", None); p.pop("visto", None)
    if p["fem"] or p["corte"] not in LISO + CACHO: continue
    v = visto(i); conta[(p["corte"], v)] += 1
    if v != p["corte"]: p["visto"] = v
    if v == "raspado": p["pelo"] = [round(float(np.clip(alto[i], .25, .55)) / RAIO_CM, 3), round(float(np.clip(lado[i], .12, .4)) / RAIO_CM, 3), 0]
    else:
        f = 0. if v == "topete" else float(franja[i])
        p["pelo"] = [round(float(np.clip(alto[i], .55, 5.5)) / RAIO_CM, 3), round(float(np.clip(lado[i], .15, 4.)) / RAIO_CM, 3), round(f, 2)]
json.dump(banco, open(R + "gente.json", "w"), separators=(",", ":"), ensure_ascii=False)
for k, n in sorted(conta.items()): print("%-12s -> %-12s %d" % (*k, n))
if len(sys.argv) > 1:
    for alvo in LISO + CACHO:
        L = sorted((i for i in homens if "pelo" in gente[i] and gente[i].get("visto", gente[i]["corte"]) == alvo), key=lambda i: alto[i])
        passo = max(1., len(L) / 112); L = [L[int(k * passo)] for k in range(min(112, len(L)))]
        folha = Image.new("RGB", (16 * 112, 7 * 128), (46, 46, 50)); escreve = ImageDraw.Draw(folha)
        for k, i in enumerate(L):
            f = foto(gente[i]).resize((150, 150), Image.LANCZOS).crop((19, 0, 131, 112)); x, y = k % 16 * 112, k // 16 * 128
            folha.paste(f, (x, y), f); escreve.text((x + 2, y + 113), "%s %.1f %.1f %.1f" % (gente[i]["id"], alto[i], lado[i], franja[i]), fill=(255, 255, 0))
        folha.save(os.path.join(sys.argv[1], f"cabelo_{alvo}.png"))
