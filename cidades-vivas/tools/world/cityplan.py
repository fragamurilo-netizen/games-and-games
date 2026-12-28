"""Cidades do mapa: contornos, bairros (Voronoi distorcido), malha de ruas por estilo de bairro e
lotes com prédios. Cada estilo segue o jeito real de cada tipo de bairro brasileiro: orla de
prédios altos, centro histórico de sobrados colados, bairro de casas com quintal, favela de
becos que sobem o morro, conjunto habitacional de blocos repetidos, superquadras com pilotis..."""
import math

import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree

from numba import njit

from geo import km, fractal, catmull, resample, Grid, FieldAcc
from noise import smoothstep
import streets as streetgen
from nomes import StreetNamer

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
    "orla_alta": dict(org=0.12, bx=92, bz=70, warp=10, wl=700, av_every=4, lots=[("predio", .82), ("comercio", .18)], front=(20, 30), depth=(22, 30), setback=3, gap=(1.5, 5)),
    "residencial_medio": dict(org=0.22, bx=112, bz=70, warp=20, wl=600, av_every=5, lots=[("predio", .38), ("casa", .44), ("comercio", .18)], front=(11, 22), depth=(16, 26), setback=2, gap=(1, 4), empty=0.06),
    "casas": dict(org=0.3, bx=124, bz=62, warp=24, wl=550, av_every=6, lots=[("casa", .8), ("sobrado", .1), ("comercio", .1)], front=(9, 14), depth=(14, 20), setback=2.5, gap=(0.6, 3), empty=0.08),
    "centro_historico": dict(org=0.45, bx=76, bz=52, warp=26, wl=380, av_every=5, lots=[("sobrado", .7), ("comercio", .22), ("predio", .06), ("igreja", .02)], front=(8, 12), depth=(14, 22), setback=0, gap=(0, 1.5), empty=0.1),
    "centro_alto": dict(org=0.15, bx=92, bz=72, warp=12, wl=650, av_every=4, lots=[("predio", .74), ("torre", .1), ("comercio", .16)], front=(14, 26), depth=(22, 30), setback=0.5, gap=(0, 1.5)),
    "torres": dict(org=0.1, bx=125, bz=100, warp=8, wl=900, av_every=3, lots=[("torre", .86), ("comercio", .14)], front=(30, 44), depth=(26, 38), setback=7, gap=(6, 14)),
    "favela": dict(bx=46, bz=27, warp=34, wl=180, av_every=5, street="viela", lots=[("barraco", .94), ("comercio", .05), ("igreja", .01)], front=(4.5, 7.5), depth=(6.5, 10), setback=0, gap=(0.0, 1.2), fill=0.9, pack=True, empty=0.04, drop=0.25, steep=1.0, org=1.0),
    "palafitas": dict(org=0.9, bx=52, bz=30, warp=26, wl=200, av_every=0, street="viela", lots=[("palafita", 1.0)], front=(5.5, 8), depth=(6, 9), setback=0.5, gap=(1.5, 4), fill=0.5, empty=0.2, drop=0.2, steep=0.8, water_ok=True),
    "conjunto": dict(org=0.1, bx=150, bz=115, warp=8, wl=800, av_every=4, lots=[("bloco", .88), ("comercio", .12)], front=(26, 34), depth=(11, 14), setback=9, gap=(10, 16)),
    "industrial": dict(org=0.08, bx=190, bz=150, warp=10, wl=900, av_every=3, lots=[("galpao", 1.0)], front=(34, 80), depth=(28, 64), setback=8, gap=(6, 14)),
    "porto": dict(org=0.05, bx=210, bz=160, warp=6, wl=900, av_every=3, lots=[("galpao", .55), ("conteineres", .45)], front=(40, 90), depth=(26, 50), setback=8, gap=(6, 12)),
    "casas_nobres": dict(org=0.7, bx=150, bz=92, warp=40, wl=520, av_every=0, lots=[("casa", 1.0)], front=(16, 24), depth=(14, 22), setback=6, gap=(3, 8), pool=0.35, empty=0.1),
    "mansoes": dict(org=1.0, bx=200, bz=130, warp=60, wl=420, av_every=0, lots=[("mansao", 1.0)], front=(26, 40), depth=(20, 30), setback=12, gap=(10, 22), pool=0.8, steep=0.5),
    "condominio": dict(org=0.9, bx=170, bz=110, warp=55, wl=380, av_every=0, lots=[("mansao", .55), ("casa", .45)], front=(18, 28), depth=(16, 24), setback=8, gap=(6, 14), pool=0.6),
    "chales": dict(org=1.0, bx=160, bz=110, warp=55, wl=420, av_every=0, lots=[("chale", .9), ("comercio", .1)], front=(12, 18), depth=(10, 14), setback=6, gap=(6, 16), steep=0.55, empty=0.25),
    "alpino": dict(org=0.5, bx=82, bz=70, warp=20, wl=450, av_every=5, lots=[("enxaimel", .72), ("comercio", .24), ("igreja", .04)], front=(10, 16), depth=(12, 18), setback=1, gap=(0.5, 3)),
    "vila": dict(org=0.6, bx=92, bz=74, warp=26, wl=420, av_every=0, lots=[("casa", .74), ("comercio", .2), ("igreja", .06)], front=(9, 14), depth=(10, 16), setback=1.5, gap=(1, 6), drop=0.35, empty=0.15),
    "campus": dict(org=0.7, bx=230, bz=180, warp=40, wl=600, av_every=0, lots=[("campus", 1.0)], front=(40, 70), depth=(18, 30), setback=16, gap=(20, 40), park=True),
    "parque": dict(org=1.0, bx=170, bz=170, warp=70, wl=300, av_every=0, street="viela", lots=[], front=(10, 10), depth=(10, 10), setback=0, gap=(0, 0), park=True),
    "superquadra": dict(bx=300, bz=300, warp=0, wl=1000, av_every=0, lots=[], front=(1, 1), depth=(1, 1), setback=0, gap=(0, 0), park=True),
    "eixo": dict(bx=400, bz=400, warp=0, wl=1000, av_every=0, lots=[], front=(1, 1), depth=(1, 1), setback=0, gap=(0, 0), park=True),
    "aeroporto": dict(org=0.05, bx=320, bz=240, warp=10, wl=900, av_every=0, lots=[("hangar", 1.0)], front=(50, 90), depth=(40, 60), setback=10, gap=(20, 40), drop=0.5),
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
CORRIDOR = {"rua": 8.3, "avenida": 12.0, "viela": 2.2, "passarela": 1.6}


@njit(cache=True)
def _occ_line(a, ox, oz, res, pts, hw):
    H, W = a.shape
    for k in range(len(pts) - 1):
        ax, az, bx, bz = pts[k, 0], pts[k, 1], pts[k + 1, 0], pts[k + 1, 1]
        c0 = max(0, int((min(ax, bx) - hw - ox) / res))
        c1 = min(W, int(math.ceil((max(ax, bx) + hw - ox) / res)) + 1)
        r0 = max(0, int((min(az, bz) - hw - oz) / res))
        r1 = min(H, int(math.ceil((max(az, bz) + hw - oz) / res)) + 1)
        abx, abz = bx - ax, bz - az
        l2 = max(abx * abx + abz * abz, 1e-9)
        for r in range(r0, r1):
            z = oz + r * res
            for c in range(c0, c1):
                x = ox + c * res
                t = ((x - ax) * abx + (z - az) * abz) / l2
                t = min(1.0, max(0.0, t))
                dx = x - ax - t * abx
                dz = z - az - t * abz
                if dx * dx + dz * dz < hw * hw:
                    a[r, c] = True


