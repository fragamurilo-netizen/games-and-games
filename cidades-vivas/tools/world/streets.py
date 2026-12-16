"""Malha de ruas por campo de direções (linhas de fluxo com espaçamento uniforme).

Cada cidade tem um campo que diz, em cada ponto, para onde as ruas "querem" correr: a grade
do bairro, a curva de nível na encosta, a margem do rio, a linha da praia, a avenida desenhada.
As ruas são traçadas seguindo esse campo em duas famílias perpendiculares, e cada rua nova
nasce a um quarteirão da vizinha. O resultado é uma malha contínua: a grade de um bairro entorta
para casar com a do vizinho, acompanha a orla, sobe o morro em curva e faz ponte no córrego,
em vez de várias grades retas recortadas e coladas.

Método: Chen et al. 2008 (campos tensoriais) + Jobard & Lefer 1997 (linhas espaçadas)."""
import math

import numpy as np
from numba import njit

OCC = 4.0      # resolução da grade de ocupação (m)


@njit(cache=True)
def _bil(a, fx, fz):
    H, W = a.shape
    if fx < 0.0:
        fx = 0.0
    if fz < 0.0:
        fz = 0.0
    if fx > W - 1.001:
        fx = W - 1.001
    if fz > H - 1.001:
        fz = H - 1.001
    i = int(fx)
    j = int(fz)
    tx = fx - i
    tz = fz - j
    return (a[j, i] * (1 - tx) + a[j, i + 1] * tx) * (1 - tz) + (a[j + 1, i] * (1 - tx) + a[j + 1, i + 1] * tx) * tz


@njit(cache=True)
def _near(a, fx, fz):
    H, W = a.shape
    i = int(fx + 0.5)
    j = int(fz + 0.5)
    if i < 0 or j < 0 or i >= W or j >= H:
        return 0
    return a[j, i]


@njit(cache=True)
def _dir(c2, s2, fx, fz, fam):
    c = _bil(c2, fx, fz)
    s = _bil(s2, fx, fz)
    th = 0.5 * math.atan2(s, c)
    if fam == 1:
        th += math.pi * 0.5
    return math.cos(th), math.sin(th)


@njit(cache=True)
def _occ_any(occ, fam, x, z, r, self_id):
    """Tem linha da família fam (que não seja a própria) a menos de r metros?"""
    H, W = occ.shape[1], occ.shape[2]
    ci = int(x / OCC)
    cj = int(z / OCC)
    n = int(r / OCC) + 1
    r2 = (r / OCC) ** 2
    for dj in range(-n, n + 1):
        jj = cj + dj
        if jj < 0 or jj >= H:
            continue
        for di in range(-n, n + 1):
            ii = ci + di
            if ii < 0 or ii >= W:
                continue
            v = occ[fam, jj, ii]
            if v != 0 and v != self_id and di * di + dj * dj <= r2:
                return True
    return False


@njit(cache=True)
def _mark(occ, fam, x0, z0, x1, z1, lid):
    H, W = occ.shape[1], occ.shape[2]
    d = math.hypot(x1 - x0, z1 - z0)
    n = int(d / (OCC * 0.5)) + 1
    for k in range(n + 1):
        t = k / n
        i = int((x0 + (x1 - x0) * t) / OCC)
        j = int((z0 + (z1 - z0) * t) / OCC)
        if 0 <= i < W and 0 <= j < H:
            occ[fam, j, i] = lid


