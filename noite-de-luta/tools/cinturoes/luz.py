"""Estúdio de reflexo do cinturão: o ambiente que o metal espelha.

O metal polido é só reflexo, então a qualidade do cinturão vem daqui: caixas de luz, recortes
pretos e um horizonte. O mapa é equirretangular em luz linear, já borrado por aspereza (GGX), um
nível de mipmap para cada grau. O jogo lê o mesmo arquivo que a prévia daqui.
"""
import numpy as np
from numba import njit, prange

W, H, NIVEIS = 256, 128, 7


def _dir(w, h):
    u = (np.arange(w) + 0.5) / w; v = (np.arange(h) + 0.5) / h
    U, V = np.meshgrid(u, v)
    az = (U - 0.5) * 2 * np.pi          # 0 = para a câmera (+z), +x à direita
    el = (0.5 - V) * np.pi
    return np.stack([np.sin(az) * np.cos(el), np.sin(el), np.cos(az) * np.cos(el)], -1), az, el


def _caixa(az, el, a0, e0, la, le, borda):
    """Caixa de luz: retângulo em azimute e elevação (graus) com borda macia."""
    d = (az - np.radians(a0) + np.pi) % (2 * np.pi) - np.pi
    x = (np.abs(d) - np.radians(la) / 2) / np.radians(borda)
    y = (np.abs(el - np.radians(e0)) - np.radians(le) / 2) / np.radians(borda)
    s = lambda t: 1 - np.clip(t * 0.5 + 0.5, 0, 1) ** 2 * (3 - 2 * np.clip(t * 0.5 + 0.5, 0, 1))
    return s(x) * s(y)


def estudio(w=W * 2, h=H * 2):
    """Mesa de produto: teto claro, dois painéis altos, fundo escuro e chão quente."""
    d, az, el = _dir(w, h)
    g = np.degrees(el)
    base = np.interp(g, [-90, -50, -24, -9, -2.0, 1.0, 8, 24, 48, 90], [0.06, 0.10, 0.26, 0.17, 0.045, 0.09, 0.44, 0.30, 0.16, 0.22])
    frio = np.array([0.95, 0.98, 1.05]); quente = np.array([1.07, 1.0, 0.90])
    k = np.clip((g + 15) / 30, 0, 1)[..., None]
    c = base[..., None] * (quente * (1 - k) + frio * k)
    # Painéis: um teto largo, duas tiras altas e um recorte de brilho baixo.
    c += _caixa(az, el, 0, 60, 150, 22, 8)[..., None] * 1.9 * frio
    c += _caixa(az, el, -60, 16, 17, 62, 6)[..., None] * 1.9 * np.array([1.0, 1.0, 1.02])
    c += _caixa(az, el, 64, 8, 12, 70, 5)[..., None] * 1.5 * np.array([1.03, 1.0, 0.96])
    c += _caixa(az, el, 21, 21, 8, 15, 3)[..., None] * 2.6
    c += _caixa(az, el, -24, 30, 20, 5, 2.5)[..., None] * 1.6
    c += _caixa(az, el, -19, -27, 46, 7, 4)[..., None] * 0.75 * quente
    c += _caixa(az, el, 140, 25, 40, 60, 12)[..., None] * 1.1 * frio
    c += _caixa(az, el, -140, 20, 34, 70, 12)[..., None] * 0.9 * quente
    # Recortes pretos entre os painéis: dão o contraste do cromado.
    c *= (1 - 0.82 * _caixa(az, el, -38, 8, 13, 100, 5))[..., None]
    c *= (1 - 0.76 * _caixa(az, el, 43, 6, 13, 100, 5))[..., None]
    c *= (1 - 0.55 * _caixa(az, el, 2, 4, 9, 30, 6))[..., None]
    return np.maximum(c, 0.004).astype(np.float32)


def arena(w=W * 2, h=H * 2):
    """Grade montada: treliças de refletores no teto, painéis de LED e flashes na altura dos olhos, lona clara embaixo.
    A placa na cintura fica em pé e espelha o horizonte: sem luz ali o ouro saía marrom."""
    d, az, el = _dir(w, h)
    g = np.degrees(el)
    base = np.interp(g, [-90, -55, -25, -8, 0, 8, 25, 55, 90], [0.52, 0.50, 0.42, 0.30, 0.22, 0.24, 0.20, 0.18, 0.22])
    c = base[..., None] * np.array([1.0, 0.98, 0.97])
    for a in range(-165, 181, 30):
        c += _caixa(az, el, a, 50, 14, 10, 3)[..., None] * 7.5 * np.array([1.0, 0.99, 0.97])
    for a in range(-150, 181, 60):
        c += _caixa(az, el, a, 29, 11, 8, 3)[..., None] * 5.5 * np.array([1.0, 1.0, 1.03])
    for i, a in enumerate(range(-172, 180, 43)):
        c += _caixa(az, el, a, 9 + 3 * (i % 3), 15, 15, 5)[..., None] * (1.9 + 0.5 * (i % 2)) * np.array([1.0, 0.99, 0.97])
    c += _caixa(az, el, 0, 76, 360, 12, 5)[..., None] * 1.6
    c += _caixa(az, el, -70, 2, 40, 4, 2)[..., None] * 0.9 * np.array([1.2, 0.5, 0.42])
    c += _caixa(az, el, 75, 2, 40, 4, 2)[..., None] * 0.9 * np.array([0.45, 0.68, 1.3])
    return np.maximum(c, 0.004).astype(np.float32)


