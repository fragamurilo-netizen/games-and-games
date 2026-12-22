"""Passo 5: o que se sabe de cada rosto. Medidas das camadas e leitura por CLIP (origem, textura do cabelo, idade).

Grava obra/fichas.json. A origem é uma lista de afinidades com grupos de
aparência, para o sorteio do jogo não dar olhos coreanos a um nigeriano.
"""
import json
import os
import sys
import cv2
import numpy as np
import torch
from transformers import CLIPModel, CLIPProcessor
import fontes

OBRA = fontes.OBRA
GRUPOS = {
    "euro": ["a photo of a northern European face", "a photo of a British or Slavic face"],
    "medi": ["a photo of a southern European face", "a photo of a Middle Eastern or Caucasus face", "a photo of an Arab or Turkish face"],
    "lati": ["a photo of a Latin American mestizo face", "a photo of a mixed race Brazilian face"],
    "afro": ["a photo of a Black African face", "a photo of an African American face"],
    "asia": ["a photo of an East Asian face", "a photo of a Korean or Japanese or Chinese face"],
    "suda": ["a photo of an Indian face", "a photo of a Pakistani face"],
    "ocea": ["a photo of a Polynesian face", "a photo of a Filipino or Indonesian face"],
}
TEXTURA = {"liso": "straight hair", "ondulado": "wavy hair", "cacho": "curly hair", "crespo": "afro coily hair", "tranca": "braided cornrows hair", "locs": "dreadlocks"}
IDADE = {20: "a 20 year old person", 28: "a 28 year old person", 36: "a 36 year old person", 45: "a 45 year old person", 58: "a 58 year old person"}


def main():
    torch.set_num_threads(2)
    nome = "openai/clip-vit-large-patch14"
    net, pr = CLIPModel.from_pretrained(nome).eval(), CLIPProcessor.from_pretrained(nome)
    pedidos = {}
    for f in ("rostos.json",):
        if os.path.exists(f"{OBRA}/{f}"):
            pedidos = {j["id"]: j for j in json.load(open(f"{OBRA}/{f}"))}

    # Corte de cada pessoa gerada (moicano, topo, afro, preso, mullet, longo, ralo).
    tipos = json.load(open(f"{OBRA}/tipos.json")) if os.path.exists(f"{OBRA}/tipos.json") else {}

    def texto(fr):
        with torch.inference_mode():
            t = net.get_text_features(**pr(text=fr, return_tensors="pt", padding=True))
        t = t if torch.is_tensor(t) else t.pooler_output
        return t / t.norm(dim=-1, keepdim=True)

    tg, ti, tt = texto([x for v in GRUPOS.values() for x in v]), texto(list(IDADE.values())), texto(["a photo of a person with " + x for x in TEXTURA.values()])
    dono = [k for k, v in GRUPOS.items() for _ in v]
    fichas = json.load(open(f"{OBRA}/fichas.json")) if os.path.exists(f"{OBRA}/fichas.json") else {}
    molde = np.load(f"{OBRA}/molde.npz")
    c = molde["canon"]
    ids = sorted(f[:-9] for f in os.listdir(f"{OBRA}/cam") if f.endswith("_pele.png"))
    for i in ids:
        if i in fichas and "-f" not in sys.argv:
            continue
        im = cv2.imread(f"{OBRA}/seg/{i}.png")[..., ::-1]
        with torch.inference_mode():
            v = net.get_image_features(**pr(images=[im.copy()], return_tensors="pt"))
        v = v if torch.is_tensor(v) else v.pooler_output
        v = v / v.norm(dim=-1, keepdim=True)
        g = (100 * v @ tg.T).softmax(-1)[0].numpy()
        afin = {k: round(float(sum(x for x, d in zip(g, dono) if d == k)), 3) for k in GRUPOS}
        idade = float(((100 * v @ ti.T).softmax(-1)[0].numpy() * np.array(list(IDADE))).sum())
        tex = list(TEXTURA)[int((v @ tt.T)[0].argmax())]
        d = {"fem": bool(i[0] == "w" or (i.isdigit() and fontes.mulher(int(i)))), "origem": afin, "idade": round(idade, 1)}
        bgr = np.load(f"{OBRA}/cam/{i}.npz")["tom"]
        d["cor"] = [round(float(x), 4) for x in bgr]
        f = f"{OBRA}/cam/{i}_cabelo.png"
        if os.path.exists(f):
            h = cv2.imread(f, cv2.IMREAD_UNCHANGED).astype(np.float32) / 255
            a = h[..., 3]
            # alto: quanto passa do crânio; lado: cobertura acima da orelha; testa: quanto desce; queda: abaixo da orelha.
            linha = a[:, 470:556].mean(1)
            alto = max(0, 118 - int(np.argmax(linha > .35))) / 1024 if (linha > .35).any() else 0
            lado = float((a[300:400, 190:290].mean() + a[300:400, 735:835].mean()) / 2)
            fora = float((a[180:420, 120:225].mean() + a[180:420, 800:905].mean()) / 2)
            testa = float(a[250:345, 400:626].mean())
            queda = float((a[620:1000, 150:300].mean() + a[620:1000, 724:874].mean()) / 2)
            w = a * (a > .8)
            cor = (h[..., 2::-1] * w[..., None]).sum((0, 1)) / max(w.sum(), 1) if w.sum() > 50 else np.zeros(3)
            d["cabeleira"] = {"alto": round(alto, 4), "lado": round(lado, 3), "fora": round(fora, 3), "testa": round(testa, 3), "queda": round(queda, 3),
                              "massa": round(float(a.mean()), 4), "tex": tex, "cor": [round(float(x), 3) for x in cor]}
            if tipos.get(i) in ("moicano", "topo", "afro", "preso", "mullet", "longo", "ralo"):
                d["cabeleira"]["tipo"] = tipos[i]
            if i in fontes.SEM_CABELO:
                d["sem_cabelo"] = True
        f = f"{OBRA}/cam/{i}_barba.png"
        if os.path.exists(f) and not d["fem"]:
            b = cv2.imread(f, cv2.IMREAD_UNCHANGED).astype(np.float32) / 255
            a = b[..., 3]
            bx = lambda x0, x1, y0, y1: round(float(a[y0:y1, x0:x1].mean()), 3)
            d["pelos"] = {"bigode": bx(450, 578, 565, 598), "queixo": bx(450, 578, 700, 775), "lado": round((bx(300, 360, 560, 660) + bx(668, 728, 560, 660)) / 2, 3),
                          "baixo": bx(400, 628, 790, 860), "cavanhaque": round((bx(405, 440, 620, 700) + bx(588, 623, 620, 700)) / 2, 3)}
            if max(d["pelos"].values()) < .06 or i in fontes.SEM_BARBA:
                d["sem_barba"] = True
        elif d["fem"]:
            d["sem_barba"] = True
        for k in ("corte", "barba"):
            if i in pedidos and pedidos[i].get(k):
                d["pedido_" + k] = pedidos[i][k]
        fichas[i] = d
    json.dump(fichas, open(f"{OBRA}/fichas.json", "w"), indent=0, ensure_ascii=False)
    print(len(fichas))


main()
