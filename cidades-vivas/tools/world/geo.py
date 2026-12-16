"""Geometria do assador: curvas, contornos fractais, rasterização e campos de distância."""
import math
import numpy as np
from PIL import Image, ImageDraw


class Grid:
    """Grade do mundo: pontos em x = X0 + i*R, z = Z0 + j*R (arrays [j, i])."""

    def __init__(self, x0, z0, x1, z1, res):
        self.x0, self.z0, self.res = x0, z0, res
        self.w = int(round((x1 - x0) / res)) + 1
        self.h = int(round((z1 - z0) / res)) + 1
        self.xs = x0 + np.arange(self.w) * res
        self.zs = z0 + np.arange(self.h) * res

    def shape(self):
        return (self.h, self.w)

    def to_px(self, pts):
        pts = np.asarray(pts, dtype=np.float64)
        return np.stack([(pts[:, 0] - self.x0) / self.res, (pts[:, 1] - self.z0) / self.res], axis=1)

    def mesh(self):
        return np.meshgrid(self.xs, self.zs)

    def polygon_mask(self, pts, value=1, into=None, scale=1):
        """Máscara de polígono (pontos em metros). scale>1 rasteriza mais fino e reduz (borda suave)."""
        if into is None:
            img = Image.new("L", (self.w * scale, self.h * scale), 0)
        else:
            img = into
        px = self.to_px(pts) * scale
        ImageDraw.Draw(img).polygon([tuple(p) for p in px], fill=value)
        return img

    def mask_array(self, polys, scale=2):
        img = Image.new("L", (self.w * scale, self.h * scale), 0)
        d = ImageDraw.Draw(img)
        for pts in polys:
            px = self.to_px(pts) * scale + (scale - 1) * 0.5
            d.polygon([tuple(p) for p in px], fill=255)
        if scale > 1:
            img = img.resize((self.w, self.h), Image.BILINEAR)
        return np.asarray(img, dtype=np.float32) / 255.0

    def sample(self, arr, x, z):
        """Bilinear em metros (x, z escalares ou arrays)."""
        fx = (np.asarray(x) - self.x0) / self.res
        fz = (np.asarray(z) - self.z0) / self.res
        ix = np.clip(np.floor(fx).astype(np.int64), 0, self.w - 2)
        iz = np.clip(np.floor(fz).astype(np.int64), 0, self.h - 2)
        tx = np.clip(fx - ix, 0, 1)
        tz = np.clip(fz - iz, 0, 1)
        a = arr[iz, ix]
        b = arr[iz, ix + 1]
        c = arr[iz + 1, ix]
        d = arr[iz + 1, ix + 1]
        return (a * (1 - tx) + b * tx) * (1 - tz) + (c * (1 - tx) + d * tx) * tz

    def nearest(self, arr, x, z):
        ix = np.clip(np.rint((np.asarray(x) - self.x0) / self.res).astype(np.int64), 0, self.w - 1)
        iz = np.clip(np.rint((np.asarray(z) - self.z0) / self.res).astype(np.int64), 0, self.h - 1)
        return arr[iz, ix]


def km(pts):
    return np.asarray(pts, dtype=np.float64) * 1000.0


def catmull(pts, step, closed=False):
    """Catmull-Rom centrípeta amostrada a cada ~step metros."""
    p = np.asarray(pts, dtype=np.float64)
    if len(p) < 2:
        return p
    if closed:
        p = np.vstack([p[-1], p, p[0], p[1]])
    else:
        p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(p) - 2):
        p0, p1, p2, p3 = p[i - 1], p[i], p[i + 1], p[i + 2]
        seg = np.linalg.norm(p2 - p1)
        n = max(1, int(math.ceil(seg / step)))
        t = np.arange(n) / n
        t2 = t * t
        t3 = t2 * t
        pt = 0.5 * ((2 * p1)[None, :] + (-p0 + p2)[None, :] * t[:, None] + (2 * p0 - 5 * p1 + 4 * p2 - p3)[None, :] * t2[:, None] + (-p0 + 3 * p1 - 3 * p2 + p3)[None, :] * t3[:, None])
        out.append(pt)
    if not closed:
        out.append(p[-2][None, :])
    return np.vstack(out)


