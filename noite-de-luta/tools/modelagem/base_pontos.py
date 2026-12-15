#!/usr/bin/env python3
"""Monta a base de treino do detector de pontos do jogo: imagem em tons de cinza, os 60 pontos
que o MediaPipe acha (professor) e os mesmos pontos vistos de frente.

Entrada: um parquet com imagens (por exemplo o LFW do Hugging Face) e/ou pastas de fotos.
Saída: um .npz fora do repositório. Nenhuma imagem entra no git ou no APK.

    /opt/mpvenv/bin/python -I tools/modelagem/base_pontos.py --parquet /opt/treino/lfw.parquet \
        [--pasta /tmp/fotos] --saida /opt/treino/base.npz
"""
import argparse
import io
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import medir  # noqa: E402

SIDE = 250


def frontal_reference(meshes3d):
    """Forma média de frente (478 x 3) pelos rostos com pouca rotação, alinhados por Procrustes."""
    ref = meshes3d[0]
    for _ in range(3):
        acc = []
        for m in meshes3d:
            acc.append(procrustes3(m, ref))
        ref = np.mean(acc, axis=0)
        ref = (ref - ref.mean(0)) / np.sqrt(((ref - ref.mean(0)) ** 2).sum(1).mean())
    return ref


def procrustes3(src, ref):
    """Alinha src a ref com rotação 3D e escala (sem reflexo). Devolve src alinhado."""
    a = src - src.mean(0)
    b = ref - ref.mean(0)
    sa = np.sqrt((a ** 2).sum(1).mean())
    a = a / sa
    u, s, vt = np.linalg.svd(a.T @ b)
    d = np.sign(np.linalg.det(u @ vt))
    D = np.diag([1, 1, d])
    r = u @ D @ vt
    out = a @ r
    k = (out * b).sum() / (out * out).sum()
    return out * k


def to_gray_square(rgb):
    from PIL import Image
    im = Image.fromarray(rgb)
    w, h = im.size
    k = SIDE / max(w, h)
    im = im.resize((max(1, round(w * k)), max(1, round(h * k))), Image.BILINEAR)
    canvas = Image.new("RGB", (SIDE, SIDE), (128, 128, 128))
    canvas.paste(im, ((SIDE - im.size[0]) // 2, (SIDE - im.size[1]) // 2))
    return np.asarray(canvas)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--parquet", action="append", default=[])
    ap.add_argument("--pasta", action="append", default=[])
    ap.add_argument("--saida", required=True)
    ap.add_argument("--limite", type=int, default=0)
    args = ap.parse_args()
    import mediapipe as mp
    from PIL import Image
    models = medir.load_models("/opt/mpmodels")
    sources = []
    for pq in args.parquet:
        import pyarrow.parquet as pqm
        t = pqm.read_table(pq)
        col = t.column("image").to_pylist()
        for row in col:
            sources.append(("bytes", row["bytes"]))
    for folder in args.pasta:
        for root, _, files in os.walk(folder):
            for fn in sorted(files):
                if fn.lower().endswith((".jpg", ".jpeg", ".png", ".webp")):
                    sources.append(("path", os.path.join(root, fn)))
    if args.limite:
        sources = sources[: args.limite]
    grays, pts2d, mesh3d, poses, origin = [], [], [], [], []
    for n, (kind, src) in enumerate(sources):
        try:
            im = Image.open(io.BytesIO(src) if kind == "bytes" else src)
            rgb = np.asarray(im.convert("RGB"))
        except Exception:
            continue
        if kind == "path":
            # Fotos grandes: recorta em volta do rosto principal antes de reduzir.
            image = mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(rgb))
            res = models["face"].detect(image)
            if not res.face_landmarks:
                continue
            h, w = rgb.shape[:2]
            for k, lm in enumerate(res.face_landmarks):
                xy = np.array([[p.x * w, p.y * h] for p in lm])
                cx, cy = xy.mean(0)
                size = (xy.max(0) - xy.min(0)).max() * 2.3
                x0, y0 = int(max(0, cx - size / 2)), int(max(0, cy - size / 2))
                crop = rgb[y0:int(min(h, cy + size / 2)), x0:int(min(w, cx + size / 2))]
                if min(crop.shape[:2]) < 90:
                    continue
                sq = to_gray_square(crop)
                _add(models, sq, grays, pts2d, mesh3d, poses, origin, "%s#%d" % (src, k))
        else:
            sq = rgb if rgb.shape[:2] == (SIDE, SIDE) else to_gray_square(rgb)
            _add(models, sq, grays, pts2d, mesh3d, poses, origin, "lfw#%d" % n)
        if n % 500 == 0:
            print("%d/%d fontes, %d rostos" % (n, len(sources), len(grays)), flush=True)
    medir.close(models)
    meshes = np.array(mesh3d, dtype=np.float32)
    frontal_idx = [i for i, p in enumerate(poses) if abs(p[0]) < 6 and abs(p[1]) < 8]
    ref = frontal_reference(meshes[frontal_idx[:400]])
    front = np.array([procrustes3(m, ref)[medir.POINTS, :2] * [1, -1] for m in meshes], dtype=np.float32)
    np.savez_compressed(args.saida, gray=np.array(grays, dtype=np.uint8), pts=np.array(pts2d, dtype=np.float32),
                        front=front, pose=np.array(poses, dtype=np.float32), ref=(ref[medir.POINTS] * [1, -1, -1]).astype(np.float32),
                        origin=np.array(origin))
    print("fim: %d rostos" % len(grays))


def _add(models, rgb, grays, pts2d, mesh3d, poses, origin, tag):
    mp = models["mp"]
    image = mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(rgb))
    res = models["face"].detect(image)
    if not res.face_landmarks:
        return
    h, w = rgb.shape[:2]
    best = None
    for k, lm in enumerate(res.face_landmarks):
        xy = np.array([[p.x * w, p.y * h, p.z * w] for p in lm])
        d = np.linalg.norm(xy[:, :2].mean(0) - [w / 2, h / 2])
        if best is None or d < best[0]:
            best = (d, k, xy)
    _, k, xy = best
    if (xy[:, 0].max() - xy[:, 0].min()) < 50:
        return
    yaw, pitch, roll = medir.euler(res.facial_transformation_matrixes[k]) if res.facial_transformation_matrixes else (0, 0, 0)
    gray = (0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]).astype(np.uint8)
    grays.append(gray)
    pts2d.append(xy[medir.POINTS, :2])
    # y para baixo na imagem: o 3D vira y para cima para o Procrustes não espelhar.
    m3 = xy.copy()
    m3[:, 1] *= -1
    m3[:, 2] *= -1
    mesh3d.append(m3)
    poses.append([yaw, pitch, roll])
    origin.append(tag)


if __name__ == "__main__":
    sys.exit(main())
