"""Passo 1, pessoas geradas: marca os pontos e recorta o fundo liso. Já nascem em 1024 px, não precisam de ampliação.

Lê obra/rostos/{id}.png e grava obra/hd como o passo 1 das bases antigas. Quem não tem um rosto de frente fica de fora.
"""
import glob
import os
import cv2
import mediapipe as mp
import numpy as np
from mediapipe.tasks.python import BaseOptions, vision
from pymatting import estimate_alpha_cf, estimate_foreground_ml
import fontes

OBRA, M = fontes.OBRA, os.environ.get("MODELOS", "/opt/m")
ROSTO = vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(
    base_options=BaseOptions(f"{M}/face_landmarker.task"), output_face_blendshapes=True))
SEG = vision.ImageSegmenter.create_from_options(vision.ImageSegmenterOptions(base_options=BaseOptions(f"{M}/selfie.tflite"), output_confidence_masks=True))


def main():
    os.makedirs(f"{OBRA}/hd", exist_ok=True)
    for f in sorted(glob.glob(f"{OBRA}/rostos/*.png")):
        i = os.path.basename(f)[:-4]
        if os.path.exists(f"{OBRA}/hd/{i}.npz"):
            continue
        im = cv2.imread(f)
        H, W = im.shape[:2]
        foto = mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(im[..., ::-1]))
        r = ROSTO.detect(foto)
        if not r.face_landmarks:
            print(i, "sem rosto")
            continue
        p = np.array([[q.x * W, q.y * H, q.z * W] for q in r.face_landmarks[0]], np.float32)
        b = np.array([q.score for q in r.face_blendshapes[0]], np.float32)
        # De lado ou inclinado demais deforma o molde.
        giro = abs(p[1, 0] - (p[234, 0] + p[454, 0]) / 2) / np.ptp(p[[234, 454], 0])
        if giro > .09 or p[152, 1] > H * .93:
            print(i, "fora de posição", round(float(giro), 3))
            continue
        fundo = SEG.segment(foto).confidence_masks[0].numpy_view().squeeze()
        # A matte fina sai em meia resolução: um quarto do tempo, mesma borda.
        meio = cv2.resize(im, (W // 2, H // 2), interpolation=cv2.INTER_AREA)
        fundo = cv2.resize(fundo, (W // 2, H // 2))
        k = lambda n: cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * n + 1,) * 2)
        tri = np.full(fundo.shape, .5)
        tri[cv2.erode((fundo < .14).astype(np.uint8), k(7)) > 0] = 1
        tri[cv2.erode((fundo > .84).astype(np.uint8), k(9)) > 0] = 0
        a = estimate_alpha_cf(meio / 255., tri)
        a = cv2.resize(np.clip((a - .06) / .88, 0, 1), (W, H), interpolation=cv2.INTER_CUBIC).clip(0, 1)
        # Tira o fundo claro da borda dos fios.
        g = estimate_foreground_ml(im / 255., a.astype(np.float64)).clip(0, 1)
        cv2.imwrite(f"{OBRA}/hd/{i}.png", (g * 255).astype(np.uint8))
        cv2.imwrite(f"{OBRA}/hd/{i}_a.png", (a * 255).astype(np.uint8))
        np.savez(f"{OBRA}/hd/{i}.npz", p=p, b=b)
        print(i, flush=True)


main()
