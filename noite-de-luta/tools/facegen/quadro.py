"""Quadro e malha dos retratos 5 (FaceGen). A foto inteira de cada pessoa, da cabeça aos ombros, vira uma
textura só no quadro estendido. Os 478 marcos do rosto e os 10 pontos antigos de orelha e pescoço ficam na
mesma ordem e no mesmo lugar do molde de 2026-12: saves e atletas medidos continuam valendo."""
import json, os
import cv2
import numpy as np
from scipy.interpolate import LinearNDInterpolator, NearestNDInterpolator, RBFInterpolator
from scipy.spatial import Delaunay

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OBRA = os.environ.get("FACEGEN_OBRA", "/opt/w/prod")
L = 1024                      # unidade: a cabeça média ocupa um quadro de 1024
X0, Y0, LADO = -61.44, -21.8, 1146.88   # quadro estendido (1,12), que chega aos ombros
OLHO_Y, DIPU = 0.385, 0.2055
OVAL = [10, 338, 297, 332, 284, 251, 389, 356, 454, 323, 361, 288, 397, 365, 379, 378, 400, 377,
        152, 148, 176, 149, 150, 136, 172, 58, 132, 93, 234, 127, 162, 21, 54, 103, 67, 109]
TESTA = [127, 162, 21, 54, 103, 67, 109, 10, 338, 297, 332, 284, 251, 389, 356]
CENTRO = np.array([513.0, 400.0])
RAIOS = 25                    # contorno do crânio, de uma orelha à outra pelo alto
ANG = np.radians(np.linspace(-172, -8, RAIOS))
PIVO = np.array([[-90.0, 690.0], [1116.0, 690.0]])   # de onde se olha o pescoço e o ombro
RAMPA = np.radians([4, 14, 25, 36, 47, 58, 69, 80])
PELE, NARIZ, _, OLHO_E, OLHO_D, SOBR_E, SOBR_D, OR_E, OR_D, DENTES, LABIO_S, LABIO_I, CABELO, CHAPEU, BRINCO, COLAR, PESCOCO, ROUPA = range(1, 19)


def molde_antigo():
    d = json.load(open(f"{RAIZ}/data/retratos/rostos.json")) if not os.path.exists(f"{OBRA}/antigo.json") else json.load(open(f"{OBRA}/antigo.json"))
    b = open(f"{OBRA}/antigo.bin", "rb").read()
    m = d["molde"]
    return d, lambda k, t: np.frombuffer(b[m[k][0]:m[k][0] + m[k][1]], t)


def alinha(p):
    """Semelhança que põe as pupilas no lugar do quadro. Pontos (n,3) e a matriz 2x3 foto -> quadro."""
    a, b = p[468, :2], p[473, :2]
    if a[0] > b[0]:
        a, b = b, a
    d = b - a
    s = DIPU * L / np.hypot(*d)
    t = -np.arctan2(d[1], d[0])
    R = s * np.array([[np.cos(t), -np.sin(t)], [np.sin(t), np.cos(t)]])
    c = np.array([0.5 * L, OLHO_Y * L]) - R @ ((a + b) / 2)
    q = p.copy()
    q[:, :2] = p[:, :2] @ R.T + c
    q[:, 2] = (p[:, 2] - p[OVAL, 2].mean()) * s
    return q, np.hstack([R, c[:, None]])


def raios(alfa, centro, angulos, r0, r1, passo=1.0):
    """Última distância em que cada raio ainda encontra a figura. `alfa` no quadro estendido, `centro` em unidades."""
    k = alfa.shape[0] / LADO
    r = np.arange(r0, r1, passo)
    out = []
    for a in angulos:
        x = ((centro[0] + np.cos(a) * r - X0) * k).astype(np.float32)
        y = ((centro[1] + np.sin(a) * r - Y0) * k).astype(np.float32)
        v = cv2.remap(alfa, x[None], y[None], cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)[0]
        out.append((r, v))
    return out


def cranio(alfa):
    """Raio do crânio em cada ângulo, de uma cabeça raspada."""
    R = []
    for r, v in raios(alfa, CENTRO, ANG, 120, 620):
        d = np.nonzero(v > 0.5)[0]
        R.append(r[d[-1]] if len(d) else np.nan)
    R = np.array(R)
    # Nas pontas o raio encosta na orelha: a linha do crânio segue por dentro dela.
    return R


