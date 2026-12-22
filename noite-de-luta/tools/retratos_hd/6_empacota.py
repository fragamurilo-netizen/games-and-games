"""Passo 6: junta tudo nos arquivos que o jogo lê (data/retratos).

- rostos.json: índice. Para cada pessoa, onde estão a pele, o cabelo e a barba,
  e o que se sabe dela (sexo, tom, idade, origem, corte, barba, formas).
- molde.bin: malha, relevo, medidas e formas de cada pessoa.
- rostos_N.bin: imagens WebP coladas uma depois da outra.
"""
import glob
import io
import json
import os
import sys
import cv2
import numpy as np
from PIL import Image
import fontes

OBRA = fontes.OBRA
LADO = 768
TETO = 24 * 1024 * 1024
SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../data/retratos")


class Pacote:
    def __init__(self, nome):
        self.nome, self.k, self.buf, self.tam = nome, 0, [], 0

    def poe(self, b):
        if self.tam + len(b) > TETO:
            self.fecha()
        r = [self.k, self.tam, len(b)]
        self.buf.append(b)
        self.tam += len(b)
        return r

    def fecha(self):
        if self.buf:
            with open(f"{SAIDA}/{self.nome}_{self.k}.bin", "wb") as f:
                f.write(b"".join(self.buf))
            self.k += 1
            self.buf, self.tam = [], 0


def webp(im, q, qa=90):
    b = io.BytesIO()
    im = im[..., [2, 1, 0, 3]] if im.shape[2] == 4 else im[..., ::-1]
    Image.fromarray(im).save(b, "WEBP", quality=q, alpha_quality=qa, method=6, exact=True)
    return b.getvalue()


def reduz(f, lado=LADO):
    im = cv2.imread(f, cv2.IMREAD_UNCHANGED)
    return cv2.resize(im, (lado, lado), interpolation=cv2.INTER_AREA)


def orelhas(i, boas):
    """Orelha que o cabelo cobria sai manchada: vem de quem a mostra inteira, no tom desta pessoa."""
    im = cv2.imread(f"{OBRA}/cam/{i}_pele.png", cv2.IMREAD_UNCHANGED).astype(np.float32) / 255
    seg = np.load(f"{OBRA}/seg/{i}.npz")["seg"]
    tom = np.load(f"{OBRA}/cam/{i}.npz")["tom"]
    fem = i[0] == "w" or (i.isdigit() and fontes.mulher(int(i)))
    for lado, x0, x1, rot in ((-1, 0, 330, (8, 9)), (1, 694, 1024, (8, 9))):
        area = (np.isin(seg[:, x0:x1], rot)).sum()
        if area > 6900:
            continue
        cand = [b for b in boas[lado] if (b[0][0] == "w" or (b[0].isdigit() and fontes.mulher(int(b[0])))) == fem and b[0] != i]
        j = min(cand, key=lambda b: abs(float(b[1].mean() - tom.mean())) + .00001 * (hash(b[0] + i) % 997))[0]
        o = cv2.imread(f"{OBRA}/cam/{j}_pele.png", cv2.IMREAD_UNCHANGED).astype(np.float32) / 255
        t2 = np.load(f"{OBRA}/cam/{j}.npz")["tom"]
        o[..., :3] = o[..., :3].clip(.002, 1) ** (np.log(tom[::-1]) / np.log(t2[::-1]))
        y, x = np.mgrid[0:1024, 0:1024].astype(np.float32)
        d = (np.abs(x - 512) - 232) / 14
        m = np.clip(d + .5, 0, 1) * np.clip((y - 340) / 24, 0, 1) * np.clip((640 - y) / 34, 0, 1) * ((x < 512) if lado < 0 else (x >= 512))
        im = im * (1 - m[..., None]) + o * m[..., None]
    return (im * 255 + .5).astype(np.uint8)


def boas_orelhas(ids):
    out = {-1: [], 1: []}
    for i in ids:
        seg = np.load(f"{OBRA}/seg/{i}.npz")["seg"]
        tom = np.load(f"{OBRA}/cam/{i}.npz")["tom"]
        for lado, x0, x1 in ((-1, 0, 330), (1, 694, 1024)):
            a = np.isin(seg[:, x0:x1], (8, 9)).sum()
            if a > 9000:
                out[lado].append((i, tom, a))
    return out


