"""Junta tudo em data/retratos: rostos.json (índice e fichas), molde.bin (malha, medidas, formas, máscaras) e rostos_N.bin (WebP).
O número de cada pessoa é permanente: 0 a 164 são as pessoas de antes, refotografadas; as novas entram depois, na ordem de ordem.json."""
import glob, io, json, os, sys
import cv2
import numpy as np
from PIL import Image
from quadro import *
import importlib
import medidas
molde = importlib.import_module("2_molde")

TEX = int(os.environ.get("TEX", "768"))
TETO = 24 * 1024 * 1024
SAIDA = f"{RAIZ}/data/retratos"
LUM = np.array([.299, .587, .114])
V = json.load(open(f"{OBRA}/antigo.json"))["pessoas"]
P = {x["id"]: x for x in json.load(open(f"{OBRA}/pessoas.json"))}
P.update({x["id"]: x for x in json.load(open(f"{OBRA}/pessoas_t.json"))})
H = json.load(open(f"{OBRA}/cabelos.json"))
fora = set(open(f"{OBRA}/fora.txt").read().split()) if os.path.exists(f"{OBRA}/fora.txt") else set()


# Cortes de máquina: o número é a altura do pente.
RENTE = {0: 2, 21: 1, 45: 3, 49: 2, 29: 4, 62: 2, 63: 3}


class Pacote:
    def __init__(s, nome): s.nome, s.k, s.buf, s.tam = nome, 0, [], 0
    def poe(s, b):
        if s.tam + len(b) > TETO: s.fecha()
        r = [s.k, s.tam, len(b)]; s.buf.append(b); s.tam += len(b); return r
    def fecha(s):
        if s.buf:
            open(f"{SAIDA}/{s.nome}_{s.k}.bin", "wb").write(b"".join(s.buf)); s.k += 1; s.buf, s.tam = [], 0


def webp(im, q, qa=95):
    b = io.BytesIO()
    Image.fromarray(im).save(b, "WEBP", quality=q, alpha_quality=qa, method=5, exact=True)
    return b.getvalue()


def abre(f, lado=TEX):
    im = cv2.cvtColor(cv2.imread(f, -1), cv2.COLOR_BGRA2RGBA)
    return cv2.resize(im, (lado, lado), interpolation=cv2.INTER_AREA)


