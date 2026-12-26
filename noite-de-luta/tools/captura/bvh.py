"""Leitor de BVH: posições e orientações globais de cada junta, quadro a quadro."""
import numpy as np


def load(path, step=1):
    toks = open(path).read().split()
    names, parents, offs, chans, stack, cur = [], [], [], [], [], -1
    i = 1
    while toks[i] != "MOTION":
        t = toks[i]
        if t in ("ROOT", "JOINT"):
            names.append(toks[i + 1]); parents.append(stack[-1] if stack else -1)
            offs.append(None); chans.append([]); cur = len(names) - 1; i += 2
        elif t == "End":
            names.append("End_" + names[cur]); parents.append(stack[-1])
            offs.append(None); chans.append([]); cur = len(names) - 1; i += 2
        elif t == "{":
            stack.append(cur); i += 1
        elif t == "}":
            stack.pop(); cur = stack[-1] if stack else -1; i += 1
        elif t == "OFFSET":
            offs[cur] = [float(x) for x in toks[i + 1:i + 4]]; i += 4
        elif t == "CHANNELS":
            n = int(toks[i + 1]); chans[cur] = toks[i + 2:i + 2 + n]; i += 2 + n
        else:
            raise ValueError(t)
    n, dt = int(toks[i + 2]), float(toks[i + 5])
    nc = sum(len(c) for c in chans)
    data = np.array(toks[i + 6:i + 6 + n * nc], dtype=np.float32).reshape(n, nc)
    data = data[np.r_[0, 1:n:step]]  # o quadro 0 é a pose em T
    n = len(data)
    offs = np.array(offs)
    R = np.zeros((n, len(names), 3, 3)); P = np.zeros((n, len(names), 3)); k = 0

    def rot(ax, a):
        a = np.radians(a); c, s = np.cos(a), np.sin(a)
        m = np.tile(np.eye(3), (len(a), 1, 1))
        x, y = {"X": (1, 2), "Y": (2, 0), "Z": (0, 1)}[ax]
        m[:, x, x] = c; m[:, y, y] = c; m[:, x, y] = -s; m[:, y, x] = s
        return m

    for j in range(len(names)):
        L = np.tile(np.eye(3), (n, 1, 1)); T = np.tile(offs[j], (n, 1))
        for c in chans[j]:
            v = data[:, k]; k += 1
            if c.endswith("position"):
                T[:, "XYZ".index(c[0])] = v if parents[j] < 0 else T[:, "XYZ".index(c[0])] + v
            else:
                L = L @ rot(c[0], v)
        p = parents[j]
        if p < 0:
            R[:, j] = L; P[:, j] = T
        else:
            R[:, j] = R[:, p] @ L
            P[:, j] = P[:, p] + np.einsum("nij,nj->ni", R[:, p], T)
    return dict(names=names, P=P, R=R, dt=dt * step, n=n)
