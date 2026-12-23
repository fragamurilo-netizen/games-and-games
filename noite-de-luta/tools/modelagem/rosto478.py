#!/usr/bin/env python3
"""Liga os 478 pontos do MediaPipe FaceLandmarker à malha da cabeça 3D.

  rosto478.py pontos  IMAGENS...           lê cada imagem e grava ao lado um .npz com os pontos crus
  rosto478.py malha   PASTA SAIDA.bin      acha onde cada ponto cai no molde (PASTA vem de tools/rosto478_dump.gd)
  rosto478.py atletas MALHA.bin SAIDA.bin NPZ...   junta os rostos medidos num arquivo compacto. Um .npz com
                                           `slugs` ("nome-do-atleta|fonte") e `p` traz vários; a fonte espn vale mais

O arquivo final só tem números: as fotos ficam fora do projeto. Precisa de mediapipe, numpy e opencv.
"""
import json, os, struct, sys
import numpy as np

MODEL = os.environ.get("FACE_LANDMARKER", "/opt/mpmodels/face_landmarker.task")
N = 468
FAR, FOV, SIZE = 11.0, 11.0, 700
WIDE, FINE = 64, 468
KW, KF = 16, 12
RW, RF = 1.15, 0.30
# Pontos firmes no osso: alinham a cabeça sem seguir sorriso, sobrancelha franzida ou queixo caído.
RIGID = [10, 338, 297, 332, 284, 251, 389, 356, 454, 323, 361, 127, 162, 21, 54, 103, 67, 109, 234, 93, 132, 168, 6, 197, 195,
         33, 133, 263, 362, 4, 1, 5, 151, 9, 8, 2, 98, 327]


def pontos(files):
    import cv2, mediapipe as mp
    from mediapipe.tasks.python import vision, BaseOptions
    det = vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(
        base_options=BaseOptions(model_asset_path=MODEL), output_facial_transformation_matrixes=True,
        output_face_blendshapes=True, min_face_detection_confidence=0.2))
    for f in files:
        a = cv2.imread(f, cv2.IMREAD_UNCHANGED)
        if a is None:
            print("sem imagem", f); continue
        if a.ndim == 3 and a.shape[2] == 4:
            al = a[..., 3:] / 255.0
            a = (a[..., :3] * al + 140 * (1 - al)).astype("uint8")
        a = cv2.cvtColor(a, cv2.COLOR_BGR2RGB)
        h, w = a.shape[:2]
        r = det.detect(mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(a)))
        if not r.face_landmarks:
            print("sem rosto", f); continue
        p = np.array([[l.x * w, l.y * h, l.z * w] for l in r.face_landmarks[0]], "f4")
        bs = np.array([b.score for b in r.face_blendshapes[0]], "f4")
        np.savez(os.path.splitext(f)[0] + ".npz", p=p, m=r.facial_transformation_matrixes[0], bs=bs)


def to_body(p):
    """Pontos da imagem (x para a direita, y para baixo, z para dentro) nos eixos do corpo (X frente, Y alto, Z lado)."""
    return np.stack([-p[:, 2], -p[:, 1], -p[:, 0]], 1)


def align(a, b, w=None, turn=True):
    """Escala, giro e posição que levam `a` até `b`."""
    w = np.ones(len(a)) if w is None else w
    w = w / w.sum()
    ca, cb = (a * w[:, None]).sum(0), (b * w[:, None]).sum(0)
    x, y = a - ca, b - cb
    r = np.eye(3)
    if turn:
        u, _, vt = np.linalg.svd((x * w[:, None]).T @ y)
        r = (u @ np.diag([1, 1, np.sign(np.linalg.det(u @ vt))]) @ vt).T
    x = x @ r.T
    s = (w[:, None] * x * y).sum() / (w[:, None] * x * x).sum()
    return lambda q: ((q - ca) @ r.T) * s + cb


def rigid_w():
    w = np.zeros(N)
    w[RIGID] = 1
    return w


