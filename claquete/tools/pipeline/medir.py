#!/usr/bin/env python3
"""Mede traços de desenho nas fotos livres já baixadas, para o boneco ilustrado sair parecido com a pessoa.

  python3 tools/pipeline/medir.py medir [quantas] [processos]     foto -> build/fotos/medidas.json (retoma de onde parou; --tudo refaz)
  python3 tools/pipeline/medir.py fichas                          medidas -> data/fonte/medidos.json, que rostos.py junta à curadoria
  python3 tools/pipeline/medir.py resumo                          mostra a média e o desvio de cada medida

Só geometria e cor: contorno do rosto, olhos, sobrancelhas, nariz, boca, tom de pele, cor e tamanho do cabelo, barba e óculos.
Nada aqui identifica ninguém: quem é a pessoa vem do nome do arquivo na base. A unidade é a distância dos olhos ao queixo.
Precisa de: mediapipe, opencv, numpy, pillow e dos modelos em build/modelos (baixados na primeira vez).
"""
import json, os, sys, time, urllib.request
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
BRUTO = RAIZ / "build/fotos/bruto"
SAIDA = RAIZ / "build/fotos/medidas.json"
MODELOS = RAIZ / "build/modelos"
FONTE = "https://storage.googleapis.com/mediapipe-models/"
ARQ = {"face_landmarker.task": "face_landmarker/face_landmarker/float16/latest/", "selfie_multiclass_256x256.tflite": "image_segmenter/selfie_multiclass_256x256/float32/latest/"}
# pontos do modelo de 478 marcas: [lado esquerdo da imagem, lado direito]
OVAL = [[10, 10], [109, 338], [67, 297], [103, 332], [54, 284], [21, 251], [162, 389], [127, 356], [234, 454], [93, 323], [132, 361], [58, 288], [172, 397], [136, 365], [150, 379], [149, 378], [176, 400], [148, 377], [152, 152]]
SOBR = [[107, 336], [66, 296], [105, 334], [63, 293], [70, 300]]          # borda de cima, de dentro para fora
SOBR_B = [[55, 285], [65, 295], [52, 282], [53, 283], [46, 276]]          # borda de baixo
NIVEIS = [-0.45, -0.3, -0.15, 0.0, 0.16, 0.3, 0.45, 0.56, 0.68, 0.8, 0.9, 0.96]
LADO = 512                      # recorte normalizado
JAN = (-2.1, -1.95, 4.2)        # canto e lado do recorte, em unidades


def ferramentas():
    import mediapipe as mp
    from mediapipe.tasks import python as t
    from mediapipe.tasks.python import vision as v
    rosto = v.FaceLandmarker.create_from_options(v.FaceLandmarkerOptions(base_options=t.BaseOptions(model_asset_path=str(MODELOS / "face_landmarker.task")), num_faces=4,
                                                 output_face_blendshapes=True, output_facial_transformation_matrixes=True, min_face_detection_confidence=0.4))
    seg = v.ImageSegmenter.create_from_options(v.ImageSegmenterOptions(base_options=t.BaseOptions(model_asset_path=str(MODELOS / "selfie_multiclass_256x256.tflite")), output_category_mask=True, output_confidence_masks=False))
    return mp, rosto, seg


