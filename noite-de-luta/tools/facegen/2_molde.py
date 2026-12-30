"""O molde: malha média estendida, forma de cada pessoa, relevo, máscaras e o deslocamento de cada medida.
Os 488 primeiros pontos não mudam. O crânio e os ombros médios saem de `referencia`, gente raspada de frente."""
import glob, json, os, sys
import cv2
import numpy as np
from quadro import *
import medidas

REFERENCIA = [f"tm{k:03d}" for k in range(8)] + [f"tw{k:03d}" for k in range(4)] + ["nm000", "v000"]


def abre(i):
    d = np.load(f"{OBRA}/ler/{i}.npz")
    a = cv2.imread(f"{OBRA}/ler/{i}.png", -1)[..., 3].astype(np.float32) / 255
    return d, a


def tampa(v):
    """Preenche raio que não achou nada com os vizinhos."""
    k = np.arange(len(v))
    ok = np.isfinite(v)
    return np.interp(k, k[ok], v[ok])


def medida(i):
    d, a = abre(i)
    p = d["p"][:, :2].astype(float)
    seg = d["seg"]
    k = seg.shape[0] / LADO
    c = tampa(cranio(a))
    # Raio perto da orelha pega a orelha: a linha do crânio ali continua a da têmpora.
    dir_ = np.stack([np.cos(ANG), np.sin(ANG)], 1)
    oval = np.linalg.norm(Malha.linha_testa(p) - CENTRO, axis=1)
    for q in (0, 1, RAIOS - 2, RAIOS - 1):
        c[q] = min(c[q], oval[q] * 1.06)
    # Orelhas: topo, ponto mais de fora e lóbulo de cada lado da imagem.
    e = []
    ant = ANTIGO["canon"][478:488]
    for lado in (0, 1):
        m = np.isin(seg, (OR_E, OR_D))
        meio = int((513 - X0) * k)
        m[:, meio:] &= lado == 1
        m[:, :meio] &= lado == 0
        n, r, st, _ = cv2.connectedComponentsWithStats(m.astype(np.uint8))
        if n < 2 or st[1:, 4].max() < 160:
            e += [ant[lado * 3 + q] + [(p[234, 0] - ANTIGO["canon"][234, 0]) if lado == 0 else (p[454, 0] - ANTIGO["canon"][454, 0]), 0] for q in range(3)]
            continue
        y, x = np.nonzero(r == 1 + st[1:, 4].argmax())
        x, y = x / k + X0, y / k + Y0
        h = y.max() - y.min()
        fora = np.percentile(x, 1.5 if lado == 0 else 98.5)
        e += [np.array([x[y < y.min() + .12 * h].mean(), y.min()]), np.array([fora, y[np.abs(x - fora) < 5].mean()]), np.array([x[y > y.max() - .12 * h].mean(), y.max()])]
    # Pescoço em duas alturas abaixo do queixo, pela silhueta.
    for dy in (34, 78):
        yy = min(p[152, 1] + dy, 1040)
        lin = a[int((yy - Y0) * a.shape[0] / LADO)]
        x = np.nonzero(lin > .5)[0] / a.shape[0] * LADO + X0
        x = x[(x > 130) & (x < 900)]
        e += [np.array([x.min(), yy]), np.array([x.max(), yy])]
    return np.concatenate([p, np.array(e)]), c, ombros(a), d["p"][:, 2]


d_, g_ = molde_antigo()
C0 = g_("canon", "<f4").reshape(-1, 2)
ANTIGO = {"canon": C0, "nomes": d_["medidas"]}


def deg(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def malha():
    f = f"{OBRA}/molde_ref.npz"
    if not os.path.exists(f):
        R = [medida(i) for i in REFERENCIA]
        c = np.nanmedian([r[1] for r in R], 0)
        c = (c + c[::-1]) / 2
        o = np.nanmedian([r[2] for r in R], 0)
        esp = o[1] * [-1, 1] + [1026, 0]
        o[0] = (o[0] + esp) / 2
        o[1] = o[0] * [-1, 1] + [1026, 0]
        np.savez(f, c=c, o=o)
    z = np.load(f)
    return Malha(C0[:488].astype(float), z["c"], z["o"].reshape(-1, 2))


if __name__ == "__main__":
    M = malha()
    print(M.n, "pontos,", len(M.tri), "triângulos; crânio", M.cran.round().astype(int))
    print("ombro", M.completo[M.i["ombro"]].round().astype(int).tolist())
    v = np.zeros((1024, 1024, 3), np.uint8)
    q = sub(M.canon, 1024 / LADO)
    for t in M.tri:
        cv2.polylines(v, [q[t].astype(np.int32)], True, (90, 200, 90), 1, cv2.LINE_AA)
    im = cv2.imread(f"{OBRA}/ler/{sys.argv[1] if len(sys.argv) > 1 else 'tm001'}.png", -1).astype(np.float32) / 255
    p, c, o, _ = medida(sys.argv[1] if len(sys.argv) > 1 else "tm001")
    pos = M.forma(p, c, o)
    u = M.desdobra(im, pos)
    w = (im[..., :3] * im[..., 3:] * 255).astype(np.uint8).copy()
    for x, y in sub(pos, 1024 / LADO):
        cv2.circle(w, (int(x), int(y)), 2, (0, 255, 0), -1)
    cv2.imwrite("/tmp/fg/malha.png", np.hstack([v, w, (u[..., :3].clip(0, 1) * u[..., 3:].clip(0, 1) * 255).astype(np.uint8)]))
