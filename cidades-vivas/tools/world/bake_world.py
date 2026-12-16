#!/usr/bin/env python3
"""Assador do mapa de Costa Verde.

Lê data/world/costa_verde.json (o mapa desenhado à mão, em km) e gera o que o jogo usa:

  data/world/relevo.dat    PNG RGBA (20 m por pixel): R,G = altura 16 bits, B = bioma | bandeiras,
                           A = bairro (0 = nenhum)
  data/world/vias.dat      ruas, avenidas, rodovias, estradas de terra e ferrovia (pedaços de até
                           ~160 m, com altura e bandeiras por ponto) + índice por célula
  data/world/predios.dat   prédios gerados (posição, tamanho, giro, andares, tipo) + índice por célula
  data/world/mundo.json    metadados: limites, bairros, cidades, rios, lagos, nomes, marcos
  data/world/mapa.dat      PNG do mapa do estado (tela de mapa e minimapa)

Uso:  python3 tools/world/bake_world.py [--preview /tmp/mapa.png] [--rapido]
Precisa de numpy, scipy e pillow (pip install numpy scipy pillow).
"""
import argparse
import json
import math
import struct
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.interpolate import RBFInterpolator
from scipy.spatial import cKDTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from geo import Grid, km, catmull, resample, fractal, meander, FieldAcc  # noqa: E402
from noise import Noise, smoothstep  # noqa: E402
import cityplan  # noqa: E402
import maprender  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "data" / "world"

H_MIN = -100.0
H_MAX = 1900.0
CELL = 250.0

# biomas (B & 31)
OCEANO, AREIA, PASTO, MATA, CERRADO, CANA, LAVOURA, ROCHA, MANGUE, URBANO, LEITO, AMAZONIA, \
    RESTINGA, PARQUE, CAMPO_ALTO, TERRA, EUCALIPTO, BANANAL = range(18)
F_VIA = 32       # perto de via com perfil próprio: sem ruído fino, terreno segue a via
F_AGUA = 64      # tem lâmina d'água por cima (rio ou lago)
F_URB = 128      # chão urbano: sem ruído fino

PA_RECT = (-260.0, -260.0, 260.0, 200.0)   # fatia feita à mão de Porto Aurora


def log(msg, t0=[time.time()]):
    print("[%6.1fs] %s" % (time.time() - t0[0], msg), flush=True)


# ---------------------------------------------------------------------------------- relevo

def pa_height(X, Z, pa_relevo):
    """Mesma fórmula de scripts/city/terrain.gd (sem os planos urbanos)."""
    praia = pa_relevo["praia"]
    sand_z, water_z, fundo = praia["z_areia"], praia["z_agua"], praia["fundo"]
    sea = pa_relevo["nivel_mar"]
    base = np.full(np.broadcast(X, Z).shape, -0.05)
    t = np.clip((Z - sand_z) / (water_z - sand_z), 0, 1)
    beach = 0.02 + (sea - 0.25 - 0.02) * t ** 1.25
    base = np.where(Z > sand_z, beach, base)
    deep = (sea - 0.25) + (fundo - (sea - 0.25)) * smoothstep(water_z, water_z + 90.0, Z)
    base = np.where(Z > water_z, deep, base)
    hl = np.zeros_like(base)
    for m in pa_relevo["morros"]:
        d = np.hypot(X - m["c"][0], Z - m["c"][1])
        tt = d / m["r"]
        hl += np.where(d < m["r"] * 1.6, m["h"] * np.exp(-tt * tt * 2.2), 0.0)
    return base + hl