def resample(pts, step):
    p = np.asarray(pts, dtype=np.float64)
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    if d[-1] < 1e-6:
        return p[:1]
    n = max(2, int(math.ceil(d[-1] / step)) + 1)
    s = np.linspace(0, d[-1], n)
    return np.stack([np.interp(s, d, p[:, 0]), np.interp(s, d, p[:, 1])], axis=1)


def fractal(pts, rng, depth=6, rough=0.22, closed=False, fixed=None, rough_fn=None):
    """Deslocamento de ponto médio: deixa contornos com cara de litoral de verdade."""
    p = [np.asarray(q, dtype=np.float64) for q in pts]
    if closed:
        p.append(p[0])
    for _ in range(depth):
        out = [p[0]]
        for a, b in zip(p[:-1], p[1:]):
            m = (a + b) * 0.5
            d = b - a
            ln = np.linalg.norm(d)
            if ln > 1.0 and not (fixed is not None and fixed(m)):
                nrm = np.array([-d[1], d[0]]) / ln
                r = rough if rough_fn is None else rough_fn(m)
                m = m + nrm * rng.normal() * ln * r * 0.5
            out.append(m)
            out.append(b)
        p = out
    arr = np.array(p)
    if closed:
        arr = arr[:-1]
    return arr


def meander(pts, noise, amp, wavelength, seed_off=0.0):
    """Desloca um caminho para os lados com ruído (rios serpenteando)."""
    p = np.asarray(pts)
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    tang = np.gradient(p, axis=0)
    tang /= np.maximum(np.linalg.norm(tang, axis=1)[:, None], 1e-9)
    nrm = np.stack([-tang[:, 1], tang[:, 0]], axis=1)
    off = noise.fbm(d / wavelength + seed_off, np.full_like(d, seed_off * 3.1), 3) * 1.6 * amp
    # pontas presas (nascente e foz no lugar)
    fade = np.clip(np.minimum(d, d[-1] - d) / (wavelength * 0.8), 0, 1)
    return p + nrm * (off * fade)[:, None]


class FieldAcc:
    """Campo de distância até polilinhas, guardando valores interpolados do ponto mais perto."""

    def __init__(self, grid, names):
        self.g = grid
        self.d = np.full(grid.shape(), np.inf, dtype=np.float32)
        self.v = {n: np.zeros(grid.shape(), dtype=np.float32) for n in names}

    def add(self, pts, vals, margin, only_closer=True):
        g = self.g
        p = np.asarray(pts, dtype=np.float64)
        for i in range(len(p) - 1):
            a, b = p[i], p[i + 1]
            mg = margin[i] if np.ndim(margin) else margin
            x0 = min(a[0], b[0]) - mg
            x1 = max(a[0], b[0]) + mg
            z0 = min(a[1], b[1]) - mg
            z1 = max(a[1], b[1]) + mg
            c0 = max(0, int(math.floor((x0 - g.x0) / g.res)))
            c1 = min(g.w, int(math.ceil((x1 - g.x0) / g.res)) + 1)
            r0 = max(0, int(math.floor((z0 - g.z0) / g.res)))
            r1 = min(g.h, int(math.ceil((z1 - g.z0) / g.res)) + 1)
            if c0 >= c1 or r0 >= r1:
                continue
            X = g.xs[c0:c1][None, :]
            Z = g.zs[r0:r1][:, None]
            ab = b - a
            l2 = max(ab @ ab, 1e-9)
            t = np.clip(((X - a[0]) * ab[0] + (Z - a[1]) * ab[1]) / l2, 0, 1)
            dx = X - a[0] - t * ab[0]
            dz = Z - a[1] - t * ab[1]
            d = np.sqrt(dx * dx + dz * dz)
            sub = self.d[r0:r1, c0:c1]
            m = d < sub
            if not m.any():
                continue
            sub[m] = d[m]
            for n, arr in vals.items():
                vv = arr[i] + t * (arr[i + 1] - arr[i])
                self.v[n][r0:r1, c0:c1][m] = vv[m]