@njit(cache=True)
def _occ_rect(a, ox, oz, res, cx, cz, w, d, rot, pad, mark):
    H, W = a.shape
    hw, hd = w * 0.5 + pad, d * 0.5 + pad
    cr, sr = math.cos(rot), math.sin(rot)
    ex = abs(hw * cr) + abs(hd * sr)
    ez = abs(hw * sr) + abs(hd * cr)
    c0 = max(0, int((cx - ex - ox) / res))
    c1 = min(W, int(math.ceil((cx + ex - ox) / res)) + 1)
    r0 = max(0, int((cz - ez - oz) / res))
    r1 = min(H, int(math.ceil((cz + ez - oz) / res)) + 1)
    if c0 >= c1 or r0 >= r1:
        return False
    for r in range(r0, r1):
        Z = oz + r * res - cz
        for c in range(c0, c1):
            X = ox + c * res - cx
            if abs(X * cr - Z * sr) <= hw and abs(X * sr + Z * cr) <= hd and a[r, c]:
                return False
    if mark:
        for r in range(r0, r1):
            Z = oz + r * res - cz
            for c in range(c0, c1):
                X = ox + c * res - cx
                if abs(X * cr - Z * sr) <= hw and abs(X * sr + Z * cr) <= hd:
                    a[r, c] = True
    return True


@njit(cache=True)
def _occ_mark(a, ox, oz, res, cx, cz, w, d, rot, pad):
    H, W = a.shape
    hw, hd = w * 0.5 + pad, d * 0.5 + pad
    cr, sr = math.cos(rot), math.sin(rot)
    ex = abs(hw * cr) + abs(hd * sr)
    ez = abs(hw * sr) + abs(hd * cr)
    c0 = max(0, int((cx - ex - ox) / res))
    c1 = min(W, int(math.ceil((cx + ex - ox) / res)) + 1)
    r0 = max(0, int((cz - ez - oz) / res))
    r1 = min(H, int(math.ceil((cz + ez - oz) / res)) + 1)
    for r in range(r0, r1):
        Z = oz + r * res - cz
        for c in range(c0, c1):
            X = ox + c * res - cx
            if abs(X * cr - Z * sr) <= hw and abs(X * sr + Z * cr) <= hd:
                a[r, c] = True


