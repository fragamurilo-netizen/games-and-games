"""Passo 2: recorta rosto, cabelo, orelhas, pescoço e roupa (SegFormer) e acha orelhas e pescoço.

Grava em obra/seg: rótulos no tamanho 1024, já no quadro alinhado, a imagem
alinhada e os pontos extras. Lê obra/hd (bases antigas) e obra/novos (geradas).
"""
import glob
import json
import os
import sys
import cv2
import numpy as np
import torch
from transformers import SegformerForSemanticSegmentation
import fontes
import malha

L = malha.LADO
PELE, NARIZ, OCULOS, OLHO_E, OLHO_D, SOBR_E, SOBR_D, OR_E, OR_D, DENTES, LABIO_S, LABIO_I, CABELO, CHAPEU, BRINCO, COLAR, PESCOCO, ROUPA = range(1, 19)


def extras(seg, p):
    """Topo, borda e lóbulo de cada orelha e a largura do pescoço em duas alturas. NaN onde não aparece."""
    out = []
    # Lado da imagem, não da pessoa.
    orelha = np.isin(seg, (OR_E, OR_D))
    meio = p[OVAL_X].mean()
    for lado in (-1, 1):
        m = orelha.copy()
        if lado < 0:
            m[:, int(meio):] = False
        else:
            m[:, :int(meio)] = False
        n, r, st, _ = cv2.connectedComponentsWithStats(m.astype(np.uint8))
        if n < 2 or st[1:, 4].max() < 900:
            out += [(np.nan, np.nan)] * 3
            continue
        k = 1 + st[1:, 4].argmax()
        y, x = np.nonzero(r == k)
        h = y.max() - y.min()
        topo = y < y.min() + 0.12 * h
        base = y > y.max() - 0.12 * h
        fora = np.percentile(x, 1.5 if lado < 0 else 98.5)
        out += [(x[topo].mean(), y.min()), (fora, y[np.abs(x - fora) < 5].mean()), (x[base].mean(), y.max())]
    pesc = np.isin(seg, (PESCOCO, PELE))
    q = p[152, 1]
    for dy in (34, 78):
        yy = int(min(L - 2, q + dy))
        x = np.nonzero(pesc[yy])[0]
        out += [(x.min(), yy), (x.max(), yy)] if len(x) > 60 else [(np.nan, np.nan)] * 2
    return np.array(out, np.float32)


OVAL_X = (malha.OVAL, 0)


def main():
    torch.set_num_threads(4)
    net = SegformerForSemanticSegmentation.from_pretrained("jonathandinu/face-parsing").eval()
    saida = os.path.join(fontes.OBRA, "seg")
    os.makedirs(saida, exist_ok=True)
    M, S = np.array([.485, .456, .406], np.float32), np.array([.229, .224, .225], np.float32)
    for f in sorted(glob.glob(f"{fontes.OBRA}/hd/*.npz")):
        i = os.path.basename(f)[:-4]
        if os.path.exists(f"{saida}/{i}.npz"):
            continue
        d = np.load(f)
        q, A = malha.alinha(d["p"])
        img = cv2.warpAffine(cv2.imread(f[:-4] + ".png"), A, (L, L), flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)
        alfa = cv2.imread(f[:-4] + "_a.png", 0)
        alfa = cv2.warpAffine(alfa if alfa is not None else np.full(img.shape[:2], 255, np.uint8), A, (L, L))
        x = cv2.resize(img, (512, 512), interpolation=cv2.INTER_AREA)[..., ::-1].astype(np.float32) / 255
        with torch.inference_mode(), torch.autocast("cpu", torch.bfloat16):
            y = net(torch.from_numpy(((x - M) / S).transpose(2, 0, 1))[None].float()).logits
            y = torch.nn.functional.interpolate(y, (L, L), mode="bilinear")[0].float().softmax(0)
        seg = y.argmax(0).numpy().astype(np.uint8)
        np.savez_compressed(f"{saida}/{i}.npz", p=q, b=d["b"], e=extras(seg, q), seg=seg,
                            cab=(y[CABELO].numpy() * 255).astype(np.uint8), A=A)
        cv2.imwrite(f"{saida}/{i}.png", np.dstack([img, alfa]))
        print(i, flush=True)


main()