def build_terrain(src, g, nz, rng, pa_def):
    sea = src["nivel_mar"]
    X, Z = g.mesh()

    # --- litoral e ilhas
    def fixed(m):
        return abs(m[0]) < 900 and m[1] > -400 and m[1] < 400

    def rough_fn(m):
        n = nz.fbm(m[0] / 5000.0, m[1] / 5000.0, 2)
        return 0.10 + 0.22 * (n * 0.5 + 0.5)

    coast = fractal(km(src["litoral"]), rng, depth=7, rough=0.2, fixed=fixed, rough_fn=rough_fn)
    lim = src["limites_km"]
    ocean_poly = np.vstack([coast, km([[lim[2] + 2, lim[1] - 2], [lim[2] + 2, lim[3] + 2], [lim[0] - 2, lim[3] + 2], [lim[0] - 2, src["litoral"][0][1]]])])
    islands = []
    for il in src["ilhas"]:
        pts = fractal(km(il["pontos"]), rng, depth=6, rough=0.22, closed=True)
        islands.append({"nome": il["nome"], "pts": pts, "alt": il["alt"]})
    ocean = g.mask_array([ocean_poly], scale=2) > 0.5
    for il in islands:
        ocean &= ~(g.mask_array([il["pts"]], scale=2) > 0.5)
    land = ~ocean
    d_land = ndimage.distance_transform_edt(land) * g.res
    d_sea = ndimage.distance_transform_edt(ocean) * g.res
    log("litoral: %.0f km² de terra" % (land.sum() * g.res * g.res / 1e6))

    # --- relevo grande (pontos de altura)
    anc = np.array(src["relevo"]["ancoras"], dtype=np.float64)
    rbf = RBFInterpolator(anc[:, :2], anc[:, 2], kernel="thin_plate_spline", smoothing=3.0)
    step = 10
    cz = np.arange(0, g.h, step)
    cx = np.arange(0, g.w, step)
    CX, CZ = np.meshgrid((g.x0 + cx * g.res) / 1000.0, (g.z0 + cz * g.res) / 1000.0)
    coarse = rbf(np.stack([CX.ravel(), CZ.ravel()], axis=1)).reshape(CX.shape)
    jj, ii = np.mgrid[0:g.h, 0:g.w]
    macro = ndimage.map_coordinates(coarse, [jj / step, ii / step], order=3, mode="nearest").astype(np.float64)
    macro = np.clip(macro, 2.0, 1700.0)
    del jj, ii
    log("relevo grande")

    # --- serras (faixas de montanha)
    mtn = np.zeros(g.shape())
    for s in src["relevo"]["serras"]:
        pts = catmull(km(s["pontos"]), 150.0)
        w = s["largura"] * 1000.0
        acc = FieldAcc(g, [])
        acc.add(pts, {}, w * 1.3)
        mtn = np.maximum(mtn, s.get("forca", 1.0) * smoothstep(w, w * 0.15, acc.d))
    # domínio distorcido: nada de bolhas redondas
    wx = X + 700.0 * nz.fbm(X / 4200.0, Z / 4200.0, 3)
    wz = Z + 700.0 * nz.fbm(X / 4200.0 + 40.0, Z / 4200.0 - 13.0, 3)
    ridge = nz.ridged(wx / 2300.0, wz / 2300.0, 6)
    relief = mtn * (ridge * 700.0 - 250.0) * smoothstep(40.0, 500.0, macro + mtn * 400)
    hills_amp = (5.0 + 0.045 * macro) * (1.0 - 0.7 * mtn)
    hills = nz.fbm(wx / 1400.0 + 7.0, wz / 1400.0 - 3.0, 5) * hills_amp
    hills += nz.fbm(wx / 380.0 - 11.0, wz / 380.0 + 5.0, 3) * hills_amp * 0.25
    log("serras e morros")

    coast_t = smoothstep(0.0, 1100.0, d_land)
    h = 1.0 + (macro - 1.0) * coast_t ** 0.85 + (relief + hills) * smoothstep(0.0, 700.0, d_land)
    # morros que chegam ao mar (costões): a montanha continua até a água
    cliff = mtn * smoothstep(250.0, 30.0, d_land)
    h = np.maximum(h, cliff * (60.0 + ridge * 160.0) * smoothstep(0.0, 120.0, d_land))

    # ilhas: cada uma com seu próprio morro
    for il in islands:
        m = g.mask_array([il["pts"]], scale=1) > 0.5
        if not m.any():
            continue
        dd = ndimage.distance_transform_edt(m) * g.res
        mx = max(dd.max(), 1.0)
        hi = il["alt"] * (dd / mx) ** 0.7 * (0.75 + 0.5 * (ridge * 0.6 + 0.4))
        h = np.where(m, np.maximum(1.0, hi + 1.0), h)

    # praias: perfil suave perto da água onde o terreno é baixo
    beach_prof = sea + 0.35 + d_land * 0.028 + np.maximum(d_land - 90.0, 0) * 0.09
    lowland = smoothstep(26.0, 8.0, h)
    h = np.where(land, h * (1 - lowland) + np.minimum(h, beach_prof) * lowland, h)

    # fundo do mar: plataforma que desce devagar
    sea_floor = sea - 0.9 - 38.0 * (1.0 - np.exp(-d_sea / 2600.0)) + nz.fbm(X / 900.0, Z / 900.0, 3) * 2.0 * smoothstep(0, 400, d_sea)
    h = np.where(ocean, np.minimum(sea_floor, sea - 0.25 - d_sea * 0.03), h)

    # fatia de Porto Aurora feita à mão: o relevo de fora casa com o dela
    pa = pa_height(X, Z, pa_def["relevo"])
    rx0, rz0, rx1, rz1 = PA_RECT
    dx = np.maximum(np.maximum(rx0 - X, X - rx1), 0)
    dz = np.maximum(np.maximum(rz0 - Z, Z - rz1), 0)
    dpa = np.hypot(dx, dz)
    wpa = smoothstep(260.0, 40.0, dpa)
    h = h * (1 - wpa) + pa * wpa

    # morros com nome (gaussianas, como as de Porto Aurora)
    for m in src["relevo"]["morros"]:
        c = km([m["c"]])[0]
        r = m["r"] * 1000.0
        d = np.hypot(wx - c[0], wz - c[1]) * 0.5 + np.hypot(X - c[0], Z - c[1]) * 0.5
        t = d / r
        bump = m["h"] * np.exp(-t * t * 2.2) * (0.85 + 0.3 * ridge)
        h = h + np.where(land, bump * smoothstep(0.0, 120.0, d_land), 0.0)

    border = fractal(km(src["fronteira"]["pontos"]), rng, depth=5, rough=0.12)
    state_poly = np.vstack([border, km([[lim[2] + 5, src["fronteira"]["pontos"][-1][1]], [lim[2] + 5, lim[3] + 5], [src["fronteira"]["pontos"][0][0], lim[3] + 5]])])
    state = g.mask_array([state_poly], scale=1) > 0.5
    info = {"border": border, "state": state, "coast": coast, "islands": islands, "ocean": ocean, "land": land, "d_land": d_land,
            "d_sea": d_sea, "mtn": mtn, "ridge": ridge, "X": X, "Z": Z, "wpa": wpa}
    return h, info