def corta(im):
    """Caixa do que tem alfa, múltipla de 16, para não gastar memória com o vazio."""
    ys, xs = np.nonzero(im[..., 3] > 3)
    x0, y0 = xs.min() // 16 * 16, ys.min() // 16 * 16
    x1, y1 = min(LADO, -(-(xs.max() + 1) // 16) * 16), min(LADO, -(-(ys.max() + 1) // 16) * 16)
    return im[y0:y1, x0:x1], [int(x0), int(y0), int(x1 - x0), int(y1 - y0)]


def arredonda_topo(im):
    """Cabelo alto encosta na borda do quadro e sairia reto: a borda vira uma curva com pontas de fio."""
    n = im.shape[0]
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) * 1024 / n
    im = im.copy()
    # Cabelo comprido passa do quadro: as mechas acabam em alturas diferentes antes da borda.
    solto = np.random.default_rng(int(im[..., 3].sum()) % 9973).normal(0, 1, (3, 256))
    fim = 968 + sum(np.interp(np.arange(n), np.linspace(0, n, k), solto[j, :k]) * f for j, (k, f) in enumerate(((14, 22), (60, 13), (200, 7))))
    im[..., 3] = (im[..., 3] * np.clip((fim[None] - y) / 46 + .5, 0, 1)).astype(np.uint8)
    # Cabelo muito largo também encosta nos lados.
    y1 = np.arange(n)
    lado = 26 + np.interp(y1, np.linspace(0, n, 26), solto[1, :26]) * 13 + np.interp(y1, np.linspace(0, n, 170), solto[2, :170]) * 6
    perto = np.minimum(x, 1024 - x)
    im[..., 3] = (im[..., 3] * np.clip((perto - lado[:, None]) / 34 + .5, 0, 1)).astype(np.uint8)
    borda = np.nonzero(im[max(1, n // 400), :, 3] > 90)[0]
    if len(borda) * 1024 / n < 60:
        return im
    x0, x1 = borda.min() * 1024 / n, borda.max() * 1024 / n
    meio, meia = (x0 + x1) / 2, max(60.0, (x1 - x0) / 2)
    r = np.random.default_rng(int(x0 * 7 + x1))
    ruido = np.interp(np.arange(n), np.linspace(0, n, 90), r.normal(0, 1, 90)) * 3.2 + np.interp(np.arange(n), np.linspace(0, n, 260), r.normal(0, 1, 260)) * 2.2
    curva = 9 + .20 * meia * np.abs((x[0] - meio) / meia) ** 2.6 + ruido
    a = im[..., 3] * np.clip((y - curva[None]) / 15 + .5, 0, 1) ** 1.3
    im[..., 3] = a.astype(np.uint8)
    return im


def tira_soltos(im):
    """Fio que ficou solto no ar, longe do corte, vira sujeira ao lado do pescoço."""
    a = im[..., 3]
    n, r, st, _ = cv2.connectedComponentsWithStats((a > 24).astype(np.uint8))
    if n > 2:
        maior = st[1:, 4].max()
        for q in range(1, n):
            if st[q, 4] < .04 * maior:
                a[r == q] = 0
    # A franja transparente dos pedaços que saíram vai junto.
    perto = cv2.dilate((a > 24).astype(np.uint8), np.ones((9, 9), np.uint8))
    im[..., 3] = a * perto
    return im


def lado_vazio(im, couro):
    """Quanto do couro cabeludo dos lados ficou sem fio: raspado na máquina, ou preso rente que o recorte perdeu."""
    n = couro.shape[0]
    a = cv2.resize(im[..., 3], (n, n), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
    y, x = np.mgrid[0:n, 0:n] * 1024 / n
    w = couro * (y < 350) * (np.abs(x - 513) > 130)
    return round(float((w * (1 - a)).sum() / w.sum()), 3)


def apara_barba(im):
    """Sobra de sombra do pescoço vira um risco: a barba termina no queixo, ou na ponta quando é comprida."""
    y = np.mgrid[0:im.shape[0], 0:im.shape[1]][0] * 1024 / im.shape[0]
    a = im[..., 3].astype(np.float32) / 255
    k = im.shape[0] / 1024
    cheia = a[int(840 * k):int(890 * k), int(450 * k):int(574 * k)].mean()
    fim = 806 + 150 * np.clip((cheia - .35) / .4, 0, 1)
    a *= 1 - np.clip((y - fim) / 44, 0, 1)
    # Sombra rala abaixo do maxilar não é pelo: some sem deixar pintas no pescoço.
    t = np.clip((cv2.GaussianBlur(a, (0, 0), 7 * k) - .20) / .30, 0, 1)
    k2 = np.clip((y - 760) / 40, 0, 1)
    a *= 1 - k2 * (1 - t * t * (3 - 2 * t))
    # Pontos soltos longe do corpo da barba.
    n, r, st, _ = cv2.connectedComponentsWithStats((a > .12).astype(np.uint8))
    for q in range(1, n):
        if st[q, 1] > 770 * k or st[q, 4] < 30 * k * k:
            a[r == q] = 0
    return np.dstack([im[..., :3], (a * 255).astype(np.uint8)])


def main():
    os.makedirs(SAIDA, exist_ok=True)
    for f in glob.glob(f"{SAIDA}/rostos_*.bin"):
        os.remove(f)
    F = np.load(f"{OBRA}/formas.npz")
    ids = [str(i) for i in F["ids"]]
    molde = np.load(f"{OBRA}/molde.npz")
    ficha = json.load(open(f"{OBRA}/fichas.json"))
    fora = set(open(f"{OBRA}/rostos_fora.txt").read().split()) if os.path.exists(f"{OBRA}/rostos_fora.txt") else set()
    ids = [i for i in ids if i in ficha and i not in fora and os.path.exists(f"{OBRA}/cam/{i}_pele.png")]
    n = len(molde["canon"])
    P = Pacote("rostos")
    boas = boas_orelhas(ids)
    print("orelhas inteiras", len(boas[-1]), len(boas[1]))
    couro = cv2.imread(f"{OBRA}/mascara2.png", cv2.IMREAD_UNCHANGED)[..., 3].astype(np.float32) / 255
    pessoas = []
    forma = F["f"][[list(F["ids"]).index(i) for i in ids]]
    for i in ids:
        d = dict(ficha[i])
        d["id"] = i
        d["pele"] = P.poe(webp(cv2.resize(orelhas(i, boas), (LADO, LADO), interpolation=cv2.INTER_AREA), 84))
        for parte, q in (("cabelo", 82), ("barba", 74)):
            f = f"{OBRA}/cam/{i}_{parte}.png"
            if os.path.exists(f) and not d.get("sem_" + parte):
                im = reduz(f)
                if parte == "cabelo":
                    im = tira_soltos(arredonda_topo(im))
                    d["cabeleira"] = dict(d["cabeleira"], vazio=lado_vazio(im, couro))
                if parte == "barba":
                    im = apara_barba(im)
                    w = im[..., 3] > 140
                    if w.sum() > 60:
                        d["pelos"] = dict(d["pelos"], luz=round(float((im[w][:, :3] @ np.array([.114, .587, .299])).mean() / 255), 3))
                im, caixa = corta(im)
                d[parte] = P.poe(webp(im, q)) + caixa
            d.pop("sem_" + parte, None)
        pessoas.append(d)
    P.fecha()
    desvio = np.round((forma - molde["canon"][None]) * 32).clip(-32767, 32767).astype("<i2")
    esc = np.abs(molde["modos"]).max((1, 2)) / 127
    modos = np.round(molde["modos"] / esc[:, None, None]).astype(np.int8)
    partes = {
        "canon": molde["canon"].astype("<f4"), "tri": molde["tri"].astype("<i4"), "prof": molde["prof"].astype("<f4"),
        "pesos": (molde["pesos"].clip(0, 1) * 255).astype(np.uint8), "escala": esc.astype("<f4"), "modos": modos, "formas": desvio,
    }
    onde, buf = {}, b""
    for k, v in partes.items():
        b = v.tobytes()
        onde[k] = [len(buf), len(b)]
        buf += b
    for k in (1, 2, 3):
        im = cv2.imread(f"{OBRA}/mascara{k}.png", cv2.IMREAD_UNCHANGED)
        b = io.BytesIO()
        Image.fromarray(im[..., [2, 1, 0, 3]]).save(b, "WEBP", lossless=True, exact=True, method=6)
        onde[f"mascara{k}"] = [len(buf), len(b.getvalue())]
        buf += b.getvalue()
    open(f"{SAIDA}/molde.bin", "wb").write(buf)
    indice = {"lado": LADO, "pontos": n, "medidas": [str(x) for x in molde["nomes"]], "molde": onde, "pessoas": pessoas}
    json.dump(indice, open(f"{SAIDA}/rostos.json", "w"), separators=(",", ":"), ensure_ascii=False)
    print(len(pessoas), "pessoas", {os.path.basename(f): round(os.path.getsize(f) / 1e6, 2) for f in sorted(glob.glob(f"{SAIDA}/*"))})


if __name__ == "__main__":
    main()
