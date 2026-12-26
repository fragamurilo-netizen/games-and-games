"""Passo 7: prepara os corpos gerados. Recorta o fundo, separa pele e roupa, mede cabeça, pescoço e articulações, e tira a cabeça.

O busto ganha um recorte ampliado, porque é o que o retrato quadrado mostra.

Grava obra/corpo/{id}.png (RGBA), {id}_b.png (busto), {id}_m.png (pele, calção, top) e fichas em obra/corpos_fichas.json.
Uso: 7_corpos.py [ids]
"""
import json
import os
import sys
import cv2
import mediapipe as mp
import numpy as np
import torch
from huggingface_hub import hf_hub_download
from mediapipe.tasks.python import BaseOptions, vision
from pymatting import estimate_alpha_cf, estimate_foreground_ml
import fontes
import malha

OBRA = fontes.OBRA
M = os.environ.get("MODELOS", "/opt/m")
SEG = vision.ImageSegmenter.create_from_options(vision.ImageSegmenterOptions(base_options=BaseOptions(f"{M}/selfie.tflite"), output_confidence_masks=True))
POSE = vision.PoseLandmarker.create_from_options(vision.PoseLandmarkerOptions(base_options=BaseOptions(f"{M}/pose_landmarker_heavy.task")))
ROSTO = vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(base_options=BaseOptions(f"{M}/face_landmarker.task")))
E = 1.0
BUSTO = (.70, .10, .48)   # meia largura, acima e abaixo do queixo, em alturas de cabeça


def mpim(bgr):
    return mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(bgr[..., ::-1]))


def guiado(g, p, r, eps=1e-3):
    b = lambda q: cv2.blur(q, (2 * r + 1, 2 * r + 1))
    mg, mp_ = b(g), b(p)
    a = (b(g * p) - mg * mp_) / (b(g * g) - mg * mg + eps)
    return b(a) * g + b(mp_ - a * mg)


def amplia(im, rede):
    x = torch.from_numpy(im[..., ::-1].astype(np.float32).copy() / 255).permute(2, 0, 1)[None]
    with torch.inference_mode(), torch.autocast("cpu", torch.bfloat16):
        y = rede(x)
    y = (y.float()[0].permute(1, 2, 0).numpy()[..., ::-1].clip(0, 1) * 255).astype(np.uint8)
    return y


