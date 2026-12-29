#!/usr/bin/env python3
"""Horizontes fotográficos das provas ao ar livre: cidade, parque, serra e campo recortados de fotos do Poly Haven (CC0).

    python3 -I tools/content/gerar_horizonte.py PASTA_DOS_HDR [nome ...]

PASTA_DOS_HDR tem os panoramas inteiros cheio_<nome>.hdr (8192 x 4096), de
https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/8k/<nome>_8k.hdr
Grava assets/ceu/terra_<nome>.webp, 8192 x 800: u = azimute a partir do sol da foto, v = altura de +26,2 graus (em cima) a -8,9.
Cor = (luz / 2) ^ (1 / 2,2), opacidade = terra. O sky.gdshader põe a faixa na frente do céu, girada para o sol da cena.
"""
import os
import sys

import cv2
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "ceu")
W = np.array([0.0722, 0.7152, 0.2126], np.float32)
ALTO, BAIXO, LINHAS = 26.235, -8.92, 800
# nome: [luz média da terra na faixa (a grama do jogo ao sol fica perto de 0,17), quanto a serra pode ser mais escura que o céu, em pontos]
TERRA = {"kloofendal_48d_partly_cloudy": [0.15, 0.75], "je_gray_park": [0.17, 0.75], "alps_field": [0.16, 0.30], "rooitou_park": [0.20, 0.75], "autumn_hilly_field": [0.18, 0.6],
    "hilly_terrain_01": [0.15, 0.75], "green_point_park": [0.13, 0.75], "champagne_castle_1": [0.10, 0.75],
    "klippad_sunrise_1": [0.12, 0.75], "simons_town_rocks": [0.20, 0.6]}


def guiado(g, a, r, eps):
    """Filtro guiado: a máscara a segue as bordas da imagem g."""
    b = lambda x: cv2.boxFilter(x, -1, (r, r), borderType=cv2.BORDER_REPLICATE)
    mg, ma = b(g), b(a)
    k = (b(g * a) - mg * ma) / (b(g * g) - mg * mg + eps)
    return b(k) * g + b(ma - k * mg)


def recorte(im, y0, y1, lim):
    """1 onde há terra, 0 no céu."""
    faixa = im[y0:y1]
    lum = faixa @ W
    lg = np.log2(np.maximum(lum, 1e-4))
    h, w = lum.shape
    s = cv2.resize(faixa, (w // 4, h // 4), interpolation=cv2.INTER_AREA)
    ls = np.log2(np.maximum(s @ W, 1e-4))
    # céu de referência: a luz logo acima da faixa, borrada de lado, um pouco mais clara perto do horizonte
    ref = np.log2(np.maximum(np.median(im[y0 - 90:y0 + 1:6] @ W, axis=0), 1e-4)).astype(np.float32)
    ref = cv2.GaussianBlur(np.concatenate([ref, ref, ref])[None], (0, 0), 120)[0][w:2 * w][::4]
    azul = s[..., 0] / np.maximum(s[..., 1], 1e-4)
    el = ALTO - (np.arange(h // 4) + 0.5) / (h // 4) * (ALTO - BAIXO)
    ceu = (ls > ref - lim) & ((azul > 0.90) | ((ls > ref - 0.2) & (el[:, None] > 0.4)))
    m = np.where(ceu, cv2.GC_PR_BGD, cv2.GC_PR_FGD).astype(np.uint8)
    m[el < -1.5] = cv2.GC_FGD
    m[:3] = np.where(ceu[:3], cv2.GC_BGD, cv2.GC_PR_FGD)
    v = np.clip((np.log2(np.maximum(s, 1e-4)) - ref.mean() + 6.0) / 8.0 * 255.0, 0, 255).astype(np.uint8)
    cv2.grabCut(v, m, None, np.zeros((1, 65)), np.zeros((1, 65)), 4, cv2.GC_INIT_WITH_MASK)
    t = np.isin(m, (cv2.GC_FGD, cv2.GC_PR_FGD)).astype(np.uint8)
    # o céu encosta no alto da faixa: buraco solto dentro da mata continua céu só se for claro
    n, rot = cv2.connectedComponents(1 - t)
    livre = np.zeros(n, bool)
    livre[np.unique(rot[:3][t[:3] == 0])] = True
    t = np.where((t == 0) & ~livre[rot] & (ls < ref - 0.2), 1, t)
    # muro ou telhado claro no meio da paisagem não é céu
    n, rot, st, _ = cv2.connectedComponentsWithStats((1 - t).astype(np.uint8))
    casa = (st[:, cv2.CC_STAT_AREA] > 14) & (st[:, cv2.CC_STAT_TOP] > int(np.argmax(el < 5.0)))
    casa[0] = False
    t = np.where(casa[rot], 1, t)
    # ilha de "terra" solta no céu é nuvem escura
    n, rot, st, _ = cv2.connectedComponentsWithStats(t.astype(np.uint8))
    toca = np.zeros(n, bool)
    toca[np.unique(rot[-2:])] = True
    t = np.where((t == 1) & ~toca[rot], 0, t)
    a = cv2.resize(t.astype(np.float32), (w, h), interpolation=cv2.INTER_LINEAR)
    a = guiado(np.clip(lg, -6, 2), a, 25, 0.02)
    return np.clip((a - 0.18) / 0.64, 0.0, 1.0)


def faz(pasta, nome):
    im = cv2.imread(os.path.join(pasta, "cheio_%s.hdr" % nome), cv2.IMREAD_UNCHANGED).astype(np.float32)
    alt, larg = im.shape[:2]
    lum = im[:alt // 2] @ W
    p = cv2.GaussianBlur(np.minimum(lum, np.percentile(lum, 99.995)), (0, 0), 9.0)
    y, x = np.unravel_index(int(p.argmax()), p.shape)
    y0 = int(round((0.5 - ALTO / 180.0) * alt))
    y1 = y0 + LINHAS
    a = recorte(im, y0, y1, TERRA[nome][1])
    f = im[y0:y1]
    luz = (f @ W)[a > 0.97]
    f = f * (TERRA[nome][0] / float(np.minimum(luz, np.percentile(luz, 96)).mean()))
    # tira o céu que sobra na borda das copas: a cor vem da terra vizinha
    q = (a > 0.97).astype(np.float32)
    viz = cv2.GaussianBlur(f * q[..., None], (0, 0), 5.0) / np.maximum(cv2.GaussianBlur(q, (0, 0), 5.0), 1e-3)[..., None]
    f = np.where((a < 0.97)[..., None], np.minimum(f, viz * 1.25 + 0.002), f)
    # um pouco de nitidez: a lente da transmissão fecha mais que a da foto
    f = np.clip(f + 0.55 * (f - cv2.GaussianBlur(f, (0, 0), 1.3)), 0.0, 2.0)
    out = np.clip((f / 2.0) ** (1.0 / 2.2) * 255.0 + 0.5, 0, 255).astype(np.uint8)[..., ::-1]
    out = np.dstack([out, (a * 255.0 + 0.5).astype(np.uint8)])
    out = np.roll(out, -int(x), axis=1)
    destino = os.path.join(OUT, "terra_%s.webp" % nome)
    Image.fromarray(out, "RGBA").save(destino, quality=92, method=4)
    print("%s: sol a %.0f graus, %.1f MB, luz da terra %.2f" % (nome, 90 - 90.0 * y / (alt // 2), os.path.getsize(destino) / 1e6, float((f @ W)[a > 0.97].mean())), flush=True)


if __name__ == "__main__":
    for nome in (sys.argv[2:] or TERRA):
        faz(sys.argv[1], nome)