def ombros(alfa):
    """De fora para dentro: onde cada raio encontra o pescoço ou o ombro. (2, 8, 2)."""
    out = []
    for lado in (0, 1):
        ang = RAMPA if lado == 0 else np.pi - RAMPA
        pts = []
        for a, (r, v) in zip(ang, raios(alfa, PIVO[lado], ang, 20, 700)):
            d = np.nonzero(v > 0.5)[0]
            q = r[d[0]] if len(d) else np.nan
            pts.append(q)
        # Raio que não achou o ombro (corpo fora do quadro) segue os vizinhos.
        q, k = np.array(pts, float), np.arange(len(pts))
        ok = np.isfinite(q)
        q = np.interp(k, k[ok], q[ok])
        out.append(PIVO[lado] + q[:, None] * np.stack([np.cos(ang), np.sin(ang)], 1))
    return np.array(out)


def sub(p, k):
    """Unidades -> pixels de um quadro estendido com k pixels por unidade."""
    return (p - np.array([X0, Y0])) * k


class Malha:
    """478 marcos + 4 orelha/pescoço antigos + contorno do crânio, couro, auréola do cabelo, pescoço e ombros, borda."""

    def __init__(self, canon488, cran, omb):
        self.base = canon488
        n = 488
        ptos = [canon488]
        self.i = {}

        def poe(nome, q):
            nonlocal n
            q = np.asarray(q, float).reshape(-1, 2)
            self.i[nome] = np.arange(n, n + len(q))
            ptos.append(q)
            n += len(q)
        self.cran = cran
        dir_ = np.stack([np.cos(ANG), np.sin(ANG)], 1)
        fio = CENTRO + dir_ * cran[:, None]
        testa = self.linha_testa(canon488)
        for k, t in enumerate((0.36, 0.70)):
            poe(f"couro{k}", testa + (fio - testa) * t)
        poe("cranio", fio)
        poe("aura0", CENTRO + dir_ * (cran[:, None] + 46))
        poe("aura1", CENTRO + dir_[::2] * (cran[::2, None] + 118))
        poe("ombro", omb)
        borda = []
        for x in np.linspace(X0, X0 + LADO, 9):
            for y in (Y0, Y0 + LADO):
                borda.append((x, y))
        for y in np.linspace(Y0, Y0 + LADO, 9)[1:-1]:
            for x in (X0, X0 + LADO):
                borda.append((x, y))
        poe("borda", borda)
        # Em volta das orelhas: sem estes pontos os triângulos vão até a borda do quadro e entortam a orelha.
        poe("orla", self.orla(canon488))
        # Miolo do pescoço e do peito, para a deformação não cruzar.
        poe("peito", [(x, y) for y in (905, 980, 1055) for x in (330, 420, 513, 606, 696)])
        self.canon = np.concatenate(ptos).astype(np.float32)
        d = np.linalg.norm(self.canon[:, None] - self.canon[None], axis=2)
        d[np.tril_indices(n)] = 99
        # Um ponto novo colado num antigo criaria triângulos sem área.
        ruins = [b for a, b in zip(*np.nonzero(d < 9)) if b >= 488]
        fica = np.array([k for k in range(n) if k not in ruins])
        # A largura antiga do pescoço (484 a 487) continua medida, mas não entra nos triângulos: cai em cima da linha do ombro.
        # Da íris fica só o centro: o alto dela mora debaixo da pálpebra e rasgaria o olho fechado.
        self.livres = np.array([k for k in range(len(fica)) if k not in (484, 485, 486, 487, 469, 470, 471, 472, 474, 475, 476, 477)])
        novo = -np.ones(n, int)
        novo[fica] = np.arange(len(fica))
        self.completo, self.fica, self.novo = self.canon, fica, novo
        self.canon = self.canon[fica]
        self.n = len(fica)
        self._raster()

    @staticmethod
    def orla(p):
        out = []
        for a in (478, 481):
            s = -1 if a == 478 else 1
            topo, fora, lob = p[a], p[a + 1], p[a + 2]
            out += [topo + [s * -14, -34], topo + [s * 26, -26], fora + [s * 34, -8], (fora + lob) / 2 + [s * 38, 10], lob + [s * 34, 26], lob + [s * 26, 78]]
        return np.array(out)

    @staticmethod
    def linha_testa(p):
        """Onde cada raio do crânio cruza o alto do oval do rosto."""
        o = p[OVAL, :2] - CENTRO
        a = np.arctan2(o[:, 1], o[:, 0])
        r = np.hypot(o[:, 0], o[:, 1])
        k = np.argsort(a)
        rr = np.interp(ANG, np.concatenate([a[k] - 2 * np.pi, a[k], a[k] + 2 * np.pi]), np.tile(r[k], 3))
        return CENTRO + np.stack([np.cos(ANG), np.sin(ANG)], 1) * rr[:, None]

    def _raster(self, px=1024):
        d = Delaunay(self.canon[self.livres])
        self.tri = self.livres[d.simplices].astype(np.int32)
        self.px = px
        k = LADO / px
        y, x = np.mgrid[0:px, 0:px]
        q = np.stack([X0 + (x.ravel() + .5) * k, Y0 + (y.ravel() + .5) * k], 1)
        s = d.find_simplex(q)
        s = np.where(s < 0, 0, s)
        T = d.transform[s]
        b = np.einsum("nij,nj->ni", T[:, :2], q - T[:, 2])
        self.px_t = self.tri[s]
        self.px_b = np.concatenate([b, 1 - b.sum(1, keepdims=True)], 1).astype(np.float32)

    def forma(self, p488, cran, omb):
        """Todos os pontos desta pessoa, em unidades."""
        dir_ = np.stack([np.cos(ANG), np.sin(ANG)], 1)
        fio = CENTRO + dir_ * cran[:, None]
        testa = self.linha_testa(p488)
        i = self.i
        out = self.completo.astype(float).copy()
        out[:488] = p488
        for k, t in enumerate((0.36, 0.70)):
            out[i[f"couro{k}"]] = testa + (fio - testa) * t
        out[i["cranio"]] = fio
        out[i["aura0"]] = CENTRO + dir_ * (cran[:, None] + 46)
        out[i["aura1"]] = CENTRO + dir_[::2] * (cran[::2, None] + 118)
        out[i["ombro"]] = omb.reshape(-1, 2)
        # A lateral do quadro sobe e desce com a ponta do ombro: a silhueta chega à borda sem degrau.
        b = i["borda"]
        for lado, x in ((0, X0), (1, X0 + LADO)):
            fim = omb.reshape(2, -1, 2)[lado, -1]
            antes = self.completo[i["ombro"]].reshape(2, -1, 2)[lado, -1]
            m = b[(np.abs(self.completo[b, 0] - x) < 1) & (np.abs(self.completo[b, 1] - Y0) > 1) & (np.abs(self.completo[b, 1] - Y0 - LADO) > 1)]
            y = self.completo[m, 1]
            t = np.where(y < antes[1], np.clip((y - 420) / (antes[1] - 420), 0, 1), np.clip((Y0 + LADO - y) / (Y0 + LADO - antes[1]), 0, 1))
            out[m, 1] = y + np.clip(fim[1] - antes[1], -130, 90) * t
        out[i["orla"]] = self.orla(p488)
        src = np.concatenate([self.completo[OVAL], self.completo[484:488], self.completo[i["ombro"]], self.completo[i["borda"]]])
        dst = np.concatenate([out[OVAL], out[484:488], out[i["ombro"]], out[i["borda"]]])
        f = RBFInterpolator(src, dst - src, kernel="thin_plate_spline", smoothing=20.0, degree=1)
        out[i["peito"]] += f(self.completo[i["peito"]])
        return out[self.fica]

    def desdobra(self, img, pos, interp=cv2.INTER_LANCZOS4):
        """Imagem no quadro estendido (quadrada) -> mesma imagem na cabeça média."""
        m = (pos[self.px_t] * self.px_b[..., None]).sum(1)
        m = sub(m, img.shape[0] / LADO).reshape(self.px, self.px, 2).astype(np.float32) - 0.5
        return cv2.remap(img, m[..., 0], m[..., 1], interp, borderMode=cv2.BORDER_REPLICATE)