def flatten_cities(h, g, info, city_mask, flat_strength):
    """Cidade fica mais plana (ruas e quarteirões), mas favela e morro mantêm o desnível."""
    u = ndimage.gaussian_filter(city_mask.astype(np.float32), 5.0)
    k = np.clip(u * 1.3, 0, 1) * flat_strength
    smooth = ndimage.gaussian_filter(h, 10.0)
    h2 = h * (1 - k) + smooth * k
    return np.where(info["land"], np.maximum(h2, np.minimum(h, 0.4)), h)


# ---------------------------------------------------------------------------------- água

def build_rivers(src, g, nz, h, info, rng):
    sea = src["nivel_mar"]
    rivers = []
    by_name = {}
    for ri, r in enumerate(src["rios"]):
        pts = catmull(km(r["pontos"]), 60.0)
        w0, w1 = r["largura"]
        d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
        frac = d / max(d[-1], 1)
        width = w0 + (w1 - w0) * frac ** 0.8
        amp = 60.0 + width * 1.2
        pts = meander(pts, nz, amp, 900.0 + width * 4.0, seed_off=ri * 3.7)
        pts = resample(pts, 45.0)
        d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
        width = w0 + (w1 - w0) * (d / max(d[-1], 1)) ** 0.8
        # corta no mar: o rio termina na foz
        in_sea = g.nearest(info["ocean"].astype(np.uint8), pts[:, 0], pts[:, 1]) > 0
        if in_sea.any():
            k = int(np.argmax(in_sea))
            k = min(len(pts), k + 3)
            pts, width = pts[:k], width[:k]
        rivers.append({"nome": r["nome"], "cor": r.get("cor", "verde"), "pts": pts, "w": width,
                       "parent": r.get("afluente_de"), "ocean_end": bool(in_sea.any())})
        by_name[r["nome"]] = rivers[-1]
    # níveis: o rio só desce. Pais antes dos afluentes.
    order = [rv for rv in rivers if rv["parent"] is None] + [rv for rv in rivers if rv["parent"] is not None]
    for rv in order:
        p = rv["pts"]
        hs = g.sample(ndimage.gaussian_filter(h, 2.0), p[:, 0], p[:, 1]) - 1.2
        end_level = sea
        if rv["parent"]:
            par = by_name[rv["parent"]]
            dd = np.linalg.norm(par["pts"] - p[-1], axis=1)
            end_level = par["level"][int(np.argmin(dd))]
        elif not rv["ocean_end"]:
            end_level = hs[-1]
        lv = np.minimum.accumulate(hs)
        lv = np.maximum(lv, end_level)
        lv[-1] = end_level
        # suaviza a descida sem nunca subir
        for _ in range(3):
            sm = np.convolve(np.r_[lv[0], lv, lv[-1]], [0.25, 0.5, 0.25], mode="valid")
            lv = np.minimum.accumulate(np.minimum(lv, sm) * 0.5 + sm * 0.5)
            lv = np.maximum(lv, end_level)
        if rv["ocean_end"]:
            # perto da foz o rio encontra o mar
            n = len(lv)
            tail = max(3, n // 12)
            lv[-tail:] = np.minimum(lv[-tail:], np.linspace(lv[-tail], sea, tail))
        rv["level"] = lv
    # escava vales, leitos e margens
    acc = FieldAcc(g, ["lv", "hw", "big"])
    for rv in rivers:
        hw = rv["w"] * 0.5
        big = np.full(len(hw), 1.0 if rv["w"].max() > 150 else 0.0)
        acc.add(rv["pts"], {"lv": rv["level"], "hw": hw, "big": big}, hw + 1600.0)
    d, lv, hw, big = acc.d, acc.v["lv"], acc.v["hw"], acc.v["big"]
    near = np.isfinite(d)
    depth = 1.4 + hw * 0.025
    s = np.maximum(d - hw, 0.0)
    fp = 30.0 + big * 380.0                       # várzea (planície de inundação)
    upper = lv + 0.35 + np.where(s < fp, s * 0.025, fp * 0.025 + (s - fp) * 0.33)
    bed = lv - depth * np.sqrt(np.clip(1.0 - (d / np.maximum(hw, 1.0)) ** 2, 0, 1)) - 0.15
    h2 = np.where(near & (d < hw), bed, h)
    h2 = np.where(near & (d >= hw), np.minimum(h2, upper), h2)
    bank = near & (d >= hw) & (d < hw + 10.0)
    h2 = np.where(bank, np.maximum(h2, lv + 0.3), h2)
    water = near & (d < hw)
    log("rios: %d (%.0f km)" % (len(rivers), sum(np.linalg.norm(np.diff(r["pts"], axis=0), axis=1).sum() for r in rivers) / 1000))
    return h2, rivers, water, acc


def build_lakes(src, g, h, info, rivers, rng):
    lakes = []
    water = np.zeros(g.shape(), dtype=bool)
    for lk in src["lagos"]:
        pts = fractal(km(lk["pontos"]), rng, depth=5, rough=0.16, closed=True)
        m = g.mask_array([pts], scale=2) > 0.5
        din = ndimage.distance_transform_edt(m) * g.res
        dout = ndimage.distance_transform_edt(~m) * g.res
        if lk.get("ligado_a"):
            rv = next(r for r in rivers if r["nome"] == lk["ligado_a"])
            c = pts.mean(axis=0)
            level = float(rv["level"][int(np.argmin(np.linalg.norm(rv["pts"] - c, axis=1)))])
        else:
            ring = (dout > 0) & (dout < 80)
            level = float(np.percentile(h[ring], 8)) - 1.2
        depth = lk.get("profundidade", 10)
        bed = level - np.minimum(depth, 0.6 + din * 0.045)
        h = np.where(m, np.minimum(h, bed), h)
        rim = (dout > 0) & (dout < 10)
        h = np.where(rim, np.maximum(h, level + 0.3), h)
        shore = (dout > 0) & (dout < 140)
        h = np.where(shore, np.minimum(h, np.maximum(level + 0.3 + dout * 0.06, np.minimum(h, level + 0.3 + dout * 0.3))), h)
        water |= m
        lakes.append({"nome": lk["nome"], "nivel": level, "pts": pts})
    log("lagos: %d" % len(lakes))
    return h, lakes, water


# ---------------------------------------------------------------------------------- vias

ROAD_CLASSES = {
    # classe: (id, meia largura do leito, rampa máx, faixa de transição)
    "rua": (0, 4.0, 0.16, 6.0),
    "avenida": (1, 8.5, 0.10, 10.0),
    "viela": (2, 1.6, 0.4, 3.0),
    "rodovia": (3, 6.0, 0.075, 34.0),
    "rodovia_dupla": (4, 11.0, 0.055, 40.0),
    "estrada_terra": (5, 3.6, 0.12, 22.0),
    "ferrovia": (6, 3.0, 0.03, 34.0),
    "pista_aviao": (7, 30.0, 0.01, 60.0),
    "vicinal": (8, 2.8, 0.14, 16.0),
    "passarela": (9, 1.2, 0.5, 0.0),
}
MAX_CUT = 12.0   # corte máximo de uma via no morro (m)
MAX_FILL = 22.0  # aterro/viaduto máximo fora da água (m)
PROFILED = {"rodovia", "rodovia_dupla", "estrada_terra", "ferrovia", "pista_aviao", "vicinal"}


def road_profile(g, h, water_any, pts, cls, levels_fn):
    _, hw, grade, _ = ROAD_CLASSES[cls]
    ds = np.r_[np.linalg.norm(np.diff(pts, axis=0), axis=1)]
    t = g.sample(h, pts[:, 0], pts[:, 1])
    # média ao longo da via (some o sobe-desce do terreno)
    sig = max(1.0, 140.0 / max(ds.mean(), 1.0))
    y = ndimage.gaussian_filter1d(t, sig, mode="nearest")
    wet = g.nearest(water_any.astype(np.uint8), pts[:, 0], pts[:, 1]) > 0
    # alarga a marcação de ponte para os lados (cabeceiras)
    wet = ndimage.binary_dilation(wet, iterations=2)
    wl = levels_fn(pts)
    y = np.where(wet, np.maximum(y, wl + 6.5), y)
    # limita a rampa (passadas para frente e para trás)
    for _ in range(4):
        for i in range(1, len(y)):
            y[i] = np.clip(y[i], y[i - 1] - grade * ds[i - 1], y[i - 1] + grade * ds[i - 1])
        for i in range(len(y) - 2, -1, -1):
            y[i] = np.clip(y[i], y[i + 1] - grade * ds[i], y[i + 1] + grade * ds[i])
        y = np.where(wet, np.maximum(y, wl + 6.5), y)
    # serra: quando a rampa máxima não vence o desnível, a via sobe junto com o morro em vez
    # de virar um corte de centenas de metros (ou um viaduto no ar). Corte até MAX_CUT e
    # aterro até MAX_FILL; fora disso a via acompanha o relevo suavizado.
    ts = ndimage.gaussian_filter1d(t, 1.0, mode="nearest")
    for _ in range(3):
        y = np.clip(y, ts - MAX_CUT, np.where(wet, np.inf, ts + MAX_FILL))
        y = ndimage.gaussian_filter1d(y, 1.5, mode="nearest")
        y = np.where(wet, np.maximum(y, wl + 6.5), y)
    flags = np.zeros(len(pts), dtype=np.uint8)
    above = y - t
    bridge = wet | (above > 9.0)
    flags[bridge] |= 2
    return y, flags


def carve_roads(g, h, roads):
    acc = FieldAcc(g, ["y", "hw", "blend", "br"])
    for rd in roads:
        if rd["cls"] not in PROFILED:
            continue
        _, hw, _, blend = ROAD_CLASSES[rd["cls"]]
        n = len(rd["pts"])
        acc.add(rd["pts"], {"y": rd["y"], "hw": np.full(n, hw), "blend": np.full(n, blend),
                            "br": (rd["flags"] & 2).astype(np.float32)}, hw + blend + 40.0)
    d = acc.d
    near = np.isfinite(d)
    hw = acc.v["hw"]
    y = acc.v["y"]
    delta = np.abs(h - y)
    bw = np.maximum(acc.v["blend"], np.minimum(delta * 2.0, 70.0))
    t = smoothstep(hw + 3.0, hw + 3.0 + bw, d)
    br = acc.v["br"] > 0.5
    h2 = np.where(near & ~br, h * t + y * (1 - t), h)
    corridor = near & (d < hw + 10.0)
    return h2, corridor


def chunk_line(pts, ys, flags, maxlen=160.0):
    """Corta uma via em pedaços de até maxlen (com um ponto em comum)."""
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
    out = []
    i = 0
    n = len(pts)
    while i < n - 1:
        j = i + 1
        while j < n - 1 and d[j + 1] - d[i] <= maxlen:
            j += 1
        out.append((pts[i:j + 1], ys[i:j + 1], flags[i:j + 1]))
        i = j
    return out


def gen_vicinais(src, g, h, info, block, rng, nz, highways):
    """Estradas de terra que saem das rodovias e vilas para os sítios e fazendas."""
    slope = slope_of(h, g)
    out = []
    starts = []
    for rd in highways:
        p = rd["pts"]
        d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
        s = rng.uniform(400, 1200)
        while s < d[-1] - 200:
            k = int(np.searchsorted(d, s))
            k = min(k, len(p) - 2)
            tg = p[k + 1] - p[k]
            tg /= max(np.linalg.norm(tg), 1e-6)
            side = rng.choice([-1, 1])
            nrm = np.array([-tg[1], tg[0]]) * side
            starts.append((p[k] + nrm * 8.0, nrm))
            if rng.random() < 0.45:
                starts.append((p[k] - nrm * 8.0, -nrm))
            s += rng.uniform(500, 1400)
    for vl in src["vilas"]:
        c = km([vl["c"]])[0]
        for a in rng.uniform(0, 2 * math.pi, 5):
            dv = np.array([math.cos(a), math.sin(a)])
            starts.append((c + dv * vl["r"] * 900, dv))
    existing = []
    for rd in highways:
        existing.append(rd["pts"])
    tree_pts = np.vstack(existing)
    tree = cKDTree(tree_pts)
    new_pts = []
    for p0, dir0 in starts:
        L = rng.uniform(1200, 5000)
        p = p0.copy()
        dv = dir0.copy()
        path = [p.copy()]
        walked = 0.0
        heading_noise = rng.uniform(0, 100)
        ok = True
        while walked < L:
            best = None
            for da in (-0.35, -0.18, 0.0, 0.18, 0.35):
                turn = da + nz.perlin(np.array([walked / 900.0 + heading_noise]), np.array([heading_noise]))[0] * 0.25
                c, s_ = math.cos(turn), math.sin(turn)
                nd = np.array([dv[0] * c - dv[1] * s_, dv[0] * s_ + dv[1] * c])
                q = p + nd * 40.0
                if not (g.x0 < q[0] < g.x0 + (g.w - 1) * g.res and g.z0 < q[1] < g.z0 + (g.h - 1) * g.res):
                    continue
                if g.nearest(block, q[0], q[1]):
                    continue
                sl = g.nearest(slope, q[0], q[1])
                cost = sl * 4.0 + abs(da) * 0.3
                if best is None or cost < best[0]:
                    best = (cost, q, nd)
            if best is None or best[0] > 1.4:
                break
            p, dv = best[1], best[2]
            path.append(p.copy())
            walked += 40.0
            if walked > 160:
                dd, _ = tree.query(p)
                if dd < 25.0:
                    break
                if new_pts:
                    dn = min(np.min(np.linalg.norm(q_ - p, axis=1)) for q_ in new_pts[-60:])
                    if dn < 30.0:
                        break
        if len(path) >= 6 and ok:
            arr = catmull(np.array(path), 25.0)
            out.append({"nome": "", "cls": "vicinal", "pts": arr})
            new_pts.append(arr)
    log("estradas vicinais: %d (%.0f km)" % (len(out), sum(np.linalg.norm(np.diff(r["pts"], axis=0), axis=1).sum() for r in out) / 1000))
    return out


def slope_of(h, g):
    gz, gx = np.gradient(h, g.res)
    return np.hypot(gx, gz)


# ---------------------------------------------------------------------------------- biomas

def build_biomes(src, g, nz, h, info, river_acc, water_lr, city_urban, park_mask, corridor, rng):
    sea = src["nivel_mar"]
    X, Z = info["X"], info["Z"]
    slope = slope_of(h, g)
    b = np.full(g.shape(), PASTO, dtype=np.uint8)
    # retalhos de sítios: Voronoi de 300–700 m
    n_cells = 9000
    seeds = np.stack([rng.uniform(g.x0, g.x0 + g.w * g.res, n_cells), rng.uniform(g.z0, g.z0 + g.h * g.res, n_cells)], axis=1)
    tree = cKDTree(seeds)
    wx = X + 120 * nz.fbm(X / 700.0, Z / 700.0, 2)
    wz = Z + 120 * nz.fbm(X / 700.0 + 9, Z / 700.0 - 4, 2)
    _, idx = tree.query(np.stack([wx.ravel(), wz.ravel()], axis=1))
    idx = idx.reshape(g.shape())
    kind = rng.random(n_cells)
    cell_kind = np.select([kind < 0.52, kind < 0.70, kind < 0.79, kind < 0.86], [PASTO, MATA, LAVOURA, EUCALIPTO], MATA)
    b[:] = cell_kind[idx]
    regions = {}
    for r in src["biomas"]["regioes"]:
        m = g.mask_array([fractal(km(r["pontos"]), rng, depth=5, rough=0.2, closed=True)], scale=1) > 0.5
        regions.setdefault(r["tipo"], np.zeros(g.shape(), bool))
        regions[r["tipo"]] |= m
    pick = rng.random(n_cells)
    if "mata_atlantica" in regions:
        m = regions["mata_atlantica"]
        mk = np.where(pick < 0.72, MATA, np.where(pick < 0.86, PASTO, np.where(pick < 0.93, BANANAL, EUCALIPTO)))
        b = np.where(m, mk[idx], b)
        b = np.where(m & (slope > 0.22), MATA, b)
    if "cerrado" in regions:
        m = regions["cerrado"]
        mk = np.where(pick < 0.55, CERRADO, np.where(pick < 0.78, LAVOURA, np.where(pick < 0.9, PASTO, TERRA)))
        b = np.where(m, mk[idx], b)
    if "canavial" in regions:
        m = regions["canavial"]
        mk = np.where(pick < 0.78, CANA, np.where(pick < 0.9, PASTO, MATA))
        b = np.where(m, mk[idx], b)
    if "lavoura" in regions:
        m = regions["lavoura"]
        b = np.where(m, np.where(pick < 0.8, LAVOURA, CERRADO)[idx], b)
    if "floresta_amazonica" in regions:
        m = regions["floresta_amazonica"]
        mk = np.where(pick < 0.86, AMAZONIA, np.where(pick < 0.95, PASTO, TERRA))
        b = np.where(m, mk[idx], b)
    if "restinga" in regions:
        b = np.where(regions["restinga"], RESTINGA, b)
    # mata ciliar ao longo dos rios
    d, hw = river_acc.d, river_acc.v["hw"]
    cil = np.isfinite(d) & (d < hw + 70.0 + 50.0 * (nz.fbm(X / 300.0, Z / 300.0, 2) + 0.5))
    amz = b == AMAZONIA
    b = np.where(cil & ~amz, MATA, b)
    # campos de altitude e rocha
    b = np.where((h > 1300) & (info["mtn"] > 0.3) & (slope < 0.5), CAMPO_ALTO, b)
    b = np.where(slope > 0.75, ROCHA, b)
    # mangue: baixio perto da foz e das baías abrigadas
    mang = (h < sea + 1.6) & info["land"] & (info["d_land"] < 900) & np.isfinite(d) & (d < hw + 900)
    b = np.where(mang, MANGUE, b)
    # praia
    bw = 55.0 + 60.0 * (nz.fbm(X / 900.0, Z / 900.0, 2) * 0.5 + 0.5)
    beach = info["land"] & (info["d_land"] < bw) & (h < 5.0) & (slope < 0.25)
    b = np.where(beach, AREIA, b)
    b = np.where(beach & (h > 3.0) & (info["d_land"] > bw * 0.7), RESTINGA, b)
    rocky = info["land"] & (info["d_land"] < 60) & (h > 5.0)
    b = np.where(rocky, ROCHA, b)
    # cidade
    b = np.where(city_urban, URBANO, b)
    b = np.where(park_mask, PARQUE, b)
    # água
    b = np.where(info["ocean"], OCEANO, b)
    b = np.where(water_lr, LEITO, b)
    flags = np.zeros(g.shape(), dtype=np.uint8)
    flags |= np.where(corridor, F_VIA, 0).astype(np.uint8)
    flags |= np.where(water_lr, F_AGUA, 0).astype(np.uint8)
    flags |= np.where(city_urban, F_URB, 0).astype(np.uint8)
    return b, flags


# ---------------------------------------------------------------------------------- saída

def write_png(path, arr_rgba):
    Image.fromarray(arr_rgba, "RGBA").save(path, format="PNG", optimize=True)


def cell_index(g, bboxes):
    """bboxes: lista (x0, z0, x1, z1). Devolve (cols, rows, offsets u32, counts u16, ids u32)."""
    cx0 = int(math.floor(g.x0 / CELL))
    cz0 = int(math.floor(g.z0 / CELL))
    cols = int(math.ceil((g.x0 + (g.w - 1) * g.res) / CELL)) - cx0
    rows = int(math.ceil((g.z0 + (g.h - 1) * g.res) / CELL)) - cz0
    buckets = [[] for _ in range(cols * rows)]
    for i, (x0, z0, x1, z1) in enumerate(bboxes):
        a = max(0, int(math.floor(x0 / CELL)) - cx0)
        b = min(cols - 1, int(math.floor(x1 / CELL)) - cx0)
        c = max(0, int(math.floor(z0 / CELL)) - cz0)
        d = min(rows - 1, int(math.floor(z1 / CELL)) - cz0)
        for r in range(c, d + 1):
            for q in range(a, b + 1):
                buckets[r * cols + q].append(i)
    offs = np.zeros(cols * rows, np.uint32)
    cnts = np.zeros(cols * rows, np.uint16)
    ids = []
    for k, bk in enumerate(buckets):
        offs[k] = len(ids)
        cnts[k] = len(bk)
        ids.extend(bk)
    return cx0, cz0, cols, rows, offs, cnts, np.array(ids, np.uint32)


def write_index(f, idx):
    cx0, cz0, cols, rows, offs, cnts, ids = idx
    f.write(struct.pack("<iiiiI", cx0, cz0, cols, rows, len(ids)))
    f.write(offs.astype("<u4").tobytes())
    f.write(cnts.astype("<u2").tobytes())
    f.write(ids.astype("<u4").tobytes())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", default="")
    ap.add_argument("--rapido", action="store_true", help="resolução 40 m, para testar")
    args = ap.parse_args()

    src = json.loads((ROOT / "data/world/costa_verde.json").read_text())
    pa_def = json.loads((ROOT / "data/cities/porto_aurora.json").read_text())
    seed = int(src.get("semente", 2026))
    rng = np.random.default_rng(seed)
    nz = Noise(seed)
    lim = km(src["limites_km"][:2]).tolist() + km(src["limites_km"][2:]).tolist()
    res = float(src["metros_por_pixel"]) * (2 if args.rapido else 1)
    g = Grid(lim[0], lim[1], lim[2], lim[3], res)
    log("grade %d x %d (%.0f m)" % (g.w, g.h, res))

    h, info = build_terrain(src, g, nz, rng, pa_def)
    log("relevo base")

    # cidades: contornos e bairros (antes dos rios: o plano urbano é aplainado)
    plan = cityplan.CityPlan(src, g, nz, rng, info, PA_RECT)
    plan.build_districts()
    h = flatten_cities(h, g, info, plan.city_mask, plan.flat_strength)
    # morros com nome reaparecem por cima do plano (favelas na encosta)
    log("bairros: %d" % len(plan.districts))

    h, rivers, water_r, river_acc = build_rivers(src, g, nz, h, info, rng)
    h, lakes, water_l = build_lakes(src, g, h, info, rivers, rng)
    water_lr = water_r | water_l
    water_any = water_lr | info["ocean"]

    # nível d'água em qualquer ponto (para pontes)
    lake_level = np.full(g.shape(), -1e9, np.float32)
    for lk in lakes:
        m = g.mask_array([lk["pts"]], scale=1) > 0.5
        lake_level[m] = lk["nivel"]
    wl_grid = np.where(np.isfinite(river_acc.d) & (river_acc.d < river_acc.v["hw"] + 30), river_acc.v["lv"], -1e9)
    wl_grid = np.maximum(wl_grid, lake_level)
    wl_grid = np.where(info["ocean"], src["nivel_mar"], wl_grid)
    wl_grid = ndimage.grey_dilation(wl_grid, size=(5, 5))

    def levels_fn(pts):
        return np.maximum(g.nearest(wl_grid, pts[:, 0], pts[:, 1]), -1e8)

    # rodovias, ferrovia, pistas de pouso
    highways = []
    for r in src["rodovias"]:
        highways.append({"nome": r["nome"], "id": r.get("id", ""), "cls": r["classe"], "pts": catmull(km(r["pontos"]), 25.0)})
    for r in src.get("ferrovias", []):
        highways.append({"nome": r["nome"], "cls": "ferrovia", "pts": catmull(km(r["pontos"]), 25.0)})
    for c in src["cidades"]:
        for e in c.get("especiais", []):
            if e["tipo"] == "pista_aviao":
                a, b = km([e["de"]])[0], km([e["ate"]])[0]
                highways.append({"nome": e["nome"], "cls": "pista_aviao", "pts": resample(np.array([a, b]), 25.0), "largura": e["largura"]})
    block = (water_any | plan.city_mask.astype(bool) | (info["wpa"] > 0.3)).astype(np.uint8)
    vic = gen_vicinais(src, g, h, info, block, rng, nz, [r for r in highways if r["cls"] in ("rodovia", "rodovia_dupla", "estrada_terra")])
    profiled = highways + vic
    for rd in profiled:
        rd["y"], rd["flags"] = road_profile(g, h, water_any, rd["pts"], rd["cls"], levels_fn)
    h, corridor = carve_roads(g, h, profiled)
    log("rodovias: %d, perfis e cortes" % len(highways))

    # ruas e prédios das cidades e vilas (sobre o relevo final)
    plan.h = h
    plan.water = water_any
    plan.slope = slope_of(h, g)
    plan.highways = profiled
    plan.wl = wl_grid
    streets, buildings = plan.build_streets_and_buildings()
    farms = plan.build_farms(vic)
    buildings += farms
    log("ruas: %d, prédios: %d (sítios %d)" % (len(streets), len(buildings), len(farms)))
    from collections import Counter
    cnt = Counter(cityplan.KIND_NAMES[b["kind"]] for b in buildings)
    log("por tipo: " + ", ".join("%s %d" % kv for kv in cnt.most_common()))
    cnt = Counter(plan.districts[b["dist"] - 1]["cidade"] if b["dist"] else "campo" for b in buildings)
    log("por cidade: " + ", ".join("%s %d" % kv for kv in cnt.most_common()))

    urban, parks = plan.urban_masks(streets, buildings)
    biome, flags = build_biomes(src, g, nz, h, info, river_acc, water_lr, urban, parks, corridor, rng)
    log("biomas")

    # ---- saída: relevo
    OUT.mkdir(parents=True, exist_ok=True)
    hq = np.clip(np.rint((h - H_MIN) / (H_MAX - H_MIN) * 65535.0), 0, 65535).astype(np.uint16)
    rgba = np.zeros(g.shape() + (4,), np.uint8)
    rgba[..., 0] = hq >> 8
    rgba[..., 1] = hq & 255
    rgba[..., 2] = (biome & 31) | flags
    rgba[..., 3] = plan.district_map.astype(np.uint8)
    if not args.rapido:
        write_png(OUT / "relevo.dat", rgba)

    # ---- vias (todas em pedaços)
    names = [""]
    name_id = {"": 0}

    def nid(s):
        if s not in name_id:
            name_id[s] = len(names)
            names.append(s)
        return name_id[s]

    chunks = []
    for rd in profiled:
        ys = rd["y"]
        for pts, yy, fl in chunk_line(rd["pts"], ys, rd["flags"]):
            chunks.append((ROAD_CLASSES[rd["cls"]][0], nid(rd["nome"]), pts, yy, fl, rd.get("largura", 0)))
    for st in streets:
        ys = g.sample(h, st["pts"][:, 0], st["pts"][:, 1])
        for pts, yy, fl in chunk_line(st["pts"], ys, st["flags"]):
            chunks.append((ROAD_CLASSES[st["cls"]][0], nid(st.get("nome", "")), pts, yy, fl, 0))
    bbs = []
    if not args.rapido:
        with open(OUT / "vias.dat", "wb") as f:
            f.write(b"CVV1")
            f.write(struct.pack("<I", len(chunks)))
            body = bytearray()
            offs = []
            for cls, ni, pts, yy, fl, wd in chunks:
                offs.append(len(body))
                body += struct.pack("<BBHH", cls, int(wd) // 2, ni, len(pts))
                arr = np.zeros(len(pts), dtype=[("x", "<f4"), ("z", "<f4"), ("y", "<f4"), ("f", "u1")])
                arr["x"], arr["z"], arr["y"], arr["f"] = pts[:, 0], pts[:, 1], yy, fl
                body += arr.tobytes()
                bbs.append((pts[:, 0].min() - 20, pts[:, 1].min() - 20, pts[:, 0].max() + 20, pts[:, 1].max() + 20))
            f.write(np.array(offs, "<u4").tobytes())
            f.write(struct.pack("<I", len(body)))
            f.write(bytes(body))
            write_index(f, cell_index(g, bbs))

        # ---- prédios (ordenados por célula)
        buildings.sort(key=lambda b: (int(math.floor(b["z"] / CELL)), int(math.floor(b["x"] / CELL))))
        with open(OUT / "predios.dat", "wb") as f:
            f.write(b"CVP1")
            f.write(struct.pack("<I", len(buildings)))
            arr = np.zeros(len(buildings), dtype=[("x", "<f4"), ("z", "<f4"), ("w", "<u2"), ("d", "<u2"), ("r", "<u2"),
                                                   ("fl", "u1"), ("k", "u1"), ("pal", "u1"), ("flags", "u1"), ("dist", "<u2"), ("by", "<f4")])
            for i, b in enumerate(buildings):
                arr[i] = (b["x"], b["z"], int(b["w"] * 10), int(b["d"] * 10), int((b["rot"] % (2 * math.pi)) / (2 * math.pi) * 65535),
                          min(255, int(b["floors"])), b["kind"], b.get("pal", 0), b.get("flags", 0), b.get("dist", 0), b.get("base", -9999.0))
            f.write(arr.tobytes())
            bb = [(b["x"] - 1, b["z"] - 1, b["x"] + 1, b["z"] + 1) for b in buildings]
            write_index(f, cell_index(g, bb))

    # ---- metadados
    meta = {
        "nome": src["nome"],
        "x0": g.x0, "z0": g.z0, "res": g.res, "w": g.w, "h": g.h,
        "h_min": H_MIN, "h_max": H_MAX, "celula": CELL, "nivel_mar": src["nivel_mar"],
        "fatia_porto_aurora": list(PA_RECT),
        "classes_via": {k: {"id": v[0], "meia_largura": v[1]} for k, v in ROAD_CLASSES.items()},
        "tipos_predio": cityplan.KIND_NAMES,
        "biomas": ["oceano", "areia", "pasto", "mata", "cerrado", "cana", "lavoura", "rocha", "mangue", "urbano", "leito",
                   "amazonia", "restinga", "parque", "campo_altitude", "terra", "eucalipto", "bananal"],
        "bairros": [{"nome": d["nome"], "cidade": d["cidade"], "classe": d["classe"], "estilo": d["estilo"],
                     "c": [round(d["c"][0], 1), round(d["c"][1], 1)]} for d in plan.districts],
        "cidades": plan.city_meta(),
        "nomes_vias": names,
        "rios": [{"nome": r["nome"], "cor": r["cor"],
                  "pts": [[round(float(p[0]), 1), round(float(p[1]), 1), round(float(lv), 2), round(float(w), 1)] for p, lv, w in zip(r["pts"], r["level"], r["w"])]}
                 for r in rivers],
        "lagos": [{"nome": lk["nome"], "nivel": round(lk["nivel"], 2), "pts": [[round(float(p[0]), 1), round(float(p[1]), 1)] for p in lk["pts"]]} for lk in lakes],
        "ilhas": [{"nome": il["nome"], "c": [round(float(v), 1) for v in il["pts"].mean(axis=0)]} for il in info["islands"]],
        "marcos": [{"nome": m["nome"], "c": [m["c"][0] * 1000, m["c"][1] * 1000], "tipo": m.get("tipo", "")} for m in src["marcos"]],
        "balsas": [{"nome": b["nome"], "de": [b["de"][0] * 1000, b["de"][1] * 1000], "ate": [b["ate"][0] * 1000, b["ate"][1] * 1000]} for b in src["balsas"]],
        "rodovias": [{"id": r.get("id", ""), "nome": r["nome"], "cls": r["cls"], "c": [round(float(v), 1) for v in r["pts"][len(r["pts"]) // 2]]} for r in highways],
        "contagem": {"predios": len(buildings), "vias": len(chunks)},
    }
    if not args.rapido:
        (OUT / "mundo.json").write_text(json.dumps(meta, ensure_ascii=False, separators=(",", ":")))

    # ---- mapa
    img = maprender.render(g, h, biome, flags, info, rivers, lakes, profiled, streets, buildings, plan, src, meta)
    if not args.rapido:
        img.save(OUT / "mapa.dat", format="PNG", optimize=True)
    if args.preview:
        img.save(args.preview)
        big = maprender.render_labeled(img, g, plan, src, meta)
        big.save(args.preview.replace(".png", "_nomes.png"))
    log("pronto")


if __name__ == "__main__":
    main()