def par(P, ij):
    """Média dos dois lados, com x espelhado: devolve (|x|, y, z)."""
    a, b = P[ij[0]], P[ij[1]]
    return (b[0] - a[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2


def desenho(cab, lab, vale, un, np, cv2):
    """O desenho do cabelo: contorno suavizado e algumas mechas que seguem a direção real dos fios. Tudo em centésimos da unidade."""
    m = cab.astype(np.uint8)
    nc, rot, est, _ = cv2.connectedComponentsWithStats(m)
    maior = max([est[i, 4] for i in range(1, nc)] or [0])
    for i in range(1, nc):
        if est[i, 4] < maior * 0.05:
            m[rot == i] = 0
    m = cv2.morphologyEx(cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((9, 9))), cv2.MORPH_OPEN, np.ones((5, 5)))
    # Onde a foto corta o cabelo embaixo, afina cada mecha até a ponta em vez de deixar um corte reto.
    ult = [int(np.nonzero(vale[:, x])[0].max()) if vale[:, x].any() else 0 for x in range(LADO)]
    fundo = int(np.median([u for u in ult if u > 0] or [LADO - 1]))
    if fundo > (1.0 - JAN[1]) * un and m[max(0, fundo - 6):fundo + 1].any():
        alt = int(0.55 * un)
        for y in range(max(0, fundo - alt), LADO):
            t = min(1.0, (y - (fundo - alt)) / alt) ** 2
            l = m[y].copy()
            b = np.flatnonzero(np.diff(np.r_[0, l, 0]))
            m[y] = 0
            for a, z in zip(b[::2], b[1::2]):
                d = (z - a) / 2 * t
                if z - a - 2 * d > 1:
                    m[y, int(a + d):int(z - d)] = 1
    m = (cv2.GaussianBlur(m.astype(np.float32), (0, 0), 4.6) > 0.5).astype(np.uint8)
    borda = cv2.dilate(m, np.ones((7, 7))) & (~vale).astype(np.uint8)
    yb = np.nonzero(borda)[0]
    cobre = 0
    for g in range(-155, -24, 10):                                 # quanto do alto do crânio tem cabelo: chapéu, lenço e calva ficam de fora
        a = np.deg2rad(g)
        cobre += any(m[int((-0.24 + 0.72 * k * np.sin(a) - JAN[1]) * un), int((0.64 * k * np.cos(a) - JAN[0]) * un)] for k in (0.88, 1.0, 1.12, 1.24))
    fora = {"cortado": bool((yb < (-0.2 - JAN[1]) * un).sum() > 25), "cobre": round(cobre / 14, 2)}
    cs, hi = cv2.findContours(m, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
    linhas = []
    for i, c in enumerate(cs):
        if cv2.contourArea(c) < 0.02 * un * un:
            continue
        a = cv2.approxPolyDP(c, 2.3, True)[:, 0]
        linhas.append([int(hi[0][i][3] >= 0)] + [int(round(z)) for x, y in a for z in ((x / un + JAN[0]) * 100, (y / un + JAN[1]) * 100)])
    fora["linhas"] = linhas
    # mechas: segue a direção do fio a partir de sementes espalhadas; claras e escuras conforme a foto
    l = cv2.GaussianBlur(lab[:, :, 0], (0, 0), 1.2)
    gx, gy = cv2.Sobel(l, cv2.CV_32F, 1, 0, 3), cv2.Sobel(l, cv2.CV_32F, 0, 1, 3)
    j = [cv2.GaussianBlur(z, (0, 0), 3.5) for z in (gx * gx, gy * gy, gx * gy)]
    ang = 0.5 * np.arctan2(2 * j[2], j[0] - j[1]) + np.pi / 2
    dx, dy = np.cos(ang), np.sin(ang)
    base = cv2.GaussianBlur(lab[:, :, 0], (0, 0), 14)
    miolo = cv2.erode(m, np.ones((5, 5)))
    rng = np.random.default_rng(7)
    passo = int(max(13, np.sqrt(m.sum() / 46)))
    mechas = []
    for y0 in range(passo // 2, LADO, passo):
        for x0 in range(passo // 2, LADO, passo):
            x, y = x0 + rng.uniform(-0.4, 0.4) * passo, y0 + rng.uniform(-0.4, 0.4) * passo
            if not (0 <= int(x) < LADO and 0 <= int(y) < LADO) or not miolo[int(y), int(x)]:
                continue
            tom = float(np.clip((l[int(y), int(x)] - base[int(y), int(x)]) / 9.0, -1, 1))
            lado = []
            for s in (1, -1):
                px, py, vx, vy, pts = x, y, None, None, []
                for n in range(int(passo * 1.5)):
                    ax, ay = dx[int(py), int(px)], dy[int(py), int(px)]
                    if vx is None:
                        ax, ay = ax * s, ay * s
                    elif ax * vx + ay * vy < 0:
                        ax, ay = -ax, -ay
                    if vx is not None:
                        ax, ay = vx * 0.8 + ax * 0.2, vy * 0.8 + ay * 0.2
                    q = max(1e-6, float(np.hypot(ax, ay)))
                    vx, vy = ax / q, ay / q
                    px, py = px + vx, py + vy
                    if not (0 <= int(px) < LADO and 0 <= int(py) < LADO) or not m[int(py), int(px)]:
                        break
                    if n % 9 == 8:
                        pts.append((px, py))
                lado.append(pts)
            pts = lado[1][::-1] + [(x, y)] + lado[0]
            if len(pts) >= 3:
                if len(pts) > 5:
                    pts = [pts[int(round(i * (len(pts) - 1) / 4))] for i in range(5)]
                mechas.append([int(round(tom * 9))] + [int(round(z)) for a, b in pts for z in ((a / un + JAN[0]) * 100, (b / un + JAN[1]) * 100)])
    fora["mechas"] = mechas
    return fora


def medir_um(q):
    import cv2, numpy as np
    from PIL import Image, ImageOps
    g = medir_um.__dict__
    if "ap" not in g:
        g["ap"] = ferramentas()
    mp, rosto, seg = g["ap"]
    try:
        a = np.asarray(ImageOps.exif_transpose(Image.open(BRUTO / f"{q}.jpg")).convert("RGB"))
    except Exception:
        return q, {"erro": "ilegivel"}
    r = rosto.detect(mp.Image(image_format=mp.ImageFormat.SRGB, data=a.copy()))
    if not r.face_landmarks:
        return q, {"erro": "sem rosto"}
    H, W = a.shape[:2]
    tam = [max(p.x for p in f) - min(p.x for p in f) for f in r.face_landmarks]
    ordem = sorted(range(len(tam)), key=lambda i: -tam[i])
    if len(ordem) > 1 and tam[ordem[1]] > tam[ordem[0]] * 0.65:
        return q, {"erro": "mais de uma pessoa"}
    k = ordem[0]
    L = np.array([[p.x * W, p.y * H, p.z * W] for p in r.face_landmarks[k]])
    M = np.array(r.facial_transformation_matrixes[k])[:3, :3]
    M = M / np.linalg.norm(M, axis=0)
    ex = {c.category_name: c.score for c in r.face_blendshapes[k]}
    P = (L * [1, -1, -1]) @ M * [1, -1, -1]                        # de frente
    olhos = (P[33] + P[133] + P[263] + P[362]) / 4
    u = P[152][1] - olhos[1]
    if u * W / W < 28:
        return q, {"erro": "rosto pequeno"}
    P = (P - olhos) / u
    P[:, 0] -= (P[168][0] + P[6][0] + P[152][0] * 0.0) / 2 * 0.5
    d = {"giro": [round(float(np.degrees(np.arctan2(-M[2, 0], M[2, 2]))), 1), round(float(np.degrees(np.arcsin(np.clip(M[2, 1], -1, 1)))), 1)], "u": round(float(u), 1),
         "ex": {n: round(ex.get(n, 0.0), 2) for n in ("mouthSmileLeft", "mouthSmileRight", "jawOpen", "browInnerUp", "browOuterUpLeft", "browDownLeft", "eyeBlinkLeft", "eyeBlinkRight", "eyeSquintLeft", "eyeWideLeft", "mouthPucker", "mouthPressLeft")}}
    o = np.array([par(P, ij) for ij in OVAL])
    yy, xx = o[1:-1, 1], o[1:-1, 0]
    d["larg"] = [round(float(np.interp(y, yy, xx)), 4) for y in NIVEIS]
    ol = [par(P, ij) for ij in ([133, 362], [33, 263], [159, 386], [145, 374], [158, 385], [160, 387])]
    d["olho"] = {"dentro": ol[0][0], "fora": ol[1][0], "alto": (ol[2][1] + ol[4][1] + ol[5][1]) / 3, "baixo": ol[3][1], "giro": ol[0][1] - ol[1][1]}
    # dobra da pálpebra: distância do sulco à borda do olho
    pr = [par(P, ij) for ij in ([27, 257], [159, 386], [470, 475], [472, 477])]
    d["olho"]["dobra"] = pr[1][1] - pr[0][1]
    c, b = np.array([par(P, ij) for ij in SOBR]), np.array([par(P, ij) for ij in SOBR_B])
    m = (c + b) / 2
    d["sobr"] = {"x0": m[0][0], "x1": m[4][0], "y0": m[0][1], "ym": m[2][1], "y1": m[4][1], "topo": c[:, 1].min(), "esp": float(np.mean(b[:, 1] - c[:, 1]))}
    d["nariz"] = {"base": P[2][1], "asa": par(P, [48, 278])[0], "asa2": par(P, [64, 294])[0], "ponta": P[1][1], "fora": -(P[1][2] - par(P, [64, 294])[2]), "ponte": par(P, [193, 417])[0], "dorso": -(P[6][2] - par(P, [133, 362])[2])}
    d["boca"] = {"larg": par(P, [61, 291])[0], "y": (P[13][1] + P[14][1]) / 2, "canto": par(P, [61, 291])[1], "sup": P[13][1] - P[0][1], "inf": P[17][1] - P[14][1], "pico": P[0][1] - par(P, [37, 267])[1], "abre": P[14][1] - P[13][1]}
    d["lado"] = round(float((abs(P[234][0]) - abs(P[454][0])) / (abs(P[234][0]) + abs(P[454][0]))), 3)

    # Recorte alinhado (só gira no plano), com o rosto sempre no mesmo lugar e tamanho.
    e1, e2 = (L[33] + L[133]) / 2, (L[263] + L[362]) / 2
    ang = np.arctan2(e2[1] - e1[1], e2[0] - e1[0])
    ce = (e1 + e2)[:2] / 2
    esc = float(np.hypot(*(L[152][:2] - ce)))
    f = LADO / (JAN[2] * esc)
    co, si = np.cos(-ang) * f, np.sin(-ang) * f
    A = np.array([[co, -si, 0], [si, co, 0]])
    A[:, 2] = [-JAN[0] / JAN[2] * LADO - A[0, :2] @ ce, -JAN[1] / JAN[2] * LADO - A[1, :2] @ ce]
    rec = cv2.warpAffine(a, A, (LADO, LADO), flags=cv2.INTER_AREA if f < 1 else cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT, borderValue=(127, 127, 127))
    vale = cv2.warpAffine(np.full((H, W), 255, np.uint8), A, (LADO, LADO)) > 0
    cat = np.asarray(seg.segment(mp.Image(image_format=mp.ImageFormat.SRGB, data=rec.copy())).category_mask.numpy_view()).reshape(LADO, LADO)
    Q = (np.c_[L[:, :2], np.ones(len(L))] @ A.T)
    un = LADO / JAN[2]
    px = lambda x, y: (int((x - JAN[0]) * un), int((y - JAN[1]) * un))
    lab = cv2.cvtColor(rec.astype(np.float32) / 255.0, cv2.COLOR_RGB2LAB)
    Y, X = np.mgrid[:LADO, :LADO]
    Xu, Yu = X / un + JAN[0], Y / un + JAN[1]
    d["cinza"] = bool(np.abs(a.astype(np.int16)[:, :, 0] - a[:, :, 2]).mean() < 5 and np.abs(a.astype(np.int16)[:, :, 0] - a[:, :, 1]).mean() < 4)

    pele = np.zeros((LADO, LADO), np.uint8)
    cv2.fillConvexPoly(pele, cv2.convexHull(Q[[p for s in OVAL for p in s]].astype(np.int32)), 1)
    for pts in ([33, 160, 159, 158, 133, 153, 145, 144], [263, 387, 386, 385, 362, 380, 374, 373], [70, 63, 105, 66, 107, 55, 65, 52, 53, 46], [300, 293, 334, 296, 336, 285, 295, 282, 283, 276], [61, 37, 0, 267, 291, 405, 17, 181]):
        cv2.fillConvexPoly(pele, cv2.convexHull(Q[pts].astype(np.int32)), 0)
    alta = np.zeros_like(pele)
    cv2.fillConvexPoly(alta, cv2.convexHull(Q[[50, 101, 100, 47, 114, 217, 126, 142, 36, 205, 187, 123, 280, 330, 329, 277, 343, 437, 355, 371, 266, 425, 411, 352, 9, 8, 107, 336, 108, 337, 151]].astype(np.int32)), 1)
    boa = (pele > 0) & (alta > 0) & (cat == 3) & vale
    if boa.sum() < 200:
        boa = (pele > 0) & vale
    v = lab[boa]
    corte = np.percentile(v[:, 0], [40, 88])
    v = v[(v[:, 0] >= corte[0]) & (v[:, 0] <= corte[1])]
    d["pele"] = [round(float(z), 1) for z in np.median(v, 0)]
    # branco do olho: serve de referência da cor da luz
    br = np.zeros_like(pele)
    for pts in ([33, 160, 159, 158, 133, 153, 145, 144], [263, 387, 386, 385, 362, 380, 374, 373]):
        cv2.fillConvexPoly(br, cv2.convexHull(Q[pts].astype(np.int32)), 1)
    iris = np.zeros_like(pele)
    anel = np.zeros_like(pele)
    for c0, bd in ((468, (469, 470, 471, 472)), (473, (474, 475, 476, 477))):
        ri = float(np.mean([np.hypot(*(Q[c0] - Q[i])) for i in bd]))
        cc = tuple(int(z) for z in Q[c0])
        cv2.circle(iris, cc, max(2, int(ri * 1.15)), 1, -1)
        cv2.circle(anel, cc, max(2, int(ri * 0.86)), 1, -1)
        cv2.circle(anel, cc, max(1, int(ri * 0.42)), 0, -1)
        d["iris"] = round(ri / un, 4)
    bb = (br > 0) & (iris == 0)
    if bb.sum() > 12:
        w = lab[bb]
        w = w[w[:, 0] >= np.percentile(w[:, 0], 60)]
        d["branco"] = [round(float(z), 1) for z in np.median(w, 0)]
    ii = (anel > 0) & (br > 0)
    if ii.sum() > 10:
        w = lab[ii]
        w = w[w[:, 0] <= np.percentile(w[:, 0], 85)]
        d["iris_cor"] = [round(float(z), 1) for z in np.median(w, 0)]

    # Cabelo: onde começa, até onde desce, quanto abre, de que cor é.
    cab = (cat == 1) & vale
    cab[(pele > 0) & (Yu > 0.25)] = False
    n = max(1, int(cab.sum()))
    d["cab"] = {"area": round(n / un / un, 3)}
    if n > 250:
        w = lab[cab]
        p5 = np.percentile(w[:, 0], [15, 50, 85])
        meio = w[(w[:, 0] >= p5[0]) & (w[:, 0] <= p5[2])]
        d["cab"].update({"cor": [round(float(z), 1) for z in np.median(meio, 0)], "claro": [round(float(z), 1) for z in np.median(w[w[:, 0] >= p5[2]], 0)], "escuro": round(float(p5[0]), 1)})
        col = lambda x0, x1: cab & (Xu >= x0) & (Xu < x1)
        topo = [np.percentile(Yu[c_], 2) if (c_ := col(x0, x0 + 0.2)).sum() > 8 else 9 for x0 in np.arange(-0.7, 0.7, 0.2)]
        d["cab"]["topo"] = [round(float(t_), 2) for t_ in topo]
        franja = []
        for x0 in np.arange(-0.6, 0.6, 0.15):                       # onde o cabelo termina na testa
            c_ = col(x0, x0 + 0.15) & (Yu < 0.1)
            franja.append(round(float(np.percentile(Yu[c_], 97)), 2) if c_.sum() > 8 else 9)
        d["cab"]["franja"] = franja
        d["cab"]["lados"] = [[round(float((cab & (np.abs(Yu - y) < 0.07) & (Xu * s > 0)).sum() / (0.14 * un * un)), 3) for s in (-1, 1)] for y in (-0.7, -0.3, 0.1, 0.5, 0.9, 1.3, 1.7, 2.0)]
        d["cab"]["abre"] = [round(float(np.percentile(np.abs(Xu[(cab & (np.abs(Yu - y) < 0.1))]), 96)), 2) if (cab & (np.abs(Yu - y) < 0.1)).sum() > 10 else 0 for y in (-0.7, -0.3, 0.1, 0.5, 0.9, 1.3, 1.7)]
        bx = [Yu[cab & (Xu * s > 0.45)] for s in (-1, 1)]
        d["cab"]["fim"] = [round(float(np.percentile(z, 97)), 2) if len(z) > 60 else -1 for z in bx]
        # textura: fio liso tem direção vizinha parecida; cacho e crespo não
        gx, gy = cv2.Sobel(lab[:, :, 0], cv2.CV_32F, 1, 0, 3), cv2.Sobel(lab[:, :, 0], cv2.CV_32F, 0, 1, 3)
        J = [cv2.GaussianBlur(z, (0, 0), 5) for z in (gx * gx, gy * gy, gx * gy)]
        coe = np.sqrt((J[0] - J[1]) ** 2 + 4 * J[2] ** 2) / (J[0] + J[1] + 1e-3)
        miolo = cv2.erode(cab.astype(np.uint8), np.ones((9, 9))) > 0
        if miolo.sum() > 150:
            d["cab"]["liso"] = round(float(coe[miolo].mean()), 3)
            d["cab"]["fio"] = round(float(np.sqrt(J[0] + J[1])[miolo].mean()), 2)
        d["cab"].update(desenho(cab, lab, vale, un, np, cv2))

    # Barba: escuro e áspero no queixo, no buço e na lateral, comparado com a bochecha.
    zona = lambda pts: cv2.fillConvexPoly(np.zeros_like(pele), cv2.convexHull(Q[pts].astype(np.int32)), 1) > 0
    boch = zona([50, 101, 36, 205, 187, 123]) | zona([280, 330, 266, 425, 411, 352])
    zs = {"buco": zona([164, 167, 165, 92, 322, 391, 393, 0]), "queixo": zona([18, 200, 199, 175, 208, 428, 83, 313]), "lado": zona([172, 136, 150, 210, 212, 214]) | zona([397, 365, 379, 430, 432, 434]), "costeleta": zona([93, 132, 177, 147]) | zona([323, 361, 401, 376])}
    ref = lab[boch & vale]
    lap = np.abs(cv2.Laplacian(cv2.GaussianBlur(lab[:, :, 0], (0, 0), 1.0), cv2.CV_32F))
    if len(ref) > 40:
        rl = float(np.median(ref[:, 0])); ra = float(np.median(ref[:, 1])); rt = float(lap[boch & vale].mean())
        d["barba"] = {k_: [round(rl - float(np.median(lab[z_ & vale][:, 0])), 1), round(ra - float(np.median(lab[z_ & vale][:, 1])), 1), round(float(lap[z_ & vale].mean()) / (rt + 0.05), 2), round(float((cat[z_] == 1).mean()), 2)] for k_, z_ in zs.items() if (z_ & vale).sum() > 25}
    # Óculos: acessório marcado perto dos olhos, ou haste escura cruzando o alto do nariz.
    ol_ = zona([70, 105, 107, 9, 336, 334, 300, 447, 348, 197, 119, 227])
    d["oculos"] = [round(float(np.isin(cat[ol_], (4, 5)).mean()), 3), 0]
    ponte = zona([168, 193, 417, 197])
    if ponte.sum() > 20:
        d["oculos"][1] = round(float(np.percentile(np.abs(cv2.Sobel(lab[:, :, 0], cv2.CV_32F, 0, 1, 3))[ponte], 95)), 1)
    arred = lambda z: {k_: (round(float(v_), 4) if isinstance(v_, (float, np.floating)) else v_) for k_, v_ in z.items()}
    for k_ in ("olho", "sobr", "nariz", "boca"):
        d[k_] = arred(d[k_])
    if os.environ.get("VER"):
        ver = rec.copy()
        cores = np.array([[0, 0, 0], [255, 60, 60], [60, 255, 60], [60, 60, 255], [255, 255, 60], [255, 60, 255]], np.uint8)
        ver = (ver * 0.6 + cores[np.minimum(cat, 5)] * 0.4).astype(np.uint8)
        for z in Q.astype(int):
            cv2.circle(ver, (int(z[0]), int(z[1])), 1, (255, 255, 255), -1)
        Image.fromarray(np.hstack([rec, ver])).save(f"{os.environ['VER']}/{q}.jpg")
    return q, d


def medir(quantas, proc, tudo):
    MODELOS.mkdir(parents=True, exist_ok=True)
    for n, c in ARQ.items():
        if not (MODELOS / n).exists():
            urllib.request.urlretrieve(FONTE + c + n, MODELOS / n)
    ja = json.loads(SAIDA.read_text()) if SAIDA.exists() and not tudo else {}
    fila = [p.stem for p in sorted(BRUTO.glob("Q*.jpg"), key=lambda p: p.stat().st_mtime) if p.stem not in ja][:quantas]
    t = time.time()
    with ProcessPoolExecutor(proc) as ex:
        for i, (q, d) in enumerate(ex.map(medir_um, fila, chunksize=4)):
            ja[q] = d
            if i % 200 == 199:
                SAIDA.write_text(json.dumps(ja, ensure_ascii=False, separators=(",", ":")))
                print(f"  {i + 1}/{len(fila)} ({time.time() - t:.0f}s)", flush=True)
    SAIDA.write_text(json.dumps(ja, ensure_ascii=False, separators=(",", ":")))
    print(f"== medidas: {len(ja)}, com erro {sum('erro' in v for v in ja.values())}, {time.time() - t:.0f}s")


def resumo():
    import statistics as st
    v = [x for x in json.loads(SAIDA.read_text()).values() if "erro" not in x]
    print(len(v), "rostos")
    for i, y in enumerate(NIVEIS):
        z = [x["larg"][i] for x in v]
        print(f"  largura em {y:+.2f}: {st.mean(z):.3f} ± {st.pstdev(z):.3f}")
    for g in ("olho", "sobr", "nariz", "boca"):
        for k in v[0][g]:
            z = [x[g][k] for x in v]
            print(f"  {g}.{k}: {st.mean(z):.4f} ± {st.pstdev(z):.4f}")


# ---------------------------------------------------------------- da medida para a ficha do motor de rostos

EXAGERO = 1.3          # desenho parecido é o que aumenta um pouco o que a pessoa tem de diferente da média
PALETA = ["f9e1d1", "f3cfb3", "e9ba96", "dba57b", "c68b5f", "ab7048", "8a5636", "6b4029", "4f2e1f", "3a2118"]


def plano(x):
    f = {f"l{i}": v for i, v in enumerate(x["larg"])}
    o, s, n, b = x["olho"], x["sobr"], x["nariz"], x["boca"]
    larg = o["fora"] - o["dentro"]
    f.update({"olho_tam": larg, "olho_abre": (o["baixo"] - o["alto"]) / larg, "olho_giro": o["giro"], "olho_dist": (o["fora"] + o["dentro"]) / 2, "palpebra": o["dobra"],
              "sob_alt": -s["ym"], "sob_arco": (s["y0"] + s["y1"]) / 2 - s["ym"], "sob_giro": s["y0"] - s["y1"], "sob_dist": -s["x0"], "sob_esp": s["esp"],
              "nariz_comp": n["base"], "nariz_larg": (n["asa"] + n["asa2"]) / 2, "nariz_ponta": n["fora"], "nariz_ponte": n["ponte"], "nariz_arreb": n["base"] - n["ponta"],
              "boca_alt": b["y"], "boca_larg": b["larg"], "labio_sup": b["sup"], "labio_inf": b["inf"], "labio_arco": b["pico"]})
    return f


def fichas():
    """medidas.json -> data/fonte/medidos.json: os ajustes de cada rosto, já sem o efeito do sorriso e do ângulo da foto."""
    import cv2, numpy as np
    gente = {str(g[0]): g for g in json.loads((RAIZ / "data/mundo/gente.json").read_text(encoding="utf-8"))}
    med = {q[1:]: x for q, x in json.loads(SAIDA.read_text()).items() if "erro" not in x and q[1:] in gente and abs(x["giro"][0]) <= 38}
    ids = list(med)
    F = [plano(med[q]) for q in ids]
    ks = list(F[0])
    A = np.array([[f[k] for k in ks] for f in F])
    S = np.array([[float(gente[q][3] == "F")] for q in ids])
    E = np.array([[(x["ex"]["mouthSmileLeft"] + x["ex"]["mouthSmileRight"]) / 2, x["ex"]["jawOpen"], x["ex"]["browInnerUp"], x["ex"]["browDownLeft"], x["ex"]["eyeSquintLeft"], abs(x["giro"][0]) / 30, x["giro"][1] / 15] for x in (med[q] for q in ids)])
    X = np.c_[np.ones(len(A)), S, E]
    B = np.linalg.solve(X.T @ X + np.diag([0, 0] + [1.5] * E.shape[1]), X.T @ A)
    C = A - E @ B[2:]
    media = {0.0: np.median(C[S[:, 0] == 0], 0), 1.0: np.median(C[S[:, 0] == 1], 0)}
    dp = np.array([np.std(np.concatenate([C[S[:, 0] == s][:, i] - media[s][i] for s in (0.0, 1.0)])) for i in range(len(ks))])
    print({k: round(float(d), 4) for k, d in zip(ks, dp)})
    lab = lambda h: cv2.cvtColor(np.float32([[[int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]]]), cv2.COLOR_RGB2LAB)[0, 0]
    # Tom de pele: a luz de cada foto engana, então aprende a corrigir com quem já tem o tom escrito à mão.
    mao = json.loads((RAIZ / "data/mundo/rostos.json").read_text(encoding="utf-8")) if (RAIZ / "data/mundo/rostos.json").exists() else {}
    def pistas(x):
        p, b, c = x["pele"], x.get("branco", [55, 8, 8]), x["cab"].get("cor", [30, 5, 8])
        return [1, p[0] / 100, p[1] / 30, p[2] / 30, (p[0] - b[0]) / 50, (p[0] / 100) ** 2, max(0, 60 - p[0]) / 30, c[0] / 100, float(np.hypot(p[1], p[2])) / 40]
    base = [q for q in ids if "pele" in mao.get(q, {}) and not med[q]["cinza"] and not mao[q].get("auto")]
    P, y = np.array([pistas(med[q]) for q in base]), np.array([mao[q]["pele"] for q in base])
    R = np.diag([0.0] + [0.12] * (P.shape[1] - 1))
    w = np.linalg.solve(P.T @ P + R, P.T @ y)
    dif = []
    for i in range(len(base)):
        m = np.arange(len(base)) != i
        dif.append(abs(P[i] @ np.linalg.solve(P[m].T @ P[m] + R, P[m].T @ y[m]) - y[i]))
    print(f"tom de pele: {len(base)} exemplos, erro médio {np.mean(dif):.3f}, pior {np.max(dif):.2f}")
    fora = {}
    for i, q in enumerate(ids):
        x, g = med[q], gente[q]
        s = S[i, 0]
        z = (C[i] - media[s]) / np.maximum(dp, 1e-5) / 2 * EXAGERO
        d = {k: round(float(np.clip(z[j], -1.7, 1.7)), 2) for j, k in enumerate(ks) if not k.startswith("l") or k.startswith("labio")}
        d["palpebra"] = round(float(np.clip(0.25 + d["palpebra"] * 0.4, -0.4, 1)), 2)
        d["sob_esp"] = round(d["sob_esp"] * 0.5, 2)
        n = len(NIVEIS)
        larg = media[s][:n] + (C[i][:n] - media[s][:n]) * EXAGERO
        d["contorno"] = [round(float(v) * 1.02, 3) for v in larg]
        d["vira"] = round(float(np.clip(x["giro"][0], -30, 30)), 1)
        d["ergue"] = round(float(np.clip(x["giro"][1], -12, 12)), 1)
        c = x["cab"]
        fr = [v for v in c.get("franja", [])[2:6] if v < 5]
        if fr:
            d["testa_alt"] = round(float(np.clip((-0.6 - np.median(fr)) / 0.09, -1.5, 1.5)), 2)
        if not x["cinza"]:
            d["pele"] = round(float(np.clip(np.array(pistas(x)) @ w, 0.02, 0.95)), 2)
            if "iris_cor" in x:
                L, a_, b_ = x["iris_cor"]
                d["olhos"] = "azul" if b_ < 1.5 and L > 16 else ("verde" if b_ < 7 and a_ < 4 and L > 20 else ("mel" if L > 27 else ("castanho" if L > 13 else "castanho_escuro")))
        d.update(cabelo(x, s, np))
        fora[q] = d
    (RAIZ / "data/fonte/medidos.json").write_text(json.dumps(fora, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print("==", len(fora), "fichas,", round((RAIZ / "data/fonte/medidos.json").stat().st_size / 1024), "KB")


def cabelo(x, fem, np):
    """Penteado mais próximo entre os do jogo (para o boneco pequeno e para outras idades), cor, barba, óculos e o desenho do cabelo da foto."""
    import cv2
    c = x["cab"]
    d = {}
    fim, area, liso = max(c.get("fim", [-1, -1])), c["area"], c.get("liso", 0.7)
    fr = [v for v in c.get("franja", [])[2:6] if v < 5]
    franja = bool(fr) and np.median(fr) > -0.42
    if fem:
        if area < 0.05: est = "raspado"
        elif fim < 0.45: est = "pixie" if liso > 0.5 else "cachos_curtos"
        elif fim < 1.05: est = ("chanel_franja" if franja else "chanel") if liso > 0.55 else "cachos_curtos"
        elif fim < 1.45: est = "medio" if liso > 0.55 else "crespo_medio"
        else: est = "franja_veu" if franja else ("longo_cachos" if liso < 0.55 else ("longo_ondas" if liso < 0.7 else "longo_lado"))
    else:
        if area < 0.06: est = "raspado"
        elif area < 0.32 and not fr: est = "calvo"
        elif area < 0.4: est = "militar"
        elif fim > 1.3: est = "longo_m"
        elif fim > 0.62: est = "medio_m"
        elif franja: est = "cesar"
        elif liso < 0.47: est = "cacheado_curto"
        else: est = "topete" if min(c.get("topo", [0])) < -1.12 else ("tras" if c.get("franja", [0] * 8)[3] < -0.62 else "social")
    d["cabelo"] = est
    if "cor" in c:
        L, a, b = c["cor"]
        cr = float(np.hypot(a, b))
        if x["cinza"]:
            d["cor"] = "preto" if L < 22 else ("castanho" if L < 45 else "loiro")
        elif L > 42 and cr < 10.5:
            d["branco"] = round(float(np.clip((L - 34) / 40, 0.3, 1.0)), 2)          # grisalho na foto: a cor de antes fica para a curadoria
        else:
            L2, k = min(82.0, L * 1.08 + 2), 1.12
            rgb = cv2.cvtColor(np.float32([[[L2, a * k, b * k]]]), cv2.COLOR_LAB2RGB)[0, 0]
            d["cor"] = "%02x%02x%02x" % tuple(int(np.clip(v, 0, 1) * 255) for v in rgb)
    b = x.get("barba", {})
    if not fem and len(b) == 4:
        esc = {k: v[0] + 6 * (v[2] - 1.6) for k, v in b.items()}
        bu, qu, la, co = esc["buco"], esc["queixo"], esc["lado"], esc["costeleta"]
        if bu > 24 and qu > 18 and la > 26: d["barba"] = "cheia"
        elif bu > 17 and qu > 12 and la > 18: d["barba"] = "curta"
        elif bu > 17 and qu > 12: d["barba"] = "cavanhaque"
        elif bu > 26: d["barba"] = "bigode"
        elif bu > 9 and la > 15: d["barba"] = "rala"
    if x["oculos"][1] > 100 or x["oculos"][0] > 0.3:
        d["oculos"] = "quadrado"
    if c.get("linhas") and not c.get("cortado") and area > 0.12 and c.get("cobre", 1) >= 0.78:
        d["linhas"], d["mechas"] = c["linhas"], c["mechas"]
    return d


if __name__ == "__main__":
    a = [x for x in sys.argv[1:] if not x.startswith("--")]
    if a[:1] == ["resumo"]:
        resumo()
    elif a[:1] == ["fichas"]:
        fichas()
    elif a[:1] == ["medir"]:
        medir(int(a[1]) if len(a) > 1 else 10 ** 6, int(a[2]) if len(a) > 2 else 3, "--tudo" in sys.argv)
    else:
        sys.exit(__doc__)
