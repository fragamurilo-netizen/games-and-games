"""Cidades do mapa: contornos, bairros (Voronoi distorcido), malha de ruas por estilo de bairro e
lotes com prédios. Cada estilo segue o jeito real de cada tipo de bairro brasileiro: orla de
prédios altos, centro histórico de sobrados colados, bairro de casas com quintal, favela de
becos que sobem o morro, conjunto habitacional de blocos repetidos, superquadras com pilotis..."""
import math

import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree

from geo import km, fractal, catmull

KIND_NAMES = ["casa", "sobrado", "predio", "torre", "comercio", "barraco", "bloco", "galpao", "conteineres",
              "mansao", "chale", "enxaimel", "igreja", "campus", "lamina", "ministerio", "palacio", "terminal",
              "hangar", "estadio", "sitio", "celeiro", "posto", "palafita", "usina"]
K = {n: i for i, n in enumerate(KIND_NAMES)}

FL_POOL = 1
FL_STILTS = 2
FL_GLASS = 4
FL_WALL = 8          # muro com portão na frente (casas)

# bx, bz: quadra (m); warp: distorção (m); wl: comprimento de onda da distorção
# lots: (tipo, peso); front/depth: faixa de testada e fundo; floors por tipo; setback; gap entre lotes
STYLES = {
    "orla_alta": dict(bx=92, bz=70, warp=10, wl=700, av_every=4, lots=[("predio", .82), ("comercio", .18)], front=(20, 30), depth=(20, 30), setback=3, gap=(2, 6)),
    "residencial_medio": dict(bx=110, bz=86, warp=20, wl=600, av_every=5, lots=[("predio", .38), ("casa", .44), ("comercio", .18)], front=(12, 24), depth=(14, 24), setback=2, gap=(2, 8), empty=0.15),
    "casas": dict(bx=130, bz=78, warp=24, wl=550, av_every=6, lots=[("casa", .8), ("sobrado", .1), ("comercio", .1)], front=(10, 15), depth=(12, 18), setback=2, gap=(1.5, 7), empty=0.25),
    "centro_historico": dict(bx=72, bz=58, warp=26, wl=380, av_every=5, lots=[("sobrado", .7), ("comercio", .22), ("predio", .06), ("igreja", .02)], front=(8, 12), depth=(14, 22), setback=0, gap=(0, 1.5), empty=0.1),
    "centro_alto": dict(bx=88, bz=80, warp=12, wl=650, av_every=4, lots=[("predio", .74), ("torre", .1), ("comercio", .16)], front=(16, 28), depth=(18, 28), setback=1, gap=(0, 3)),
    "torres": dict(bx=125, bz=100, warp=8, wl=900, av_every=3, lots=[("torre", .86), ("comercio", .14)], front=(30, 44), depth=(26, 38), setback=7, gap=(6, 14)),
    "favela": dict(bx=68, bz=54, warp=34, wl=180, av_every=0, street="viela", lots=[("barraco", 1.0)], front=(5.5, 8.5), depth=(7, 11), setback=0, gap=(0.8, 3.0), fill=1.0, empty=0.15, drop=0.25, steep=1.0),
    "palafitas": dict(bx=64, bz=52, warp=26, wl=200, av_every=0, street="viela", lots=[("palafita", 1.0)], front=(5.5, 8), depth=(6, 9), setback=0.5, gap=(1.5, 4), fill=0.5, empty=0.2, drop=0.2, steep=0.8, water_ok=True),
    "conjunto": dict(bx=150, bz=115, warp=8, wl=800, av_every=4, lots=[("bloco", .88), ("comercio", .12)], front=(26, 34), depth=(11, 14), setback=9, gap=(10, 16)),
    "industrial": dict(bx=190, bz=150, warp=10, wl=900, av_every=3, lots=[("galpao", 1.0)], front=(34, 80), depth=(28, 64), setback=8, gap=(6, 14)),
    "porto": dict(bx=210, bz=160, warp=6, wl=900, av_every=3, lots=[("galpao", .55), ("conteineres", .45)], front=(40, 90), depth=(26, 50), setback=8, gap=(6, 12)),
    "casas_nobres": dict(bx=150, bz=92, warp=40, wl=520, av_every=0, lots=[("casa", 1.0)], front=(16, 24), depth=(14, 22), setback=6, gap=(3, 8), pool=0.35, empty=0.1),
    "mansoes": dict(bx=200, bz=130, warp=60, wl=420, av_every=0, lots=[("mansao", 1.0)], front=(26, 40), depth=(20, 30), setback=12, gap=(10, 22), pool=0.8, steep=0.5),
    "condominio": dict(bx=170, bz=110, warp=55, wl=380, av_every=0, lots=[("mansao", .55), ("casa", .45)], front=(18, 28), depth=(16, 24), setback=8, gap=(6, 14), pool=0.6),
    "chales": dict(bx=160, bz=110, warp=55, wl=420, av_every=0, lots=[("chale", .9), ("comercio", .1)], front=(12, 18), depth=(10, 14), setback=6, gap=(6, 16), steep=0.55, empty=0.25),
    "alpino": dict(bx=82, bz=70, warp=20, wl=450, av_every=5, lots=[("enxaimel", .72), ("comercio", .24), ("igreja", .04)], front=(10, 16), depth=(12, 18), setback=1, gap=(0.5, 3)),
    "vila": dict(bx=92, bz=74, warp=26, wl=420, av_every=0, lots=[("casa", .74), ("comercio", .2), ("igreja", .06)], front=(9, 14), depth=(10, 16), setback=1.5, gap=(1, 6), drop=0.35, empty=0.15),
    "campus": dict(bx=230, bz=180, warp=40, wl=600, av_every=0, lots=[("campus", 1.0)], front=(40, 70), depth=(18, 30), setback=16, gap=(20, 40), park=True),
    "parque": dict(bx=170, bz=170, warp=70, wl=300, av_every=0, street="viela", lots=[], front=(10, 10), depth=(10, 10), setback=0, gap=(0, 0), park=True),
    "superquadra": dict(bx=300, bz=300, warp=0, wl=1000, av_every=0, lots=[], front=(1, 1), depth=(1, 1), setback=0, gap=(0, 0), park=True),
    "eixo": dict(bx=400, bz=400, warp=0, wl=1000, av_every=0, lots=[], front=(1, 1), depth=(1, 1), setback=0, gap=(0, 0), park=True),
    "aeroporto": dict(bx=320, bz=240, warp=10, wl=900, av_every=0, lots=[("hangar", 1.0)], front=(50, 90), depth=(40, 60), setback=10, gap=(20, 40), drop=0.5),
}

