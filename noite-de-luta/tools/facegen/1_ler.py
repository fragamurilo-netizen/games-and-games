"""Lê cada foto: marcos do rosto, recorte contra o fundo e regiões. Grava obra/ler/<id>.npz no quadro estendido.
Uso: 1_ler.py [id ...]. Sem ids, lê o que falta."""
import glob, os, sys
import cv2
import numpy as np
import torch
import transformers
transformers.logging.disable_progress_bar()
import mediapipe as mp
from mediapipe.tasks import python as mpt
from mediapipe.tasks.python import vision
from transformers import SegformerForSemanticSegmentation
from quadro import *

PX = 1024
torch.set_num_threads(int(os.environ.get("FIOS", "2")))


def fundo(img, pessoa):
    """O fundo liso do estúdio: um plano curvo. O alto da foto é sempre fundo; os ombros nus o recorte de rosto não conhece."""
    h, w = pessoa.shape
    y, x = np.mgrid[0:h, 0:w] / h
    A = np.stack([np.ones_like(x), x, y, x * x, y * y, x * y, x ** 3, y ** 3], -1)
    m = ~pessoa & (y < .52)
    B = None
    for volta in range(4):
        n = 4 if volta == 0 else (6 if volta == 1 else 8)
        c, *_ = np.linalg.lstsq(A[m][::7, :n], img[m][::7], rcond=None)
        B = A[..., :n] @ c
        m = ~pessoa & (np.abs(img - B).max(2) < (.07 if volta == 0 else .045)) & (y < (.75 if volta == 0 else 1))
    return B


def recorte(img, seg_pessoa, rosto):
    """Transparência da silhueta. O fundo é conhecido, então a mistura da borda sai da própria cor."""
    s = 512
    q = cv2.resize(img, (s, s), interpolation=cv2.INTER_AREA).astype(np.float64)
    p = cv2.resize(seg_pessoa.astype(np.float32), (s, s), interpolation=cv2.INTER_AREA)
    gordo = cv2.dilate((p > .3).astype(np.uint8), np.ones((25, 25))) > 0
    B = fundo(q, gordo)
    d = cv2.GaussianBlur(np.abs(q - B).max(2), (0, 0), .7)
    alto = np.zeros((s, s), bool)
    alto[:60] = True
    ruido = np.percentile(d[alto & ~gordo], 98)
    lim = max(.075, 2.5 * ruido)
    dentro = np.zeros((s, s), np.uint8)
    cv2.fillConvexPoly(dentro, cv2.convexHull(rosto.astype(np.int32)), 1)
    f = ((d > lim) | ((p > .5) & (d > .5 * lim)) | (cv2.erode(dentro, np.ones((9, 9))) > 0)).astype(np.uint8)
    f = cv2.morphologyEx(f, cv2.MORPH_OPEN, np.ones((3, 3)))
    n, r, st, _ = cv2.connectedComponentsWithStats(f)
    f = (r == (1 + st[1:, 4].argmax())).astype(np.uint8)
    # Reflexo claro da pele, da cor do fundo, cercado de figura: é figura.
    n, r, st, _ = cv2.connectedComponentsWithStats(1 - f, connectivity=4)
    for k in range(1, n):
        x, y, w, h, a = st[k]
        if (a < 90 and dentro[y:y + h, x:x + w].mean() > .5) or (y + h >= s and y > 330):
            f[r == k] = 1
    tri = np.full((s, s), .5)
    tri[cv2.erode(f, np.ones((5, 5)), borderValue=1) > 0] = 1
    tri[(cv2.dilate(f, np.ones((7, 7))) == 0) & (d < lim)] = 0
    tri[cv2.dilate(f, np.ones((45, 45))) == 0] = 0
    # A cor da figura continua para fora do miolo; na faixa da borda a foto é uma mistura dela com o fundo conhecido.
    m = (tri == 1).astype(np.float64)
    F, w = q * m[..., None], m.copy()
    for e in (2, 4, 9, 20):
        n_, d_ = cv2.GaussianBlur(q * m[..., None], (0, 0), e), cv2.GaussianBlur(m, (0, 0), e)
        k = (1 - w) * np.clip(d_ * 10, 0, 1)
        F += n_ / np.maximum(d_, 1e-5)[..., None] * k[..., None]
        w += k
    F /= np.maximum(w, 1e-4)[..., None]
    v = F - B
    a = ((q - B) * v).sum(2) / np.maximum((v * v).sum(2), 1e-3)
    # Fio mais escuro ou mais claro que o miolo também conta: usa a maior diferença por canal.
    a = np.maximum(a, (np.abs(q - B) / np.maximum(np.abs(v), .12)).min(2))
    a = np.clip((a - .05) / .88, 0, 1)
    a = np.where(tri == 1, 1, np.where(tri == 0, 0, a))
    F = np.clip((q - (1 - a)[..., None] * B) / np.maximum(a, .25)[..., None], 0, 1) * (a > .25)[..., None] + F * (a <= .25)[..., None]
    a = cv2.resize(a.astype(np.float32), (PX, PX), interpolation=cv2.INTER_CUBIC).clip(0, 1)
    F = cv2.resize(F.astype(np.float32), (PX, PX), interpolation=cv2.INTER_CUBIC).clip(0, 1)
    k = np.clip((a - .92) / .08, 0, 1)[..., None]      # no miolo vale a foto, sem suavizar
    return a, img * k + F * (1 - k), B