class Occ:
    """Grade de ocupação (2 m) para não sobrepor prédio com rua ou com outro prédio."""

    def __init__(self, x0, z0, x1, z1, res=2.0):
        self.x0, self.z0, self.res = x0, z0, res
        self.w = int(math.ceil((x1 - x0) / res)) + 1
        self.h = int(math.ceil((z1 - z0) / res)) + 1
        self.a = np.zeros((self.h, self.w), dtype=np.bool_)

    def mark_line(self, pts, hw):
        if len(pts) >= 2:
            _occ_line(self.a, self.x0, self.z0, self.res, np.ascontiguousarray(pts, dtype=np.float64), float(hw))

    def try_rect(self, cx, cz, w, d, rot, pad=0.5, mark=True):
        # eixo local: X' = (cos, -sin), Z' = (sin, cos)  (giro em torno de Y, como no Godot)
        return _occ_rect(self.a, self.x0, self.z0, self.res, float(cx), float(cz), float(w), float(d), float(rot), float(pad), mark)

    def mark_rect(self, cx, cz, w, d, rot, pad=0.0):
        """Marca sem conferir (o lote já foi conferido numa grade mais fina)."""
        _occ_mark(self.a, self.x0, self.z0, self.res, float(cx), float(cz), float(w), float(d), float(rot), float(pad))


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
        self.namer = StreetNamer(np.random.default_rng(int(src.get("semente", 1)) + 77))
        self.areas = []          # praças, campos, cemitérios, pátios de escola...
        self.water_u8 = None
        self.wcls = None         # 0 seco, 1 córrego, 2 rio, 3 água larga (lago, mar)
        self.edge_d = None

    # ------------------------------------------------------------------ bairros

    def _playable(self):
        """Onde pode haver cidade: dentro da divisa jogável, a 250 m dela (a borda vira serra)."""
        if getattr(self, "_play", None) is None:
            st = self.info.get("state")
            if st is None:
                self._play = np.ones(self.g.shape(), bool)
            else:
                self._play = ndimage.distance_transform_edt(st) * self.g.res > 250.0
            pm = self.info.get("pa_morro")
            if pm is not None:
                self._play = self._play & ~pm
        return self._play

    def _inner(self):
        """Dentro da divisa jogável com folga de 60 m: até onde vai uma avenida."""
        if getattr(self, "_inn", None) is None:
            st = self.info.get("state")
            self._inn = np.ones(self.g.shape(), bool) if st is None else ndimage.distance_transform_edt(st) * self.g.res > 60.0
        return self._inn

    def build_districts(self, h=None, roads=None):
        """Mancha urbana e bairros. O contorno desenhado é só o ponto de partida: a cidade real
        tem borda rasgada, estica ao longo das rodovias, não sobe encosta forte (só a favela
        sobe) e deixa morros verdes no meio."""
        g, rng, nz = self.g, self.rng, self.nz
        X, Z = self.info["X"], self.info["Z"]
        land = self.info["land"]
        res = g.res
        slope = None
        if h is not None:
            gz, gx = np.gradient(ndimage.gaussian_filter(h, 40.0 / res), res)
            slope = np.hypot(gx, gz)
        road_d = None
        if roads:
            rm = np.ones(g.shape(), bool)
            for pts in roads:
                ix = np.clip(np.rint((pts[:, 0] - g.x0) / res).astype(int), 0, g.w - 1)
                iz = np.clip(np.rint((pts[:, 1] - g.z0) / res).astype(int), 0, g.h - 1)
                rm[iz, ix] = False
            road_d = ndimage.distance_transform_edt(rm) * res
        for ci, c in enumerate(self.src["cidades"]):
            polys = [fractal(km(o), rng, depth=5, rough=0.14, closed=True) for o in c["contornos"]]
            m0 = (g.mask_array(polys, scale=1) > 0.5)
            sd = (ndimage.distance_transform_edt(m0) - ndimage.distance_transform_edt(~m0)) * res
            grow = nz.fbm(X / 2700.0 + ci * 7.1, Z / 2700.0 - ci * 3.3, 3) * 950.0 + nz.fbm(X / 800.0 - ci, Z / 800.0 + ci * 2.0, 3) * 320.0 \
                + nz.fbm(X / 240.0 + ci, Z / 240.0, 2) * 90.0
            if road_d is not None:
                grow = grow + 850.0 * np.exp(-road_d / 300.0)
            m = ((sd + grow) > 0) & land & (sd > -2200.0) & self._playable()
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
            wpx = px + 430 * nz.fbm(px / 1000.0, pz / 1000.0, 3) + 110 * nz.fbm(px / 230.0 + 5, pz / 230.0, 3)
            wpz = pz + 430 * nz.fbm(px / 1000.0 + 31, pz / 1000.0 - 7, 3) + 110 * nz.fbm(px / 230.0, pz / 230.0 + 9, 3)
            _, k = cKDTree(np.array(seeds)).query(np.stack([wpx, wpz], axis=1))
            dm = np.zeros(g.shape(), np.uint8)
            dm[jj, ii] = np.array(ids, np.uint8)[k]
            if slope is not None:
                lim = np.full(g.shape(), 9.0, np.float32)
                for did in ids:
                    lim[dm == did] = STYLES[self.districts[did - 1]["estilo"]].get("steep", 0.4) * 0.8 + 0.06
                keep_pa = self._in_pa(X, Z, pad=120.0)
                m &= (slope <= lim) | keep_pa
                # pedaços soltos pequenos somem; buraco pequeno no meio da cidade fecha
                lab, n = ndimage.label(m)
                if n > 1:
                    sizes = ndimage.sum(m, lab, np.arange(1, n + 1)) * res * res
                    small = np.concatenate([[False], sizes < 90000.0])
                    m &= ~small[lab]
                dm[~m] = 0
                # a cidade para atrás da areia: praia de verdade na frente da orla (menos porto,
                # pátio industrial, palafita e aeroporto, que vão até a água)
                if "beach_w" in self.info:
                    shore_ok = np.ones(g.shape(), bool)
                    for did in ids:
                        if self.districts[did - 1]["estilo"] in ("porto", "industrial", "palafitas", "aeroporto"):
                            shore_ok[dm == did] = False
                    cut = (self.info["d_land"] < self.info["beach_w"]) & (h < 5.0) & (slope < 0.25) & shore_ok & ~keep_pa
                    m &= ~cut
                    dm[~m] = 0
            self.district_map[m] = dm[m]
            self.city_mask |= m
            self.cities.append({"id": c["id"], "nome": c["nome"], "ordem": c.get("ordem", 0), "mask": m, "def": c, "ids": ids})
            if c.get("centro"):
                self.cbds = getattr(self, "cbds", []) + [km([c["centro"]])[0]]
        for v in self.src["vilas"]:
            c = km([v["c"]])[0]
            r = v["r"] * 1000.0
            ang = np.linspace(0, 2 * math.pi, 14, endpoint=False)
            circ = np.stack([c[0] + np.cos(ang) * r, c[1] + np.sin(ang) * r], axis=1)
            poly = fractal(circ, rng, depth=4, rough=0.25, closed=True)
            m = (g.mask_array([poly], scale=1) > 0.5) & land & self._playable()
            if road_d is not None:
                near = np.hypot(X - c[0], Z - c[1]) < r * 2.6
                m |= near & land & (road_d < 90.0 + 60.0 * nz.fbm(X / 300.0, Z / 300.0, 2))
            if slope is not None:
                m &= slope < 0.34
            did = len(self.districts) + 1
            self.districts.append({"id": did, "nome": v["nome"], "cidade": v["nome"], "cidade_id": "vila", "classe": "—",
                                   "estilo": v.get("estilo", "vila"), "c": c, "ang": rng.uniform(-0.5, 0.5)})
            m &= self.district_map == 0
            self.district_map[m] = did
            self.city_mask |= m
            self.cities.append({"id": "vila_%d" % did, "nome": v["nome"], "ordem": 0, "mask": m, "def": None, "ids": [did], "vila": True})
        for d in self.districts:
            fs = FLAT.get(d["estilo"], 0.9)
            self.flat_strength[self.district_map == d["id"]] = fs
        self.flat_strength = ndimage.gaussian_filter(self.flat_strength, 60.0 / res)
        self.edge_d = (ndimage.distance_transform_edt(self.city_mask) * res).astype(np.float32)

    # ------------------------------------------------------------------ ruas

    def _in_pa(self, x, z, pad=14.0):
        r = self.pa_rect
        return (x > r[0] - pad) & (x < r[2] + pad) & (z > r[1] - pad) & (z < r[3] + pad)

    def _ok_street(self, did_dil, pts, steep):
        g = self.g
        ok = g.nearest(did_dil, pts[:, 0], pts[:, 1]) > 0
        ok &= g.nearest(self.water_u8, pts[:, 0], pts[:, 1]) == 0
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

    def _arterials(self, city):
        """Avenidas entre os centros de bairro: a malha principal de uma cidade real liga um
        bairro ao vizinho (árvore mínima mais os atalhos curtos da triangulação), em vez de só
        seguir o quadriculado. Não sobe morro de favela nem atravessa água larga."""
        from scipy.spatial import Delaunay
        g = self.g
        m = city["mask"]
        cs, ids = [], []
        for did in city["ids"]:
            d = self.districts[did - 1]
            if d["estilo"] in ("favela", "palafitas", "porto", "parque", "superquadra", "eixo"):
                continue
            if not g.nearest(m.astype(np.uint8), d["c"][0], d["c"][1]):
                continue
            cs.append(d["c"])
            ids.append(did)
        if len(cs) < 3:
            return []
        P = np.asarray(cs, np.float64)
        tri = Delaunay(P)
        edges = set()
        for t in tri.simplices:
            for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
                edges.add((min(a, b), max(a, b)))
        cand = []
        for a, b in edges:
            L = float(np.linalg.norm(P[a] - P[b]))
            if L > 2600.0:
                continue
            line = np.stack([np.linspace(P[a][0], P[b][0], 60), np.linspace(P[a][1], P[b][1], 60)], axis=1)
            inside = g.nearest(m.astype(np.uint8), line[:, 0], line[:, 1]).mean()
            wet = g.nearest(self.wcls, line[:, 0], line[:, 1]) >= 3
            steep = g.nearest(self.slope, line[:, 0], line[:, 1]) > 0.22
            fav = np.isin(g.nearest(self.district_map, line[:, 0], line[:, 1]),
                          [d["id"] for d in self.districts if d["estilo"] in ("favela", "palafitas")])
            if inside < 0.85 or wet.any() or steep.mean() > 0.08 or fav.mean() > 0.15:
                continue
            cand.append((L, a, b))
        cand.sort()
        # árvore mínima (Kruskal) e depois os atalhos mais curtos
        parent = list(range(len(P)))

        def find(x):
            while parent[x] != x:
                parent[x] = parent[parent[x]]
                x = parent[x]
            return x
        keep, rest = [], []
        for L, a, b in cand:
            ra, rb = find(a), find(b)
            if ra != rb:
                parent[ra] = rb
                keep.append((a, b))
            else:
                rest.append((a, b))
        keep += rest[: max(1, len(rest) // 3)]
        avs = []
        for a, b in keep:
            pa, pb = P[a], P[b]
            dv = pb - pa
            nrm = np.array([-dv[1], dv[0]]) / max(np.linalg.norm(dv), 1.0)
            bend = self.rng.uniform(-0.08, 0.08) * np.linalg.norm(dv)
            mid = (pa + pb) * 0.5 + nrm * bend
            did = ids[a]
            nome = self.namer.name("avenida", did, self.districts[did - 1]["estilo"])
            avs.append({"nome": nome, "pontos": [list(pa / 1000.0), list(mid / 1000.0), list(pb / 1000.0)]})
        return self._authored_avenues({"avenidas": avs, "id": "_arterias"})

    ORLA_OK = ("orla_alta", "residencial_medio", "casas", "casas_nobres", "mansoes", "condominio", "vila",
               "centro_alto", "torres", "centro_historico", "conjunto", "chales")

    def _beira_mar(self, city, taken):
        """Avenida beira-mar de verdade: corre atrás da areia, acompanhando a praia (o calçadão e os
        quiosques ficam entre ela e a areia), como em toda orla urbana brasileira. Onde já existe
        avenida autoral a menos de 120 m, não duplica; no costão (sem areia) ela não vai."""
        from scipy.ndimage import gaussian_filter1d
        coast = self.info.get("coast")
        if coast is None or "beach_w" not in self.info:
            return []
        g = self.g
        m = city["mask"]
        pts = resample(np.asarray(coast, np.float64), 10.0)
        if len(pts) < 50:
            return []
        sm = np.stack([gaussian_filter1d(pts[:, 0], 10, mode="nearest"), gaussian_filter1d(pts[:, 1], 10, mode="nearest")], 1)
        tg = np.gradient(sm, axis=0)
        tg /= np.maximum(np.linalg.norm(tg, axis=1), 1e-6)[:, None]
        nrm = np.stack([-tg[:, 1], tg[:, 0]], 1)
        dl = self.info["d_land"]
        bw = g.nearest(self.info["beach_w"], sm[:, 0], sm[:, 1]).astype(np.float64)
        off = (bw + 16.0)[:, None]
        qa, qb = sm + nrm * off, sm - nrm * off
        q = np.where((g.nearest(dl, qa[:, 0], qa[:, 1]) > g.nearest(dl, qb[:, 0], qb[:, 1]))[:, None], qa, qb)
        q = np.stack([gaussian_filter1d(q[:, 0], 4, mode="nearest"), gaussian_filter1d(q[:, 1], 4, mode="nearest")], 1)
        mu = m.astype(np.uint8)
        did = g.nearest(self.district_map, q[:, 0], q[:, 1])
        okst = np.array([d > 0 and self.districts[d - 1]["estilo"] in self.ORLA_OK for d in did])
        ok = (g.nearest(mu, q[:, 0], q[:, 1]) > 0) & okst
        ok &= g.nearest(self.water_u8, q[:, 0], q[:, 1]) == 0
        ok &= g.nearest(self.slope, q[:, 0], q[:, 1]) < 0.12
        ok &= ~self._in_pa(q[:, 0], q[:, 1], pad=30.0)
        ok &= g.nearest(self._inner().astype(np.uint8), q[:, 0], q[:, 1]) > 0
        if taken:
            tree = cKDTree(np.vstack(taken))
            ok &= tree.query(q)[0] > 120.0
        # passo regular: sem dobra onde a praia faz curva fechada
        step = np.r_[10.0, np.linalg.norm(np.diff(q, axis=0), axis=1)]
        ok &= step > 4.0
        out = []
        runs = np.split(np.arange(len(q)), np.nonzero(np.diff(ok.astype(np.int8)) != 0)[0] + 1)
        for r in runs:
            if not ok[r[0]] or len(r) < 30:
                continue
            seg = resample(q[r], 10.0)
            d0 = int(np.bincount(did[r]).argmax())
            nome = self.namer.name("avenida", d0, self.districts[d0 - 1]["estilo"])
            out.append({"pts": seg, "cls": "avenida", "nome": nome, "dist": 0, "autoral": True,
                        "orla": True, "bridge": np.zeros(len(seg), np.uint8)})
        return out

    def _authored_avenues(self, c):
        out = []
        g = self.g
        for av in c.get("avenidas", []):
            pts = catmull(km(av["pontos"]), 10.0)
            wc = g.nearest(self.wcls, pts[:, 0], pts[:, 1])
            wet = wc > 0
            bridge = np.zeros(len(pts), bool)
            # água estreita no caminho vira ponte; água larga corta a avenida
            runs = np.split(np.arange(len(pts)), np.nonzero(np.diff(wet.astype(np.int8)) != 0)[0] + 1)
            for r in runs:
                if wet[r[0]] and r[0] > 0 and r[-1] < len(pts) - 1 and len(r) * 10.0 <= 340.0 and wc[r].max() < 3:
                    bridge[max(0, r[0] - 1):r[-1] + 2] = True
            ok = ~self._in_pa(pts[:, 0], pts[:, 1], pad=4.0) & (~wet | bridge)
            # não passa da divisa jogável (lá fica o muro da borda)
            ok &= self._inner()[np.clip(((pts[:, 1] - g.z0) / g.res).round().astype(int), 0, g.h - 1),
                                np.clip(((pts[:, 0] - g.x0) / g.res).round().astype(int), 0, g.w - 1)]
            runs = np.split(np.arange(len(pts)), np.nonzero(np.diff(ok.astype(np.int8)) != 0)[0] + 1)
            for r in runs:
                if ok[r[0]] and len(r) >= 3:
                    out.append({"pts": pts[r], "cls": "avenida", "nome": av["nome"], "dist": 0, "autoral": True, "bridge": np.where(bridge[r], 2, 0).astype(np.uint8)})
        if c.get("id") == "porto_aurora":
            out += self._slice_exits()
        return out

    def _slice_exits(self):
        """Continuação das ruas da fatia feita à mão: cada rua dela que chega na borda ganha um
        trecho reto do lado de fora (mesmo nome, mesma direção), e a malha gerada cresce a partir
        dele. Sem isso só a avenida da orla e uma rua do norte ligavam a fatia ao resto da cidade
        e o entorno virava um parque com ruas terminando na beira."""
        import json
        from pathlib import Path
        f = Path(__file__).resolve().parents[2] / "data/cities/porto_aurora.json"
        if not f.exists():
            return []
        city = json.loads(f.read_text())
        x0, z0, x1, z1 = self.pa_rect
        out = []
        for st in city.get("ruas", []):
            for q, other in ((st["de"], st["ate"]), (st["ate"], st["de"])):
                d_edge = min(abs(q[0] - x0), abs(q[0] - x1), abs(q[1] - z0), abs(q[1] - z1))
                if d_edge > 12.0:
                    continue
                q = np.array(q, np.float64)
                aim = q - np.array(other, np.float64)
                aim /= max(np.linalg.norm(aim), 1e-6)
                # começa logo fora da folga da fatia e anda 160 m para fora
                start = q + aim * (d_edge + 6.0)
                pts = start + np.outer(np.arange(0.0, 161.0, 10.0), aim)
                big = sum(st.get("faixas", [1, 1])) >= 4
                out.append({"pts": pts, "cls": "avenida" if big else "rua", "nome": st["nome"], "dist": 0, "autoral": True,
                            "bridge": np.zeros(len(pts), np.uint8)})
        return out

    def _reserve(self, city, occ):
        """Terrenos grandes que existem antes das ruas (cemitério): a malha desvia deles e uma
        rua contorna o muro."""
        g, rng = self.g, self.rng
        city["reservas"] = []
        out = []
        if city["def"] is None:
            return out
        cand = [self.districts[i - 1] for i in city["ids"] if self.districts[i - 1]["estilo"] in ("casas", "residencial_medio", "conjunto", "centro_historico", "vila")]
        n = 2 if len(city["ids"]) > 18 else 1
        for _ in range(200):
            if n <= 0 or not cand:
                break
            d = cand[int(rng.integers(len(cand)))]
            jj, ii = np.nonzero(self.district_map == d["id"])
            if len(jj) < 50:
                continue
            k = int(rng.integers(len(jj)))
            c = np.array([g.xs[ii[k]], g.zs[jj[k]]])
            w, dd = rng.uniform(150, 220), rng.uniform(110, 160)
            rot = d["ang"] + rng.normal(0, 0.08)
            a = {"tipo": "cemiterio", "x": float(c[0]), "z": float(c[1]), "w": float(w), "d": float(dd), "rot": float(rot), "dist": d["id"]}
            poly = _rect_poly(a, 0.0)
            ok = True
            for q in list(poly) + [c]:
                if g.nearest(self.district_map, q[0], q[1]) != d["id"] or g.nearest(self.water_u8, q[0], q[1]) or g.nearest(self.slope, q[0], q[1]) > 0.1 \
                        or g.nearest(self.edge_d, q[0], q[1]) < 120.0 or self._in_pa(q[0], q[1], pad=60.0):
                    ok = False
                    break
            if not ok or not occ.try_rect(c[0], c[1], w + 16.0, dd + 16.0, rot, pad=2.0, mark=False):
                continue
            occ.try_rect(c[0], c[1], w, dd, rot, pad=0.5, mark=True)
            self.areas.append(a)
            city["reservas"].append(_rect_poly(a, 5.0))
            rp = _rect_poly(a, 7.5)
            ring = _densify_closed(np.vstack([rp, rp[:1]]))
            out.append({"pts": ring, "cls": "rua", "dist": d["id"], "nome": self.namer.name("rua", d["id"], d["estilo"]),
                        "bridge": np.zeros(len(ring), np.uint8)})
            n -= 1
        return out

    def _lugares(self, city, occ, out):
        """Lugares grandes feitos à mão (autódromo, aeroporto, zoológico) que caem nesta cidade:
        o retângulo fica reservado (a malha contorna), uma rua dá a volta no muro e os prédios e
        áreas de dentro entram já prontos (tools/world/lugares.py)."""
        import lugares as lugmod
        g = self.g
        streets = []
        for a in getattr(self, "lugares", []):
            if a.get("feito") or not g.nearest(city["mask"].astype(np.uint8), a["x"], a["z"]):
                continue
            a["feito"] = True
            a["dist"] = int(g.nearest(self.district_map, a["x"], a["z"]))
            occ.mark_rect(a["x"], a["z"], a["w"] + 30.0, a["d"] + 30.0, a["rot"])
            city["reservas"].append(lugmod.poly(a, 15.0))
            rp = lugmod.poly(a, 22.5)
            ring = _densify_closed(np.vstack([rp, rp[:1]]))
            did = a["dist"] or (city["ids"][0] if city["ids"] else 0)
            nome = a.get("rua") or self.namer.name("avenida", did, self.districts[did - 1]["estilo"] if did else "casas")
            streets.append({"pts": ring, "cls": "avenida", "dist": did, "nome": nome, "bridge": np.zeros(len(ring), np.uint8)})
            bs, areas = lugmod.contents(a, K, FL_GLASS)
            out.extend(bs)
            self.areas.extend(areas)
        return streets

    def _trace_city(self, city, pre):
        """Campo de direções da cidade e ruas traçadas sobre ele (ver streets.py)."""
        g, nz = self.g, self.nz
        res = g.res
        m = city["mask"]
        jj, ii = np.nonzero(m)
        r0, r1 = max(0, jj.min() - 6), min(g.h, jj.max() + 7)
        c0, c1 = max(0, ii.min() - 6), min(g.w, ii.max() + 7)
        sl = (slice(r0, r1), slice(c0, c1))
        dm = self.district_map[sl]
        H, W = dm.shape
        ox, oz = g.xs[c0], g.zs[r0]
        sub = Grid(ox, oz, ox + (W - 1) * res, oz + (H - 1) * res, res)
        X, Z = np.meshgrid(sub.xs, sub.zs)
        c2 = np.zeros((H, W))
        s2 = np.zeros((H, W))
        dsa = np.zeros((H, W))
        dsb = np.zeros((H, W))
        avn = np.zeros((H, W), np.uint8)
        allow = np.zeros((H, W), np.uint8)
        steep = np.full((H, W), 0.5)
        wig = np.zeros((H, W))
        terr = np.zeros((H, W))
        for did in city["ids"]:
            d = self.districts[did - 1]
            st = STYLES[d["estilo"]]
            if d["estilo"] in ("superquadra", "eixo"):
                continue
            sel = (dm == did) & m[sl]
            if not sel.any():
                continue
            org = st.get("org", 0.3)
            wgt = 1.25 - org
            c2[sel] = math.cos(2 * d["ang"]) * wgt
            s2[sel] = math.sin(2 * d["ang"]) * wgt
            dsa[sel] = st["bz"]
            dsb[sel] = st["bx"]
            avn[sel] = st["av_every"]
            allow[sel] = 1
            steep[sel] = st.get("steep", 0.4) + 0.15
            wig[sel] = 0.10 + 0.5 * org
            terr[sel] = 0.7 + 2.8 * org
        if not allow.any():
            return []
        sig = 70.0 / res
        c2 = ndimage.gaussian_filter(c2, sig)
        s2 = ndimage.gaussian_filter(s2, sig)
        a_f = np.maximum(ndimage.gaussian_filter(allow.astype(np.float64), 30.0 / res), 1e-3)
        fill_a = ndimage.gaussian_filter(dsa, 30.0 / res) / a_f
        fill_b = ndimage.gaussian_filter(dsb, 30.0 / res) / a_f
        dsa = np.where(allow > 0, fill_a, dsa)
        dsb = np.where(allow > 0, fill_b, dsb)
        # relevo: na encosta a rua segue a curva de nível
        hs = ndimage.gaussian_filter(self.h[sl], 30.0 / res)
        gz, gx = np.gradient(hs, res)
        slope = np.hypot(gx, gz)
        phi = np.arctan2(gz, gx) + math.pi / 2
        wt = smoothstep(0.035, 0.2, slope) * terr
        c2 += np.cos(2 * phi) * wt
        s2 += np.sin(2 * phi) * wt
        # água: perto da praia, do rio e do lago a rua corre paralela à margem
        big = (self.wcls[sl] >= 2)
        if big.any():
            dw = ndimage.distance_transform_edt(~big) * res
            gz, gx = np.gradient(ndimage.gaussian_filter(dw, 50.0 / res), res)
            phi = np.arctan2(gz, gx) + math.pi / 2
            ww = 2.0 * np.exp(-dw / 190.0)
            c2 += np.cos(2 * phi) * ww
            s2 += np.sin(2 * phi) * ww
        # avenidas desenhadas e rodovias puxam a malha para o próprio rumo
        acc = FieldAcc(sub, ["c", "s"])
        for ln in pre:
            p = ln["pts"]
            t = np.gradient(p, axis=0)
            a2 = 2 * np.arctan2(t[:, 1], t[:, 0])
            acc.add(p, {"c": np.cos(a2), "s": np.sin(a2)}, 330.0)
        near = np.isfinite(acc.d)
        wr = np.where(near, 3.0 * np.exp(-np.where(near, acc.d, 0.0) / 120.0), 0.0)
        c2 += acc.v["c"] * wr
        s2 += acc.v["s"] * wr
        # ruído: ninguém traça rua com régua (menos ainda na favela)
        o = city["ids"][0] * 3.7
        th = 0.5 * np.arctan2(s2, c2) + nz.fbm(X / 340.0 + o, Z / 340.0 - o, 3) * wig * (1.0 - 0.8 * np.clip(wr / 3.0, 0, 1))
        c2 = np.cos(2 * th)
        s2 = np.sin(2 * th)
        allow &= (np.hypot(*np.gradient(ndimage.gaussian_filter(self.h[sl], 1.0), res)[::-1]) < steep).astype(np.uint8)
        allow &= (~self._in_pa(X, Z, pad=12.0)).astype(np.uint8)
        for hw in self.highways:
            if hw["cls"] == "pista_aviao":
                ra = FieldAcc(sub, [])
                ra.add(hw["pts"], {}, hw.get("largura", 50) * 0.5 + 90.0)
                allow[np.isfinite(ra.d)] = 0
        if city.get("reservas"):
            allow[sub.mask_array(city["reservas"], scale=2) > 0.3] = 0
        wcl = self.wcls[sl].astype(np.uint8)
        # sementes: centro de cada bairro e uma malha de reserva (para ilhas e cantos isolados)
        seeds = []
        for did in city["ids"]:
            d = self.districts[did - 1]
            seeds.append((d["c"][0] - ox, d["c"][1] - oz, 0))
            seeds.append((d["c"][0] - ox, d["c"][1] - oz, 1))
        jj2, ii2 = np.nonzero(allow[::5, ::5])
        for k in self.rng.permutation(len(jj2)):
            seeds.append((ii2[k] * 5 * res, jj2[k] * 5 * res, k % 2))
        pre_x, pre_z, pre_start = [], [], [0]
        for ln in pre:
            pre_x.append(ln["pts"][:, 0] - ox)
            pre_z.append(ln["pts"][:, 1] - oz)
            pre_start.append(pre_start[-1] + len(ln["pts"]))
        pre_x = np.concatenate(pre_x) if pre_x else np.zeros(0)
        pre_z = np.concatenate(pre_z) if pre_z else np.zeros(0)
        area = float(allow.sum()) * res * res
        max_pts = int(area / 40.0) + 200000
        px, pz, pf, ls, lf, lav = streetgen.trace(c2, s2, dsa, dsb, allow, wcl, avn, res, pre_x, pre_z, np.array(pre_start, np.int64),
                                                  np.array(seeds, np.float64).reshape(-1, 3), 8.0, max_pts, int(city["ids"][0]))
        out = []
        for li in range(len(ls) - 1):
            a, b = ls[li], ls[li + 1]
            if b - a < 3:
                continue
            pts = np.stack([px[a:b] + ox, pz[a:b] + oz], axis=1)
            fl = pf[a:b].copy()
            # a cabeceira da ponte também é ponte (rampa suave)
            br = ndimage.binary_dilation(fl > 0, iterations=1)
            did = g.nearest(self.district_map, pts[:, 0], pts[:, 1]).astype(np.int64)
            code = np.zeros(len(pts), np.int64)
            for u in np.unique(did):
                if u == 0:
                    continue
                st = STYLES[self.districts[u - 1]["estilo"]]
                base = st.get("street", "rua")
                cls = base
                if lav[li]:
                    cls = "rua" if base == "viela" else "avenida"
                code[did == u] = u * 4 + {"rua": 0, "avenida": 1, "viela": 2}[cls]
            # fora de bairro (ponte, beirada): herda do vizinho
            for k in range(1, len(code)):
                if code[k] == 0:
                    code[k] = code[k - 1]
            for k in range(len(code) - 2, -1, -1):
                if code[k] == 0:
                    code[k] = code[k + 1]
            cuts = np.nonzero(np.diff(code) != 0)[0] + 1
            mid = int(code[len(code) // 2])
            nome = ""
            if mid:
                nome = self.namer.name(["rua", "avenida", "viela"][mid % 4], mid // 4, self.districts[mid // 4 - 1]["estilo"])
            i0 = 0
            for cut in list(cuts) + [len(code)]:
                i1 = min(cut + 1, len(code))
                if i1 - i0 >= 2 and code[i0] != 0:
                    out.append({"pts": pts[i0:i1], "cls": ["rua", "avenida", "viela"][code[i0] % 4], "dist": int(code[i0] // 4), "nome": nome,
                                "bridge": np.where(br[i0:i1], 2, 0).astype(np.uint8)})
                i0 = cut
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

    def _floors(self, style, kind, central=0.5):
        if style == "favela" and kind == "barraco":
            # morro de verdade: quase tudo com 2 ou 3 lajes; térreo sozinho e 5 andares são raros
            return int(self.rng.choice([1, 2, 3, 4, 5], p=[0.13, 0.35, 0.32, 0.15, 0.05]))
        lo, hi = FLOORS_BY_STYLE.get((style, kind), FLOORS[kind])
        # mais baixos são mais comuns; no miolo da cidade os prédios sobem
        t = self.rng.random() ** (2.3 - 1.4 * central)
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
            avenue = st_line["cls"] == "avenida"
            while s < L[-1] - 4:
                kind = self._pick(st["lots"])
                # avenida: mais comércio de rua e, onde o bairro tem prédio, mais prédio
                if avenue and kind in ("casa", "sobrado"):
                    r_ = self.rng.random()
                    if r_ < 0.45:
                        kind = "comercio"
                    elif r_ < 0.65 and any(k == "predio" for k, _ in st["lots"]):
                        kind = "predio"
                # esquina de bairro residencial: padaria, bar, mercadinho, farmácia
                elif kind in ("casa", "sobrado") and (s < 16.0 or s > L[-1] - 24.0) \
                        and d["estilo"] in ("casas", "residencial_medio", "vila", "centro_historico") and self.rng.random() < 0.38:
                    kind = "comercio"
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
                edge = float(g.nearest(self.edge_d, cpos[0], cpos[1]))
                if self.rng.random() < st.get("empty", 0.0) + 0.5 * (1.0 - min(1.0, edge / 240.0)) ** 2:
                    continue
                if self._in_pa(cpos[0], cpos[1], pad=8.0 + max(w, dd) * 0.5):
                    continue
                if g.nearest(self.district_map, cpos[0], cpos[1]) != d["id"] and self.rng.random() < 0.7:
                    continue
                water = g.nearest(self.water_u8, cpos[0], cpos[1]) > 0
                if water and not st.get("water_ok"):
                    continue
                if g.nearest(self.slope, cpos[0], cpos[1]) > st.get("steep", 0.45):
                    continue
                if not occ.try_rect(cpos[0], cpos[1], w, dd, rot, pad=0.3):
                    # não coube: tenta um lote mais raso (fundo de quadra apertado)
                    dd2 = dd * 0.62
                    cpos = p + nrm * (corr + setback + dd2 * 0.5)
                    if dd2 < 5.0 or not occ.try_rect(cpos[0], cpos[1], w, dd2, rot, pad=0.3):
                        continue
                    dd = dd2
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
        central = float(np.clip(self.g.nearest(self.edge_d, c[0], c[1]) / 1700.0, 0, 1))
        # centralidade de verdade: o centro de negócios da cidade puxa a altura para cima
        for cbd in getattr(self, "cbds", []):
            dd = math.hypot(c[0] - cbd[0], c[1] - cbd[1])
            central = max(central, math.exp(-dd / 1400.0))
        return {"x": float(c[0]), "z": float(c[1]), "w": float(w), "d": float(d), "rot": float(rot), "floors": self._floors(dist["estilo"] if dist else "", kind, central),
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
            water = g.nearest(self.water_u8, x, z) > 0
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

    def _pack(self, occ, d, out, mask):
        """Favela de verdade: barracos colados uns nos outros, com becos de 1 a 2 m que entram no
        miolo do morro. Monta uma grade fina (0,5 m) só do bairro: o que já está ocupado na grade da
        cidade (vielas, ruas, lotes da beira) fica bloqueado; traça os becos (linhas tortas, com
        trechos interrompidos) e enche o resto com lotes irregulares, virados para o pé do morro."""
        st = STYLES[d["estilo"]]
        g = self.g
        jj, ii = np.nonzero(mask)
        if len(jj) == 0:
            return
        rng = self.rng
        x0, x1 = g.xs[ii].min() - g.res, g.xs[ii].max() + g.res
        z0, z1 = g.zs[jj].min() - g.res, g.zs[jj].max() + g.res
        R = 0.5
        fine = Occ(x0, z0, x1, z1, res=R)
        H, W = fine.a.shape
        fx = x0 + np.arange(W) * R
        fz = z0 + np.arange(H) * R
        FX, FZ = np.meshgrid(fx, fz)
        # borda do bairro sem escada de 20 m: a máscara é lida num ponto um pouco deslocado
        ph = rng.uniform(0, 6.283, 4)
        wx = 6.0 * np.sin(FZ / 37.0 + ph[0]) + 3.0 * np.sin(FX / 17.0 + ph[1])
        wz = 6.0 * np.sin(FX / 41.0 + ph[2]) + 3.0 * np.sin(FZ / 19.0 + ph[3])
        inside = g.nearest(mask, FX + wx, FZ + wz)
        blocked = ~inside
        blocked |= g.nearest(self.water_u8, FX, FZ) > 0
        blocked |= g.nearest(self.slope, FX, FZ) > st.get("steep", 0.9)
        # o que a cidade já ocupou (vielas, ruas, lotes da beira)
        ci = np.clip(np.rint((FX - occ.x0) / occ.res).astype(np.int64), 0, occ.w - 1)
        cj = np.clip(np.rint((FZ - occ.z0) / occ.res).astype(np.int64), 0, occ.h - 1)
        blocked |= occ.a[cj, ci]
        fine.a[:, :] = blocked
        del FX, FZ, wx, wz, inside, ci, cj, blocked
        # becos: duas famílias de linhas tortas no rumo do bairro, cada uma partida em trechos
        ang = d["ang"]
        U = np.array([math.cos(ang), math.sin(ang)])
        V = np.array([-U[1], U[0]])
        c = np.array([(x0 + x1) * 0.5, (z0 + z1) * 0.5])
        half = 0.5 * math.hypot(x1 - x0, z1 - z0)
        lanes = 0
        for A, B, sp in ((U, V, (17.0, 26.0)), (V, U, (21.0, 32.0))):
            off = -half + rng.uniform(0, sp[0])
            while off < half:
                amp = rng.uniform(1.5, 5.0)
                lam = rng.uniform(35.0, 80.0)
                phi = rng.uniform(0, 6.283)
                t = np.arange(-half, half, 2.0)
                pts = c + np.outer(t, A) + np.outer(off + amp * np.sin(t / lam * 6.283 + phi), B)
                # trechos: beco que some no meio de um lote e reaparece adiante
                k = 0
                while k < len(pts) - 1:
                    n = int(rng.integers(8, 22))
                    if rng.random() < 0.78:
                        fine.mark_line(pts[k:k + n + 1], rng.uniform(0.55, 0.95))
                        lanes += 1
                    k += n
                off += rng.uniform(*sp)
        # lotes: pontos numa grade com sorteio, em ordem aleatória
        sp = 3.6
        gx = np.arange(x0, x1, sp)
        gz = np.arange(z0, z1, sp)
        PX, PZ = np.meshgrid(gx, gz)
        PX = PX.ravel() + rng.uniform(-sp * 0.45, sp * 0.45, PX.size)
        PZ = PZ.ravel() + rng.uniform(-sp * 0.45, sp * 0.45, PZ.size)
        keep = g.nearest(mask, PX, PZ)
        PX, PZ = PX[keep], PZ[keep]
        order = rng.permutation(len(PX))
        edge = g.nearest(self.edge_d, PX, PZ)
        hgx = g.sample(self.h, PX + 6, PZ) - g.sample(self.h, PX - 6, PZ)
        hgz = g.sample(self.h, PX, PZ + 6) - g.sample(self.h, PX, PZ - 6)
        placed = 0
        for k in order:
            x, z = float(PX[k]), float(PZ[k])
            if self._in_pa(x, z, 10):
                continue
            # na beira da cidade o morro rareia
            if rng.random() < 0.65 * (1.0 - min(1.0, float(edge[k]) / 160.0)) ** 2:
                continue
            if abs(hgx[k]) + abs(hgz[k]) > 0.5:
                rot = math.atan2(-hgx[k], -hgz[k]) + rng.normal(0, 0.1)
            else:
                rot = ang + rng.choice([0, math.pi / 2, math.pi, -math.pi / 2]) + rng.normal(0, 0.07)
            w = rng.uniform(3.6, 7.2)
            dd = rng.uniform(4.6, 9.0)
            # metade colada no vizinho (parede de meia), metade com um vão de beco
            pad = 0.05 if rng.random() < 0.55 else rng.uniform(0.35, 0.7)
            ok = False
            for _ in range(3):
                if fine.try_rect(x, z, w, dd, rot, pad=pad):
                    ok = True
                    break
                w, dd = w * 0.78, dd * 0.8
                if w < 3.0 or dd < 3.8:
                    break
            if not ok:
                continue
            occ.mark_rect(x, z, w, dd, rot)
            kind = "comercio" if rng.random() < 0.035 else "barraco"
            if kind == "comercio":
                w = max(w, 4.0)
            b = self._make((x, z), w, dd, rot, kind, d)
            out.append(b)
            placed += 1
        d["packed"] = placed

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
                if g.nearest(self.water_u8, cx, cz):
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

    def _squares(self, city, occ, traced, out):
        """Praças, campos de futebol, cemitérios, igreja matriz, escolas e postos: o que todo
        bairro brasileiro tem. Entram antes das casas, encostados numa rua."""
        g, rng = self.g, self.rng
        by_d = {}
        for ln in traced:
            if ln["cls"] != "viela" or STYLES[self.districts[ln["dist"] - 1]["estilo"]].get("street") == "viela":
                by_d.setdefault(ln["dist"], []).append(ln)
        res2 = g.res * g.res

        def relief(c, w, dd, rot):
            """Desnível do terreno dentro do retângulo (praça em ladeira não tem coreto nem quadra)."""
            hh = getattr(self, "h", None)
            if hh is None:
                return 0.0
            u, v = np.meshgrid(np.linspace(-0.5, 0.5, 4) * w, np.linspace(-0.5, 0.5, 4) * dd)
            cs, sn = math.cos(rot), math.sin(rot)
            xs = c[0] + u * cs + v * sn
            zs = c[1] - u * sn + v * cs
            y = g.sample(hh, xs.ravel(), zs.ravel())
            return float(y.max() - y.min())

        def spot(d, w, dd, tries=30, only_av=False, max_slope=0.16, max_relief=None):
            lines = by_d.get(d["id"], [])
            if only_av:
                lines = [ln for ln in lines if ln["cls"] == "avenida"]
            for _ in range(tries):
                if not lines:
                    return None
                ln = lines[int(rng.integers(len(lines)))]
                p = ln["pts"]
                if len(p) < 4:
                    continue
                k = int(rng.integers(1, len(p) - 2))
                if ln["bridge"][k]:
                    continue
                tg = p[k + 1] - p[k - 1]
                tg = tg / max(np.linalg.norm(tg), 1e-6)
                nrm = np.array([-tg[1], tg[0]]) * rng.choice([-1, 1])
                c = p[k] + nrm * (CORRIDOR.get(ln["cls"], 6.5) + 1.0 + dd * 0.5)
                rot = math.atan2(-nrm[0], -nrm[1])
                if g.nearest(self.district_map, c[0], c[1]) != d["id"] or g.nearest(self.water_u8, c[0], c[1]):
                    continue
                if g.nearest(self.slope, c[0], c[1]) > max_slope or self._in_pa(c[0], c[1], pad=20.0 + max(w, dd)):
                    continue
                if max_relief is not None and relief(c, w, dd, rot) > max_relief:
                    continue
                if occ.try_rect(c[0], c[1], w, dd, rot, pad=1.0, mark=True):
                    return c, rot, nrm
            return None

        def area(tipo, d, c, w, dd, rot):
            self.areas.append({"tipo": tipo, "x": float(c[0]), "z": float(c[1]), "w": float(w), "d": float(dd), "rot": float(rot), "dist": d["id"]})

        first_church = True
        for did in city["ids"]:
            d = self.districts[did - 1]
            est = d["estilo"]
            if est in ("superquadra", "eixo", "parque", "aeroporto", "porto"):
                continue
            a_km2 = float((self.district_map == did).sum()) * res2 / 1e6
            if a_km2 <= 0.01:
                continue
            fav = est in ("favela", "palafitas")
            ind = est == "industrial"
            # igreja matriz de frente para a praça (centros e vilas)
            if est in ("centro_historico", "vila", "alpino") or (first_church and not fav and not ind):
                sp = spot(d, 84.0, 62.0, tries=60, max_relief=4.0) or spot(d, 84.0, 62.0)
                if sp:
                    c, rot, nrm = sp
                    area("praca", d, c, 84.0, 62.0, rot)
                    ch = c + nrm * (31.0 + 4.0 + 17.0)
                    if occ.try_rect(ch[0], ch[1], 20.0, 34.0, rot, pad=1.0):
                        out.append({"x": float(ch[0]), "z": float(ch[1]), "w": 20.0, "d": 34.0, "rot": float(rot), "floors": 3, "kind": K["igreja"],
                                    "pal": int(rng.integers(0, 256)), "flags": 0, "dist": did})
                    first_church = False
            if not ind:
                n_pr = int(rng.poisson(a_km2 * (0.9 if fav else 2.6)))
                for _ in range(n_pr):
                    w, dd = rng.uniform(46, 96), rng.uniform(36, 70)
                    if fav:
                        w, dd = rng.uniform(18, 30), rng.uniform(14, 24)
                    sp = spot(d, w, dd, tries=45, max_relief=2.5 if fav else 4.0)
                    if sp:
                        area("praca", d, sp[0], w, dd, sp[1])
                # campo de futebol: de terra na periferia, gramado no bairro bom
                n_cp = int(rng.poisson(a_km2 * (1.5 if fav or est in ("casas", "conjunto", "vila") else 0.5)))
                if est in ("orla_alta", "centro_alto", "torres", "centro_historico", "alpino"):
                    n_cp = 0          # no miolo da cidade não sobra terreno para campo
                for _ in range(n_cp):
                    w, dd = (rng.uniform(52, 70), rng.uniform(32, 42)) if fav else (rng.uniform(90, 105), rng.uniform(58, 68))
                    sp = spot(d, w, dd, max_slope=0.10 if fav else 0.06)
                    if sp:
                        area("campo_terra" if fav or est in ("casas", "conjunto", "vila") else "campo_grama", d, sp[0], w, dd, sp[1])
                # escola (uma a cada ~0,7 km²)
                for _ in range(int(rng.poisson(a_km2 * (1.0 if fav else 1.4)))):
                    w, dd = rng.uniform(44, 64), rng.uniform(22, 30)
                    sp = spot(d, w + 16.0, dd + 26.0)
                    if sp:
                        c, rot, _n = sp
                        out.append({"x": float(c[0]), "z": float(c[1]), "w": float(w), "d": float(dd), "rot": float(rot), "floors": int(rng.integers(2, 4)),
                                    "kind": K["campus"], "pal": int(rng.integers(0, 256)), "flags": 0, "dist": did})
                        area("escola", d, c, w + 16.0, dd + 26.0, rot)
                # igrejas de bairro
                for _ in range(int(rng.poisson(a_km2 * 1.1))):
                    sp = spot(d, 16.0, 28.0)
                    if sp:
                        c, rot, _n = sp
                        out.append({"x": float(c[0]), "z": float(c[1]), "w": 14.0, "d": 24.0, "rot": float(rot), "floors": 2, "kind": K["igreja"],
                                    "pal": int(rng.integers(0, 256)), "flags": 0, "dist": did})
            # posto de gasolina na avenida
            for _ in range(int(rng.poisson(a_km2 * 0.9))):
                sp = spot(d, 36.0, 26.0, tries=12, only_av=True)
                if sp:
                    c, rot, _n = sp
                    out.append({"x": float(c[0]), "z": float(c[1]), "w": 30.0, "d": 20.0, "rot": float(rot), "floors": 1, "kind": K["posto"],
                                "pal": int(rng.integers(0, 256)), "flags": 0, "dist": did})
        # cemitério e rodoviária: um por cidade (dois cemitérios nas grandes)
        if city["def"] is not None:
            cand = [self.districts[i - 1] for i in city["ids"] if self.districts[i - 1]["estilo"] in ("casas", "residencial_medio", "conjunto", "vila", "centro_historico")]
            rng.shuffle(cand)
            for d in cand:
                sp = spot(d, 120.0, 80.0, tries=60, only_av=True) or spot(d, 120.0, 80.0, tries=60)
                if sp:
                    c, rot, _n = sp
                    out.append({"x": float(c[0]), "z": float(c[1]), "w": 86.0, "d": 34.0, "rot": float(rot), "floors": 2, "kind": K["terminal"],
                                "pal": 9, "flags": 0, "dist": d["id"]})
                    area("rodoviaria", d, c, 120.0, 80.0, rot)
                    break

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
                city_streets += self._arterials(city)
                city_streets += self._beira_mar(city, [s_["pts"] for s_ in city_streets if s_.get("cls") == "avenida"])
            # rodovias que cruzam a cidade também ocupam
            for hw in self.highways:
                if hw.get("elevado"):
                    continue          # via elevada: a cidade continua embaixo dela
                p = hw["pts"]
                inb = (p[:, 0] > x0) & (p[:, 0] < x1) & (p[:, 1] > z0) & (p[:, 1] < z1)
                if inb.any():
                    occ.mark_line(p[inb], 14.0 if hw["cls"] != "pista_aviao" else hw.get("largura", 50) * 0.5 + 30)
            pre = list(city_streets)
            for hw in self.highways:
                if hw["cls"] in ("rodovia", "rodovia_dupla", "estrada_terra") and not hw.get("elevado"):
                    p = hw["pts"]
                    inb = (p[:, 0] > x0) & (p[:, 0] < x1) & (p[:, 1] > z0) & (p[:, 1] < z1)
                    if inb.sum() >= 2:
                        runs = np.split(np.arange(len(p)), np.nonzero(np.diff(inb.astype(np.int8)) != 0)[0] + 1)
                        for r in runs:
                            if inb[r[0]] and len(r) >= 2:
                                pre.append({"pts": p[r]})
            for s_ in city_streets:
                occ.mark_line(s_["pts"], CORRIDOR["avenida"])
            ring = self._reserve(city, occ)
            ring += self._lugares(city, occ, buildings)
            pre += ring
            city_streets += ring
            traced = self._trace_city(city, pre)
            city_streets += traced
            # ordem: avenidas primeiro (ocupam o espaço), depois ruas, depois becos
            rank = {"avenida": 0, "rua": 1, "viela": 2, "passarela": 3}
            city_streets.sort(key=lambda s: rank.get(s["cls"], 4))
            for s_ in city_streets:
                occ.mark_line(s_["pts"], CORRIDOR.get(s_["cls"], 6.0) - 0.2)
            self._squares(city, occ, traced, buildings)
            for did in city["ids"]:
                d = self.districts[did - 1]
                dm = self.district_map == did
                if d["estilo"] == "superquadra":
                    self._superquadras(occ, d, dm, buildings, city_streets)
                elif d["estilo"] == "eixo":
                    self._eixo(occ, d, buildings)
            for ln in traced:
                self._place_along(occ, ln, self.districts[ln["dist"] - 1], buildings)
            for did in city["ids"]:
                d = self.districts[did - 1]
                if STYLES[d["estilo"]].get("pack"):
                    self._pack(occ, d, buildings, self.district_map == did)
                elif STYLES[d["estilo"]].get("fill"):
                    self._fill(occ, d, buildings, self.district_map == did)
            # avenidas desenhadas também ganham prédios (do bairro onde estão)
            for s_ in city_streets:
                if s_.get("autoral"):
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
            if hw["cls"] not in ("rodovia", "rodovia_dupla") or hw.get("elevado"):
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
                if not g.nearest(self.city_mask.astype(np.uint8), c[0], c[1]) and not g.nearest(self.water_u8, c[0], c[1]) and g.nearest(self.slope, c[0], c[1]) < 0.2:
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
                            if g.nearest(self.slope, cc[0], cc[1]) > 0.25 or g.nearest(self.water_u8, cc[0], cc[1]):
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
                if g.nearest(self.slope, c[0], c[1]) < 0.18 and not g.nearest(self.water_u8, c[0], c[1]) and not g.nearest(self.city_mask.astype(np.uint8), c[0], c[1]):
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
            s["flags"] = s["bridge"].copy() if "bridge" in s else np.zeros(len(s["pts"]), np.uint8)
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


def _rect_poly(a, grow):
    hw, hd = a["w"] * 0.5 + grow, a["d"] * 0.5 + grow
    c, s = math.cos(a["rot"]), math.sin(a["rot"])
    return np.array([(a["x"] + lx * c + lz * s, a["z"] - lx * s + lz * c) for lx, lz in ((-hw, -hd), (hw, -hd), (hw, hd), (-hw, hd))])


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