FLOORS = {
    "casa": (1, 2), "sobrado": (2, 3), "predio": (4, 14), "torre": (18, 46), "comercio": (1, 3), "barraco": (1, 4),
    "bloco": (4, 5), "galpao": (1, 2), "conteineres": (1, 3), "mansao": (2, 3), "chale": (1, 2), "enxaimel": (2, 4),
    "igreja": (2, 3), "campus": (2, 5), "lamina": (6, 6), "ministerio": (10, 10), "palacio": (2, 3), "terminal": (2, 3),
    "hangar": (1, 1), "estadio": (4, 4), "sitio": (1, 1), "celeiro": (1, 1), "posto": (1, 1), "palafita": (1, 2), "usina": (2, 4),
}
FLOORS_BY_STYLE = {
    ("orla_alta", "predio"): (10, 20), ("centro_alto", "predio"): (6, 22), ("residencial_medio", "predio"): (4, 12),
    ("torres", "torre"): (20, 58), ("centro_historico", "predio"): (4, 9),
}
FLAT = {"favela": 0.25, "palafitas": 0.55, "chales": 0.45, "mansoes": 0.5, "condominio": 0.6, "parque": 0.5}
CORRIDOR = {"rua": 6.5, "avenida": 12.0, "viela": 2.2, "passarela": 1.6}


class Occ:
    """Grade de ocupação (2 m) para não sobrepor prédio com rua ou com outro prédio."""

    def __init__(self, x0, z0, x1, z1, res=2.0):
        self.x0, self.z0, self.res = x0, z0, res
        self.w = int(math.ceil((x1 - x0) / res)) + 1
        self.h = int(math.ceil((z1 - z0) / res)) + 1
        self.a = np.zeros((self.h, self.w), dtype=bool)

    def _box(self, x0, z0, x1, z1):
        c0 = max(0, int((x0 - self.x0) / self.res))
        c1 = min(self.w, int(math.ceil((x1 - self.x0) / self.res)) + 1)
        r0 = max(0, int((z0 - self.z0) / self.res))
        r1 = min(self.h, int(math.ceil((z1 - self.z0) / self.res)) + 1)
        return c0, c1, r0, r1

    def mark_line(self, pts, hw):
        for a, b in zip(pts[:-1], pts[1:]):
            c0, c1, r0, r1 = self._box(min(a[0], b[0]) - hw, min(a[1], b[1]) - hw, max(a[0], b[0]) + hw, max(a[1], b[1]) + hw)
            if c0 >= c1 or r0 >= r1:
                continue
            X = self.x0 + np.arange(c0, c1)[None, :] * self.res
            Z = self.z0 + np.arange(r0, r1)[:, None] * self.res
            ab = b - a
            l2 = max(ab @ ab, 1e-9)
            t = np.clip(((X - a[0]) * ab[0] + (Z - a[1]) * ab[1]) / l2, 0, 1)
            d = np.hypot(X - a[0] - t * ab[0], Z - a[1] - t * ab[1])
            self.a[r0:r1, c0:c1] |= d < hw

    def try_rect(self, cx, cz, w, d, rot, pad=0.5, mark=True):
        hw, hd = w * 0.5 + pad, d * 0.5 + pad
        cr, sr = math.cos(rot), math.sin(rot)
        ext = abs(hw * cr) + abs(hd * sr), abs(hw * sr) + abs(hd * cr)
        c0, c1, r0, r1 = self._box(cx - ext[0], cz - ext[1], cx + ext[0], cz + ext[1])
        if c0 >= c1 or r0 >= r1:
            return False
        X = self.x0 + np.arange(c0, c1)[None, :] * self.res - cx
        Z = self.z0 + np.arange(r0, r1)[:, None] * self.res - cz
        # eixo local: X' = (cos, -sin), Z' = (sin, cos)  (giro em torno de Y, como no Godot)
        lx = X * cr - Z * sr
        lz = X * sr + Z * cr
        inside = (np.abs(lx) <= hw) & (np.abs(lz) <= hd)
        sub = self.a[r0:r1, c0:c1]
        if (sub & inside).any():
            return False
        if mark:
            sub |= inside
        return True