def aperta(lados, baixo):
    """Cabeça grande na foto deixa o quadro maior que ela. Ombro e peito se estreitam um pouco para caber; o rosto não muda."""
    x = np.arange(PX) + .5
    gx, gy = x.copy(), x.copy()
    meio = PX * .5

    def curva(d, de, ate):
        """De `de` em diante a foto estica por igual, com entrada suave, até caber `ate` no fim do quadro."""
        n = PX * (1.0 if de > meio else .5) - de
        k = (n + de - ate) / n / .85
        t = np.linspace(0, 1, 400)
        u = np.clip(t / .3, 0, 1)
        g = np.concatenate([[0], np.cumsum(1 - k * u * u * (3 - 2 * u))[:-1]]) / 400
        return np.where(d > de, de + n * np.interp((d - de) / n, t, g), d)
    for s, lim in ((-1, lados[0] + 3), (1, lados[1] - 3)):
        if (lim - meio) * s < meio:
            d = (x - meio) * s
            gx = np.where(d > 0, meio + s * curva(d, PX * .25, (lim - meio) * s), gx)
    if baixo - 3 < PX:
        gy = curva(x, PX * .715, baixo - 3)
    return gx, gy


def main():
    fotos = {os.path.basename(f)[:-4]: f for f in sorted(glob.glob(f"{OBRA}/img/*.png")) if ".tmp" not in f}
    ids = sys.argv[1:] or [i for i in fotos if not os.path.exists(f"{OBRA}/ler/{i}.npz")]
    det = vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(
        base_options=mpt.BaseOptions(model_asset_path="/opt/m/face_landmarker.task"), num_faces=1, output_face_blendshapes=True))
    net = SegformerForSemanticSegmentation.from_pretrained("jonathandinu/face-parsing", local_files_only=True).eval()
    M, S = np.array([.485, .456, .406], np.float32), np.array([.229, .224, .225], np.float32)
    for i in ids:
        im = cv2.cvtColor(cv2.imread(fotos[i]), cv2.COLOR_BGR2RGB)
        h, w = im.shape[:2]
        r = det.detect(mp.Image(image_format=mp.ImageFormat.SRGB, data=cv2.resize(im, (1024, 1024), interpolation=cv2.INTER_CUBIC)))
        if not r.face_landmarks:
            print(i, "SEM ROSTO", flush=True)
            continue
        p = np.array([[q.x * w, q.y * h, q.z * w] for q in r.face_landmarks[0]])
        q, A = alinha(p)
        k = PX / LADO
        T = np.array([[k, 0, -X0 * k], [0, k, -Y0 * k]])
        Ae = T[:, :2] @ A[:, :2]
        Ae = np.hstack([Ae, (T[:, :2] @ A[:, 2] + T[:, 2])[:, None]])
        inv = cv2.invertAffineTransform(Ae)
        gx, gy = aperta((Ae[0, 2], Ae[0, 0] * w + Ae[0, 2]), Ae[1, 1] * h + Ae[1, 2])
        mx, my = np.meshgrid(gx, gy)
        img = cv2.remap(im.astype(np.float32) / 255, (inv[0, 0] * mx + inv[0, 1] * my + inv[0, 2]).astype(np.float32) - .5,
                        (inv[1, 0] * mx + inv[1, 1] * my + inv[1, 2]).astype(np.float32) - .5, cv2.INTER_LANCZOS4, borderMode=cv2.BORDER_REPLICATE).clip(0, 1)
        x = cv2.resize(img, (512, 512), interpolation=cv2.INTER_AREA)
        with torch.inference_mode():
            y = net(torch.from_numpy(((x - M) / S).transpose(2, 0, 1))[None].float()).logits[0].softmax(0)
        y = np.stack([cv2.resize(c, (512, 512), interpolation=cv2.INTER_LINEAR) for c in y.numpy()])
        seg = y.argmax(0).astype(np.uint8)
        a, cor, B = recorte(img, y[0] < .5, sub(q[:, :2], 512 / LADO))
        np.savez_compressed(f"{OBRA}/ler/{i}.npz", p=q.astype(np.float32), seg=seg, cab=(y[CABELO] * 255).astype(np.uint8), A=A,
                            pano=(y[ROUPA] * 255).astype(np.uint8), bs=np.array([b.score for b in r.face_blendshapes[0]], np.float32))
        cv2.imwrite(f"{OBRA}/ler/{i}.png", cv2.cvtColor((np.dstack([cor, a]) * 255 + .5).astype(np.uint8), cv2.COLOR_RGBA2BGRA))
        print(i, flush=True)


main()
