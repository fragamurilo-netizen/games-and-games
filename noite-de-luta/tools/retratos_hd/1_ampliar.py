"""Passo 1: cada base de 418 px vira um retrato de 1024 px.

O rosto passa pelo GFPGAN (textura de pele, íris e pelos), o resto da cabeça
pelo RealPLKSR. A cor vem sempre da base original. Uso: 1_ampliar.py [resto módulo]
"""
import os
import sys
import cv2
import numpy as np
import torch
import mediapipe as mp
from mediapipe.tasks import python as mpt
from mediapipe.tasks.python import vision
from huggingface_hub import hf_hub_download
from spandrel import ModelLoader
import fontes

LADO = 1024
FUNDO = 0.45
Q = LADO / fontes.LADO


def marcador():
    o = vision.FaceLandmarkerOptions(
        base_options=mpt.BaseOptions(model_asset_path=os.environ.get("MARCOS", "/opt/m/face_landmarker.task")),
        output_face_blendshapes=True, min_face_detection_confidence=0.2)
    return vision.FaceLandmarker.create_from_options(o)


def marcos(det, bgr):
    im = mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(bgr[..., ::-1]))
    r = det.detect(im)
    if not r.face_landmarks:
        return None, None
    h, w = bgr.shape[:2]
    p = np.array([[q.x * w, q.y * h, q.z * w] for q in r.face_landmarks[0]], np.float32)
    return p, np.array([b.score for b in r.face_blendshapes[0]], np.float32)


def tensor(t):
    return torch.from_numpy(t[..., ::-1].copy()).permute(2, 0, 1)[None]


def imagem(y):
    return y[0].float().clamp(0, 1).permute(1, 2, 0).numpy()[..., ::-1].copy()


def borra(x, s):
    return cv2.GaussianBlur(x, (0, 0), s)


def main():
    resto, modulo = (int(sys.argv[1]), int(sys.argv[2])) if len(sys.argv) > 2 else (0, 1)
    torch.set_num_threads(max(1, 4 // modulo))
    rosto = ModelLoader().load_from_file(hf_hub_download("gmk123/GFPGAN", "GFPGANv1.4.pth")).eval()
    fios = ModelLoader().load_from_file(hf_hub_download(
        "Phips/4xNomosWebPhoto_RealPLKSR", "4xNomosWebPhoto_RealPLKSR.safetensors")).eval()
    det = marcador()
    saida = os.path.join(fontes.OBRA, "hd")
    os.makedirs(saida, exist_ok=True)
    for i in range(resto, fontes.N, modulo):
        if os.path.exists(f"{saida}/{i:03d}.npz"):
            continue
        f = fontes.recorte(i)
        a = f[..., 3]
        t = f[..., :3] * a[..., None] + FUNDO * (1 - a[..., None])
        grande = cv2.resize(t, (LADO, LADO), interpolation=cv2.INTER_CUBIC).clip(0, 1)
        p, _ = marcos(det, (grande * 255).astype(np.uint8))
        olho = p[[468, 473], :2].mean(0) / Q
        ipd = np.linalg.norm(p[473, :2] - p[468, :2]) / Q
        menor = cv2.resize(borra(t, 0.7), None, fx=0.6, fy=0.6, interpolation=cv2.INTER_AREA)
        # O alinhamento do FFHQ deixa as pupilas a 126 px numa foto de 512.
        s = 126.0 / ipd
        M = np.float32([[s, 0, 256 - s * olho[0]], [0, s, 241 - s * olho[1]]])
        corte = cv2.warpAffine(t, M, (512, 512), flags=cv2.INTER_CUBIC, borderValue=(FUNDO,) * 3).clip(0, 1)
        with torch.inference_mode():
            resto_hd = cv2.resize(imagem(fios(tensor(menor))), (LADO, LADO), interpolation=cv2.INTER_AREA)
            y = imagem(rosto(tensor(corte)))
        # Luz e cor largas da base. Matiz também nos detalhes, senão a rede
        # troca íris castanha por azul.
        L0 = cv2.cvtColor(corte.astype(np.float32), cv2.COLOR_BGR2LAB)
        L1 = cv2.cvtColor(y.astype(np.float32), cv2.COLOR_BGR2LAB)
        L1[..., 0] += borra(L0[..., 0], 14) - borra(L1[..., 0], 14)
        for c in (1, 2):
            L1[..., c] += borra(L0[..., c], 2.2) - borra(L1[..., c], 2.2)
        y = cv2.cvtColor(L1, cv2.COLOR_LAB2BGR).clip(0, 1)
        k = Q / s
        N = np.float32([[k, 0, (olho[0] - 256 / s) * Q], [0, k, (olho[1] - 241 / s) * Q]])
        face = cv2.warpAffine(y, N, (LADO, LADO), flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)
        m = np.zeros((512, 512), np.float32)
        m[26:486, 26:486] = 1
        m = cv2.warpAffine(borra(m, 9), N, (LADO, LADO))[..., None]
        hd = resto_hd * (1 - m) + face * m
        p, b = marcos(det, (hd * 255).clip(0, 255).astype(np.uint8))
        cv2.imwrite(f"{saida}/{i:03d}.png", (hd * 255).clip(0, 255).astype(np.uint8))
        alfa = cv2.resize(a, (LADO, LADO), interpolation=cv2.INTER_CUBIC).clip(0, 1)
        cv2.imwrite(f"{saida}/{i:03d}_a.png", (alfa * 255).astype(np.uint8))
        np.savez(f"{saida}/{i:03d}.npz", p=p, b=b)
        print(i, flush=True)


main()