class CityPlan:
    def __init__(self, src, g, nz, rng, info, pa_rect):
        self.src, self.g, self.nz, self.rng, self.info, self.pa_rect = src, g, nz, rng, info, pa_rect
        self.districts = []
        self.city_mask = np.zeros(g.shape(), bool)
        self.district_map = np.zeros(g.shape(), np.uint8)
        self.flat_strength = np.zeros(g.shape(), np.float32)
        self.cities = []
        self.h = None
        self.water = None
        self.slope = None
        self.highways = []

    # ------------------------------------------------------------------ bairros

    def build_districts(self):
        g, rng, nz = self.g, self.rng, self.nz
        X, Z = self.info["X"], self.info["Z"]
        land = self.info["land"]
        style_map = {}
        for c in self.src["cidades"]:
            polys = [fractal(km(o), rng, depth=5, rough=0.14, closed=True) for o in c["contornos"]]
            m = (g.mask_array(polys, scale=1) > 0.5) & land
            ids = []
            seeds = []
            for b in c["bairros"]:
                did = len(self.districts) + 1
                self.districts.append({"id": did, "nome": b["nome"], "cidade": c["nome"], "cidade_id": c["id"], "classe": b["classe"],
                                       "estilo": b["estilo"], "c": km([b["c"]])[0], "ang": math.radians(b.get("ang", 0))})
                ids.append(did)
                seeds.append(self.districts[-1]["c"])
            jj, ii = np.nonzero(m)
            px = g.xs[ii]
            pz = g.zs[jj]
            wpx = px + 260 * nz.fbm(px / 900.0, pz / 900.0, 3)
            wpz = pz + 260 * nz.fbm(px / 900.0 + 31, pz / 900.0 - 7, 3)
            _, k = cKDTree(np.array(seeds)).query(np.stack([wpx, wpz], axis=1))
            self.district_map[jj, ii] = np.array(ids, np.uint8)[k]
            self.city_mask |= m
            self.cities.append({"id": c["id"], "nome": c["nome"], "ordem": c.get("ordem", 0), "mask": m, "def": c, "ids": ids})
        for v in self.src["vilas"]:
            c = km([v["c"]])[0]
            r = v["r"] * 1000.0
            ang = np.linspace(0, 2 * math.pi, 14, endpoint=False)
            circ = np.stack([c[0] + np.cos(ang) * r, c[1] + np.sin(ang) * r], axis=1)
            poly = fractal(circ, rng, depth=4, rough=0.25, closed=True)
            m = (g.mask_array([poly], scale=1) > 0.5) & land
            did = len(self.districts) + 1
            self.districts.append({"id": did, "nome": v["nome"], "cidade": v["nome"], "cidade_id": "vila", "classe": "—",
                                   "estilo": v.get("estilo", "vila"), "c": c, "ang": rng.uniform(-0.5, 0.5)})
            self.district_map[m & (self.district_map == 0)] = did
            self.city_mask |= m
            self.cities.append({"id": "vila_%d" % did, "nome": v["nome"], "ordem": 0, "mask": m, "def": None, "ids": [did], "vila": True})
        for d in self.districts:
            fs = FLAT.get(d["estilo"], 0.9)
            self.flat_strength[self.district_map == d["id"]] = fs
        self.flat_strength = ndimage.gaussian_filter(self.flat_strength, 3.0)

    # ------------------------------------------------------------------ ruas

    def _in_pa(self, x, z, pad=14.0):
        r = self.pa_rect
        return (x > r[0] - pad) & (x < r[2] + pad) & (z > r[1] - pad) & (z < r[3] + pad)

    def _ok_street(self, did_dil, pts, steep):
        g = self.g
        ok = g.nearest(did_dil, pts[:, 0], pts[:, 1]) > 0
        ok &= g.nearest(self.water.astype(np.uint8), pts[:, 0], pts[:, 1]) == 0
        ok &= g.nearest(self.slope, pts[:, 0], pts[:, 1]) < steep
        ok &= ~self._in_pa(pts[:, 0], pts[:, 1])
        return ok

    def _warp(self, P, d):
        st = STYLES[d["estilo"]]
        a = st["warp"]
        if a <= 0:
            return P
        wl = st["wl"]
        nz = self.nz
        o = d["id"] * 13.7
        dx = nz.fbm(P[:, 0] / wl + o, P[:, 1] / wl, 3) * a * 1.5
        dz = nz.fbm(P[:, 0] / wl - o, P[:, 1] / wl + 50, 3) * a * 1.5
        return P + np.stack([dx, dz], axis=1)

    def _grid_lines(self, d, mask_dil, steep):
        g = self.g
        st = STYLES[d["estilo"]]
        jj, ii = np.nonzero(mask_dil)
        if len(jj) == 0:
            return []
        px, pz = g.xs[ii], g.zs[jj]
        c = d["c"]
        U = np.array([math.cos(d["ang"]), math.sin(d["ang"])])
        V = np.array([-U[1], U[0]])
        rel = np.stack([px - c[0], pz - c[1]], axis=1)
        u = rel @ U
        v = rel @ V
        out = []
        street_cls = st.get("street", "rua")
        drop = st.get("drop", 0.0)
        for fam, (spacing, along_min, along_max, cross_min, cross_max) in enumerate([
                (st["bz"], u.min() - 60, u.max() + 60, v.min() - 60, v.max() + 60),
                (st["bx"], v.min() - 60, v.max() + 60, u.min() - 60, u.max() + 60)]):
            k0 = int(math.floor(cross_min / spacing))
            k1 = int(math.ceil(cross_max / spacing))
            for k in range(k0, k1 + 1):
                off = k * spacing + self.rng.uniform(-0.08, 0.08) * spacing * (1 if st["warp"] > 15 else 0)
                s = np.arange(along_min, along_max, 10.0)
                if fam == 0:
                    P = c[None, :] + s[:, None] * U[None, :] + off * V[None, :]
                else:
                    P = c[None, :] + s[:, None] * V[None, :] + off * U[None, :]
                P = self._warp(P, d)
                ok = self._ok_street(mask_dil, P, steep)
                cls = street_cls
                if st["av_every"] and k % st["av_every"] == 0:
                    cls = "avenida"
                # quebra em trechos contínuos
                runs = np.split(np.arange(len(P)), np.nonzero(np.diff(ok.astype(np.int8)) != 0)[0] + 1)
                for r in runs:
                    if not ok[r[0]] or len(r) < 4:
                        continue
                    seg = P[r]
                    if drop and self.rng.random() < drop:
                        # beco sem saída: corta um pedaço
                        cut = self.rng.integers(2, max(3, len(seg) - 1))
                        seg = seg[:cut] if self.rng.random() < 0.5 else seg[cut - 2:]
                        if len(seg) < 4:
                            continue
                    out.append({"pts": seg, "cls": cls, "dist": d["id"]})
        return out

    def _authored_avenues(self, c):
        out = []
        for av in c.get("avenidas", []):
            pts = catmull(km(av["pontos"]), 10.0)
            ok = ~self._in_pa(pts[:, 0], pts[:, 1], pad=4.0)
            ok &= self.g.nearest(self.water.astype(np.uint8), pts[:, 0], pts[:, 1]) == 0
            runs = np.split(np.arange(len(pts)), np.nonzero(np.diff(ok.astype(np.int8)) != 0)[0] + 1)
            for r in runs:
                if ok[r[0]] and len(r) >= 3:
                    out.append({"pts": pts[r], "cls": "avenida", "nome": av["nome"], "dist": 0})
        return out

    # ------------------------------------------------------------------ prédios

    def _pick(self, lots):
        r = self.rng.random()
        acc = 0.0
        for k, w in lots:
            acc += w
            if r <= acc:
                return k
        return lots[-1][0]

    def _floors(self, style, kind):
        lo, hi = FLOORS_BY_STYLE.get((style, kind), FLOORS[kind])
        # mais baixos são mais comuns
        t = self.rng.random() ** 1.6
        return int(round(lo + (hi - lo) * t))

    def _place_along(self, occ, st_line, d, out):
        st = STYLES[d["estilo"]]
        if not st["lots"]:
            return
        g = self.g
        pts = st_line["pts"]
        seg = np.diff(pts, axis=0)
        L = np.r_[0, np.cumsum(np.linalg.norm(seg, axis=1))]
        corr = CORRIDOR.get(st_line["cls"], 6.5)
        for side in (1, -1):
            s = self.rng.uniform(0, 6)
            while s < L[-1] - 4:
                kind = self._pick(st["lots"])
                w = self.rng.uniform(*st["front"])
                dd = self.rng.uniform(*st["depth"])
                if kind == "igreja":
                    w, dd = self.rng.uniform(14, 22), self.rng.uniform(24, 34)
                if kind == "comercio" and st["front"][0] < 12:
                    w = self.rng.uniform(8, 14)
                sm = s + w * 0.5
                if sm > L[-1]:
                    break
                k = min(int(np.searchsorted(L, sm)) - 1, len(seg) - 1)
                k = max(k, 0)
                t = (sm - L[k]) / max(L[k + 1] - L[k], 1e-6)
                p = pts[k] + seg[k] * t
                tg = seg[k] / max(np.linalg.norm(seg[k]), 1e-6)
                nrm = np.array([-tg[1], tg[0]]) * side
                setback = st["setback"] * self.rng.uniform(0.6, 1.4)
                cpos = p + nrm * (corr + setback + dd * 0.5)
                # frente (+Z local) olhando para a rua
                fx, fz = -nrm
                rot = math.atan2(fx, fz)
                s += w + self.rng.uniform(*st["gap"])
                if self.rng.random() < st.get("empty", 0.0):
                    continue
                if self._in_pa(cpos[0], cpos[1], pad=8.0 + max(w, dd) * 0.5):
                    continue
                if g.nearest(self.district_map, cpos[0], cpos[1]) != d["id"] and self.rng.random() < 0.7:
                    continue
                water = g.nearest(self.water.astype(np.uint8), cpos[0], cpos[1]) > 0
                if water and not st.get("water_ok"):
                    continue
                if g.nearest(self.slope, cpos[0], cpos[1]) > st.get("steep", 0.45):
                    continue
                if not occ.try_rect(cpos[0], cpos[1], w, dd, rot, pad=0.3):
                    continue
                b = self._make(cpos, w, dd, rot, kind, d)
                if water or kind == "palafita":
                    self._stilts(b)
                out.append(b)

    def _make(self, c, w, d, rot, kind, dist):
        flags = 0
        st = STYLES.get(dist["estilo"], {})
        if kind in ("casa", "mansao") and self.rng.random() < st.get("pool", 0.0):
            flags |= FL_POOL
        if kind in ("torre",) or (kind == "predio" and self.rng.random() < 0.25 and dist["estilo"] in ("orla_alta", "centro_alto")):
            flags |= FL_GLASS
        if kind in ("casa", "sobrado", "mansao") and dist["estilo"] in ("casas", "casas_nobres", "mansoes", "condominio", "residencial_medio"):
            flags |= FL_WALL
        return {"x": float(c[0]), "z": float(c[1]), "w": float(w), "d": float(d), "rot": float(rot), "floors": self._floors(dist["estilo"] if dist else "", kind),
                "kind": K[kind], "pal": int(self.rng.integers(0, 256)), "flags": flags, "dist": dist["id"] if dist else 0}

    def _stilts(self, b):
        h = float(self.g.sample(self.h, b["x"], b["z"]))
        wl = float(self.g.nearest(self.wl, b["x"], b["z"]))
        if wl > -1e8 and h < wl + 1.2:
            b["base"] = wl + 1.3
            b["flags"] |= FL_STILTS

    def _fill(self, occ, d, out, mask):
        """Favela: casas por toda parte, não só na beira do beco."""
        st = STYLES[d["estilo"]]
        g = self.g
        jj, ii = np.nonzero(mask)
        if len(jj) == 0:
            return
        area = len(jj) * g.res * g.res
        n = int(area / 420.0 * st.get("fill", 0))
        xs = g.xs[ii] + self.rng.uniform(-g.res / 2, g.res / 2, len(ii))
        zs = g.zs[jj] + self.rng.uniform(-g.res / 2, g.res / 2, len(jj))
        pick = self.rng.integers(0, len(jj), n)
        for k in pick:
            x, z = xs[k] + self.rng.uniform(-8, 8), zs[k] + self.rng.uniform(-8, 8)
            if self._in_pa(x, z, 10):
                continue
            water = g.nearest(self.water.astype(np.uint8), x, z) > 0
            if water and not st.get("water_ok"):
                continue
            if g.nearest(self.slope, x, z) > st.get("steep", 0.9):
                continue
            w = self.rng.uniform(*st["front"])
            dd = self.rng.uniform(*st["depth"])
            # alinha com o morro (frente para baixo da encosta) e com a quadra
            gx = float(g.sample(self.h, x + 6, z) - g.sample(self.h, x - 6, z))
            gz = float(g.sample(self.h, x, z + 6) - g.sample(self.h, x, z - 6))
            if abs(gx) + abs(gz) > 0.6:
                rot = math.atan2(-gx, -gz) + self.rng.normal(0, 0.15)
            else:
                rot = d["ang"] + self.rng.choice([0, math.pi / 2, math.pi, -math.pi / 2]) + self.rng.normal(0, 0.12)
            if not occ.try_rect(x, z, w, dd, rot, pad=0.35):
                continue
            kind = STYLES[d["estilo"]]["lots"][0][0]
            b = self._make((x, z), w, dd, rot, kind, d)
            if water or kind == "palafita":
                self._stilts(b)
            out.append(b)

    def _superquadras(self, occ, d, mask, out, streets):
        g = self.g
        c = d["c"]
        jj, ii = np.nonzero(mask)
        px, pz = g.xs[ii], g.zs[jj]
        S = 300.0
        for qx in np.arange(math.floor((px.min() - c[0]) / S), math.ceil((px.max() - c[0]) / S) + 1):
            for qz in np.arange(math.floor((pz.min() - c[1]) / S), math.ceil((pz.max() - c[1]) / S) + 1):
                cx, cz = c[0] + qx * S + S / 2, c[1] + qz * S + S / 2
                if g.nearest(self.district_map, cx, cz) != d["id"]:
                    continue
                if g.nearest(self.water.astype(np.uint8), cx, cz):
                    continue
                # via interna em anel
                ring = np.array([[cx - 110, cz - 110], [cx + 110, cz - 110], [cx + 110, cz + 110], [cx - 110, cz + 110], [cx - 110, cz - 110]])
                streets.append({"pts": _densify_closed(ring), "cls": "rua", "dist": d["id"]})
                occ.mark_line(streets[-1]["pts"], CORRIDOR["rua"])
                along_x = (int(qx) + int(qz)) % 2 == 0
                rot = 0.0 if along_x else math.pi / 2
                for a in (-45.0, 45.0):
                    for b_ in (-72.0, -24.0, 24.0, 72.0):
                        x, z = (cx + a, cz + b_) if along_x else (cx + b_, cz + a)
                        if self.rng.random() < 0.12:
                            continue
                        if occ.try_rect(x, z, 78.0, 13.0, rot, pad=1.0):
                            out.append({"x": x, "z": z, "w": 78.0, "d": 13.0, "rot": rot, "floors": 6,
                                        "kind": K["lamina"], "pal": int(self.rng.integers(0, 256)), "flags": 0, "dist": d["id"]})
                # comércio local de quadra
                if occ.try_rect(cx, cz - 140, 70.0, 12.0, 0.0, pad=0.5):
                    out.append(self._make((cx, cz - 140), 70.0, 12.0, 0.0, "comercio", d))

    def _eixo(self, occ, d, out):
        c = d["c"]
        for i, x in enumerate(np.arange(c[0] - 650, c[0] + 650, 130.0)):
            for side in (-1, 1):
                z = c[1] + side * 120.0
                if occ.try_rect(x, z, 95.0, 20.0, 0.0 if side < 0 else math.pi, pad=1.0):
                    out.append({"x": x, "z": z, "w": 95.0, "d": 20.0, "rot": 0.0 if side < 0 else math.pi, "floors": 10,
                                "kind": K["ministerio"], "pal": 40, "flags": FL_GLASS, "dist": d["id"]})
        # palácio e torres no fim do eixo, perto do lago
        out.append({"x": c[0] + 860, "z": c[1], "w": 200.0, "d": 70.0, "rot": math.pi / 2, "floors": 3, "kind": K["palacio"], "pal": 0, "flags": 0, "dist": d["id"]})
        for dz in (-14.0, 14.0):
            out.append({"x": c[0] + 940, "z": c[1] + dz, "w": 22.0, "d": 22.0, "rot": 0.0, "floors": 28, "kind": K["torre"], "pal": 1, "flags": FL_GLASS, "dist": d["id"]})
        out.append({"x": c[0] - 200, "z": c[1] + 60, "w": 60.0, "d": 60.0, "rot": 0.0, "floors": 3, "kind": K["igreja"], "pal": 250, "flags": 0, "dist": d["id"]})

    def build_streets_and_buildings(self):
        g = self.g
        streets = []
        buildings = []
        for city in self.cities:
            m = city["mask"]
            jj, ii = np.nonzero(m)
            if len(jj) == 0:
                continue
            x0, x1 = g.xs[ii].min() - 200, g.xs[ii].max() + 200
            z0, z1 = g.zs[jj].min() - 200, g.zs[jj].max() + 200
            occ = Occ(x0, z0, x1, z1)
            city_streets = []
            if city["def"] is not None:
                city_streets += self._authored_avenues(city["def"])
            # rodovias que cruzam a cidade também ocupam
            for hw in self.highways:
                p = hw["pts"]
                inb = (p[:, 0] > x0) & (p[:, 0] < x1) & (p[:, 1] > z0) & (p[:, 1] < z1)
                if inb.any():
                    occ.mark_line(p[inb], 14.0 if hw["cls"] != "pista_aviao" else hw.get("largura", 50) * 0.5 + 30)
            per_district = {}
            for did in city["ids"]:
                d = self.districts[did - 1]
                dm = self.district_map == did
                dil = ndimage.binary_dilation(dm, iterations=1).astype(np.uint8)
                st = STYLES[d["estilo"]]
                lines = []
                if d["estilo"] not in ("superquadra", "eixo"):
                    lines = self._grid_lines(d, dil, st.get("steep", 0.4) + 0.15)
                per_district[did] = (d, dm, lines)
                city_streets += lines
            # ordem: avenidas primeiro (ocupam o espaço), depois ruas, depois becos
            rank = {"avenida": 0, "rua": 1, "viela": 2, "passarela": 3}
            city_streets.sort(key=lambda s: rank.get(s["cls"], 4))
            for s_ in city_streets:
                occ.mark_line(s_["pts"], CORRIDOR.get(s_["cls"], 6.0) - 0.2)
            for did, (d, dm, lines) in per_district.items():
                st = STYLES[d["estilo"]]
                if d["estilo"] == "superquadra":
                    self._superquadras(occ, d, dm, buildings, city_streets)
                    continue
                if d["estilo"] == "eixo":
                    self._eixo(occ, d, buildings)
                    continue
                for ln in lines:
                    self._place_along(occ, ln, d, buildings)
                if st.get("fill"):
                    self._fill(occ, d, buildings, dm)
            # avenidas desenhadas também ganham prédios (do bairro onde estão)
            for s_ in city_streets:
                if s_.get("nome"):
                    mid = s_["pts"][len(s_["pts"]) // 2]
                    did = int(g.nearest(self.district_map, mid[0], mid[1]))
                    if did:
                        self._place_along(occ, s_, self.districts[did - 1], buildings)
            if city["def"] is not None:
                for e in city["def"].get("especiais", []):
                    if e["tipo"] == "estadio":
                        c = km([e["c"]])[0]
                        r = e["r"] * 1000
                        buildings.append({"x": c[0], "z": c[1], "w": r * 2.4, "d": r * 2.0, "rot": 0.3, "floors": 4, "kind": K["estadio"], "pal": 3, "flags": 0,
                                          "dist": int(g.nearest(self.district_map, c[0], c[1]))})
                    elif e["tipo"] == "pista_aviao":
                        a, b = km([e["de"]])[0], km([e["ate"]])[0]
                        dv = (b - a) / np.linalg.norm(b - a)
                        nrm = np.array([-dv[1], dv[0]])
                        mid = (a + b) / 2 + nrm * (e["largura"] * 0.5 + 170)
                        rot = math.atan2(-nrm[0], -nrm[1])
                        buildings.append({"x": mid[0], "z": mid[1], "w": min(320.0, np.linalg.norm(b - a) * 0.3), "d": 60.0, "rot": rot, "floors": 3,
                                          "kind": K["terminal"], "pal": 5, "flags": FL_GLASS, "dist": int(g.nearest(self.district_map, mid[0], mid[1]))})
                        for k in range(4):
                            hp = a + dv * (np.linalg.norm(b - a) * (0.55 + k * 0.1)) + nrm * (e["largura"] * 0.5 + 130)
                            buildings.append({"x": hp[0], "z": hp[1], "w": 60.0, "d": 50.0, "rot": rot, "floors": 1, "kind": K["hangar"], "pal": 7, "flags": 0, "dist": 0})
            streets += city_streets
        # postos e povoados na beira da estrada
        buildings += self._roadside(streets)
        self._junctions(streets)
        return streets, buildings

    def _roadside(self, streets):
        g = self.g
        out = []
        for hw in self.highways:
            if hw["cls"] not in ("rodovia", "rodovia_dupla"):
                continue
            p = hw["pts"]
            L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
            s = self.rng.uniform(1500, 5000)
            while s < L[-1] - 200:
                k = min(int(np.searchsorted(L, s)), len(p) - 2)
                tg = p[k + 1] - p[k]
                tg /= max(np.linalg.norm(tg), 1e-6)
                side = self.rng.choice([-1, 1])
                nrm = np.array([-tg[1], tg[0]]) * side
                c = p[k] + nrm * 34.0
                if not g.nearest(self.city_mask.astype(np.uint8), c[0], c[1]) and not g.nearest(self.water.astype(np.uint8), c[0], c[1]) and g.nearest(self.slope, c[0], c[1]) < 0.2:
                    rot = math.atan2(-nrm[0], -nrm[1])
                    out.append({"x": c[0], "z": c[1], "w": 34.0, "d": 22.0, "rot": rot, "floors": 1, "kind": K["posto"], "pal": int(self.rng.integers(0, 256)), "flags": 0, "dist": 0})
                    # povoado de beira de estrada em volta de alguns postos
                    if self.rng.random() < 0.55:
                        for j in range(int(self.rng.integers(6, 22))):
                            ss = s + self.rng.uniform(-260, 260)
                            kk = min(max(int(np.searchsorted(L, ss)), 0), len(p) - 2)
                            sd = self.rng.choice([-1, 1])
                            nn = np.array([-tg[1], tg[0]]) * sd
                            cc = p[kk] + nn * self.rng.uniform(22, 40)
                            if g.nearest(self.slope, cc[0], cc[1]) > 0.25 or g.nearest(self.water.astype(np.uint8), cc[0], cc[1]):
                                continue
                            kind = "casa" if self.rng.random() < 0.8 else "comercio"
                            out.append({"x": cc[0], "z": cc[1], "w": self.rng.uniform(8, 12), "d": self.rng.uniform(9, 13), "rot": math.atan2(-nn[0], -nn[1]) + self.rng.normal(0, 0.05),
                                        "floors": 1, "kind": K[kind], "pal": int(self.rng.integers(0, 256)), "flags": 0, "dist": 0})
                s += self.rng.uniform(3500, 8000)
        return _dedupe(out)

    def build_farms(self, vicinais):
        g = self.g
        out = []
        for v in vicinais:
            p = v["pts"]
            L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
            s = self.rng.uniform(150, 700)
            while s < L[-1] - 60:
                k = min(int(np.searchsorted(L, s)), len(p) - 2)
                tg = p[k + 1] - p[k]
                tg /= max(np.linalg.norm(tg), 1e-6)
                side = self.rng.choice([-1, 1])
                nrm = np.array([-tg[1], tg[0]]) * side
                off = self.rng.uniform(30, 70)
                c = p[k] + nrm * off
                if g.nearest(self.slope, c[0], c[1]) < 0.18 and not g.nearest(self.water.astype(np.uint8), c[0], c[1]) and not g.nearest(self.city_mask.astype(np.uint8), c[0], c[1]):
                    rot = math.atan2(-nrm[0], -nrm[1]) + self.rng.normal(0, 0.2)
                    out.append({"x": c[0], "z": c[1], "w": self.rng.uniform(9, 13), "d": self.rng.uniform(8, 11), "rot": rot, "floors": 1, "kind": K["sitio"], "pal": int(self.rng.integers(0, 256)), "flags": 0, "dist": 0})
                    if self.rng.random() < 0.7:
                        bc = c + tg * self.rng.uniform(22, 34) * self.rng.choice([-1, 1]) + nrm * self.rng.uniform(5, 15)
                        out.append({"x": bc[0], "z": bc[1], "w": self.rng.uniform(14, 22), "d": self.rng.uniform(10, 14), "rot": rot + self.rng.normal(0, 0.1), "floors": 1, "kind": K["celeiro"], "pal": int(self.rng.integers(0, 256)), "flags": 0, "dist": 0})
                s += self.rng.uniform(350, 1300)
        return out

    def _junctions(self, streets):
        """Marca os pontos de ruas que caem num cruzamento (sem calçada nem faixa ali)."""
        allp = []
        owner = []
        for i, s in enumerate(streets):
            allp.append(s["pts"])
            owner.append(np.full(len(s["pts"]), i))
            s["flags"] = np.zeros(len(s["pts"]), np.uint8)
        if not allp:
            return
        P = np.vstack(allp)
        O = np.concatenate(owner)
        tree = cKDTree(P)
        pairs = tree.query_pairs(r=13.0, output_type="ndarray")
        if len(pairs) == 0:
            return
        diff = O[pairs[:, 0]] != O[pairs[:, 1]]
        hit = np.zeros(len(P), bool)
        hit[pairs[diff, 0]] = True
        hit[pairs[diff, 1]] = True
        k = 0
        for s in streets:
            n = len(s["pts"])
            s["flags"] |= hit[k:k + n].astype(np.uint8)
            k += n

    # ------------------------------------------------------------------ máscaras e metadados

    def urban_masks(self, streets, buildings):
        g = self.g
        m = np.zeros(g.shape(), bool)
        for s in streets:
            ix = np.clip(np.rint((s["pts"][:, 0] - g.x0) / g.res).astype(int), 0, g.w - 1)
            iz = np.clip(np.rint((s["pts"][:, 1] - g.z0) / g.res).astype(int), 0, g.h - 1)
            m[iz, ix] = True
        for b in buildings:
            if b["kind"] in (K["sitio"], K["celeiro"]):
                continue
            ix = int(round((b["x"] - g.x0) / g.res))
            iz = int(round((b["z"] - g.z0) / g.res))
            if 0 <= ix < g.w and 0 <= iz < g.h:
                m[iz, ix] = True
        urban = ndimage.binary_dilation(m, iterations=2) & self.city_mask
        parks = np.zeros(g.shape(), bool)
        for d in self.districts:
            if STYLES.get(d["estilo"], {}).get("park"):
                parks |= self.district_map == d["id"]
        parks &= self.city_mask
        urban &= ~parks | ndimage.binary_dilation(m, iterations=1)
        return urban, parks & ~urban

    def city_meta(self):
        g = self.g
        out = []
        for c in self.cities:
            jj, ii = np.nonzero(c["mask"])
            if len(jj) == 0:
                continue
            out.append({"id": c["id"], "nome": c["nome"], "ordem": c["ordem"], "vila": bool(c.get("vila", False)),
                        "c": [round(float(g.xs[ii].mean()), 1), round(float(g.zs[jj].mean()), 1)],
                        "bbox": [float(g.xs[ii].min()), float(g.zs[jj].min()), float(g.xs[ii].max()), float(g.zs[jj].max())],
                        "area_km2": round(len(jj) * g.res * g.res / 1e6, 2)})
        return out


def _densify_closed(ring):
    out = []
    for a, b in zip(ring[:-1], ring[1:]):
        n = max(1, int(np.linalg.norm(b - a) / 10.0))
        for t in np.arange(n) / n:
            out.append(a + (b - a) * t)
    out.append(ring[-1])
    return np.array(out)


def _dedupe(bs):
    out = []
    pts = []
    for b in bs:
        p = np.array([b["x"], b["z"]])
        if any(np.linalg.norm(p - q) < 14.0 for q in pts[-40:]):
            continue
        pts.append(p)
        out.append(b)
    return out
