#!/usr/bin/env python3
"""Mede rosto, cabelo, barba e pele numa foto com o MediaPipe (Apache 2.0), fora do jogo.

Serve de professor: os pontos que ele acha treinam o detector que roda dentro do jogo
(treinar_pontos.py) e conferem as medidas do jogo nas fotos e nos retratos desenhados
(calibrar.py). Nada daqui vai para o APK.

Modelos (baixe uma vez para --modelos):
  face_landmarker.task, pose_landmarker_heavy.task, selfie_multiclass_256x256.tflite
  https://storage.googleapis.com/mediapipe-models/...

    /opt/mpvenv/bin/python tools/modelagem/medir.py FOTO.jpg [--modelos /opt/mpmodels] [--json]
"""
import argparse
import json
import math
import os
import sys

import numpy as np

# Os 60 pontos que o jogo procura. Índices da malha de 478 pontos do MediaPipe.
OVAL = [10, 297, 284, 389, 454, 361, 397, 379, 400, 152, 176, 150, 172, 132, 234, 162, 54, 67]
BROWS = [70, 63, 105, 66, 107, 336, 296, 334, 293, 300]
EYES = [33, 160, 158, 133, 153, 144, 362, 385, 387, 263, 373, 380, 468, 473]
NOSE = [168, 6, 4, 2, 64, 294, 98, 327]
MOUTH = [61, 291, 0, 13, 14, 17, 37, 267, 84, 314]
POINTS = OVAL + BROWS + EYES + NOSE + MOUTH
# Espelho de cada ponto (para virar a foto no treino).
MIRROR_MESH = {10: 10, 297: 67, 284: 54, 389: 162, 454: 234, 361: 132, 397: 172, 379: 150, 400: 176, 152: 152,
               70: 300, 63: 293, 105: 334, 66: 296, 107: 336, 33: 263, 160: 387, 158: 385, 133: 362, 153: 380,
               144: 373, 468: 473, 168: 168, 6: 6, 4: 4, 2: 2, 64: 294, 98: 327, 61: 291, 0: 0, 13: 13,
               14: 14, 17: 17, 37: 267, 84: 314}
for a, b in list(MIRROR_MESH.items()):
    MIRROR_MESH[b] = a
MIRROR = [POINTS.index(MIRROR_MESH[p]) for p in POINTS]
P = {m: i for i, m in enumerate(POINTS)}

SEG_CLASSES = ["fundo", "cabelo", "pele_corpo", "pele_rosto", "roupa", "outros"]


def load_models(folder):
    import mediapipe as mp
    from mediapipe.tasks import python as mpt
    from mediapipe.tasks.python import vision
    face = vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(
        base_options=mpt.BaseOptions(model_asset_path=os.path.join(folder, "face_landmarker.task")),
        num_faces=4, output_facial_transformation_matrixes=True, min_face_detection_confidence=0.5))
    seg = vision.ImageSegmenter.create_from_options(vision.ImageSegmenterOptions(
        base_options=mpt.BaseOptions(model_asset_path=os.path.join(folder, "selfie_multiclass_256x256.tflite")),
        output_category_mask=True))
    pose = None
    if os.path.exists(os.path.join(folder, "pose_landmarker_heavy.task")):
        pose = vision.PoseLandmarker.create_from_options(vision.PoseLandmarkerOptions(
            base_options=mpt.BaseOptions(model_asset_path=os.path.join(folder, "pose_landmarker_heavy.task")),
            num_poses=2, output_segmentation_masks=False))
    return {"mp": mp, "face": face, "seg": seg, "pose": pose}


def read_rgb(path):
    from PIL import Image, ImageOps
    im = Image.open(path)
    im = ImageOps.exif_transpose(im)
    if im.mode in ("RGBA", "LA", "P"):
        im = im.convert("RGBA")
        bg = Image.new("RGBA", im.size, (235, 235, 235, 255))
        bg.alpha_composite(im)
        im = bg
    return np.asarray(im.convert("RGB"))


def euler(matrix):
    """Guinada, arfagem e rolagem (graus) da matriz de pose do rosto."""
    r = np.asarray(matrix)[:3, :3]
    sy = math.hypot(r[0, 0], r[1, 0])
    pitch = math.degrees(math.atan2(r[2, 1], r[2, 2]))
    yaw = math.degrees(math.atan2(-r[2, 0], sy))
    roll = math.degrees(math.atan2(r[1, 0], r[0, 0]))
    return yaw, pitch, roll