def bary(p, a, b, c):
    v0, v1, v2 = b - a, c - a, p - a
    d00, d01, d11 = (v0 * v0).sum(-1), (v0 * v1).sum(-1), (v1 * v1).sum(-1)
    d20, d21 = (v2 * v0).sum(-1), (v2 * v1).sum(-1)
    den = np.where(np.abs(d00 * d11 - d01 * d01) < 1e-14, 1e-14, d00 * d11 - d01 * d01)
    v, w = (d11 * d20 - d01 * d21) / den, (d00 * d21 - d01 * d20) / den
    return np.stack([1 - v - w, v, w], -1)


def nearest(q, pos, tris):
    a, b, c = pos[tris[:, 0]], pos[tris[:, 1]], pos[tris[:, 2]]
    k = np.clip(bary(q[None], a, b, c), 0, 1)
    k /= k.sum(1, keepdims=True)
    at = a * k[:, :1] + b * k[:, 1:2] + c * k[:, 2:]
    i = ((at - q) ** 2).sum(1).argmin()
    return tris[i], k[i]


def malha(folder, out):
    pos = np.fromfile(folder + "/molde.bin", "f4").reshape(-1, 3)
    tris = np.fromfile(folder + "/tris.bin", "i4").reshape(-1, 3)
    heads = []
    for i in range(99):
        f = "%s/%02d" % (folder, i)
        if os.path.exists(f + ".npz"):
            heads.append((np.load(f + ".npz")["p"][:N], np.fromfile(f + ".bin", "f4").reshape(-1, 3), np.fromfile(f + ".cam", "f4")))
    k = SIZE * 0.5 / np.tan(np.radians(FOV) / 2)
    sums, hits = np.zeros((N, 3)), np.zeros(N)
    for p, m, aim in heads:
        dep = aim[0] + FAR - m[:, 0]
        s = np.stack([SIZE / 2 - (m[:, 2] - aim[2]) / dep * k, SIZE / 2 - (m[:, 1] - aim[1]) / dep * k], 1)
        a, b, c = s[tris[:, 0]], s[tris[:, 1]], s[tris[:, 2]]
        depth = m[tris, 0].mean(1)
        for i in range(N):
            w = bary(p[i, :2][None], a, b, c)
            ok = np.where((w > -1e-3).all(1) & (depth > aim[0] - 1.0))[0]
            if len(ok):
                t = ok[depth[ok].argmax()]
                sums[i] += (pos[tris[t]] * w[t][:, None]).sum(0); hits[i] += 1
            else:
                near = np.where(m[:, 0] > aim[0] - 0.75)[0]
                near = near[np.isin(near, tris)]
                j = near[((s[near] - p[i, :2]) ** 2).sum(1).argmin()]
                sums[i] += pos[j]; hits[i] += 1
    anchor = sums / hits[:, None]
    tri, wt = np.zeros((N, 3), "i4"), np.zeros((N, 3), "f4")
    for i in range(N):
        tri[i], wt[i] = nearest(anchor[i], pos, tris)
    on = lambda m: (m[tri] * wt[..., None]).sum(1)
    anchor = on(pos)
    # O leitor não acerta sempre o mesmo lugar da malha: o desvio médio de cada ponto sai dos rostos medidos.
    diff = []
    for p, m, aim in heads:
        q = on(m)
        unit = np.linalg.norm(q[234] - q[454]) / np.linalg.norm(anchor[234] - anchor[454])
        diff.append((align(to_body(p), q, rigid_w())(to_body(p)) - q) / unit)
    diff = np.array(diff)
    bias = diff.mean(0)
    print("desvio médio %.4f dm, variação %.4f dm em %d cabeças" % (np.abs(bias).mean(), diff.std(0).mean(), len(heads)))
    print("variação por eixo", diff.std(0).mean(0), "viés por eixo", np.abs(bias).mean(0))
    # Pontos largos, bem espalhados, levam a cabeça toda; os finos acertam o detalhe.
    pick = [10]
    while len(pick) < WIDE:
        pick.append(int(np.min(((anchor[:, None] - anchor[pick][None]) ** 2).sum(2), 1).argmax()))
    pick = np.array(pick)
    verts = np.unique(tris)
    verts = verts[pos[verts, 1] > 5.6]

    def table(q, src, radius, count):
        d = np.sqrt(((q[:, None] - src[None]) ** 2).sum(2))
        i = d.argsort(1)[:, :count]
        t = np.clip(np.take_along_axis(d, i, 1) / radius, 0, 1)
        return i, (1 - t) ** 4 * (4 * t + 1)

    rows = []
    for q in (anchor, pos[verts]):
        rows += [table(q, anchor[pick], RW, KW), table(q, anchor, RF, KF)]
    with open(out, "wb") as f:
        f.write(b"CPM1" + struct.pack("<6i", N, len(verts), WIDE, KW, KF, 0))
        f.write(tri.astype("<i4").tobytes() + wt.astype("<f4").tobytes() + bias.astype("<f4").tobytes() + anchor.astype("<f4").tobytes())
        f.write(pick.astype("<i4").tobytes() + verts.astype("<i4").tobytes())
        for i, w in rows:
            f.write(i.astype("<i4").tobytes() + w.astype("<f4").tobytes())
    print("gravado", out, os.path.getsize(out), "bytes,", len(verts), "vértices")


