"""Texturas na cabeça média. Pele: a foto raspada inteira. Cabelo e barba: a diferença entre a mesma pessoa com e sem fios,
já com a sombra que o fio faz na pele. Uso: 3_camadas.py pele|fios [ids]"""
import json, os, sys
import cv2
import numpy as np
from quadro import *
import importlib
molde = importlib.import_module("2_molde")

PX = 1024
LUM = np.array([.299, .587, .114], np.float32)
M = None


def deg(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def borra(x, s):
    if s < 10:
        return cv2.GaussianBlur(x, (0, 0), s)
    k = 4 if s < 40 else 8
    y = cv2.resize(x, (PX // k, PX // k), interpolation=cv2.INTER_AREA)
    return cv2.resize(cv2.GaussianBlur(y, (0, 0), s / k), (PX, PX), interpolation=cv2.INTER_LINEAR)


def estende(x, m, escalas=(5, 12, 26, 60, 140)):
    """Continua `x` para fora de `m` com médias cada vez mais largas."""
    out, w = x * m[..., None], m.copy()
    for s in escalas:
        n, d = borra(x * m[..., None], s), borra(m, s)
        k = (1 - w) * np.clip(d * 12, 0, 1)
        out += n / np.maximum(d, 1e-4)[..., None] * k[..., None]
        w += k
    return out / np.maximum(w, 1e-4)[..., None]


def foto(i):
    return cv2.cvtColor(cv2.imread(f"{OBRA}/ler/{i}.png", -1), cv2.COLOR_BGRA2RGBA).astype(np.float32) / 255


GY, GX = np.mgrid[0:PX, 0:PX].astype(np.float32)
UX, UY = X0 + (GX + .5) * LADO / PX, Y0 + (GY + .5) * LADO / PX
R = np.abs(UX - 513)


def dentro_do_rosto():
    m = np.zeros((PX, PX), np.uint8)
    cv2.fillPoly(m, [sub(M.canon[OVAL], PX / LADO).astype(np.int32)], 1)
    return m


def pele(i):
    im = foto(i)
    p, c, o, _ = molde.medida(i)
    pos = M.forma(p, c, o)
    np.savez(f"{OBRA}/cam/{i}.npz", pos=pos)
    pm = im.copy()
    pm[..., :3] *= pm[..., 3:]
    u = M.desdobra(pm, pos)
    a = u[..., 3].clip(0, 1)
    cor = (u[..., :3] / np.maximum(a, .02)[..., None]).clip(0, 1)
    # Fora da figura a cor continua: a redução da textura não pode puxar o fundo para a borda.
    cheio = (a > .97).astype(np.float32)
    ext = estende(cor, cheio, (3, 8, 20, 60))
    k = np.clip((a - .5) / .45, 0, 1)[..., None]
    cor = cor * k + ext * (1 - k)
    pano = cv2.resize(np.load(f"{OBRA}/ler/{i}.npz")["pano"], (PX, PX), interpolation=cv2.INTER_LINEAR).astype(np.float32) / 255
    pano = M.desdobra(np.dstack([pano] * 3), pos, cv2.INTER_LINEAR)[..., 0] * (UY > 800) if i[1] == "w" or MULHER.get(i) else np.zeros_like(a)
    if pano.max() > 0:
        pano = pano * (1 - deg(.20, .36, borra(cor, 1.2) @ LUM))
    pele_ = (dentro_do_rosto() > 0) & (((np.abs(R - 105) < 45) & (np.abs(UY - 520) < 40)) | ((R < 90) & (np.abs(UY - 285) < 28)))
    tom = np.median(cor[pele_], 0)
    np.savez(f"{OBRA}/cam/{i}.npz", pos=pos, tom=tom, pano=pano.astype(np.float16) if pano.max() > 0 else np.zeros(1))
    cv2.imwrite(f"{OBRA}/cam/{i}_pele.png", cv2.cvtColor((np.dstack([cor, a]) * 255 + .5).astype(np.uint8), cv2.COLOR_RGBA2BGRA))


INTERNOS = [i for i in range(478) if i not in OVAL]


def fios(h):
    """Separa os fios da foto `h` da pele da mesma pessoa raspada."""
    b, i = h["base"], h["id"]
    S = foto(b)
    H = foto(i)
    dS, dH = np.load(f"{OBRA}/ler/{b}.npz"), np.load(f"{OBRA}/ler/{i}.npz")
    pos = np.load(f"{OBRA}/cam/{b}.npz")["pos"].astype(float)
    # A foto editada repete a pose. O que mudou um pouco de lugar por dentro do rosto é acompanhado.
    d = (dH["p"][:, :2] - dS["p"][:, :2]).astype(float)
    posH = pos.copy()
    src = np.concatenate([pos[INTERNOS[::3]], pos[OVAL], pos[488:]])
    dlt = np.concatenate([d[INTERNOS[::3]], np.tile(np.median(d[INTERNOS], 0), (len(OVAL), 1)), np.zeros((M.n - 488, 2))])
    f = RBFInterpolator(src, dlt, kernel="thin_plate_spline", smoothing=400., degree=1)
    posH += f(pos)

    def abre(im, q):
        pm = im.copy()
        pm[..., :3] *= pm[..., 3:]
        u = M.desdobra(pm, q)
        return u[..., :3].clip(0, 1), u[..., 3].clip(0, 1)
    PS, AS = abre(S, pos)
    PH, AH = abre(H, posH)
    cab = M.desdobra(np.dstack([cv2.resize(dH["cab"], (PX, PX)).astype(np.float32) / 255] * 3), posH, cv2.INTER_LINEAR)[..., 0].clip(0, 1)
    rosto = dentro_do_rosto().astype(np.float32)
    # A exposição das duas fotos varia um pouco: iguala pela pele que as duas mostram.
    vis = (AS > .98) & (AH > .98) & (cab < .1) & (UY > 260) & (UY < 560) & (R < 190)
    ganho = np.median(PH[vis] / np.maximum(PS[vis], .02), 0)
    PH = (PH / ganho).clip(0, 1)
    yS, yH = PS @ LUM, PH @ LUM
    fem = h["fem"]
    # Região de cada camada na cabeça média.
    olhos = deg(1.15, .85, np.minimum(np.hypot((UX - 410) / 82, (UY - 372) / 66), np.hypot((UX - 616) / 82, (UY - 372) / 66)))
    zona_barba = deg(455, 520, UY) * np.maximum(deg(150, 185, R) * rosto, deg(555, 580, UY)) * (1 - deg(300, 330, R - .55 * np.clip(UY - 760, 0, 300)))
    # Fora do rosto a barba só desce do queixo: ao lado do pescoço o que há é trança ou cabelo comprido.
    zona_barba *= np.maximum(cv2.dilate(rosto, np.ones((25, 25))), deg(700, 730, UY) * (1 - deg(118, 160, R)))
    labio = np.zeros((PX, PX), np.uint8)
    cv2.fillPoly(labio, [sub(M.canon[[61, 185, 40, 39, 37, 0, 267, 269, 270, 409, 291, 375, 321, 405, 314, 17, 84, 181, 91, 146]], PX / LADO).astype(np.int32)], 1)
    labio = cv2.GaussianBlur(cv2.erode(labio, np.ones((3, 3))).astype(np.float32), (0, 0), 1.5)
    out = {}
    for parte in ("cabelo", "barba"):
        if parte == "barba" and (fem or h["barba"].startswith("no ")):
            continue
        careca = parte == "cabelo" and h["cabelo"].startswith("shaved head")
        if careca:
            continue
        razao = (yH + .02) / (yS + .02)
        if parte == "cabelo":
            certo = (cv2.erode((cab > .75).astype(np.uint8), np.ones((9, 9))) > 0) & (AH > .95) & ((UY < 560) | (R > 210))
            zona = np.maximum(cv2.dilate((cab > .35).astype(np.uint8), np.ones((31, 31))), (AS < .6)).astype(np.float32)
            zona = borra(zona, 5) * (1 - olhos)
            if not fem:
                # A costeleta e a barba são da outra camada.
                zona *= 1 - zona_barba * (AS > .5)
        else:
            certo = (borra(razao, 3) < .62) & (zona_barba > .8) & (labio < .1)
            zona = zona_barba * (1 - labio)
        n = int(certo.sum())
        if n < 400:
            if parte == "cabelo":
                print(i, parte, "vazio", n)
                continue
            escuro = np.array([.13, .10, .085], np.float32)
        else:
            y = yH[certo]
            escuro = PH[certo][y <= np.percentile(y, 30)].mean(0)
        G = np.tile(escuro.astype(np.float32), (PX, PX, 1))
        if n >= 400:
            # A cor do fio varia pela cabeça (raiz, pontas, luz): segue a vizinhança, puxada para o escuro.
            loc = estende(PH, certo.astype(np.float32), (9, 26, 70, 160))
            G = np.minimum(loc, .55 * loc + .45 * G) if escuro @ LUM < .33 else loc
        fundo = PS
        num = ((PH - fundo) * (G - fundo)).sum(2)
        den = ((G - fundo) ** 2).sum(2)
        a0 = np.clip(num / (den + .0015), 0, 1.15)
        a0 = np.clip((a0 - .07) / .86, 0, 1)
        conf = deg(.02, .09, den)
        if parte == "cabelo":
            macio = borra(np.maximum(cab, 0), 1.6)
            a0 = a0 * conf + np.maximum(a0, deg(.25, .85, macio)) * (1 - conf)
            cheio = deg(.50, .80, borra(np.where(certo, np.maximum(a0, .0), a0), 7)) * deg(.5, .9, borra(cab, 3))
            a0 = a0 * (1 - cheio) + np.maximum(a0, .97) * cheio
        else:
            cheio = deg(.60, .88, borra(a0, 5))
            a0 = a0 * (1 - cheio) + np.maximum(a0, .95) * cheio
        a = a0 * np.where(AS > .5, zona, 1 if parte == "cabelo" else zona)
        # Fora da cabeça raspada o que existe é fio: a transparência é a da silhueta.
        sil = np.clip((AH - AS) / np.maximum(1 - AS, .02), 0, 1)
        fora = 1 - deg(.35, .95, AS)
        longe = deg(720, 790, UY) * (1 - deg(.35, .6, borra(cab, 6))) if parte == "cabelo" else 1 - deg(660, 700, UY) * deg(195, 160, R)
        a = a * (1 - fora) + sil * fora * (1 - longe)
        # Só vale o que está perto de fio de verdade: sobra fora a diferença de contorno entre as duas fotos.
        if parte == "cabelo":
            semente = cv2.erode((cab > .5).astype(np.uint8), np.ones((7, 7)))
            # Na altura da orelha as duas silhuetas nunca batem: ali só o que a leitura chama de cabelo.
            a *= 1 - deg(352, 384, UY) * (1 - deg(.15, .5, borra(cab, 3)))
            a *= deg(.10, .45, borra(cv2.dilate(semente, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (61, 61))).astype(np.float32), 9))
        else:
            a *= deg(1110, 1040, UY) * (1 - deg(205, 222, R) * deg(640, 600, UY))
            denso = borra(a, 7)
            semente = (denso > np.where(dentro_do_rosto() > 0, .16, .42)) & (borra((a > .3).astype(np.float32), 16) > .10)
            n_, rot, est, _ = cv2.connectedComponentsWithStats(semente.astype(np.uint8))
            fica = np.zeros_like(rot, bool)
            for q in range(1, n_):
                m_ = rot == q
                # Pedaço que mora só no pescoço ou no ombro é sombra, não barba.
                if est[q, 4] > 420 and cv2.distanceTransform(m_.astype(np.uint8), cv2.DIST_L2, 3).max() > 7 and (dentro_do_rosto() > 0)[m_].mean() > .12: fica |= m_
            a *= deg(.10, .5, borra(cv2.dilate(fica.astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (31, 31))).astype(np.float32), 6))
        F = (PH - (1 - a)[..., None] * PS) / np.maximum(a, .05)[..., None]
        k = deg(.12, .55, a)[..., None]
        F = (F.clip(0, 1) * k + G * (1 - k)).clip(0, 1)
        # Borda com resto do fundo claro ou de pele: o fio ali não brilha mais que o miolo.
        yF, teto = F @ LUM, G @ LUM * 1.7 + .05
        F *= np.where((a < .95) & (yF > teto), teto / np.maximum(yF, .02), 1)[..., None]
        # Sombra do fio na pele em volta: escurece a pele de quem receber a camada.
        if parte == "cabelo":
            perto = borra((a > .5).astype(np.float32), 14) * (AS > .9) * (1 - olhos)
            sombra = np.clip(1 - borra(np.where(a < .3, razao, 1), 5), 0, .4) * deg(.03, .3, perto)
            t = 1 - (1 - a) * (1 - sombra)
            F = F * (a / np.maximum(t, .02))[..., None]
            a = t
        w = a > .9
        cor = F[w].mean(0) if w.sum() > 200 else escuro
        # Contorno sem cor de fundo.
        ext = estende(F, (a > .5).astype(np.float32), (3, 9, 24, 60))
        kk = deg(.04, .4, a)[..., None]
        F = F * kk + ext * (1 - kk)
        out[parte] = (F, a, cor)
        cv2.imwrite(f"{OBRA}/cam/{i}_{parte}.png", cv2.cvtColor((np.dstack([F, a]).clip(0, 1) * 255 + .5).astype(np.uint8), cv2.COLOR_RGBA2BGRA))
    np.savez(f"{OBRA}/cam/{i}.npz", **{f"cor_{k}": v[2] for k, v in out.items()}, ganho=ganho)
    return out


MULHER = {}
if __name__ == "__main__":
    os.makedirs(f"{OBRA}/cam", exist_ok=True)
    cv2.setNumThreads(int(os.environ.get("FIOS", "2")))
    V = json.load(open(f"{OBRA}/antigo.json"))["pessoas"]
    MULHER.update({f"v{k:03d}": bool(p["fem"]) for k, p in enumerate(V)})
    M = molde.malha()
    H = {h["id"]: h for h in json.load(open(f"{OBRA}/cabelos.json"))}
    if sys.argv[1] == "pele":
        ids = sys.argv[2:] or sorted(f[:-4] for f in os.listdir(f"{OBRA}/ler") if f.endswith(".npz") and f[0] in "nvt" and not os.path.exists(f"{OBRA}/cam/{f[:-4]}_pele.png"))
        for i in ids:
            pele(i)
            print(i, flush=True)
    else:
        ids = sys.argv[2:] or [i for i in H if os.path.exists(f"{OBRA}/ler/{i}.npz") and os.path.exists(f"{OBRA}/cam/{H[i]['base']}.npz") and not os.path.exists(f"{OBRA}/cam/{i}.npz")]
        for i in ids:
            fios(H[i])
            print(i, flush=True)