def corpo(i, ficha, rede):
    im0 = cv2.imread(f"{OBRA}/corpos/{i}.png")
    H, W = im0.shape[:2]
    p = POSE.detect(mpim(im0)).pose_landmarks
    if not p:
        return None
    P = np.array([(q.x * W, q.y * H, q.visibility) for q in p[0]])
    # Rosto pequeno: detecta num recorte ampliado.
    cx, cy = P[0, :2]
    lado = np.hypot(*(P[11, :2] - P[12, :2])) * .95
    x0, y0 = int(max(0, cx - lado / 2)), int(max(0, cy - lado / 2))
    rec = im0[y0:y0 + int(lado), x0:x0 + int(lado)]
    r4 = cv2.resize(rec, None, fx=4, fy=4, interpolation=cv2.INTER_CUBIC)
    f = ROSTO.detect(mpim(r4)).face_landmarks
    if not f:
        return None
    F = np.array([(q.x * r4.shape[1] / 4 + x0, q.y * r4.shape[0] / 4 + y0) for q in f[0]])
    ipd = np.hypot(*(F[468] - F[473]))
    olhos = (F[468] + F[473]) / 2
    # Escala pela altura do rosto e pela distância dos olhos: um só dos dois erra com rosto virado.
    alto = np.hypot(*(F[152] - olhos))
    un = .5 * (ipd / malha.DIPU) + .5 * (alto / .378)
    conf = np.stack([m.numpy_view().reshape(m.height, m.width) for m in SEG.segment(mpim(im0)).confidence_masks], 2)
    conf = cv2.resize(conf, (W, H), interpolation=cv2.INTER_LINEAR)
    g = cv2.cvtColor(im0, cv2.COLOR_BGR2GRAY).astype(np.float32) / 255
    fundo = conf[..., 0]
    k = lambda n: cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * n + 1,) * 2)
    den, fo = (fundo < .12).astype(np.uint8), (fundo > .9).astype(np.uint8)
    tri = np.full((H, W), .5)
    tri[cv2.erode(den, k(9)) > 0] = 1
    tri[cv2.erode(fo, k(9)) > 0] = 0
    A = estimate_alpha_cf(im0.astype(np.float64) / 255, tri).astype(np.float32).clip(0, 1)
    A = np.clip((A - .08) / .84, 0, 1)
    n, rot, st, _ = cv2.connectedComponentsWithStats((A > .5).astype(np.uint8))
    maior = 1 + st[1:, 4].argmax()
    A *= cv2.dilate((rot == maior).astype(np.uint8), k(5)).astype(np.float32)
    B = estimate_foreground_ml(im0.astype(np.float64) / 255, A.astype(np.float64)).astype(np.float32).clip(0, 1)
    roupa = conf[..., 4] / np.maximum(conf[..., 1:].sum(2), 1e-3)
    roupa = np.clip((guiado(g, roupa.astype(np.float32), 10) - .5) * 5 + .5, 0, 1)
    pele = np.clip(1 - roupa, 0, 1) * A
    # Escala final e detalhe.
    w2, h2 = W, H
    G = (B * 255).astype(np.uint8)
    A2, R2 = (cv2.resize(q, (w2, h2), interpolation=cv2.INTER_CUBIC).clip(0, 1) for q in (A, roupa))
    P2, F2, un2 = P[:, :2] * E, F * E, un * E
    queixo = F2[152]
    # Pescoço: meia largura pouco abaixo do queixo e o eixo.
    def faixa(y):
        q = np.nonzero(A2[int(y)] > .5)[0]
        q = q[(q > queixo[0] - un2 * .45) & (q < queixo[0] + un2 * .45)]
        return (q.min(), q.max()) if len(q) else (queixo[0], queixo[0])
    a, b = faixa(queixo[1] + un2 * .055)
    c, d = faixa(queixo[1] + un2 * .11)
    quadril = (P2[23] + P2[24]) / 2
    linha = R2[:, int(quadril[0] - un2 * .12):int(quadril[0] + un2 * .12)].mean(1)
    # O cós é o começo do último trecho de tecido: na mulher, o primeiro é o top.
    ys = np.nonzero(linha > .5)[0]
    ys = ys[ys > P2[11, 1]]
    trechos = [t for t in np.split(ys, np.nonzero(np.diff(ys) > 5)[0] + 1) if len(t) > un2 * .1]
    cos = float(trechos[-1].min()) if trechos else float(quadril[1])
    inteiro = ficha["fem"] and (len(trechos) < 2 or cos < P2[11, 1] + un2 * .8)
    if inteiro:
        # Regata por dentro do calção: sem pele no meio, a divisa fica na bacia.
        cos = float(quadril[1] - un2 * .28)
    y = np.mgrid[0:h2, 0:w2][0].astype(np.float32)
    sem = np.clip((y - (queixo[1] - un2 * .07)) / (un2 * .05), 0, 1)
    A3 = A2 * sem
    folga_cos = 0 if inteiro else un2 * .1
    if trechos and len(trechos) > 1 and not inteiro:
        folga_cos = (cos - trechos[-2].max()) * .5
    top = R2 * (y < cos - folga_cos)
    calcao = R2 * (y >= cos - folga_cos)
    # A pele dentro da malha de roupa e a cor média do tórax.
    tx = (A3 > .95) & (R2 < .05) & (y > queixo[1] + un2 * .25) & (y < cos - un2 * .05)
    cor = np.median(G[tx], 0)[::-1] / 255
    cinza = cv2.cvtColor(G, cv2.COLOR_BGR2GRAY).astype(np.float32) / 255
    panos = [max(.05, float(np.median(cinza[q > .9]))) if (q > .9).sum() > 400 else .2 for q in (top * A3, calcao * A3)]
    out = np.dstack([G, (A3 * 255).astype(np.uint8)])
    os.makedirs(f"{OBRA}/corpo", exist_ok=True)
    bx = [int(round(v)) for v in (queixo[0] - BUSTO[0] * un2, queixo[1] - BUSTO[1] * un2, queixo[0] + BUSTO[0] * un2, queixo[1] + BUSTO[2] * un2)]
    folga = cv2.copyMakeBorder(G, h2, h2, w2, w2, cv2.BORDER_REPLICATE)[h2 + bx[1]:h2 + bx[3], w2 + bx[0]:w2 + bx[2]]
    # O ampliador exagera o contraste fino: metade dele, sobre a versão suave.
    e = 896 / folga.shape[1]
    suave = cv2.resize(folga, (896, int(round(folga.shape[0] * e))), interpolation=cv2.INTER_CUBIC)
    nitido = cv2.resize(amplia(cv2.GaussianBlur(folga, (0, 0), .6), rede), suave.shape[1::-1], interpolation=cv2.INTER_AREA)
    ab = cv2.copyMakeBorder(A3, h2, h2, w2, w2, cv2.BORDER_CONSTANT)[h2 + bx[1]:h2 + bx[3], w2 + bx[0]:w2 + bx[2]]
    ab = cv2.resize(ab, suave.shape[1::-1], interpolation=cv2.INTER_CUBIC).clip(0, 1)
    cv2.imwrite(f"{OBRA}/corpo/{i}_b.png", np.dstack([cv2.addWeighted(suave, .35, nitido, .65, 0), (ab * 255).astype(np.uint8)]))
    cv2.imwrite(f"{OBRA}/corpo/{i}.png", out)
    cv2.imwrite(f"{OBRA}/corpo/{i}_m.png", (np.dstack([top, calcao, (1 - R2) * A3]) * 255).astype(np.uint8))
    d2 = {k_: ficha[k_] for k_ in ("fem", "ms", "bf", "kg", "tom", "pose")}
    d2.update({"tam": [w2, h2], "busto": bx, "un": round(float(un2), 2), "queixo": [round(float(v), 1) for v in queixo], "pescoco": [round(float(v), 1) for v in (a, b, c, d)],
               "cos": round(cos, 1), "panos": [round(v, 3) for v in panos], "cor": [round(float(v), 4) for v in cor],
               "juntas": [[round(float(v), 1) for v in P2[q]] for q in (11, 12, 13, 14, 15, 16, 23, 24)]})
    return d2


def main():
    from spandrel import ModelLoader
    torch.set_num_threads(int(os.environ.get("NT", "4")))
    rede = ModelLoader().load_from_file(hf_hub_download("Phips/4xNomosWebPhoto_RealPLKSR", "4xNomosWebPhoto_RealPLKSR.safetensors")).model.eval()
    pedidos = {j["id"]: j for j in json.load(open(f"{OBRA}/corpos.json"))}
    arq = f"{OBRA}/corpos_fichas.json"
    fichas = json.load(open(arq)) if os.path.exists(arq) else {}
    ids = sys.argv[1].split(",") if len(sys.argv) > 1 else [i for i in pedidos if os.path.exists(f"{OBRA}/corpos/{i}.png") and i not in fichas]
    for i in ids:
        d = corpo(i, pedidos[i], rede)
        if d is None:
            print(i, "sem pose ou rosto")
            continue
        fichas[i] = d
        json.dump(fichas, open(arq, "w"), indent=0)
        print(i, d["un"], d["cor"], flush=True)


main()
