"""Água que esculpe o relevo: preenchimento de depressões, direção e acúmulo de fluxo, erosão
fluvial (lei de potência do rio, esquema implícito) e extração de córregos.

É o que tira a cara de "ruído" do terreno: os vales passam a se juntar em árvore, as encostas
ganham grotas e todo fundo de vale tem um córrego que deságua em rio, lago ou mar.
Precisa de numba (pip install numba)."""
import heapq

import numpy as np
from numba import njit

DX = np.array([1, 1, 0, -1, -1, -1, 0, 1], dtype=np.int64)
DZ = np.array([0, 1, 1, 1, 0, -1, -1, -1], dtype=np.int64)
DL = np.array([1.0, 1.41421356, 1.0, 1.41421356, 1.0, 1.41421356, 1.0, 1.41421356])


@njit(cache=True)
def priority_flood(h, sink, eps):
    """Preenche depressões (Barnes 2014) com um caimento mínimo eps, para todo ponto escoar até
    um sumidouro (mar, rio, lago ou borda). Devolve o relevo preenchido."""
    H, W = h.shape
    out = h.copy()
    done = np.zeros((H, W), dtype=np.bool_)
    heap = [(0.0, 0)]
    heap.pop()
    for j in range(H):
        for i in range(W):
            if sink[j, i] or j == 0 or i == 0 or j == H - 1 or i == W - 1:
                done[j, i] = True
                heapq.heappush(heap, (out[j, i], j * W + i))
    while len(heap) > 0:
        v, k = heapq.heappop(heap)
        j = k // W
        i = k - j * W
        for d in range(8):
            jj = j + DZ[d]
            ii = i + DX[d]
            if jj < 0 or ii < 0 or jj >= H or ii >= W or done[jj, ii]:
                continue
            done[jj, ii] = True
            nv = out[jj, ii]
            if nv < v + eps:
                nv = v + eps
                out[jj, ii] = nv
            heapq.heappush(heap, (nv, jj * W + ii))
    return out


@njit(cache=True)
def receivers(f, sink, seed):
    """Para onde cada ponto escoa. Com seed >= 0 o vizinho é sorteado entre os mais baixos, com
    chance proporcional ao declive ao cubo: em rampa lisa a água deixa de descer em linhas retas
    paralelas (defeito clássico de escolher sempre o vizinho mais íngreme)."""
    H, W = f.shape
    rcv = np.empty(H * W, dtype=np.int64)
    dist = np.ones(H * W, dtype=np.float64)
    sl = np.zeros(8)
    for j in range(H):
        for i in range(W):
            k = j * W + i
            rcv[k] = k
            if sink[j, i]:
                continue
            best = 0.0
            tot = 0.0
            bd = -1
            for d in range(8):
                sl[d] = 0.0
                jj = j + DZ[d]
                ii = i + DX[d]
                if jj < 0 or ii < 0 or jj >= H or ii >= W:
                    continue
                s = (f[j, i] - f[jj, ii]) / DL[d]
                if s > 0.0:
                    sl[d] = s * s * s
                    tot += sl[d]
                    if s > best:
                        best = s
                        bd = d
            if bd < 0:
                continue
            if seed >= 0:
                # sorteio determinístico por ponto
                x = (k * 2654435761 + seed * 40503 + 12345) & 0xFFFFFFFF
                x ^= x >> 15
                x = (x * 2246822519) & 0xFFFFFFFF
                x ^= x >> 13
                u = (x & 0xFFFFFF) / 16777216.0 * tot
                c = 0.0
                for d in range(8):
                    if sl[d] > 0.0:
                        c += sl[d]
                        if u <= c:
                            bd = d
                            break
            rcv[k] = (j + DZ[bd]) * W + (i + DX[bd])
            dist[k] = DL[bd]
    return rcv, dist


@njit(cache=True)
def accumulate(order, rcv, weight):
    """Área de drenagem (em células) de cada ponto. order = índices do mais baixo ao mais alto."""
    acc = weight.copy()
    for q in range(len(order) - 1, -1, -1):
        k = order[q]
        r = rcv[k]
        if r != k:
            acc[r] += acc[k]
    return acc


@njit(cache=True)
def _incise(h, target, order, rcv, dist, acc, relax, kdt, m, res, eps):
    """Um passo implícito: cada ponto é puxado para o relevo-alvo (a envoltória dos topos) e, ao
    mesmo tempo, rebaixado para a altura do ponto para onde escoa, com força que cresce com a área
    de drenagem. Topo de morro fica no alvo; fundo de vale desce até o nível do rio."""
    out = h.copy()
    cell = res * res
    for q in range(len(order)):
        k = order[q]
        r = rcv[k]
        if r == k:
            continue
        f = kdt * (acc[k] * cell) ** m / (dist[k] * res)
        v = (h[k] + relax * target[k] + f * out[r]) / (1.0 + relax + f)
        if v < out[r] + eps:
            v = out[r] + eps
        out[k] = v
    return out


@njit(cache=True)
def _talus(h, w, limit, res, rate):
    """Encosta mais íngreme que o limite escorrega (deixa as cristas menos serrilhadas)."""
    H, W = h.shape
    dh = np.zeros((H, W))
    for j in range(1, H - 1):
        for i in range(1, W - 1):
            if w[j, i] <= 0.0:
                continue
            for d in range(8):
                jj = j + DZ[d]
                ii = i + DX[d]
                drop = h[j, i] - h[jj, ii] - limit * DL[d] * res
                if drop > 0.0:
                    mv = drop * rate * 0.125
                    dh[j, i] -= mv
                    dh[jj, ii] += mv
    return h + dh * w


