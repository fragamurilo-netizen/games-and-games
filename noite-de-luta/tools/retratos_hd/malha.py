"""Malha comum a todas as cabeças: 478 marcos do rosto e pontos em volta.

Cada base vira a mesma malha com posições próprias. A textura de cada uma é
desdobrada no quadro da cabeça média, onde os olhos, o nariz e a boca de
todos caem no mesmo lugar.
"""
import os
import cv2
import numpy as np
from scipy.interpolate import RBFInterpolator
from scipy.spatial import Delaunay
import fontes

LADO = 1024
OLHO_Y = 0.385      # altura das pupilas no quadro médio
DIPU = 0.2055       # distância entre as pupilas, em frações do quadro
OVAL = [10, 338, 297, 332, 284, 251, 389, 356, 454, 323, 361, 288, 397, 365, 379, 378, 400, 377,
        152, 148, 176, 149, 150, 136, 172, 58, 132, 93, 234, 127, 162, 21, 54, 103, 67, 109]


def alinha(p):
    """Semelhança que põe as pupilas no lugar do quadro. Devolve pontos e a matriz 2x3."""
    a, b = p[468, :2], p[473, :2]
    if a[0] > b[0]:
        a, b = b, a
    d = b - a
    s = DIPU * LADO / np.hypot(*d)
    t = -np.arctan2(d[1], d[0])
    R = s * np.array([[np.cos(t), -np.sin(t)], [np.sin(t), np.cos(t)]])
    c = np.array([0.5 * LADO, OLHO_Y * LADO]) - R @ ((a + b) / 2)
    q = p.copy()
    q[:, :2] = p[:, :2] @ R.T + c
    q[:, 2] = (p[:, 2] - p[OVAL, 2].mean()) * s
    return q, np.hstack([R, c[:, None]]).astype(np.float32)


def fora(media):
    """Pontos fora do oval: anéis que se abrem até a borda do quadro."""
    c = np.array([0.5 * LADO, 0.43 * LADO])
    oval = media[OVAL, :2]
    pts = []
    for k in (1.10, 1.24, 1.42, 1.66, 2.0):
        n = 40
        ang = np.linspace(0, 2 * np.pi, n, endpoint=False)
        av = np.arctan2(oval[:, 1] - c[1], oval[:, 0] - c[0])
        r = np.hypot(oval[:, 0] - c[0], oval[:, 1] - c[1])
        o = np.argsort(av)
        rr = np.interp(ang, np.concatenate([av[o] - 2 * np.pi, av[o], av[o] + 2 * np.pi]), np.tile(r[o], 3))
        pts.append(np.stack([c[0] + np.cos(ang) * rr * k, c[1] + np.sin(ang) * rr * k], 1))
    pts = np.concatenate(pts)
    ok = (pts > 14).all(1) & (pts < LADO - 14).all(1)
    g = np.linspace(0, LADO, 9)
    borda = [(x, y) for x in g for y in g if x in (0, LADO) or y in (0, LADO)]
    return np.concatenate([pts[ok], np.array(borda)]).astype(np.float32)


class Malha:
    def __init__(self, formas, extras_por_base):
        """formas: (n, 478, 3) já alinhadas. extras: (n, k, 2) com orelhas e pescoço."""
        self.media = formas.mean(0)
        self.extra_media = extras_por_base.mean(0)
        self.fora = fora(self.media)
        # Afasta os anéis dos pontos medidos nas orelhas e no pescoço.
        d = np.linalg.norm(self.fora[:, None] - self.extra_media[None], axis=2).min(1)
        self.fora = self.fora[d > 26]
        self.canon = np.concatenate([self.media[:, :2], self.extra_media, self.fora]).astype(np.float32)
        self.tri = Delaunay(self.canon).simplices.astype(np.int32)
        self.n = len(self.canon)
        self._raster()

    def _raster(self):
        d = Delaunay(self.canon)
        self.tri = d.simplices.astype(np.int32)
        y, x = np.mgrid[0:LADO, 0:LADO].astype(np.float32)
        q = np.stack([x.ravel() + 0.5, y.ravel() + 0.5], 1)
        s = d.find_simplex(q)
        T = d.transform[s]
        b = np.einsum("nij,nj->ni", T[:, :2], q - T[:, 2])
        self.px_t = self.tri[s]
        self.px_b = np.concatenate([b, 1 - b.sum(1, keepdims=True)], 1).astype(np.float32)

    def forma(self, p, extra):
        """Posição de todos os pontos numa base (quadro já alinhado)."""
        src = np.concatenate([self.media[OVAL, :2], self.extra_media])
        dst = np.concatenate([p[OVAL, :2], extra])
        borda = np.array([(x, y) for x in (0, LADO / 2, LADO) for y in (0, LADO) if True] + [(0, LADO / 2), (LADO, LADO / 2)], np.float32)
        src2 = np.concatenate([src, borda])
        delta = np.concatenate([dst - src, np.zeros_like(borda)])
        f = RBFInterpolator(src2, delta, kernel="thin_plate_spline", smoothing=60.0, degree=1)
        return np.concatenate([p[:, :2], extra, self.fora + f(self.fora)]).astype(np.float32)

    def desdobra(self, img, pos, inv=None, interp=cv2.INTER_CUBIC, borda=cv2.BORDER_REPLICATE):
        """img no quadro alinhado (ou original com `inv`: alinhado -> original)."""
        m = (pos[self.px_t] * self.px_b[..., None]).sum(1)
        if inv is not None:
            m = m @ inv[:, :2].T + inv[:, 2]
        m = m.reshape(LADO, LADO, 2).astype(np.float32) - 0.5
        return cv2.remap(img, m[..., 0], m[..., 1], interp, borderMode=borda)