@njit(cache=True, parallel=True, fastmath=True)
def _borra(src, w, h, asp, n):
    SH, SW = src.shape[0], src.shape[1]
    out = np.zeros((h, w, 3), np.float32)
    a2 = asp ** 4
    for i in prange(h):
        el = (0.5 - (i + 0.5) / h) * np.pi
        for j in range(w):
            az = ((j + 0.5) / w - 0.5) * 2 * np.pi
            nx = np.sin(az) * np.cos(el); ny = np.sin(el); nz = np.cos(az) * np.cos(el)
            if abs(ny) < 0.9:
                tx, ty, tz = nz, 0.0, -nx
            else:
                tx, ty, tz = 0.0, -nz, ny
            l = np.sqrt(tx * tx + ty * ty + tz * tz); tx /= l; ty /= l; tz /= l
            bx = ny * tz - nz * ty; by = nz * tx - nx * tz; bz = nx * ty - ny * tx
            r = 0.0; g = 0.0; b = 0.0; s = 0.0
            for k in range(n):
                u1 = (k + 0.5) / n
                q = k; inv = 0.0; f = 0.5
                while q > 0:
                    inv += f * (q & 1); q >>= 1; f *= 0.5
                ct = np.sqrt((1 - u1) / (1 + (a2 - 1) * u1)); st = np.sqrt(max(0.0, 1 - ct * ct))
                p = 2 * np.pi * inv
                hx = st * np.cos(p); hy = st * np.sin(p)
                # V = N: reflete em torno de H
                lx = 2 * ct * hx; ly = 2 * ct * hy; lz = 2 * ct * ct - 1
                if lz <= 0:
                    continue
                dx = tx * lx + bx * ly + nx * lz; dy = ty * lx + by * ly + ny * lz; dz = tz * lx + bz * ly + nz * lz
                uu = (np.arctan2(dx, dz) / (2 * np.pi) + 0.5) * SW
                vv = (0.5 - np.arcsin(min(1.0, max(-1.0, dy))) / np.pi) * SH
                jj = int(uu) % SW; ii = min(SH - 1, max(0, int(vv)))
                r += src[ii, jj, 0] * lz; g += src[ii, jj, 1] * lz; b += src[ii, jj, 2] * lz; s += lz
            out[i, j, 0] = r / s; out[i, j, 1] = g / s; out[i, j, 2] = b / s
    return out


def niveis(src):
    """Nível 0 quase espelho; o último serve de luz difusa. Cada nível tem metade do tamanho."""
    import cv2
    out = []
    w, h = W, H
    for i in range(NIVEIS):
        asp = i / (NIVEIS - 1)
        if i == 0:
            out.append(cv2.resize(src, (w, h), interpolation=cv2.INTER_AREA))
        else:
            s = cv2.GaussianBlur(src, (0, 0), 0.6 + 2.2 * asp, borderType=cv2.BORDER_REPLICATE)
            out.append(_borra(s, w, h, max(0.06, asp), 256 if i < 5 else 512))
        w = max(1, w // 2); h = max(1, h // 2)
    return out


def le(nv, d, asp):
    """Lê o ambiente na direção `d` (H, W, 3) com a aspereza `asp` (campo 0..1)."""
    import cv2
    az = np.arctan2(d[..., 0], d[..., 2]); el = np.arcsin(np.clip(d[..., 1], -1, 1))
    u = az / (2 * np.pi) + 0.5; v = 0.5 - el / np.pi
    l = np.clip(asp, 0, 1) * (NIVEIS - 1)
    out = np.zeros(d.shape, np.float32)
    for i, m in enumerate(nv):
        p = np.clip(1 - np.abs(l - i), 0, 1)
        if p.max() <= 0:
            continue
        h, w = m.shape[:2]
        mm = np.concatenate([m[:, -1:], m, m[:, :1]], 1)
        s = cv2.remap(mm, (u * w - 0.5 + 1).astype(np.float32), (v * h - 0.5).astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
        out += s.reshape(d.shape) * p[..., None]
    return out


def tom(c):
    """Curva de filme da prévia: a mesma do shader."""
    a, b, cc, d, e = 2.51, 0.03, 2.43, 0.59, 0.14
    x = np.maximum(0, c) * 0.82
    y = np.clip((x * (a * x + b)) / (x * (cc * x + d) + e), 0, 1)
    return np.where(y <= 0.0031308, y * 12.92, 1.055 * np.power(np.maximum(y, 1e-6), 1 / 2.4) - 0.055)


if __name__ == "__main__":
    import cv2
    for n, f in (("estudio", estudio), ("arena", arena)):
        nv = niveis(f())
        t = [cv2.resize(m, (512, 256), interpolation=cv2.INTER_NEAREST) for m in nv[:6]]
        im = np.vstack([np.hstack(t[:3]), np.hstack(t[3:])])
        cv2.imwrite(f"/tmp/work/out/luz_{n}.png", (tom(im)[..., ::-1] * 255).astype(np.uint8))