def ratios(pts):
    """Proporções do rosto pelos 60 pontos (x, y em pixels), corrigindo a rolagem pela linha das pupilas.
    As mesmas contas estão em scripts/generation/photo_model.gd."""
    pts = np.asarray(pts, dtype=float)
    a, b = pts[P[468]], pts[P[473]]
    axis = (b - a) / max(1e-6, np.linalg.norm(b - a))
    if axis[0] < 0:
        axis = -axis
    down = np.array([-axis[1], axis[0]])
    if down[1] < 0:
        down = -down
    H = lambda i, j: abs(np.dot(pts[P[j]] - pts[P[i]], axis))
    V = lambda i, j: np.dot(pts[P[j]] - pts[P[i]], down)
    mid = lambda i, j: (pts[P[i]] + pts[P[j]]) * 0.5
    fw = H(234, 454)
    pupils = mid(468, 473)
    mouth = mid(61, 291)
    eye_l = H(33, 133)
    eye_r = H(362, 263)
    out = {
        "altura": V(10, 152) / fw,
        "temporas": H(162, 389) / fw,
        "testa": H(54, 284) / fw,
        "mandibula": H(172, 397) / fw,
        "queixo_largura": H(176, 400) / fw,
        "queixo": np.dot(pts[P[152]] - pts[P[17]], down) / fw,
        "olhos_dist": H(468, 473) / fw,
        "olhos_canto": H(133, 362) / fw,
        "olho": (eye_l + eye_r) * 0.5 / fw,
        "abertura": (V(160, 144) + V(158, 153) + V(385, 380) + V(387, 373)) * 0.25 / max(1e-6, (eye_l + eye_r) * 0.5),
        "inclinacao": (np.dot(pts[P[133]] - pts[P[33]], down) + np.dot(pts[P[362]] - pts[P[263]], down)) * 0.5 / fw,
        "nariz": H(64, 294) / fw,
        "narinas": H(98, 327) / fw,
        "nariz_altura": np.dot(pts[P[2]] - pupils, down) / fw,
        "boca": H(61, 291) / fw,
        "boca_altura": np.dot(mouth - pts[P[2]], down) / fw,
        "labio_sup": V(0, 13) / fw,
        "labio_inf": V(14, 17) / fw,
        "sobrancelha": np.dot(pupils - (mid(105, 334)), down) / fw,
        "sobrancelha_vao": H(107, 336) / fw,
        "testa_altura": np.dot(mid(105, 334) - pts[P[10]], down) / fw,
        "mandibula_baixa": H(150, 379) / fw,
    }
    return {k: float(v) for k, v in out.items()}


def measure(models, path):
    mp = models["mp"]
    rgb = read_rgb(path)
    h, w = rgb.shape[:2]
    image = mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(rgb))
    res = models["face"].detect(image)
    faces = []
    for k, lm in enumerate(res.face_landmarks):
        xy = np.array([[p.x * w, p.y * h] for p in lm])
        box = [float(xy[:, 0].min()), float(xy[:, 1].min()), float(xy[:, 0].max()), float(xy[:, 1].max())]
        yaw, pitch, roll = euler(res.facial_transformation_matrixes[k]) if res.facial_transformation_matrixes else (0, 0, 0)
        faces.append({"box": box, "area": (box[2] - box[0]) * (box[3] - box[1]), "yaw": yaw, "pitch": pitch, "roll": roll,
                      "pts": [[float(x), float(y)] for x, y in xy[POINTS]], "mesh": xy})
    faces.sort(key=lambda f: -f["area"])
    out = {"w": w, "h": h, "faces": len(faces)}
    if not faces:
        return out, rgb, None
    main = faces[0]
    out["dominante"] = len(faces) == 1 or main["area"] > 2.5 * faces[1]["area"]
    out.update({k: main[k] for k in ("box", "yaw", "pitch", "roll", "pts")})
    out["outros"] = [f["box"] for f in faces[1:]]
    out["ratios"] = ratios(main["pts"])
    seg = models["seg"].segment(image)
    mask = np.asarray(seg.category_mask.numpy_view()).copy()
    if mask.ndim == 3:
        mask = mask[:, :, 0]
    if mask.shape[:2] != (h, w):
        from PIL import Image
        mask = np.asarray(Image.fromarray(mask).resize((w, h), Image.NEAREST))
    out["cores"] = colors(rgb, mask, main["mesh"])
    return out, rgb, (mask, main["mesh"])


def colors(rgb, mask, mesh):
    """Medianas de pele (bochechas e testa), cabelo e da íris."""
    h, w = mask.shape[:2]
    def around(idx, radius, cls):
        vals = []
        for i in idx:
            cx, cy = mesh[i]
            x0, x1 = int(max(0, cx - radius)), int(min(w, cx + radius + 1))
            y0, y1 = int(max(0, cy - radius)), int(min(h, cy + radius + 1))
            sub = rgb[y0:y1, x0:x1].reshape(-1, 3)
            m = mask[y0:y1, x0:x1].reshape(-1)
            if cls is not None:
                sub = sub[np.isin(m, cls)]
            if len(sub):
                vals.append(sub)
        if not vals:
            return None
        allv = np.concatenate(vals)
        lum = allv.mean(axis=1)
        keep = allv[(lum > np.percentile(lum, 20)) & (lum < np.percentile(lum, 85))]
        return [int(v) for v in np.median(keep if len(keep) else allv, axis=0)]
    fw = np.linalg.norm(mesh[454] - mesh[234])
    out = {"pele": around([50, 280, 101, 330, 151], max(2, fw * 0.035), [3]),
           "iris": around([468, 473], max(1, fw * 0.012), None)}
    hair = rgb[mask == 1]
    if len(hair) > 50:
        lum = hair.mean(axis=1)
        keep = hair[(lum > np.percentile(lum, 15)) & (lum < np.percentile(lum, 90))]
        out["cabelo"] = [int(v) for v in np.median(keep, axis=0)]
    return out


def close(models):
    for k in ("face", "seg", "pose"):
        if models.get(k) is not None:
            models[k].close()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("fotos", nargs="+")
    ap.add_argument("--modelos", default="/opt/mpmodels")
    args = ap.parse_args()
    models = load_models(args.modelos)
    for path in args.fotos:
        out, _, _ = measure(models, path)
        out.pop("pts", None)
        print(path, json.dumps(out, ensure_ascii=False))
    close(models)


if __name__ == "__main__":
    sys.exit(main())