def read_mesh(path):
    b = open(path, "rb").read()
    assert b[:4] == b"CPM1"
    at = 4 + 24 + N * 12 + N * 12
    bias = np.frombuffer(b, "<f4", N * 3, at).reshape(N, 3)
    anchor = np.frombuffer(b, "<f4", N * 3, at + N * 12).reshape(N, 3)
    return bias, anchor


def atletas(mesh, out, files, parts=72):
    bias, anchor = read_mesh(mesh)
    found = {}
    for f in files:
        z = np.load(f)
        if "slugs" not in z:
            found[os.path.splitext(os.path.basename(f))[0]] = z["p"][:N]
            continue
        for slug, p in sorted(zip(z["slugs"], z["p"]), key=lambda r: r[0].endswith("|espn")):
            found[str(slug).split("|")[0]] = p[:N]
    names, rows = [], []
    for name, p in sorted(found.items()):
        q = align(to_body(p), anchor + bias, rigid_w())(to_body(p)) - bias - anchor
        names.append(name); rows.append(q.ravel())
    rows = np.array(rows)
    mean = rows.mean(0)
    u, s, vt = np.linalg.svd(rows - mean, full_matrices=False)
    k = min(parts, len(names))
    code = u[:, :k] * s[:k]
    span = np.abs(code).max(0) + 1e-9
    top = np.abs(vt[:k]).max(1, keepdims=True) + 1e-9
    cq, vq = np.round(code / span * 127).astype("i1"), np.round(vt[:k] / top * 32767).astype("<i2")
    back = mean + (cq / 127.0 * span) @ (vq / 32767.0 * top)
    print("%d rostos, erro da compactação %.4f dm (médio), %.4f (maior)" % (len(names), np.abs(back - rows).mean(), np.abs(back - rows).max()))
    head = json.dumps(names, separators=(",", ":")).encode()
    with open(out, "wb") as f:
        f.write(b"CPR1" + struct.pack("<4i", N, len(names), k, len(head)) + head + b" " * (-len(head) % 4))
        f.write(mean.astype("<f4").tobytes() + (span / 127.0).astype("<f4").tobytes() + (top[:, 0] / 32767.0).astype("<f4").tobytes())
        f.write(vq.tobytes() + cq.tobytes())
    print("gravado", out, os.path.getsize(out), "bytes")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 2 else ""
    if cmd == "pontos":
        pontos(sys.argv[2:])
    elif cmd == "malha":
        malha(sys.argv[2], sys.argv[3])
    elif cmd == "atletas":
        atletas(sys.argv[2], sys.argv[3], sys.argv[4:])
    else:
        sys.exit(__doc__)
