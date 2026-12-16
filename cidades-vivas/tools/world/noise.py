"""Ruído determinístico em numpy (Perlin 2D, fbm, crista, distorção) para o assador do mapa."""
import numpy as np


class Noise:
    def __init__(self, seed: int):
        rng = np.random.default_rng(seed)
        p = rng.permutation(256)
        self.perm = np.concatenate([p, p]).astype(np.int32)
        ang = rng.random(256) * np.pi * 2.0
        self.gx = np.cos(ang)
        self.gy = np.sin(ang)

    def perlin(self, x, y):
        x = np.asarray(x, dtype=np.float64)
        y = np.asarray(y, dtype=np.float64)
        xi = np.floor(x).astype(np.int64)
        yi = np.floor(y).astype(np.int64)
        xf = x - xi
        yf = y - yi
        xi &= 255
        yi &= 255
        perm = self.perm

        def grad(ix, iy, dx, dy):
            h = perm[perm[ix] + iy]
            return self.gx[h] * dx + self.gy[h] * dy

        u = xf * xf * xf * (xf * (xf * 6 - 15) + 10)
        v = yf * yf * yf * (yf * (yf * 6 - 15) + 10)
        n00 = grad(xi, yi, xf, yf)
        n10 = grad((xi + 1) & 255, yi, xf - 1, yf)
        n01 = grad(xi, (yi + 1) & 255, xf, yf - 1)
        n11 = grad((xi + 1) & 255, (yi + 1) & 255, xf - 1, yf - 1)
        a = n00 + u * (n10 - n00)
        b = n01 + u * (n11 - n01)
        return (a + v * (b - a)) * 1.41  # ~[-1, 1]

    def fbm(self, x, y, octaves=5, lac=2.03, gain=0.5):
        tot = np.zeros(np.broadcast(x, y).shape)
        amp = 1.0
        norm = 0.0
        for i in range(octaves):
            tot += amp * self.perlin(x * (lac ** i) + i * 17.3, y * (lac ** i) - i * 9.1)
            norm += amp
            amp *= gain
        return tot / norm

    def ridged(self, x, y, octaves=6, lac=2.0, gain=0.5):
        """Crista: 0 no vale, 1 na crista; com pesos que deixam as cristas mais nítidas."""
        tot = np.zeros(np.broadcast(x, y).shape)
        amp = 1.0
        norm = 0.0
        w = np.ones_like(tot)
        for i in range(octaves):
            n = 1.0 - np.abs(self.perlin(x * (lac ** i) + i * 31.7, y * (lac ** i) + i * 7.7))
            n = n * n * w
            w = np.clip(n * 1.6, 0.0, 1.0)
            tot += amp * n
            norm += amp
            amp *= gain
        return tot / norm


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)
