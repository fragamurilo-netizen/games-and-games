"""Leitura de BVH (acervo de captura de movimento da Carnegie Mellon, versão de Bruce Hahne)."""
import numpy as np


class Bvh:
    def __init__(self, path):
        self.names, self.parent, self.off, self.chan = [], [], [], []
        ends = {}
        stack = []
        with open(path) as f:
            lines = f.read().split("\n")
        i = 0
        cur = -1
        in_end = False
        while True:
            t = lines[i].split()
            i += 1
            if not t:
                continue
            if t[0] in ("ROOT", "JOINT"):
                self.names.append(t[1])
                self.parent.append(cur)
                self.off.append(None)
                self.chan.append(None)
                cur = len(self.names) - 1
            elif t[0] == "End":
                in_end = True
            elif t[0] == "{":
                stack.append((cur, in_end))
            elif t[0] == "}":
                _, e = stack.pop()
                if e:
                    in_end = False
                else:
                    cur = self.parent[cur]
            elif t[0] == "OFFSET":
                v = np.array([float(x) for x in t[1:4]])
                if in_end:
                    ends[cur] = v
                else:
                    self.off[cur] = v
            elif t[0] == "CHANNELS":
                self.chan[cur] = t[2:]
            elif t[0] == "MOTION":
                break
        self.ends = ends
        n = int(lines[i].split()[1])
        self.dt = float(lines[i + 1].split()[2])
        data = np.array(" ".join(lines[i + 2:i + 2 + n]).split(), dtype=np.float64)
        self.data = data.reshape(n, -1)
        self.idx = {nm: k for k, nm in enumerate(self.names)}

    def globals(self, frames):
        """Rotações (n, j, 3, 3) e posições (n, j, 3) no mundo."""
        D = self.data[frames]
        n = len(D)
        J = len(self.names)
        R = np.zeros((n, J, 3, 3))
        P = np.zeros((n, J, 3))
        c = 0
        for j in range(J):
            m = np.tile(np.eye(3), (n, 1, 1))
            pos = np.tile(self.off[j], (n, 1))
            for ch in self.chan[j]:
                v = D[:, c]
                c += 1
                if ch.endswith("position"):
                    pos = pos.copy()
                    pos[:, "XYZ".index(ch[0])] = v
                else:
                    a = np.radians(v)
                    co, si = np.cos(a), np.sin(a)
                    r = np.tile(np.eye(3), (n, 1, 1))
                    ax = ch[0]
                    x, y = {"X": (1, 2), "Y": (2, 0), "Z": (0, 1)}[ax]
                    r[:, x, x] = co
                    r[:, y, y] = co
                    r[:, x, y] = -si
                    r[:, y, x] = si
                    m = m @ r
            p = self.parent[j]
            if p < 0:
                R[:, j] = m
                P[:, j] = pos
            else:
                R[:, j] = R[:, p] @ m
                P[:, j] = P[:, p] + np.einsum("nij,nj->ni", R[:, p], pos)
        return R, P