@njit(cache=True)
def trace(c2, s2, dsa, dsb, allow, wcls, avn, res, pre_x, pre_z, pre_start, seeds, step, max_pts, seed0):
    """Traça as ruas de uma cidade. Tudo em metros locais (origem no canto da janela).

    c2, s2   campo de direções (cos 2θ, sen 2θ) na grade de `res` metros
    dsa, dsb distância entre ruas da família 0 (profundidade da quadra) e da 1 (comprimento)
    allow    onde pode passar rua;  wcls: 0 seco, 1 córrego, 2 rio estreito, 3 água larga
    avn      de quantas em quantas ruas vem uma avenida (0 = nunca)
    pre_*    vias que já existem (avenidas desenhadas e rodovias): pontos e início de cada uma
    seeds    (n, 3): x, z, família
    Devolve px, pz, pflag (2 = ponte), início de cada linha, família, é_avenida."""
    H, W = c2.shape
    occ = np.zeros((2, int(H * res / OCC) + 2, int(W * res / OCC) + 2), dtype=np.int32)
    px = np.empty(max_pts)
    pz = np.empty(max_pts)
    pf = np.zeros(max_pts, dtype=np.uint8)
    n_pts = 0
    l_start = [0]
    l_fam = [0]
    l_av = [0]
    l_start.pop()
    l_fam.pop()
    l_av.pop()
    QN = 4000000
    qx = np.empty(QN)
    qz = np.empty(QN)
    qf = np.empty(QN, dtype=np.int8)
    qc = np.empty(QN, dtype=np.int32)
    qh = 0
    qt = 0

    # vias existentes: ocupam a família com que estão mais alinhadas e semeiam vizinhas
    for li in range(len(pre_start) - 1):
        a = pre_start[li]
        b = pre_start[li + 1]
        for k in range(a, b - 1):
            x0, z0, x1, z1 = pre_x[k], pre_z[k], pre_x[k + 1], pre_z[k + 1]
            tx, tz = x1 - x0, z1 - z0
            ln = math.hypot(tx, tz)
            if ln < 1e-6:
                continue
            tx /= ln
            tz /= ln
            ex, ez = _dir(c2, s2, x0 / res, z0 / res, 0)
            fam = 0 if abs(tx * ex + tz * ez) > 0.7071 else 1
            _mark(occ, fam, x0, z0, x1, z1, 1)
            if k % 3 == 0 and qt < QN - 4:
                ds = _bil(dsa, x0 / res, z0 / res) if fam == 0 else _bil(dsb, x0 / res, z0 / res)
                for sgn in (-1.0, 1.0):
                    qx[qt] = x0 - tz * ds * sgn
                    qz[qt] = z0 + tx * ds * sgn
                    qf[qt] = fam
                    qc[qt] = 1 if sgn > 0 else -1
                    qt += 1
                qx[qt] = x0
                qz[qt] = z0
                qf[qt] = 1 - fam
                qc[qt] = k // 3
                qt += 1
    for k in range(len(seeds)):
        if qt < QN:
            qx[qt] = seeds[k, 0]
            qz[qt] = seeds[k, 1]
            qf[qt] = int(seeds[k, 2])
            qc[qt] = k
            qt += 1

    bx = np.empty(6000)
    bz = np.empty(6000)
    bf = np.zeros(6000, dtype=np.uint8)
    fx_ = np.empty(6000)
    fz_ = np.empty(6000)
    ff = np.zeros(6000, dtype=np.uint8)
    lid = 1
    while qh < qt:
        sx = qx[qh]
        sz = qz[qh]
        fam = int(qf[qh])
        cnt = qc[qh]
        qh += 1
        gx = sx / res
        gz = sz / res
        if gx < 1 or gz < 1 or gx > W - 2 or gz > H - 2:
            continue
        if _near(allow, gx, gz) == 0 or _near(wcls, gx, gz) != 0:
            continue
        ds_here = _bil(dsa, gx, gz) if fam == 0 else _bil(dsb, gx, gz)
        if ds_here <= 1.0:
            continue
        if _occ_any(occ, fam, sx, sz, ds_here * 0.82, 0):
            continue
        n_av = _near(avn, gx, gz)
        is_av = 1 if (n_av > 0 and cnt % n_av == 0) else 0
        lid += 1
        hsh = (lid * 2654435761 + seed0) & 0xFFFF
        lens = np.zeros(2, dtype=np.int64)
        ring = False
        for side in range(2):
            if ring:
                break
            sgn = 1.0 if side == 0 else -1.0
            ox = fx_ if side == 0 else bx
            oz = fz_ if side == 0 else bz
            of = ff if side == 0 else bf
            x = sx
            z = sz
            vx, vz = _dir(c2, s2, gx, gz, fam)
            vx *= sgn
            vz *= sgn
            n = 0
            last_j = -1
            closing = False
            extra = 0.0
            dry = 1000.0          # metros em terra firme desde a última ponte
            mk = 0                # até onde a própria linha já foi marcada (para não espiralar)
            while n < 5990:
                ex, ez = _dir(c2, s2, x / res, z / res, fam)
                if ex * vx + ez * vz < 0:
                    ex, ez = -ex, -ez
                mx = x + ex * step * 0.5
                mz = z + ez * step * 0.5
                e2x, e2z = _dir(c2, s2, mx / res, mz / res, fam)
                if e2x * ex + e2z * ez < 0:
                    e2x, e2z = -e2x, -e2z
                # campo degenerado (virada brusca): segue reto
                if e2x * vx + e2z * vz < 0.5:
                    e2x, e2z = vx, vz
                nx = x + e2x * step
                nz_ = z + e2z * step
                fgx = nx / res
                fgz = nz_ / res
                if fgx < 1 or fgz < 1 or fgx > W - 2 or fgz > H - 2:
                    break
                if _near(allow, fgx, fgz) == 0:
                    break
                wc = _near(wcls, fgx, fgz)
                flag = 0
                if wc != 0:
                    ok = False
                    span = 0.0
                    if wc == 1 and (is_av == 1 or hsh % 3 != 0):
                        span = 70.0
                    elif wc == 2 and is_av == 1:
                        span = 240.0
                    if span > 0.0 and not closing and dry > 90.0:
                        t = step
                        while t <= span:
                            qx_ = nx + e2x * t
                            qz_ = nz_ + e2z * t
                            w2 = _near(wcls, qx_ / res, qz_ / res)
                            if w2 == 3:
                                break
                            if w2 == 0:
                                if _near(allow, qx_ / res, qz_ / res) != 0:
                                    ok = True
                                break
                            t += step
                        if ok:
                            # ponte: segue reto até a outra margem
                            m = int(t / step) + 1
                            for q in range(m):
                                if n >= 5990:
                                    break
                                ox[n] = nx + e2x * step * q
                                oz[n] = nz_ + e2z * step * q
                                of[n] = 2
                                n += 1
                            x = nx + e2x * step * m
                            z = nz_ + e2z * step * m
                            vx, vz = e2x, e2z
                            ox[n] = x
                            oz[n] = z
                            of[n] = 0
                            n += 1
                            dry = 0.0
                            continue
                    break
                ds = _bil(dsa, fgx, fgz) if fam == 0 else _bil(dsb, fgx, fgz)
                if ds <= 1.0:
                    break
                if _occ_any(occ, 1 - fam, nx, nz_, 5.0, 0):
                    last_j = n
                    if closing:
                        ox[n] = nx
                        oz[n] = nz_
                        of[n] = flag
                        n += 1
                        break
                if not closing and _occ_any(occ, fam, nx, nz_, ds * 0.5, -1):
                    closing = True
                if closing and side == 0 and n > 12 and math.hypot(nx - sx, nz_ - sz) < max(ds * 0.55, step * 2.0):
                    # voltou ao começo: fecha o anel
                    ox[n] = nx
                    oz[n] = nz_
                    of[n] = 0
                    n += 1
                    ox[n] = sx
                    oz[n] = sz
                    of[n] = 0
                    n += 1
                    ring = True
                    break
                if closing:
                    extra += step
                    do = _bil(dsb, fgx, fgz) if fam == 0 else _bil(dsa, fgx, fgz)
                    if extra > do * 1.15 or _occ_any(occ, fam, nx, nz_, max(ds * 0.16, 9.0), -1):
                        # não achou rua para encostar: volta até o último cruzamento
                        if last_j >= 0:
                            if last_j == n:
                                ox[n] = nx
                                oz[n] = nz_
                                of[n] = 0
                            n = last_j + 1
                        else:
                            n = max(0, n - int(extra / step))
                        break
                ox[n] = nx
                oz[n] = nz_
                of[n] = flag
                n += 1
                x = nx
                z = nz_
                vx, vz = e2x, e2z
                dry += step
                # marca o próprio rastro com atraso: a linha não pode se enrolar em si mesma
                lag = int(ds * 1.4 / step) + 2
                while mk < n - lag:
                    _mark(occ, fam, ox[mk], oz[mk], ox[mk + 1], oz[mk + 1], lid)
                    mk += 1
                # laço fechado
                if n > 12 and math.hypot(x - sx, z - sz) < step * 1.2:
                    break
            lens[side] = n
        total = lens[0] + lens[1] + 1
        if total * step < 44.0 or n_pts + total >= max_pts:
            continue
        a0 = n_pts
        for k in range(lens[1] - 1, -1, -1):
            px[n_pts] = bx[k]
            pz[n_pts] = bz[k]
            pf[n_pts] = bf[k]
            n_pts += 1
        px[n_pts] = sx
        pz[n_pts] = sz
        pf[n_pts] = 0
        n_pts += 1
        for k in range(lens[0]):
            px[n_pts] = fx_[k]
            pz[n_pts] = fz_[k]
            pf[n_pts] = ff[k]
            n_pts += 1
        l_start.append(a0)
        l_fam.append(fam)
        l_av.append(is_av)
        acc = 0.0
        nxt_same = 0.0
        nxt_cross = 0.0
        ci = 0
        for k in range(a0, n_pts - 1):
            _mark(occ, fam, px[k], pz[k], px[k + 1], pz[k + 1], lid)
            tx = px[k + 1] - px[k]
            tz = pz[k + 1] - pz[k]
            ln = math.hypot(tx, tz)
            if ln < 1e-6:
                continue
            tx /= ln
            tz /= ln
            acc += ln
            if pf[k] != 0:
                continue
            g1 = px[k] / res
            g2 = pz[k] / res
            ds = _bil(dsa, g1, g2) if fam == 0 else _bil(dsb, g1, g2)
            do = _bil(dsb, g1, g2) if fam == 0 else _bil(dsa, g1, g2)
            if acc >= nxt_same and qt < QN - 2:
                nxt_same = acc + max(ds * 0.5, 16.0)
                qx[qt] = px[k] - tz * ds
                qz[qt] = pz[k] + tx * ds
                qf[qt] = fam
                qc[qt] = cnt + 1
                qt += 1
                qx[qt] = px[k] + tz * ds
                qz[qt] = pz[k] - tx * ds
                qf[qt] = fam
                qc[qt] = cnt - 1
                qt += 1
            if acc >= nxt_cross and qt < QN - 1:
                nxt_cross = acc + do
                qx[qt] = px[k]
                qz[qt] = pz[k]
                qf[qt] = 1 - fam
                qc[qt] = ci + (hsh % 7)
                ci += 1
                qt += 1
    l_start.append(n_pts)
    return px[:n_pts], pz[:n_pts], pf[:n_pts], np.array(l_start), np.array(l_fam), np.array(l_av)