def flow(h, sink, eps=0.002, seed=-1):
    """(preenchido, ordem, receptor, distância, acúmulo em células)."""
    f = priority_flood(h.astype(np.float64), sink, eps)
    order = np.argsort(f.ravel(), kind="stable")
    rcv, dist = receivers(f, sink, seed)
    acc = accumulate(order, rcv, np.ones(h.size))
    return f, order, rcv, dist, acc.reshape(h.shape)


def erode(target, sink, weight, res, iters=24, relax=0.25, kdt=0.02, m=0.45, log=None):
    """Erosão fluvial até o equilíbrio. target = relevo de partida (vira a envoltória dos topos);
    weight (0..1) diz quanto cada ponto pode mudar; sink = pontos de altura fixa (mar, rios)."""
    from scipy import ndimage
    t = target.astype(np.float64)
    cur = t.copy()
    for it in range(iters):
        f, order, rcv, dist, acc = flow(cur, sink, eps=0.005 * res, seed=7)
        new = _incise(cur.ravel(), t.ravel(), order, rcv, dist, acc.ravel(), relax, kdt, m, res, 0.004).reshape(t.shape)
        cur = t + weight * (new - t)
        cur = _talus(cur, weight, 0.9, res, 0.5)
        sm = ndimage.gaussian_filter(cur, 14.0 / res)
        keep = np.clip(np.log10(np.maximum(acc, 1.0)) / 2.0, 0.0, 1.0)   # fundo de vale não difunde
        cur = cur + weight * (1.0 - keep) * 0.2 * (sm - cur)
        if log and (it + 1) % 6 == 0:
            log("  erosão %d/%d (corte médio %.1f m)" % (it + 1, iters, float((t - cur)[weight > 0.5].mean())))
    return cur


@njit(cache=True)
def _trace_streams(order, rcv, acc, thresh, stop, W):
    """Segue o fluxo a partir de cada nascente (primeiro ponto com área >= limiar). Devolve
    lista plana de índices e o começo de cada córrego. Cada córrego termina num sumidouro (stop)
    ou no ponto em que encontra um córrego já traçado (confluência, incluída)."""
    n = len(rcv)
    seen = np.zeros(n, dtype=np.bool_)
    has_up = np.zeros(n, dtype=np.bool_)
    for k in range(n):
        if acc[k] >= thresh[k]:
            r = rcv[k]
            if r != k:
                has_up[r] = True
    idx = []
    starts = []
    # das nascentes com maior área (troncos) para as menores: o tronco fica inteiro
    for q in range(n - 1, -1, -1):
        k = order[q]
        if acc[k] < thresh[k] or has_up[k] or stop[k]:
            continue
        starts.append(len(idx))
        c = k
        while True:
            idx.append(c)
            if seen[c] or stop[c]:
                break
            seen[c] = True
            r = rcv[c]
            if r == c:
                break
            c = r
    starts.append(len(idx))
    return np.array(idx, dtype=np.int64), np.array(starts, dtype=np.int64)


def streams(f, order, rcv, acc, thresh, stop):
    """Lista de córregos: cada um é um array de índices planos (da nascente para a foz)."""
    W = f.shape[1]
    idx, st = _trace_streams(order, rcv, acc.ravel(), thresh.ravel().astype(np.float64), stop.ravel(), W)
    return [idx[a:b] for a, b in zip(st[:-1], st[1:]) if b - a >= 2]


@njit(cache=True)
def route(h, extra, goal, sj, si, res, gmax, k_grade):
    """Caminho de menor custo (Dijkstra, 8 vizinhos) de (sj, si) até o primeiro ponto de "goal".
    O custo de cada passo cresce com o quadrado da rampa (estrada boa contorna o morro, faz
    serpentina na serra) e muito acima de gmax (aí só com corte ou túnel); "extra" multiplica o
    custo por célula (água, cidade, mata fechada; <1 para reaproveitar via que já existe).
    Devolve os índices (j, i) do caminho, do começo ao fim (vazio se não achou)."""
    H, W = h.shape
    dist = np.full((H, W), np.inf)
    prev = np.full((H, W), -1, dtype=np.int64)
    dist[sj, si] = 0.0
    heap = [(0.0, sj * W + si)]
    end = -1
    while heap:
        d, k = heapq.heappop(heap)
        j = k // W
        i = k - j * W
        if d > dist[j, i]:
            continue
        if goal[j, i]:
            end = k
            break
        for n in range(8):
            jj = j + DZ[n]
            ii = i + DX[n]
            if jj < 0 or ii < 0 or jj >= H or ii >= W:
                continue
            L = DL[n] * res
            gr = abs(h[jj, ii] - h[j, i]) / L
            c = 1.0 + k_grade * (gr / gmax) ** 2
            if gr > gmax:
                c += 25.0 * (gr - gmax) / gmax
            nd = d + L * c * extra[jj, ii]
            if nd < dist[jj, ii]:
                dist[jj, ii] = nd
                prev[jj, ii] = k
                heapq.heappush(heap, (nd, jj * W + ii))
    if end < 0:
        return np.zeros((0, 2), dtype=np.int64)
    out = []
    k = end
    while k >= 0:
        out.append(k)
        k = prev[k // W, k - (k // W) * W]
    res_a = np.zeros((len(out), 2), dtype=np.int64)
    for t in range(len(out)):
        kk = out[len(out) - 1 - t]
        res_a[t, 0] = kk // W
        res_a[t, 1] = kk - (kk // W) * W
    return res_a
