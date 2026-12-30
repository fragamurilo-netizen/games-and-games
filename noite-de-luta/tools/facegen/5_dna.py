"""Como as medidas do rosto andam juntas em gente de verdade. Das medidas de 1.9 mil atletas (só números, já no jogo)
saem a média, os eixos principais e o espalhamento de cada sexo. Grava data/retratos/dna.json."""
import base64, json
import numpy as np
from quadro import *

d = json.load(open(f"{RAIZ}/data/world/scan_rostos.json"))
ant, _ = molde_antigo()
fem = [bool(p["fem"]) for p in ant["pessoas"]]
nomes = d["medidas"]
X, S = [], []
for a in d["atletas"].values():
    v = np.frombuffer(base64.b64decode(a["v"]), np.int8) / 48.
    if "p" in a and len(v) == len(nomes):
        X.append(v); S.append(fem[a["p"][0]])
X, S = np.array(X), np.array(S)
print(X.shape, S.sum(), len(nomes), nomes[-14:])
# Expressão da foto não é osso: fica fora da estatística.
sem = [nomes.index(k) for k in ("sorriso", "meio_sorriso", "aperto", "queixo_lado", "desvio") if k in nomes]
out = {"medidas": nomes, "fora": [nomes[k] for k in sem]}
for s, chave in ((False, "homem"), (True, "mulher")):
    x = X[S == s].copy()
    lim = np.percentile(x, [2, 98], axis=0)
    x = x.clip(*lim)
    x[:, sem] = 0
    m = x.mean(0)
    u, e, vt = np.linalg.svd(x - m, full_matrices=False)
    sd = e / np.sqrt(len(x))
    k = 26
    print(chave, len(x), "variância em", k, "eixos:", round((sd[:k] ** 2).sum() / (sd ** 2).sum(), 3), "desvio médio", (x.std(0)).round(2)[:12])
    out[chave] = {"media": m.round(4).tolist(), "eixos": vt[:k].round(4).tolist(), "desvio": sd[:k].round(4).tolist(), "resto": np.sqrt(np.maximum(((x - m - (x - m) @ vt[:k].T @ vt[:k]) ** 2).mean(0), 1e-5)).round(4).tolist()}
json.dump(out, open(f"{RAIZ}/data/retratos/dna.json", "w"), separators=(",", ":"))