def corta(im):
    ys, xs = np.nonzero(im[..., 3] > 3)
    x0, y0 = xs.min() // 16 * 16, ys.min() // 16 * 16
    x1, y1 = min(TEX, -(-(xs.max() + 1) // 16) * 16), min(TEX, -(-(ys.max() + 1) // 16) * 16)
    return im[y0:y1, x0:x1], [int(x0), int(y0), int(x1 - x0), int(y1 - y0)]


def acaba(im):
    """Mecha comprida termina em alturas diferentes antes da borda de baixo; nada encosta reto nas bordas."""
    n = im.shape[0]
    r = np.random.default_rng(int(im[..., 3].sum()) % 9973).normal(0, 1, (3, 256))
    x = np.arange(n) / n * 256
    fim = n * (.968 + .010 * np.interp(x, np.arange(256)[::12], r[0][::12]) + .006 * np.interp(x, np.arange(256), r[1]))
    y = np.arange(n)[:, None]
    a = im[..., 3].astype(np.float32) * np.clip((fim[None] - y) / (n * .05) + .5, 0, 1)
    d = np.minimum(np.arange(n), n - 1 - np.arange(n))[None]
    a *= np.clip(d / (n * .02), 0, 1) * np.clip(y / (n * .006), 0, 1)
    im = im.copy(); im[..., 3] = a.astype(np.uint8)
    return im


def tira_soltos(im, minimo=.03):
    a = im[..., 3]
    n, r, st, _ = cv2.connectedComponentsWithStats((a > 40).astype(np.uint8))
    if n > 2:
        for q in range(1, n):
            if st[q, 4] < minimo * st[1:, 4].max(): a[r == q] = 0
        im[..., 3] = a * cv2.dilate((a > 40).astype(np.uint8), np.ones((9, 9), np.uint8))
    return im


def mede_cabelo(im):
    """As mesmas medidas do banco antigo, em unidades da cabeça média."""
    a = cv2.resize(im[..., 3].astype(np.float32) / 255, (1147, 1147), interpolation=cv2.INTER_AREA)
    c = lambda y0, y1, x0, x1: float(a[y0 + 22:y1 + 22, x0 + 61:x1 + 61].mean())
    linha = a[22:, 531:617].mean(1)
    alto = max(0, 90 - int(np.argmax(linha > .35))) / 1024 if (linha > .35).any() else 0
    y, x = np.mgrid[0:1147, 0:1147]
    rr = np.abs(x - 574)
    lados = (y > 150) & (y < 372) & (rr > 130) & (rr < 215)
    return {"alto": round(alto, 4), "lado": round((c(300, 400, 250, 300) + c(300, 400, 726, 776)) / 2, 3), "fora": round((c(180, 420, 120, 225) + c(180, 420, 800, 905)) / 2, 3),
            "testa": round(c(250, 345, 400, 626), 3), "queda": round((c(700, 1000, 130, 300) + c(700, 1000, 724, 894)) / 2, 3), "massa": round(float(a.sum()) / 1024 ** 2, 4),
            "vazio": round(float((lados * (1 - a)).sum() / lados.sum()), 3)}


def mede_barba(im):
    a = cv2.resize(im[..., 3].astype(np.float32) / 255, (1147, 1147), interpolation=cv2.INTER_AREA)
    c = lambda x0, x1, y0, y1: round(float(a[y0 + 22:y1 + 22, x0 + 61:x1 + 61].mean()), 3)
    return {"bigode": c(450, 578, 572, 602), "queixo": c(450, 578, 700, 775), "lado": round((c(300, 360, 560, 660) + c(668, 728, 560, 660)) / 2, 3),
            "baixo": c(400, 628, 800, 870), "cavanhaque": round((c(405, 440, 620, 700) + c(588, 623, 620, 700)) / 2, 3)}


def deg(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def reg_olhos(x, y, a=.74, b=1.16):
    d = np.minimum(np.hypot((x - 408) / 98, (y - 376) / 62), np.hypot((x - 616) / 98, (y - 376) / 62))
    return 1 - deg(a, b, d)


def reg_nariz(x, y, a=.72, b=1.14):
    meia = np.interp(y, [380, 430, 480, 520, 560], [30, 38, 66, 96, 88])
    return (1 - deg(a, b, np.abs(x - 513) / meia)) * deg(396, 440, y) * (1 - deg(552, 574, y))


def reg_boca(x, y, a=.74, b=1.14):
    return 1 - deg(a, b, np.hypot((x - 514) / 122, (y - 630) / 50))


OLHO = ([33, 246, 161, 160, 159, 158, 157, 173, 133, 155, 154, 153, 145, 144, 163, 7], [362, 398, 384, 385, 386, 387, 388, 466, 263, 249, 390, 373, 374, 380, 381, 382])
PALP = ([33, 246, 161, 160, 159, 158, 157, 173, 133, 155, 154, 153, 145, 144, 163, 7], [263, 466, 388, 387, 386, 385, 384, 398, 362, 382, 381, 380, 374, 373, 390, 249])
BAIXO = [78, 95, 88, 178, 87, 14, 317, 402, 318, 324, 308]
CIMA = [78, 191, 80, 81, 82, 13, 312, 311, 310, 415, 308]
LABIOS = [61, 185, 40, 39, 37, 0, 267, 269, 270, 409, 291, 375, 321, 405, 314, 17, 84, 181, 91, 146]
SOBR = ([70, 63, 105, 66, 107, 55, 65, 52, 53, 46], [300, 293, 334, 296, 336, 285, 295, 282, 283, 276])


def mascaras(M):
    n = 512
    k = LADO / n
    yy, xx = np.mgrid[0:n, 0:n]
    x, y = X0 + (xx + .5) * k, Y0 + (yy + .5) * k
    C = M.canon

    def poli(idx, s, cresce=0):
        m = np.zeros((n * 2, n * 2), np.uint8)
        cv2.fillPoly(m, [sub(C[idx], n * 2 / LADO).astype(np.int32)], 255)
        if cresce:
            q = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * cresce + 1,) * 2)
            m = cv2.dilate(m, q)
        return cv2.resize(cv2.GaussianBlur(m.astype(np.float32) / 255, (0, 0), s), (n, n), interpolation=cv2.INTER_AREA)
    mo, mn, mb = reg_olhos(x, y), reg_nariz(x, y), reg_boca(x, y)
    mn = mn * (1 - mo)
    rosto = np.zeros((n, n), np.uint8)
    cv2.fillPoly(rosto, [sub(C[OVAL], n / LADO).astype(np.int32)], 255)
    longe = cv2.distanceTransform(255 - rosto, cv2.DIST_L2, 5) * k
    globo = np.maximum(poli(OLHO[0], 1.4, 0), poli(OLHO[1], 1.4, 0))
    sobr = np.maximum(poli(SOBR[0], 6, 8), poli(SOBR[1], 6, 8))
    r = np.abs(x - 513)
    ang = np.arctan2(y - CENTRO[1], x - CENTRO[0])
    raio = np.hypot(x - CENTRO[0], y - CENTRO[1])
    alto = np.interp(ang, ANG, M.cran)
    testa = np.interp(ang, ANG, np.linalg.norm(Malha.linha_testa(C) - CENTRO, axis=1))
    alto = np.maximum(alto, testa + 40)
    couro = deg(0, .55, (raio - testa * .985) / (alto - testa * .985)) * (ang < 0) * (raio < alto * 1.1)
    # A linha do cabelo desce pela têmpora até a frente da orelha.
    lateral = deg(196, 226, r) * (1 - deg(420, 470, y)) * deg(200, 300, y)
    couro = np.maximum(couro * deg(405, 385, y), lateral * (r < 262))
    # Contorno irregular, como o de gente: sem risco reto na têmpora.
    onda = cv2.GaussianBlur(np.random.default_rng(5).normal(size=(n, n)).astype(np.float32), (0, 0), 5)
    couro = cv2.GaussianBlur(couro.astype(np.float32), (0, 0), 4)
    couro = np.clip(couro + 1.1 * onda / onda.std() * .12 * couro * (1 - couro) * 4, 0, 1)
    barba = deg(560, 575, y) * (1 - deg(790, 850, y)) * (rosto / 255.)
    lab = poli(LABIOS, 1.6, 1)
    face = deg(500, 610, y) * deg(118, 172, r + (y - 560) * .45)
    barba = cv2.GaussianBlur((np.maximum(face, barba * np.maximum(1 - deg(96, 130, r) * (1 - deg(640, 690, y)), 0)) * (rosto / 255.) * (1 - lab)).astype(np.float32), (0, 0), 6)
    orelha = np.exp(-((r - 285) / 34) ** 2 - ((y - 480) / 100) ** 2)
    m1 = np.dstack([mo, mn, mb, np.clip(longe / 90, 0, 1)])
    m2 = np.dstack([globo, sobr, lab, couro])
    m3 = np.dstack([barba, orelha, np.zeros_like(barba), np.ones_like(barba)])
    return [(np.clip(m, 0, 1) * 255 + .5).astype(np.uint8) for m in (m1, m2, m3)]


def iris(i, pos):
    """Cor média da íris, sem o reflexo e sem a pupila."""
    im = cv2.cvtColor(cv2.imread(f"{OBRA}/ler/{i}.png"), cv2.COLOR_BGR2RGB).astype(np.float32) / 255
    k = im.shape[0] / LADO
    p = np.load(f"{OBRA}/ler/{i}.npz")["p"][:, :2]
    cs = []
    yy, xx = np.mgrid[0:im.shape[0], 0:im.shape[1]]
    for c, b in ((468, (469, 470, 471, 472)), (473, (474, 475, 476, 477))):
        r = np.mean([np.linalg.norm(p[q] - p[c]) for q in b]) * k
        x, y = sub(p[c], k)
        d = np.hypot(xx - x, yy - y)
        m = (d > .48 * r) & (d < .84 * r) & (yy > y - .25 * r)
        cs.append(im[m])
    q = np.concatenate(cs)
    l = q @ LUM
    return q[l <= np.percentile(l, 70)].mean(0)


def main():
    M = molde.malha()
    nomes, campos = medidas.campos(M.canon)
    # A borda do quadro nunca sai do lugar.
    borda = np.isin(np.arange(M.n), M.novo[M.i["borda"]])
    # Os lados só sobem e descem com o ombro; alto e baixo não saem do lugar.
    livre = np.stack([~borda, ~borda | ((M.canon[:, 1] > Y0 + 4) & (M.canon[:, 1] < Y0 + LADO - 4))], 1)
    campos = [c * livre for c in campos]
    d0, g0 = molde_antigo()
    n0 = d0["pontos"]
    esc0 = g0("escala", "<f4")
    raw = g0("modos", np.int8).reshape(len(esc0), n0, 2) * esc0[:, None, None]
    # Os 478 pontos do rosto repetem os números de antes; os novos usam a mesma conta.
    for k, nome in enumerate(d0["medidas"]):
        if nome in nomes:
            campos[k][:488] = raw[k, :488]
        else:
            c = np.zeros((M.n, 2)); c[:488] = raw[k, :488]
            nomes.append(nome); campos.append(c)
    # Idade e expressão, medidas em pares de fotos: a média de todas as pessoas que fizeram a mesma cara.
    pares = {}
    for f in sorted(glob.glob(f"{OBRA}/cam/x_*.npz")):
        _, quem, nome = os.path.basename(f)[:-4].split("_")
        if os.path.basename(f)[:-4] not in fora: pares.setdefault(nome, []).append((quem, np.load(f)))
    movidos = {}
    for nome, lista in pares.items():
        d = np.median(np.stack([z["d"] for _, z in lista]), 0) if len(lista) > 2 else np.mean([z["d"] for _, z in lista], 0)
        movidos[nome] = d * ~borda[:, None]
        nomes.append(f"x_{nome}"); campos.append(movidos[nome])
    campos = np.stack(campos)
    ordem = json.load(open(f"{OBRA}/ordem.json")) if os.path.exists(f"{OBRA}/ordem.json") else []
    tem = {os.path.basename(f)[:-9] for f in glob.glob(f"{OBRA}/cam/*_pele.png")}
    for i in sorted(tem):
        if i[0] in "nt" and i not in ordem and i not in fora: ordem.append(i)
    json.dump(ordem, open(f"{OBRA}/ordem.json", "w"))
    ids = [f"v{k:03d}" for k in range(len(V))] + ordem
    info = {}
    for i in ids:
        if i in tem: info[i] = np.load(f"{OBRA}/cam/{i}.npz")
    for f in glob.glob(f"{SAIDA}/rostos_*.bin"): os.remove(f)
    pac = Pacote("rostos")
    pessoas, formas, onde = [], [], {}
    falta = 0
    for k, i in enumerate(ids):
        if k < len(V):
            d = {q: V[k][q] for q in ("fem", "origem", "idade")}
            alvo = np.array(V[k]["cor"])
            d["tom0"] = round(float(alvo @ LUM), 5)
        else:
            x = P[i]
            d = {"fem": x["fem"], "origem": x["origem"], "idade": x["idade"]}
        d["id"] = i
        j = i
        if i not in tem or i in fora:
            falta += 1
            cand = [q for q in info if (P[q]["fem"] if q in P else V[int(q[1:])]["fem"]) == d["fem"] and q not in fora]
            def af(q):
                o = P[q]["origem"] if q in P else V[int(q[1:])]["origem"]
                return -sum(min(o.get(g, 0), v) for g, v in d["origem"].items()) * 2 + abs(float(info[q]["tom"] @ LUM) - float(alvo @ LUM)) * 3
            j = min(cand, key=af)
            d["de"] = ids.index(j)
        if j not in onde:
            z = info[j]
            im = abre(f"{OBRA}/cam/{j}_pele.png")
            a = im[..., 3].astype(np.float32) / 255
            pano = cv2.resize(z["pano"].astype(np.float32), (TEX, TEX), interpolation=cv2.INTER_AREA) if z["pano"].ndim == 2 else 0
            im[..., 3] = np.clip(a * 127 + a * pano * 128 + .5, 0, 255).astype(np.uint8)
            onde[j] = (pac.poe(webp(im, 84, 90)), [round(float(q), 4) for q in z["tom"]], [round(float(q), 4) for q in iris(j, z["pos"])], z["pos"])
        r = onde[j]
        d["pele"], d["cor"], d["olho"] = r[0], r[1], r[2]
        pos = r[3]
        om = [M.novo[k] for k in M.i["ombro"]]
        d["porte"] = round(float(pos[om[8], 0] - pos[om[0], 0]) / 2048, 4)
        d["ombro"] = round(float(np.mean([pos[M.novo[M.i["ombro"][3]], 1], pos[M.novo[M.i["ombro"][11]], 1]]) - pos[152, 1]) / 1024, 4)
        if i in P: d["peso"] = P[i]["peso"]
        pessoas.append(d); formas.append(pos)
    cabelos, barbas = [], []
    for h in H:
        for parte, lista in (("cabelo", cabelos), ("barba", barbas)):
            f = f"{OBRA}/cam/{h['id']}_{parte}.png"
            if not os.path.exists(f) or f"{h['id']}_{parte}" in fora: continue
            z = np.load(f"{OBRA}/cam/{h['id']}.npz")
            im = abre(f)
            if parte == "cabelo":
                im = tira_soltos(acaba(im)); q = mede_cabelo(im); q["tex"] = h["tex"]
                if h["tipo"]: q["tipo"] = h["tipo"]
                if int(h["id"][2:]) in RENTE and not h["fem"]: q["rente"] = RENTE[int(h["id"][2:])]
            else:
                im = tira_soltos(im, .004); q = mede_barba(im)
            q.update(id=h["id"], fem=h["fem"], cor=[round(float(c), 4) for c in z[f"cor_{parte}"]], base=h["base"])
            if parte == "barba" and max(q[c] for c in ("bigode", "queixo", "lado", "baixo", "cavanhaque")) < .05: continue
            im, caixa = corta(im)
            q["img"] = pac.poe(webp(im, 84)) + caixa
            lista.append(q)
    mapas = []
    for nome, lista in pares.items():
        for quem, z in lista:
            im = cv2.cvtColor(cv2.imread(f"{OBRA}/cam/x_{quem}_{nome}_mapa.png"), cv2.COLOR_BGR2RGB)
            im = cv2.resize(im, (TEX, TEX), interpolation=cv2.INTER_AREA)
            q = {"nome": nome, "fem": bool(P[quem]["fem"]) if quem in P else bool(V[int(quem[1:])]["fem"]), "tom": round(float(info[quem]["tom"] @ LUM), 3), "idade": P[quem]["idade"] if quem in P else 28}
            if z["boca"].ndim == 3:
                w, h = TEX // 4, TEX // 8
                im[:h, :w] = cv2.resize(z["boca"], (w, h), interpolation=cv2.INTER_AREA)
                q["boca"] = [np.round(z["d"][CIMA, 1], 2).tolist(), np.round(z["alt"], 2).tolist()]
            q["img"] = pac.poe(webp(im, 86))
            mapas.append(q)
    pac.fecha()
    forma = np.stack(formas)
    desvio = np.round((forma - M.canon[None]) * 32).clip(-32767, 32767).astype("<i2")
    esc = np.abs(campos).max((1, 2)) / 127
    esc = np.maximum(esc, 1e-6)
    modos = np.round(campos / esc[:, None, None]).astype(np.int8)
    forma = np.stack([arredonda(M, f) for f in forma])
    desvio = np.round((forma - M.canon[None]) * 32).clip(-32767, 32767).astype("<i2")
    # Quanto de cada medida cada pessoa traz em cada região (contorno, olhos, nariz, boca).
    dn = json.load(open(f"{SAIDA}/dna.json"))["medidas"]
    A = np.stack([campos[nomes.index(k)][:478].ravel() for k in dn], 1)
    G = np.linalg.solve(A.T @ A + 260 * np.eye(A.shape[1]), A.T)
    prof = profundidade(M, g0("prof", "<f4"))
    X, Y = M.canon[:, 0], M.canon[:, 1]
    po, pn, pb = reg_olhos(X, Y, .7, 1.7), reg_nariz(X, Y, .7, 1.5), reg_boca(X, Y, .7, 1.7)
    pn = pn * (1 - po); pb = pb * (1 - pn)
    pesos = np.stack([po, pn, pb], 1)
    pesos[478:] = 0
    w4 = np.concatenate([1 - pesos[:478].sum(1, keepdims=True).clip(0, 1), pesos[:478]], 1)
    delta = (forma - M.canon[None])[:, :478]
    trac = np.stack([(delta * w4[None, :, r:r + 1]).reshape(len(forma), -1) @ G.T for r in range(4)], 1)
    print("medidas das pessoas: desvio", np.round(trac.sum(1).std(0)[:12], 2), "resíduo", round(float((delta.reshape(len(forma), -1) - trac.sum(1) @ A.T).std()), 2), "de", round(float(delta.std()), 2))
    # O tronco não gira com a cabeça.
    gira = 1 - deg(790, 930, Y + .10 * np.maximum(np.abs(X - 513) - 200, 0))
    # O globo do olho e o vão da boca são desenhados primeiro: a pálpebra e o lábio passam por cima ao fechar.
    fundo = np.array([bool(set(t) & set(range(468, 478))) or set(t) <= set(PALP[0]) or set(t) <= set(PALP[1]) or set(t) <= set(CIMA + BAIXO) for t in M.tri.tolist()])
    M.tri = np.concatenate([M.tri[fundo], M.tri[~fundo]])
    partes = {"canon": M.canon.astype("<f4"), "tri": M.tri.astype("<i4"), "prof": prof.astype("<f4"), "gira": gira.astype("<f4"),
              "pesos": (pesos.clip(0, 1) * 255).astype(np.uint8), "escala": esc.astype("<f4"), "modos": modos, "formas": desvio, "dna": np.round(trac * 1024).clip(-32767, 32767).astype("<i2")}
    lugar, buf = {}, b""
    for k, v in partes.items():
        b = v.tobytes(); lugar[k] = [len(buf), len(b)]; buf += b
    for k, m in enumerate(mascaras(M)):
        b = io.BytesIO(); Image.fromarray(m).save(b, "WEBP", lossless=True, exact=True, method=6)
        lugar[f"mascara{k + 1}"] = [len(buf), len(b.getvalue())]; buf += b.getvalue()
    open(f"{SAIDA}/molde.bin", "wb").write(buf)
    # Cabelo e barba que os atletas medidos já usavam: o mais parecido da coleção nova.
    troca_c, troca_b = [], []
    for v in V:
        if "cabelo" in v and cabelos:
            a = v["cabeleira"]
            def nota(b):
                s = abs(a["massa"] - b["massa"]) * 22 + abs(a["lado"] - b["lado"]) * 2.0 + abs(a["testa"] - b["testa"]) * 5 + abs(a["queda"] - b["queda"]) * 4 + abs(a.get("vazio", 0) - b["vazio"]) * 1.4
                ordem_t = ["liso", "ondulado", "cacho", "crespo", "_", "tranca", "locs"]
                s += min(4, 1.3 * abs(ordem_t.index(a["tex"]) - ordem_t.index(b["tex"]))) + (0 if a.get("tipo", "") == b.get("tipo", "") else 1.6)
                s += abs(np.sqrt(np.array(a["cor"]) @ LUM) - np.sqrt(np.array(b["cor"]) @ LUM)) * 5 + (0 if bool(v["fem"]) == b["fem"] else 3)
                return s
            troca_c.append(int(np.argmin([nota(b) for b in cabelos])))
        else: troca_c.append(-1)
        if "barba" in v and barbas:
            a = v["pelos"]
            troca_b.append(int(np.argmin([sum(abs(min(1, a[q] * 1.4) - min(1, b[q])) * w for q, w in (("bigode", 1.3), ("queixo", 1.4), ("lado", 1.6), ("baixo", 1.1), ("cavanhaque", 1))) for b in barbas])))
        else: troca_b.append(-1)
    indice = {"versao": 5, "lado": TEX, "quadro": [X0, Y0, LADO], "pontos": M.n, "medidas": nomes, "dna": len(dn), "vaos": int(fundo.sum()), "molde": lugar, "pessoas": pessoas, "cabelos": cabelos, "barbas": barbas, "mapas": mapas,
              "cabelo_antigo": troca_c, "barba_antiga": troca_b}
    json.dump(indice, open(f"{SAIDA}/rostos.json", "w"), separators=(",", ":"), ensure_ascii=False)
    print(len(pessoas), "pessoas,", falta, "emprestadas;", len(cabelos), "cabelos,", len(barbas), "barbas", {os.path.basename(f): round(os.path.getsize(f) / 1e6, 2) for f in sorted(glob.glob(f"{SAIDA}/*"))})


def arredonda(M, pos, k=.75):
    """O gerador de fotos faz alguns crânios em ponta. O contorno volta para uma curva de crânio (superelipse) ajustada à própria pessoa."""
    from scipy.optimize import least_squares
    pos = pos.copy()
    i = [M.novo[q] for q in M.i["cranio"]]
    p = pos[i]
    usa = slice(2, RAIOS - 2)
    def curva(v, ang):
        cx, cy, a, b = v
        c, s = np.cos(ang), np.sin(ang)
        r = (np.abs(c / a) ** 2.25 + np.abs(s / b) ** 2.25) ** (-1 / 2.25)
        return np.stack([cx + c * r, cy + s * r], 1)
    def erro(v):
        d = p[usa] - v[:2]
        return np.linalg.norm(p[usa] - curva(v, np.arctan2(d[:, 1], d[:, 0])), axis=1)
    v = least_squares(erro, [513, 330, 240, 270], bounds=([470, 240, 170, 170], [556, 430, 340, 420])).x
    d = p - v[:2]
    q = curva(v, np.arctan2(d[:, 1], d[:, 0]))
    # Arredonda sem crescer: o alto da cabeça fica onde a foto o pôs.
    q[:, 1] += max(0, p[RAIOS // 2 - 2:RAIOS // 2 + 3, 1].min() + 4 - q[:, 1].min()) * deg(330, 180, p[:, 1])
    m = k * deg(330, 250, p[:, 1])[:, None]
    dlt = (q - p) * m
    pos[i] = p + dlt
    for nome, f in (("couro0", .36), ("couro1", .70), ("aura0", 1.), ("aura1", 1.)):
        dd = dlt[::2] if nome == "aura1" else dlt
        for a, b in enumerate(M.i[nome]):
            if M.novo[b] >= 0: pos[M.novo[b]] += dd[a] * f
    return pos


def profundidade(M, antiga):
    C, X, Y = M.canon, M.canon[:, 0], M.canon[:, 1]
    out = np.zeros(M.n)
    out[:488] = antiga[:488]
    f = LinearNDInterpolator(C[:478], antiga[:478]); g = NearestNDInterpolator(C[:478], antiga[:478])
    for k in range(488, M.n):
        q = f(X[k], Y[k])
        out[k] = q if np.isfinite(q) else float(g(X[k], Y[k])) - .55 * np.hypot(max(0, abs(X[k] - 513) - 235), max(0, 230 - Y[k], Y[k] - 780))
    out[488:] = np.maximum(out[488:], -190)
    return out


if __name__ == "__main__":
    main()
