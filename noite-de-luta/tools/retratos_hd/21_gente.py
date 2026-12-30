"""Banco de pessoas inteiras (4.22): mede e recorta cada foto da lista de 20_gente.py.

Uso: 21_gente.py medir PASTA_DAS_FOTOS OBRA
Grava OBRA/{id}.png (quadro oficial de 640 px, com recorte), {id}_m.png (pele, roupa e pelos) e {id}.json.
Foto sem rosto de frente, de boca aberta ou de olho fechado fica com o motivo em `fora`.

Uso: 21_gente.py conferir PASTA_DAS_FOTOS OBRA
Grava OBRA/_conferir.json: os pares parecidos demais (SFace e aparência geral) e as fotos em que corte, barba ou cor
não batem com o pedido. É só um apoio para quem olha as folhas: quem decide é o olho.

Uso: 21_gente.py empacotar OBRA [banco.json]
Junta em data/retratos quem está em gente_banco.json, na ordem do arquivo. A posição nele é o número da pessoa
nos saves: nome novo entra no fim e ninguém sai da lista. Quem não deve mais ser sorteado recebe "fora": true.
"""
import glob
import io
import json
import os
import sys
import cv2
import mediapipe as mp
import numpy as np
import torch
from PIL import Image
from mediapipe.tasks.python import BaseOptions, vision
from pymatting import estimate_alpha_cf, estimate_foreground_ml
from transformers import SegformerForSemanticSegmentation
import malha

AQUI = os.path.dirname(os.path.abspath(__file__))
M = os.environ.get("MODELOS", "/opt/m")
LADO, MASC, Q = 640, 160, 80
# Tamanho no APK. A medida sai sempre em LADO, para trocar este sem medir tudo de novo.
FINAL = int(os.environ.get("LADO_FINAL", 576))
TETO = 24 * 1024 * 1024
# Quadro da foto oficial na régua da cabeça média (1024): canto e lado.
QX, QY, QL = -61.44, -21.81, 1146.7
PELE = (1, 2, 8, 9, 17)
CABELO, ROUPA, CHAPEU = 13, 18, 14


def molde():
    ix = json.load(open(f"{AQUI}/../../data/retratos/rostos.json"))
    b = open(f"{AQUI}/../../data/retratos/molde.bin", "rb").read()
    a, n = ix["molde"]["canon"]
    c = np.frombuffer(b[a:a + n], np.float32).reshape(-1, 2)
    m = malha.Malha.__new__(malha.Malha)
    m.media, m.extra_media, m.fora, m.canon, m.n = c[:478], c[478:488], c[488:], c, len(c)
    return m


def extras(orelha, pele, p):
    """Topo, borda e lóbulo de cada orelha e a largura do pescoço em duas alturas, como em 2_marcos.py."""
    out, meio, L = [], p[malha.OVAL, 0].mean(), malha.LADO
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
        topo, base = y < y.min() + 0.12 * h, y > y.max() - 0.12 * h
        fora = np.percentile(x, 1.5 if lado < 0 else 98.5)
        out += [(x[topo].mean(), y.min()), (fora, y[np.abs(x - fora) < 5].mean()), (x[base].mean(), y.max())]
    for dy in (34, 78):
        yy = int(min(L - 2, p[152, 1] + dy))
        x = np.nonzero(pele[yy])[0]
        out += [(x.min(), yy), (x.max(), yy)] if len(x) > 60 else [(np.nan, np.nan)] * 2
    return np.array(out, np.float32)


def rede():
    net = SegformerForSemanticSegmentation.from_pretrained("jonathandinu/face-parsing").eval()
    md, dv = np.array([.485, .456, .406], np.float32), np.array([.229, .224, .225], np.float32)

    def f(img):
        x = cv2.resize(img, (512, 512), interpolation=cv2.INTER_AREA)[..., ::-1].astype(np.float32) / 255
        with torch.inference_mode():
            y = net(torch.from_numpy(((x - md) / dv).transpose(2, 0, 1))[None].float()).logits
            y = torch.nn.functional.interpolate(y, img.shape[:2], mode="bilinear")[0].softmax(0)
        return y.numpy()
    return f


def elipse(n):
    return cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * n + 1,) * 2)


def recorte(im, pessoa, cabelo):
    """Alfa e cor sem o fundo cinza. A borda da pele é estreita; a do cabelo tem mais folga."""
    H, W = im.shape[:2]
    meio = cv2.resize(im, (W // 2, H // 2), interpolation=cv2.INTER_AREA)
    q = cv2.resize(pessoa, (W // 2, H // 2))
    c = cv2.dilate((cv2.resize(cabelo, (W // 2, H // 2)) > .3).astype(np.uint8), elipse(9)) > 0
    tri = np.full(q.shape, .5)
    tri[cv2.erode((q > .86).astype(np.uint8), elipse(3)) > 0] = 1
    tri[(cv2.erode((q > .86).astype(np.uint8), elipse(8)) == 0) & c] = .5
    tri[(cv2.erode((q < .16).astype(np.uint8), elipse(4)) > 0) & ~c] = 0
    tri[cv2.erode((q < .16).astype(np.uint8), elipse(11)) > 0] = 0
    a = estimate_alpha_cf(meio / 255., tri, laplacian_kwargs={"epsilon": 1e-6})
    a = cv2.resize(np.clip((a - .05) / .90, 0, 1), (W, H), interpolation=cv2.INTER_CUBIC).clip(0, 1)
    return estimate_foreground_ml(im / 255., a.astype(np.float64)).clip(0, 1), a


def mede(im, rosto, selfie, parse, m):
    H, W = im.shape[:2]
    foto = mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(im[..., ::-1]))
    r = rosto.detect(foto)
    if not r.face_landmarks:
        return {"fora": "sem rosto"}, None, None
    p = np.array([[q.x * W, q.y * H, q.z * W] for q in r.face_landmarks[0]], np.float32)
    b = {c.category_name: c.score for c in r.face_blendshapes[0]}
    giro = (p[1, 0] - (p[234, 0] + p[454, 0]) / 2) / np.ptp(p[[234, 454], 0])
    boca = float(np.hypot(*(p[13] - p[14])[:2]) / np.hypot(*(p[61] - p[291])[:2]))
    d = {"giro": round(float(giro), 3), "boca": round(boca, 3), "piscar": round(max(b["eyeBlinkLeft"], b["eyeBlinkRight"]), 2),
         "riso": round((b["mouthSmileLeft"] + b["mouthSmileRight"]) / 2, 2)}
    if abs(giro) > .085:
        d["fora"] = "de lado"
    elif boca > .09:
        d["fora"] = "boca aberta"
    elif d["piscar"] > .62:
        d["fora"] = "olho fechado"
    q, A = malha.alinha(p)
    # A foto tem de cobrir o quadro embaixo e dos lados. Se falta pouco, a pessoa desce ou vai para o lado, como
    # acontece nas fotos oficiais; se falta mais, fica um pouco mais perto.
    cant = np.array([[0, 0], [W, H]], np.float32) @ A[:, :2].T + A[:, 2]
    s = selfie.segment(foto).confidence_masks
    s = np.stack([x.numpy_view().squeeze() for x in s])
    alto = [W / 2, np.nonzero((s[0] < .5).sum(1) > W * .03)[0].min(), 1]
    desce = float(np.clip(QY + QL + 2 - cant[1, 1], 0, 48))
    lado = float(np.clip(QX + QL + 2 - cant[1, 0], 0, 22) + np.clip(QX - 2 - cant[0, 0], -22, 0))
    A[:, 2] += (lado, desce)
    q[:, :2] += (lado, desce)
    cant += (lado, desce)
    topo = np.array([512.0, 190.0])
    # Black power e topete muito alto não cabem: a foto afasta um pouco, se ela cobre o quadro.
    z = max(.93 if A[1] @ alto < QY - 30 else 1.0, (QY + QL - topo[1]) / (cant[1, 1] - topo[1]), (topo[0] - QX) / (topo[0] - cant[0, 0]), (QX + QL - topo[0]) / (cant[1, 0] - topo[0]))
    if z > 1.22:
        d["fora"] = d.get("fora", "enquadramento")
    z = z * 1.002 if z != 1.0 else z
    A = np.hstack([A[:, :2] * z, (z * A[:, 2] + (1 - z) * topo)[:, None]]).astype(np.float32)
    q[:, :2] = q[:, :2] * z + (1 - z) * topo
    # Cabelo alto não encosta no topo do quadro: a pessoa desce o que falta, até um limite.
    folga = float(np.clip(QY + 34 - A[1] @ alto, 0, 64 - min(desce, 40)))
    if alto[1] < 5:
        # O cabelo já sai pelo topo da própria foto: a borda dela não pode aparecer dentro do quadro.
        folga = min(folga, max(0.0, QY - 2 - float(A[1] @ [W / 2, 0, 1])))
    A[1, 2] += folga
    q[:, 1] += folga
    d["perto"], d["desce"] = round(float(z), 3), round(desce + folga)
    y = parse(im)
    cab = np.maximum(y[CABELO], s[1] * (1 - y[list(PELE)].sum(0)))
    g, a = recorte(im, 1 - s[0], cab)
    L = malha.LADO
    leva = lambda x, B, n, i=cv2.INTER_AREA: cv2.warpAffine(x, B, (n, n), flags=cv2.INTER_LINEAR if i == cv2.INTER_AREA else i, borderMode=cv2.BORDER_REPLICATE)
    seg = leva(y.argmax(0).astype(np.uint8), A, L, cv2.INTER_NEAREST)
    pele_l = np.isin(seg, PELE) | (leva(s[2] + s[3], A, L) > .5)
    e = extras(np.isin(seg, (8, 9)), pele_l & (leva(a.astype(np.float32), A, L) > .5), q)
    vaz = np.isnan(e[:, 0])
    # Orelha ou pescoço escondido: vai para onde a cabeça média, posta nesta, os teria.
    if vaz.any():
        T, _ = cv2.estimateAffinePartial2D(m.media[malha.OVAL, :2], q[malha.OVAL, :2])
        e[vaz] = (m.extra_media @ T[:, :2].T + T[:, 2])[vaz]
    forma = m.forma(q, e)
    k = LADO / QL
    F = np.hstack([A[:, :2] * k, (k * (A[:, 2] - (QX, QY)))[:, None]]).astype(np.float32)
    esc = float(np.hypot(*F[0, :2]))
    pre = lambda x: cv2.GaussianBlur(x, (0, 0), .42 / esc) if esc < .8 else x
    cor = leva(pre((g * a[..., None]).astype(np.float32)), F, LADO, cv2.INTER_CUBIC)
    alfa = leva(pre(a.astype(np.float32)), F, LADO, cv2.INTER_CUBIC).clip(0, 1)
    cor = (cor / np.maximum(alfa, .004)[..., None]).clip(0, 1)
    # Fora do recorte a cor continua a da borda: o WebP e a redução não puxam cinza para dentro.
    cheio = leva(g.astype(np.float32), F, LADO, cv2.INTER_LINEAR)
    cor = np.where(alfa[..., None] > .02, cor, cheio)
    canal = lambda x: leva(cv2.GaussianBlur(x.astype(np.float32), (0, 0), 1.6), F, LADO).clip(0, 1)
    pele, roupa, pelos = canal(s[2] + s[3]), canal(np.maximum(s[4], y[ROUPA] * (1 - s[2]))), canal(cab)
    d["chapeu"] = round(float(canal(y[CHAPEU]).mean() * 100), 2)
    # Barba: pixel bem mais escuro que a pele no terço de baixo.
    pf = (forma - (QX, QY)) * k
    lab = cv2.cvtColor(cor.astype(np.float32), cv2.COLOR_BGR2LAB)
    boc = np.zeros((LADO, LADO), np.uint8)
    for lista in ((50, 101, 205, 187, 147, 123, 117), (280, 330, 425, 411, 376, 352, 346), (9, 107, 109, 10, 338, 336)):
        cv2.fillConvexPoly(boc, cv2.convexHull(pf[list(lista)].astype(np.int32)), 1)
    boc = (boc > 0) & (pelos < .15)
    ref = np.median(cor[boc], 0)
    lr = np.median(lab[boc, 0])
    baixo = np.zeros((LADO, LADO), np.uint8)
    cont = [234, 227, 205, 98, 2, 327, 425, 447, 454, 361, 397, 378, 152, 149, 172, 132]
    cv2.fillPoly(baixo, [pf[cont].astype(np.int32)], 1)
    labio = np.zeros_like(baixo)
    cv2.fillPoly(labio, [pf[[61, 40, 37, 0, 267, 270, 291, 321, 314, 17, 84, 91]].astype(np.int32)], 1)
    esq = np.clip((lr - 9 - lab[..., 0]) / 20, 0, 1) * cv2.GaussianBlur(baixo.astype(np.float32), (0, 0), 4) * (1 - cv2.GaussianBlur(labio.astype(np.float32), (0, 0), 2))
    d["barba_medida"] = round(float(esq[baixo > 0].mean()), 3)
    fios = pelos > .8
    d["fio"] = [round(float(x), 4) for x in (np.median(cor[fios], 0) if fios.sum() > 900 else ref * .3)[::-1]]
    d["cabelo_area"] = round(float((pelos * alfa).mean()), 4)
    d["tom"] = [round(float(x), 4) for x in ref[::-1]]
    d["roupa"] = round(float((roupa * alfa).mean()), 4)
    mascara = np.dstack([np.maximum(pelos, esq), roupa, pele])
    im_a = np.dstack([cor, alfa])
    d["forma"] = np.round(forma * 16).astype(int).ravel().tolist()
    # Rosto para comparar duas pessoas: cinco pontos da foto original.
    d["cinco"] = [[float(v) for v in (p[468:473, :2].mean(0) if i == 0 else p[473:478, :2].mean(0) if i == 1 else p[i, :2])] for i in (0, 1, 1, 61, 291)]
    d["cinco"][2] = [float(v) for v in p[1, :2]]
    return d, (im_a * 255).round().astype(np.uint8), (mascara * 255).round().astype(np.uint8)


def medir(fotos, obra):
    torch.set_num_threads(2)
    os.makedirs(obra, exist_ok=True)
    rosto = vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(
        base_options=BaseOptions(f"{M}/face_landmarker.task"), output_face_blendshapes=True))
    selfie = vision.ImageSegmenter.create_from_options(vision.ImageSegmenterOptions(
        base_options=BaseOptions(f"{M}/selfie.tflite"), output_confidence_masks=True))
    parse, m = rede(), molde()
    sf = cv2.FaceRecognizerSF.create(f"{M}/sface/sface.onnx", "")
    for f in sorted(glob.glob(f"{fotos}/*.png") + glob.glob(f"{fotos}/*.jpg")):
        i = os.path.basename(f)[:-4]
        if os.path.exists(f"{obra}/{i}.json"):
            continue
        im = cv2.imread(f)
        if im is None:
            continue
        d, foto, masc = mede(im, rosto, selfie, parse, m)
        if foto is not None:
            c = d.pop("cinco")
            # A caixa não entra na conta, só os cinco pontos (olho, olho, nariz, cantos da boca).
            face = np.array([[0, 0, 1, 1] + [v for q in c for v in q] + [1]], np.float32)
            d["quem"] = [round(float(v), 4) for v in cv2.normalize(sf.feature(sf.alignCrop(im, face)), None).ravel()]
            cv2.imwrite(f"{obra}/{i}.png", foto)
            cv2.imwrite(f"{obra}/{i}_m.png", masc)
        json.dump(d, open(f"{obra}/{i}.json", "w"))
        print(i, d.get("fora", "ok"), d.get("perto"), flush=True)


def _regra(x, y, k, w=.004):
    """Regressão logística simples: do que se vê na foto para a ficha pedida."""
    x, y = torch.tensor(x, dtype=torch.float32), torch.tensor(y)
    p = torch.zeros(k, x.shape[1] + 1, requires_grad=True)
    op = torch.optim.LBFGS([p], max_iter=80)

    def passo():
        op.zero_grad()
        e = torch.nn.functional.cross_entropy(x @ p[:, 1:].T * 10 + p[:, 0], y) + w * (p[:, 1:] ** 2).sum()
        e.backward()
        return e
    op.step(passo)
    return p.detach()


def conferir(fotos, obra):
    """O CLIP olha cada foto uma vez (OBRA/_clip.json). Corte, barba e cor saem da comparação da foto com as outras do
    mesmo pedido: a maioria obedece, e quem parece de outro grupo é a exceção."""
    from transformers import CLIPModel, CLIPProcessor
    torch.set_num_threads(4)
    pedidos = {j["id"]: j for f in glob.glob(f"{AQUI}/gente_pedidos*.json") for j in json.load(open(f))}
    ids = sorted(os.path.basename(f)[:-5] for f in glob.glob(f"{obra}/[gf][0-9]*.json"))
    ds = {i: json.load(open(f"{obra}/{i}.json")) for i in ids}
    ids = [i for i in ids if "quem" in ds[i]]
    onde = f"{obra}/_clip.json"
    lido = json.load(open(onde)) if os.path.exists(onde) else {}
    falta = [i for i in ids if i not in lido]
    if falta:
        nome = "openai/clip-vit-large-patch14"
        net, pr = CLIPModel.from_pretrained(nome).eval(), CLIPProcessor.from_pretrained(nome)
        with torch.inference_mode():
            for k in range(0, len(falta), 8):
                lote = falta[k:k + 8]
                ims = [Image.open(next(f for f in (f"{fotos}/{i}.png", f"{fotos}/{i}.jpg") if os.path.exists(f))).convert("RGB") for i in lote]
                v = net.get_image_features(**pr(images=ims, return_tensors="pt"))
                v = torch.nn.functional.normalize(v if torch.is_tensor(v) else v.pooler_output, dim=-1)
                lido.update({i: [round(float(q), 4) for q in v[n]] for n, i in enumerate(lote)})
                if k % 160 == 152:
                    json.dump(lido, open(onde, "w"))
        json.dump(lido, open(onde, "w"))
    q, v = np.array([ds[i]["quem"] for i in ids]), np.array([lido[i] for i in ids])
    a, b = q @ q.T, v @ v.T
    pares = sorted([[round(float(a[x, y]), 3), round(float(b[x, y]), 3), ids[x], ids[y]] for x in range(len(ids)) for y in range(x + 1, len(ids)) if a[x, y] > .55 and ids[x][0] == ids[y][0]], reverse=True)
    troca = {}
    for sexo in "gf":
        for c in ("corte", "barba", "cor"):
            if sexo == "f" and c == "barba":
                continue
            quais = [n for n, i in enumerate(ids) if i[0] == sexo and not (c == "cor" and pedidos[i]["corte"] == "careca")]
            nomes = sorted({pedidos[ids[n]][c] for n in quais})
            y = np.array([nomes.index(pedidos[ids[n]][c]) for n in quais])
            x = v[quais] - v[quais].mean(0)
            for d in range(5):
                fora = np.arange(len(quais)) % 5 == d
                p = _regra(x[~fora], y[~fora], len(nomes))
                r = (torch.tensor(x[fora], dtype=torch.float32) @ p[:, 1:].T * 10 + p[:, 0]).softmax(1).numpy()
                for n, z in zip(np.nonzero(fora)[0], r):
                    m = int(z.argmax())
                    if m != y[n] and z[m] > .5 and z[y[n]] < .15:
                        troca.setdefault(ids[quais[n]], {})[c] = [nomes[y[n]], nomes[m], round(float(z[m]), 2)]
    json.dump({"pares": pares, "troca": troca}, open(f"{obra}/_conferir.json", "w"), ensure_ascii=False, indent=0)
    print(len(ids), "fotos,", len(pares), "pares parecidos,", len(troca), "com ficha a conferir")


def webp(im, q, qa=100):
    b = io.BytesIO()
    Image.fromarray(im).save(b, "WEBP", quality=q, alpha_quality=qa, method=6, exact=False)
    return b.getvalue()


def _imagens(x):
    """Foto e marcas de uma pessoa, já comprimidas."""
    obra, i, rente = x
    cv2.setNumThreads(1)
    im = cv2.imread(f"{obra}/{i}.png", cv2.IMREAD_UNCHANGED)[..., [2, 1, 0, 3]]
    # A borda branda do recorte vai em conta de cor já multiplicada, para a redução não puxar o que está fora dele.
    if FINAL != im.shape[0]:
        a = im[..., 3:].astype(np.float32) / 255
        p = cv2.resize(np.dstack([im[..., :3] * a, a * 255]), (FINAL, FINAL), interpolation=cv2.INTER_AREA)
        cheio = cv2.resize(im[..., :3].astype(np.float32), (FINAL, FINAL), interpolation=cv2.INTER_AREA)
        cor = np.where(p[..., 3:] > 5, p[..., :3] / np.maximum(p[..., 3:] / 255, .02), cheio)
        im = np.dstack([cor, p[..., 3]]).clip(0, 255).round().astype(np.uint8)
    # Os três canais da máscara viram pelos, roupa e pele, nesta ordem.
    ms = cv2.resize(cv2.imread(f"{obra}/{i}_m.png"), (MASC, MASC), interpolation=cv2.INTER_AREA)
    if rente:
        y = int(MASC * .5)
        ms[y:, :, 0] = np.where(ms[y:, :, 2] > 90, 0, ms[y:, :, 0])
    return webp(im, Q, 90), webp(ms, 70), _luz(im, json.load(open(f"{obra}/{i}.json"))["forma"])


# Bochechas, sob os olhos, cantos do bigode, queixo e testa: onde se vê de que lado vem a luz e onde a barba escurece.
LUZ = [50, 280, 111, 340, 165, 391, 199, 151]


def _luz(im, forma):
    """Claro e escuro de cada ponto em relação às bochechas. O jogo só junta duas pessoas com a luz do mesmo jeito."""
    L = im.shape[0]
    g = cv2.GaussianBlur(im[..., :3].astype(np.float32) @ np.float32([.299, .587, .114]), (0, 0), L / 60)
    p = ((np.array(forma, float).reshape(-1, 2) / 16 - [QX, QY]) / QL * L).round().astype(int).clip(0, L - 1)
    v = np.log(np.array([g[p[k][1], p[k][0]] for k in LUZ]) + 3)
    return [int(x) for x in ((v - v[:2].mean()) * 100).round()]


def empacotar(obra, banco=f"{AQUI}/gente_banco.json", saida=f"{AQUI}/../../data/retratos"):
    from concurrent.futures import ProcessPoolExecutor
    pedidos = {j["id"]: j for f in glob.glob(f"{AQUI}/gente_pedidos*.json") for j in json.load(open(f))}
    lista = [{**pedidos[x["id"].rstrip("abcdxyz")], **x} for x in json.load(open(banco))]
    pessoas, formas, partes, tam = [], [], [[]], 0
    with ProcessPoolExecutor(4) as fila:
        prontas = fila.map(_imagens, [(obra, j["id"], j["fem"] or j["barba"] in ("limpo", "sombra")) for j in lista], chunksize=8)
        for j, par in zip(lista, prontas):
            d = json.load(open(f"{obra}/{j['id']}.json"))
            onde = []
            for b in par[:2]:
                if tam + len(b) > TETO:
                    partes.append([])
                    tam = 0
                onde.append([len(partes) - 1, tam, len(b)])
                partes[-1].append(b)
                tam += len(b)
            w = {"id": j["id"], "fem": bool(j["fem"]), "eth": j["eth"], "nat": j["nat"], "idade": j["idade"], "corte": j["corte"], "barba": j["barba"], "cor": j["cor"],
                 "kg": j["kg"], "tom": d["tom"], "fio": d["fio"], "sombras": par[2], "foto": onde[0], "marca": onde[1]}
            if j.get("fora"):
                w["fora"] = True
            pessoas.append(w)
            formas.append(np.array(d["forma"], np.int16))
    for f in glob.glob(f"{saida}/gente_[0-9]*.bin"):
        os.remove(f)
    for k, b in enumerate(partes):
        open(f"{saida}/gente_{k}.bin", "wb").write(b"".join(b))
    open(f"{saida}/gente_formas.bin", "wb").write(np.array(formas, "<i2").tobytes())
    json.dump({"lado": FINAL, "pessoas": pessoas}, open(f"{saida}/gente.json", "w"), separators=(",", ":"), ensure_ascii=False)
    print(len(pessoas), "pessoas", round(sum(len(b) for p in partes for b in p) / 1e6, 1), "MB")


if __name__ == "__main__":
    {"medir": medir, "conferir": conferir, "empacotar": empacotar}[sys.argv[1]](*sys.argv[2:])
