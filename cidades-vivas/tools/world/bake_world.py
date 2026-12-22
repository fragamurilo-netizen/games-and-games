#!/usr/bin/env python3
"""Assador do mapa de Costa Verde.

Lê data/world/costa_verde.json (o mapa desenhado à mão, em km) e gera o que o jogo usa:

  data/world/relevo.dat    PNG RGBA (20 m por pixel): R,G = altura 16 bits, B = bioma | bandeiras,
                           A = bairro (0 = nenhum)
  data/world/vias.dat      ruas, avenidas, rodovias, estradas de terra e ferrovia (pedaços de até
                           ~160 m, com altura e bandeiras por ponto) + índice por célula
  data/world/predios.dat   prédios gerados (posição, tamanho, giro, andares, tipo) + índice por célula
  data/world/mundo.json    metadados: limites, bairros, cidades, rios, lagos, nomes, marcos
  data/world/gps.dat       grafo do GPS de carro e a pé com índice espacial
  data/world/mapa.dat      PNG do mapa do estado (tela de mapa e minimapa)

Uso:  python3 tools/world/bake_world.py [--preview /tmp/mapa.png] [--rapido | --so-mapa]
Precisa de numpy, scipy e pillow (pip install numpy scipy pillow).
"""
import argparse
import json
import math
import struct
import sys
import time
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.interpolate import RBFInterpolator
from scipy.spatial import cKDTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from geo import Grid, km, catmull, resample, fractal, meander, FieldAcc  # noqa: E402
from noise import Noise, smoothstep  # noqa: E402
import maprender  # noqa: E402
import ligar_pontas  # noqa: E402
import lugares  # noqa: E402
import gps  # noqa: E402
import revestimentos  # noqa: E402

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


def build_outlines(src, g, nz, rng):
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

    border = fractal(km(src["fronteira"]["pontos"]), rng, depth=5, rough=0.12)
    state_poly = np.vstack([border, km([[lim[2] + 5, src["fronteira"]["pontos"][-1][1]], [lim[2] + 5, lim[3] + 5], [src["fronteira"]["pontos"][0][0], lim[3] + 5]])])
    state = g.mask_array([state_poly], scale=1) > 0.5
    return {"border": border, "state": state, "coast": coast, "islands": islands,
            "ocean": ocean, "land": land, "d_land": d_land, "d_sea": d_sea}


def build_terrain(src, g, nz, rng, pa_def):
    sea = src["nivel_mar"]
    X, Z = g.mesh()

    info = build_outlines(src, g, nz, rng)
    land, ocean, islands = info["land"], info["ocean"], info["islands"]
    d_land, d_sea = info["d_land"], info["d_sea"]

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
    hills_amp = (16.0 + 0.07 * macro) * (1.0 - 0.6 * mtn) * (0.55 + 0.75 * (nz.fbm(X / 9000.0 + 3.0, Z / 9000.0 + 8.0, 2) * 0.5 + 0.5))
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
    # os morros da fatia continuam para fora dela como morro de verdade (mata, sem cidade em cima),
    # em vez de a cidade gerada aplainar tudo e deixar um degrau reto na divisa da fatia
    flat_pa = dict(pa_def["relevo"], morros=[])
    hills = (pa - pa_height(X, Z, flat_pa)) * wpa
    info["pa_morro"] = (hills > 5.0) & (dpa > 0.0)

    # morros com nome (gaussianas, como as de Porto Aurora)
    for m in src["relevo"]["morros"]:
        c = km([m["c"]])[0]
        r = m["r"] * 1000.0
        d = np.hypot(wx - c[0], wz - c[1]) * 0.5 + np.hypot(X - c[0], Z - c[1]) * 0.5
        t = d / r
        bump = m["h"] * np.exp(-t * t * 2.2) * (0.85 + 0.3 * ridge)
        h = h + np.where(land, bump * smoothstep(0.0, 120.0, d_land), 0.0)

    # borda do recorte jogável: o chão sobe em serra fora da divisa (fecha o mapa como uma bacia
    # entre a serra e o mar; rodovia que sai passa em túnel). Sem recorte, a divisa é a do estado
    # e a serra de oeste já está lá.
    if src.get("recorte"):
        d_out = ndimage.distance_transform_edt(~info["state"]) * g.res
        wall = smoothstep(0.0, 1400.0, d_out) * (420.0 + ridge * 380.0) + smoothstep(0.0, 300.0, d_out) * 40.0
        h = h + np.where(land, wall * smoothstep(0.0, 400.0, d_land), 0.0)

    info.update(mtn=mtn, ridge=ridge, X=X, Z=Z, wpa=wpa)
    return h, info


def flatten_cities(h, g, info, city_mask, flat_strength):
    """Cidade fica mais plana (ruas e quarteirões), mas favela e morro mantêm o desnível."""
    u = ndimage.gaussian_filter(city_mask.astype(np.float32), 100.0 / g.res)
    k = np.clip(u * 1.3, 0, 1) * flat_strength
    smooth = ndimage.gaussian_filter(h, 200.0 / g.res)
    h2 = h * (1 - k) + smooth * k
    return np.where(info["land"], np.maximum(h2, np.minimum(h, 0.4)), h)


# ---------------------------------------------------------------------------------- água

def build_rivers(src, g, nz, h, info, rng, quiet=False):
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
    if not quiet:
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


def erode_terrain(src, g, nz, h, info, rng):
    """Erosão fluvial sobre o relevo base: os vales passam a se juntar em árvore e a descer até
    os rios desenhados (que entram antes, só para o fluxo saber para onde ir)."""
    pre, _, water_r, _ = build_rivers(src, g, nz, h, info, rng, quiet=True)
    lake_m = np.zeros(g.shape(), bool)
    for lk in src["lagos"]:
        lake_m |= g.mask_array([km(lk["pontos"])], scale=1) > 0.5
    sink = info["ocean"] | water_r | lake_m
    w = smoothstep(0.0, 160.0, info["d_land"]) * (1.0 - smoothstep(0.02, 0.5, info["wpa"]))
    w = np.where(sink, 0.0, w)
    h0 = np.where(water_r, h, np.minimum(h, pre + 6.0) * 0.5 + h * 0.5)
    # rampa lisa ganha ondulação proporcional ao próprio declive (senão a água desce em paralelas)
    gz_, gx_ = np.gradient(ndimage.gaussian_filter(h0, 400.0 / g.res), g.res)
    reg = np.hypot(gx_, gz_)
    X, Z = info["X"], info["Z"]
    h0 = h0 + (nz.fbm(X / 650.0 + 5.0, Z / 650.0 - 9.0, 4) * (5.0 + 110.0 * reg) + nz.fbm(X / 210.0 - 2.0, Z / 210.0 + 4.0, 3) * (1.5 + 25.0 * reg)) * w
    import terra
    out = terra.erode(h0, sink, w, g.res, iters=int(__import__("os").environ.get("IT","24")), relax=0.25, kdt=float(__import__("os").environ.get("KDT","0.1")), m=0.5, log=log)
    log("erosão fluvial")
    return out


CREEK_NAMES_A = ["Córrego", "Córrego", "Córrego", "Ribeirão", "Ribeirão", "Riacho", "Arroio"]
CREEK_NAMES_B = ["das Pedras", "do Tatu", "da Onça", "Fundo", "do Meio", "da Prata", "das Antas", "do Cedro", "da Areia", "Seco",
                 "das Flores", "do Engenho", "da Cachoeira", "do Barreiro", "da Mata", "das Lajes", "do Saltinho", "Comprido",
                 "da Figueira", "do Jacu", "da Capivara", "do Monjolo", "Limpo", "da Lagoa", "do Salto", "das Palmeiras",
                 "do Bugre", "da Taquara", "do Açude", "Grande", "do Lambari", "da Paca", "do Ouro", "Frio", "da Divisa",
                 "do Pinhal", "das Araras", "do Gramado", "da Olaria", "do Retiro", "Claro", "da Posse", "do Sertão", "da Guabiroba",
                 "do Ipê", "da Bocaina", "do Quilombo", "da Serraria", "do Moinho", "das Três Barras", "da Cruz", "do Angico",
                 "Bonito", "da Aldeia", "do Rosário", "da Ponte Alta", "do Campo", "da Fazenda Velha", "do Cipó", "da Jabuticabeira",
                 "do Tanque", "da Boa Vista", "Vermelho", "do Brejo", "das Garças", "do Cambuí", "da Pedra Branca", "do Jatobá",
                 "da Gruta", "do Limoeiro", "Dourado", "da Samambaia", "do Mato Dentro", "da Invernada", "do Poço", "da Barra",
                 "das Pitangueiras", "do Sapé", "da Lontra", "do Pau d'Alho", "da Estiva", "do Buritizal", "Quente", "da Vargem"]


def build_creeks(src, g, nz, h, info, rivers, river_acc, lakes, water_big, plan, rng):
    """Córregos: saem do acúmulo de fluxo no relevo final e deságuam nos rios, lagos e no mar."""
    sea = src["nivel_mar"]
    lake_m = np.zeros(g.shape(), bool)
    lake_lv = np.full(g.shape(), -1e9, np.float32)
    for lk in lakes:
        m = g.mask_array([lk["pts"]], scale=1) > 0.5
        lake_m |= m
        lake_lv[m] = lk["nivel"]
    pa = info["wpa"] > 0.02
    sink = info["ocean"] | water_big | lake_m
    import terra
    f, order, rcv, dist, acc = terra.flow(h, sink, seed=11)
    cell_km2 = g.res * g.res / 1e6
    # nascentes: precisa de mais área no plano que na serra (onde chove mais e a água aparece cedo)
    thr_km2 = 2.6 - 1.5 * np.clip(info["mtn"] + smoothstep(150.0, 700.0, h) * 0.6, 0, 1)
    thr_km2 = thr_km2 + plan.city_mask * 1.6
    stop = sink | pa
    lines = terra.streams(f, order, rcv, acc, thr_km2 / cell_km2, stop)
    W = g.w
    creeks = []
    used = set()
    acc_field = FieldAcc(g, ["lv", "hw"])
    fs = ndimage.gaussian_filter(f, 0.7)
    for li, idx in enumerate(lines):
        jj, ii = idx // W, idx % W
        if len(idx) < 9:
            continue
        if pa[jj[-1], ii[-1]]:
            continue          # ia sumir dentro da fatia feita à mão
        pts = np.stack([g.xs[ii], g.zs[jj]], axis=1)
        a = acc[jj, ii] * cell_km2
        lv = fs[jj, ii] - 0.9
        # suaviza o zigue-zague da grade, prende as pontas
        for _ in range(3):
            pts[1:-1] = pts[1:-1] * 0.5 + (pts[:-2] + pts[2:]) * 0.25
        d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
        nn = max(3, int(d[-1] / 30.0) + 1)
        s = np.linspace(0, d[-1], nn)
        pts = np.stack([np.interp(s, d, pts[:, 0]), np.interp(s, d, pts[:, 1])], axis=1)
        a = np.interp(s, d, a)
        lv = np.interp(s, d, lv)
        # nível de chegada: rio, lago, mar ou o córrego em que deságua
        ej, ei = jj[-1], ii[-1]
        if info["ocean"][ej, ei]:
            end = sea
        elif lake_m[ej, ei]:
            end = float(lake_lv[ej, ei])
        elif water_big[ej, ei]:
            end = float(river_acc.v["lv"][ej, ei])
        elif np.isfinite(acc_field.d[ej, ei]) and acc_field.d[ej, ei] < 40:
            end = float(acc_field.v["lv"][ej, ei])
        else:
            end = float(lv[-1])
        lv = np.maximum(np.minimum.accumulate(lv), end)
        lv[-1] = end
        for _ in range(4):
            sm = np.convolve(np.r_[lv[0], lv, lv[-1]], [0.25, 0.5, 0.25], mode="valid")
            lv = np.maximum(np.minimum.accumulate(np.minimum(lv, sm)), end)
        width = np.clip(4.0 + 2.6 * np.sqrt(a), 6.0, 34.0)
        width = np.maximum.accumulate(width)
        nome = ""
        if d[-1] > 1400.0:
            for _ in range(30):
                nome = "%s %s" % (rng.choice(CREEK_NAMES_A), rng.choice(CREEK_NAMES_B))
                if nome not in used:
                    break
            used.add(nome)
        creeks.append({"nome": nome, "cor": "verde", "pts": pts, "w": width, "level": lv, "parent": None, "ocean_end": False, "corrego": True})
        acc_field.add(pts, {"lv": lv, "hw": width * 0.5}, 170.0)
    d, lv, hw = acc_field.d, acc_field.v["lv"], acc_field.v["hw"]
    near = np.isfinite(d) & ~sink & ~pa
    core = np.maximum(hw, 15.0)       # a grade tem 20 m: o leito ocupa pelo menos os pixels vizinhos
    s = np.maximum(d - core, 0.0)
    upper = lv + 0.25 + np.where(s < 14.0, s * 0.03, 14.0 * 0.03 + (s - 14.0) * 0.30)
    h2 = np.where(near & (d < core), np.minimum(h, lv - 0.55), h)
    h2 = np.where(near & (d >= core), np.minimum(h2, upper), h2)
    water = near & (d < core)
    log("córregos: %d (%.0f km)" % (len(creeks), sum(np.linalg.norm(np.diff(c["pts"], axis=0), axis=1).sum() for c in creeks) / 1000))
    return h2, creeks, water, acc_field


# ---------------------------------------------------------------------------------- vias

ROAD_CLASSES = {
    # classe: (id, meia largura do leito, rampa máx, faixa de transição)
    "rua": (0, 5.2, 0.16, 6.0),     # 2 faixas de 3 m + vaga de 2,2 m dos dois lados
    "avenida": (1, 8.5, 0.10, 10.0),
    "viela": (2, 1.6, 0.4, 3.0),
    "rodovia": (3, 6.0, 0.10, 34.0),
    "rodovia_dupla": (4, 11.0, 0.08, 40.0),
    "estrada_terra": (5, 3.6, 0.20, 22.0),
    "ferrovia": (6, 3.0, 0.045, 34.0),
    "pista_aviao": (7, 30.0, 0.01, 60.0),
    "vicinal": (8, 2.8, 0.22, 16.0),
    "passarela": (9, 1.2, 0.5, 0.0),
}
TUNNEL_CUT = 18.0   # corte mais fundo que isso (m) vira túnel
PROFILED = {"rodovia", "rodovia_dupla", "estrada_terra", "ferrovia", "pista_aviao", "vicinal"}


ELEVADO_VAO = 9.0      # altura do tabuleiro da via elevada sobre o chão (rua e ônibus passam embaixo)
ELEVADO_RAMPA = 320.0  # comprimento da rampa de cada ponta até o vão cheio


def road_profile(g, h, water_any, pts, cls, levels_fn, elevado=False):
    _, hw, grade, _ = ROAD_CLASSES[cls]
    ds = np.r_[np.linalg.norm(np.diff(pts, axis=0), axis=1)]
    t = g.sample(h, pts[:, 0], pts[:, 1])
    # média ao longo da via (some o sobe-desce do terreno)
    # estrada de terra e vicinal acompanham mais o terreno; rodovia e trilho são mais retos
    span = 60.0 if cls in ("estrada_terra", "vicinal") else 140.0
    sig = max(1.0, span / max(ds.mean(), 1.0))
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
    if elevado:
        # via elevada: o tabuleiro passa ELEVADO_VAO acima do chão, menos onde o perfil já corta
        # o morro (lá vira túnel); nas pontas desce em rampa até o nível da via que continua
        L = np.r_[0.0, np.cumsum(ds)]
        ramp = smoothstep(0.0, ELEVADO_RAMPA, np.minimum(L, L[-1] - L))
        cut = y < t - 3.0
        lift = np.where(cut, y, np.maximum(y, t + ELEVADO_VAO))
        y = y + (lift - y) * ramp
        for _ in range(4):
            for i in range(1, len(y)):
                y[i] = np.clip(y[i], y[i - 1] - grade * ds[i - 1], y[i - 1] + grade * ds[i - 1])
            for i in range(len(y) - 2, -1, -1):
                y[i] = np.clip(y[i], y[i + 1] - grade * ds[i], y[i + 1] + grade * ds[i])
    flags = np.zeros(len(pts), dtype=np.uint8)
    above = y - t
    bridge = wet | (above > (3.5 if elevado else 9.0))
    flags[bridge] |= 2
    # corte fundo demais vira túnel (a via passa por baixo do morro, o relevo fica inteiro)
    tunnel = ~bridge & (-above > TUNNEL_CUT)
    tunnel = ndimage.binary_closing(tunnel, iterations=2) & ~bridge
    flags[tunnel] |= 4
    return y, flags


def carve_roads(g, h, roads):
    acc = FieldAcc(g, ["y", "hw", "blend", "br"])
    for rd in roads:
        if rd["cls"] not in PROFILED:
            continue
        _, hw, _, blend = ROAD_CLASSES[rd["cls"]]
        n = len(rd["pts"])
        acc.add(rd["pts"], {"y": rd["y"], "hw": np.full(n, hw), "blend": np.full(n, blend),
                            "br": (rd["flags"] & 6).astype(np.float32)}, hw + blend + 40.0)
    d = acc.d
    near = np.isfinite(d)
    hw = acc.v["hw"]
    y = acc.v["y"]
    delta = np.abs(h - y)
    bw = np.maximum(acc.v["blend"], np.minimum(delta * 2.0, 70.0))
    t = smoothstep(hw + 3.0, hw + 3.0 + bw, d)
    br = acc.v["br"] > 0.5
    h2 = np.where(near & ~br, h * t + y * (1 - t), h)
    corridor = near & (d < hw + 10.0) & ~br
    return h2, corridor


PORTAL_COBERTURA = 7.0   # boca de túnel só onde o morro passa pelo menos isso acima da pista


def fix_tunnel_mouths(g, h, roads):
    """Depois de todo o mexe-mexe no chão (ruas, patamares, campos), confere a cobertura de cada
    túnel. Onde o morro ficou raso demais sobre a pista (a boca caía em chão quase plano e o carro
    batia na beirada do relevo), o trecho deixa de ser túnel e vira corte a céu aberto."""
    cut_roads = []
    n = 0
    for rd in roads:
        fl = rd["flags"]
        tun = (fl & 4) > 0
        if not tun.any():
            continue
        cover = g.sample(h, rd["pts"][:, 0], rd["pts"][:, 1]) - rd["y"]
        idx = np.arange(len(fl))
        runs = np.split(idx, np.nonzero(np.diff(tun.astype(np.int8)) != 0)[0] + 1)
        cleared = np.zeros(len(fl), bool)
        for r in runs:
            if not tun[r[0]]:
                continue
            a, b = r[0], r[-1]
            while a <= b and cover[a] < PORTAL_COBERTURA:
                cleared[a] = True
                a += 1
            while b >= a and cover[b] < PORTAL_COBERTURA:
                cleared[b] = True
                b -= 1
        if not cleared.any():
            continue
        n += int(cleared.sum())
        fl[cleared] &= ~np.uint8(4)
        # corta o chão nos pontos que saíram do túnel (e no vizinho de cada lado)
        near = ndimage.binary_dilation(cleared, iterations=1) & ((fl & 6) == 0)
        sel = np.nonzero(near)[0]
        for grp in np.split(sel, np.nonzero(np.diff(sel) != 1)[0] + 1):
            if len(grp) >= 2:
                cut_roads.append({"cls": rd["cls"], "pts": rd["pts"][grp], "y": rd["y"][grp],
                                  "flags": np.zeros(len(grp), np.uint8)})
    if cut_roads:
        h, _ = carve_roads(g, h, cut_roads)
    return h, n


def refine_tunnel_mouths(g, h, rd, step=5.0):
    """Os pontos da rodovia ficam a 25 m. Na boca do túnel isso deixava um trecho de 25 m entre o
    último ponto aberto e o primeiro dentro do morro: o jogo cortava o chão só até a metade e o
    carro batia na encosta ao lado da faixa. Aqui a boca ganha pontos a cada 5 m, e o túnel começa
    no primeiro deles com PORTAL_COBERTURA de morro em cima (antes dele, corte aberto)."""
    pts, y, fl = rd["pts"], rd["y"], rd["flags"]
    tun = (fl & 4) > 0
    if not tun.any():
        return
    P, Y, F = [pts[0]], [y[0]], [fl[0]]
    for i in range(len(pts) - 1):
        if tun[i] != tun[i + 1]:
            L = float(np.linalg.norm(pts[i + 1] - pts[i]))
            n = max(int(L // step), 1)
            fs = np.arange(1, n) / n
            q = pts[i][None, :] * (1 - fs[:, None]) + pts[i + 1][None, :] * fs[:, None]
            qy = y[i] * (1 - fs) + y[i + 1] * fs
            cover = g.sample(h, q[:, 0], q[:, 1]) - qy
            inside = cover >= PORTAL_COBERTURA
            # o lado de dentro tem de ser contínuo até o ponto do túnel
            if tun[i + 1]:
                inside = np.flip(np.cumprod(np.flip(inside)).astype(bool))
            else:
                inside = np.cumprod(inside).astype(bool)
            base = fl[i] if not tun[i] else fl[i + 1]
            for k in range(len(fs)):
                P.append(q[k])
                Y.append(qy[k])
                F.append(np.uint8((base & ~np.uint8(4) & ~np.uint8(16)) | (4 if inside[k] else 0)))
        P.append(pts[i + 1])
        Y.append(y[i + 1])
        F.append(fl[i + 1])
    rd["pts"] = np.asarray(P, np.float64)
    rd["y"] = np.asarray(Y, np.float64)
    rd["flags"] = np.asarray(F, np.uint8)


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
    """Estradas de terra: saem das rodovias e das vilas, procuram o caminho menos íngreme e se
    ramificam (estrada da fazenda, ramal do sítio), até encostar em outra estrada."""
    slope = slope_of(ndimage.gaussian_filter(h, 30.0 / g.res), g)
    out = []
    taken = np.zeros(g.shape(), bool)

    def mark(pts):
        ix = np.clip(np.rint((pts[:, 0] - g.x0) / g.res).astype(int), 0, g.w - 1)
        iz = np.clip(np.rint((pts[:, 1] - g.z0) / g.res).astype(int), 0, g.h - 1)
        taken[iz, ix] = True

    for rd in highways:
        mark(rd["pts"])
    x_max = g.x0 + (g.w - 1) * g.res
    z_max = g.z0 + (g.h - 1) * g.res

    def walk(p0, dir0, L):
        p = p0.copy()
        dv = dir0.copy()
        path = [p.copy()]
        walked = 0.0
        hn = rng.uniform(0, 100)
        while walked < L:
            best = None
            wob = nz.perlin(np.array([walked / 700.0 + hn]), np.array([hn]))[0] * 0.3
            for da in (-0.4, -0.2, 0.0, 0.2, 0.4):
                turn = da + wob
                c, s_ = math.cos(turn), math.sin(turn)
                nd = np.array([dv[0] * c - dv[1] * s_, dv[0] * s_ + dv[1] * c])
                q = p + nd * 40.0
                if not (g.x0 < q[0] < x_max and g.z0 < q[1] < z_max):
                    continue
                if g.nearest(block, q[0], q[1]):
                    continue
                cost = float(g.nearest(slope, q[0], q[1])) * 4.0 + abs(da) * 0.3
                if best is None or cost < best[0]:
                    best = (cost, q, nd)
            if best is None or best[0] > 1.5:
                break
            p, dv = best[1], best[2]
            path.append(p.copy())
            walked += 40.0
            if walked > 200.0:
                ix = int(round((p[0] - g.x0) / g.res))
                iz = int(round((p[1] - g.z0) / g.res))
                if taken[max(iz - 1, 0):iz + 2, max(ix - 1, 0):ix + 2].any():
                    break                     # encostou em outra estrada: vira entroncamento
        if len(path) < 6:
            return None
        arr = catmull(np.array(path), 25.0)
        return arr

    def branch_starts(p, lo, hi, both=0.4, off=8.0):
        d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
        st = []
        s = rng.uniform(lo * 0.5, hi)
        while s < d[-1] - 150:
            k = min(int(np.searchsorted(d, s)), len(p) - 2)
            tg = p[k + 1] - p[k]
            tg /= max(np.linalg.norm(tg), 1e-6)
            nrm = np.array([-tg[1], tg[0]]) * rng.choice([-1, 1])
            st.append((p[k] + nrm * off, nrm))
            if rng.random() < both:
                st.append((p[k] - nrm * off, -nrm))
            s += rng.uniform(lo, hi)
        return st

    starts = []
    for rd in highways:
        starts += branch_starts(rd["pts"], 380.0, 1000.0, both=0.5)
    for vl in src["vilas"]:
        c = km([vl["c"]])[0]
        for a in rng.uniform(0, 2 * math.pi, 6):
            dv = np.array([math.cos(a), math.sin(a)])
            starts.append((c + dv * vl["r"] * 900, dv))
    for gen, (lmin, lmax) in enumerate([(1400.0, 5200.0), (700.0, 2800.0), (400.0, 1500.0)]):
        nxt = []
        for p0, d0 in starts:
            arr = walk(p0, d0, rng.uniform(lmin, lmax))
            if arr is None:
                continue
            out.append({"nome": "", "cls": "vicinal", "pts": arr})
            mark(arr)
            nxt += branch_starts(arr, 420.0, 1100.0, both=0.25, off=5.0)
        starts = nxt
    log("estradas vicinais: %d (%.0f km)" % (len(out), sum(np.linalg.norm(np.diff(r["pts"], axis=0), axis=1).sum() for r in out) / 1000))
    return out


BEACH_STEP = 24.0
BEACH_NAMES = ["do Cação", "do Robalo", "da Tainha", "da Garoupa", "da Pedra Branca", "da Areia Fina", "do Coqueiral", "das Pitangueiras",
               "do Guaiamum", "da Ventania", "do Mar Manso", "da Ponta Grossa", "do Saco Fundo", "da Barra Velha", "do Canto Escuro",
               "do Caraguatá", "do Estaleiro", "dos Pescadores", "do Cambucá", "das Ostras", "das Canoas", "do Remanso", "do Gravatá",
               "do Jacaré", "do Pontal", "das Conchas Brancas", "Vermelha", "Brava", "Mansa", "do Meio", "do Cascalho", "da Figueira",
               "do Sapê", "das Gaivotas Velhas", "do Ingá", "da Restinga", "do Maciço", "das Garças", "do Peixe-Galo", "da Cruz",
               "do Sambaqui", "do Arraial", "da Aroeira", "do Cardume", "da Caravela", "do Ouriço", "das Tartarugas", "do Mero",
               "da Enseada Pequena", "do Pirá", "das Andorinhas", "do Sargaço", "da Jangada", "do Siri", "das Amendoeiras"]


def build_beaches(g, h, info, biome, plan, rng):
    """Praias para o jogo pôr guarda-sol, quiosque, salva-vidas, barco e coqueiro: cada praia é uma
    linha de pontos na beira d'água (de 24 em 24 m) com a direção da terra e a largura da areia."""
    sand = biome == AREIA
    lab, n = ndimage.label(sand)
    if n == 0:
        return []
    gz, gx = np.gradient(ndimage.gaussian_filter(info["d_land"], 2.0))
    shore = sand & (info["d_land"] <= g.res * 1.5)
    city = plan.city_mask
    out = []
    names_used = set()
    sizes = ndimage.sum(sand, lab, np.arange(1, n + 1))
    for k in range(1, n + 1):
        if sizes[k - 1] * g.res * g.res < 6000.0:
            continue
        jj, ii = np.nonzero(shore & (lab == k))
        if len(ii) < 4:
            continue
        # um ponto por bloco de 24 m, encadeado pelo vizinho mais perto
        key = np.stack([np.floor(g.xs[ii] / BEACH_STEP), np.floor(g.zs[jj] / BEACH_STEP)], axis=1)
        _, first = np.unique(key, axis=0, return_index=True)
        ii, jj = ii[first], jj[first]
        pts = np.stack([g.xs[ii], g.zs[jj]], axis=1)
        order = [int(np.argmin(pts[:, 0] + pts[:, 1] * 0.001))]
        left = set(range(len(pts))) - set(order)
        while left:
            last = pts[order[-1]]
            cand = np.array(sorted(left))
            d = np.hypot(pts[cand, 0] - last[0], pts[cand, 1] - last[1])
            m = int(np.argmin(d))
            if d[m] > BEACH_STEP * 4:
                break
            order.append(int(cand[m]))
            left.discard(int(cand[m]))
        rec = []
        urb = 0
        for o in order:
            i, j = ii[o], jj[o]
            nx, nzv = gx[j, i], gz[j, i]
            ln = math.hypot(nx, nzv)
            if ln < 1e-6:
                continue
            nx, nzv = nx / ln, nzv / ln
            # largura: anda terra adentro enquanto for areia
            w = 0.0
            while w < 220.0:
                px, pz = g.xs[i] + nx * (w + 5.0), g.zs[j] + nzv * (w + 5.0)
                ci, cj = int(round((px - g.x0) / g.res)), int(round((pz - g.z0) / g.res))
                if not (0 <= ci < g.w and 0 <= cj < g.h) or biome[cj, ci] != AREIA:
                    break
                w += 5.0
            if w < 12.0:
                continue
            bx, bz = g.xs[i] + nx * (w + 25.0), g.zs[j] + nzv * (w + 25.0)
            ci, cj = int(round((bx - g.x0) / g.res)), int(round((bz - g.z0) / g.res))
            u = 1 if (0 <= ci < g.w and 0 <= cj < g.h and city[cj, ci]) else 0
            urb += u
            rec.append([round(float(g.xs[i]), 1), round(float(g.zs[j]), 1), round(float(nx), 3), round(float(nzv), 3), round(w, 1), u])
        if len(rec) < 4:
            continue
        # nome: o bairro de praia mais perto, senão um nome de praia
        mid = rec[len(rec) // 2]
        nome = ""
        for dd in plan.districts:
            if dd["nome"].startswith("Praia") and math.hypot(dd["c"][0] - mid[0], dd["c"][1] - mid[1]) < 2500.0 and dd["nome"] not in names_used:
                nome = dd["nome"]
                break
        if not nome:
            pool = [x for x in BEACH_NAMES if ("Praia " + x) not in names_used]
            nome = "Praia " + (pool[int(rng.integers(len(pool)))] if pool else "Comprida %d" % len(out))
        names_used.add(nome)
        out.append({"nome": nome, "urbana": urb > len(rec) * 0.4, "pts": rec})
    return out


_FEM = {"ponte", "pista", "prainha", "praia", "cachoeira", "serra", "aldeia", "usina", "ilha",
        "ponta", "fazenda", "vila", "lagoa", "barra", "costa", "mata", "pedra", "casa", "igreja",
        "capela", "torre", "mina", "estação", "fonte", "gruta", "represa", "enseada", "colônia"}
_MASC = {"farol", "mosteiro", "observatório", "encontro", "garimpo", "morro", "porto", "rio",
         "sítio", "engenho", "forte", "mirante", "pico", "vale", "planalto", "capim-santo", "saco",
         "pontal", "arraial", "quilombo", "convento", "seminário", "cais", "posto", "alto"}


def _art(nome):
    """Artigo certo para "Estrada ___ X": substantivo comum leva do/da; nome próprio de lugar
    (Itaúna, Santa Rita, Boa Esperança) leva "de", como se fala."""
    w = nome.split()[0].lower()
    if w in _FEM:
        return "da"
    if w in _MASC:
        return "do"
    return "de"


def build_links(src, g, h, info, plan, water_any, highways, rng):
    """Liga o que estava solto: cada vila e cada lugar marcado (farol, cachoeira, mosteiro,
    garimpo, aldeia...) ganha estrada até a rodovia mais perto, e cada rodovia que chega numa
    cidade continua como avenida até o centro. O traçado é o de menor custo sobre o relevo
    (contorna morro, faz serpentina na serra, cruza rio só onde precisa); o perfil depois decide
    ponte, corte e túnel."""
    res = g.res
    hs = ndimage.gaussian_filter(h, 1.0)
    roadm = np.zeros(g.shape(), bool)

    def mark(pts):
        ix = np.clip(np.rint((pts[:, 0] - g.x0) / res).astype(int), 0, g.w - 1)
        iz = np.clip(np.rint((pts[:, 1] - g.z0) / res).astype(int), 0, g.h - 1)
        roadm[iz, ix] = True

    for hw in highways:
        if hw["cls"] in ("rodovia", "rodovia_dupla", "estrada_terra"):
            mark(resample(hw["pts"], res * 0.5))
    extra = np.ones(g.shape(), np.float64)
    extra[water_any] = 14.0
    extra[info["ocean"]] = 1e4
    extra[plan.city_mask] = 1.8
    extra[info["wpa"] > 0.3] = 1e4

    import terra
    def go(c, goal, gmax, city_ok=False, margin=2500.0):
        jj, ii = np.nonzero(goal)
        if len(jj) == 0:
            return None
        gx, gz = g.xs[ii], g.zs[jj]
        k = int(np.argmin(np.hypot(gx - c[0], gz - c[1])))
        x0, x1 = min(c[0], gx[k]) - margin, max(c[0], gx[k]) + margin
        z0, z1 = min(c[1], gz[k]) - margin, max(c[1], gz[k]) + margin
        c0, c1 = max(0, int((x0 - g.x0) / res)), min(g.w, int((x1 - g.x0) / res) + 1)
        r0, r1 = max(0, int((z0 - g.z0) / res)), min(g.h, int((z1 - g.z0) / res) + 1)
        ex = extra[r0:r1, c0:c1].copy()
        if city_ok:
            ex[plan.city_mask[r0:r1, c0:c1]] = 1.0
            ex[roadm[r0:r1, c0:c1]] = 1.0
        else:
            ex[roadm[r0:r1, c0:c1]] = 0.35
        sj = int(np.clip(round((c[1] - g.z0) / res), r0, r1 - 1)) - r0
        si = int(np.clip(round((c[0] - g.x0) / res), c0, c1 - 1)) - c0
        path = terra.route(hs[r0:r1, c0:c1], ex, goal[r0:r1, c0:c1], sj, si, res, gmax, 5.0)
        if len(path) < 3:
            return None
        pts = np.stack([g.xs[path[:, 1] + c0], g.zs[path[:, 0] + r0]], axis=1).astype(np.float64)
        # tira o serrilhado da grade: média móvel e reamostragem
        for _ in range(3):
            pts[1:-1] = (pts[:-2] + pts[1:-1] * 2.0 + pts[2:]) * 0.25
        return resample(pts, 25.0)

    links = []
    for v in src["vilas"]:
        c = km([v["c"]])[0]
        jj, ii = np.nonzero(roadm)
        if len(jj) and np.hypot(g.xs[ii] - c[0], g.zs[jj] - c[1]).min() < 350.0:
            continue
        cls = "rodovia" if v["r"] >= 0.3 else "estrada_terra"
        pts = go(c, roadm, 0.09 if cls == "rodovia" else 0.16)
        if pts is None:
            continue
        nome = ("Acesso a %s" % v["nome"]) if cls == "rodovia" else ("Estrada %s %s" % (_art(v["nome"]), v["nome"]))
        links.append({"nome": nome, "cls": cls, "pts": pts})
        mark(pts)
    for m in src["marcos"]:
        if m.get("tipo") == "plataforma":
            continue
        c = km([m["c"]])[0]
        ci, cj = int(round((c[0] - g.x0) / res)), int(round((c[1] - g.z0) / res))
        if not (0 <= ci < g.w and 0 <= cj < g.h) or info["ocean"][cj, ci]:
            continue
        jj, ii = np.nonzero(roadm)
        if len(jj) and np.hypot(g.xs[ii] - c[0], g.zs[jj] - c[1]).min() < 250.0:
            continue
        pts = go(c, roadm, 0.18)
        if pts is None:
            continue
        links.append({"nome": "Estrada %s %s" % (_art(m["nome"]), m["nome"]), "cls": "estrada_terra", "pts": pts})
        mark(pts)
    # rodovia que chega na cidade continua como avenida até o miolo
    n_av = 0
    for city in plan.cities:
        cdef = city["def"]
        if cdef is None:
            continue
        target = np.zeros(g.shape(), bool)
        for av in cdef.get("avenidas", []):
            p = catmull(km(av["pontos"]), 10.0)
            ix = np.clip(np.rint((p[:, 0] - g.x0) / res).astype(int), 0, g.w - 1)
            iz = np.clip(np.rint((p[:, 1] - g.z0) / res).astype(int), 0, g.h - 1)
            target[iz, ix] = True
        for did in city["ids"][:3]:
            d = plan.districts[did - 1]["c"]
            i0, j0 = int(round((d[0] - g.x0) / res)), int(round((d[1] - g.z0) / res))
            target[max(0, j0 - 2):j0 + 3, max(0, i0 - 2):i0 + 3] = True
        target &= ~info["ocean"]
        cm = city["mask"]
        for hw in highways:
            if hw["cls"] not in ("rodovia", "rodovia_dupla", "estrada_terra"):
                continue
            for end in (hw["pts"][0], hw["pts"][-1]):
                ei, ej = int(round((end[0] - g.x0) / res)), int(round((end[1] - g.z0) / res))
                r = int(700.0 / res)
                win = cm[max(0, ej - r):ej + r + 1, max(0, ei - r):ei + r + 1]
                if not win.any():
                    continue
                pts = go(end, target, 0.08, city_ok=True, margin=1500.0)
                if pts is None or len(pts) < 3:
                    continue
                cdef.setdefault("avenidas", []).append({"nome": hw["nome"], "pontos": (pts / 1000.0).tolist()})
                n_av += 1
    log("ligações: %d estradas novas (%.0f km), %d entradas de cidade" % (
        len(links), sum(np.linalg.norm(np.diff(l["pts"], axis=0), axis=1).sum() for l in links) / 1000.0, n_av))
    return links


def terrace_lots(g, h, buildings, streets, water_any):
    """Corte e aterro dos lotes: o chão embaixo de cada prédio (e 3 m em volta) fica num patamar
    só, na média do terreno ali. Sem isso a casa em ladeira ficava nivelada no ponto mais alto e
    a porta do lado de baixo subia 2 a 5 m acima da calçada. Não mexe no leito das ruas."""
    m = np.zeros(g.shape(), bool)
    for st in streets:
        pts = resample(np.asarray(st["pts"], np.float64), g.res * 0.5)
        ix = np.clip(np.rint((pts[:, 0] - g.x0) / g.res).astype(int), 0, g.w - 1)
        iz = np.clip(np.rint((pts[:, 1] - g.z0) / g.res).astype(int), 0, g.h - 1)
        m[iz, ix] = True
    road_d = ndimage.distance_transform_edt(~m) * g.res
    acc = np.zeros(g.shape(), np.float64)
    cnt = np.zeros(g.shape(), np.float64)
    for b in buildings:
        r = 0.5 * math.hypot(b["w"], b["d"]) + 3.0
        c0 = max(0, int((b["x"] - r - g.x0) / g.res))
        c1 = min(g.w - 1, int((b["x"] + r - g.x0) / g.res) + 1)
        r0 = max(0, int((b["z"] - r - g.z0) / g.res))
        r1 = min(g.h - 1, int((b["z"] + r - g.z0) / g.res) + 1)
        if c1 < c0 or r1 < r0:
            continue
        win = h[r0:r1 + 1, c0:c1 + 1]
        lvl = float(win.mean())
        acc[r0:r1 + 1, c0:c1 + 1] += lvl
        cnt[r0:r1 + 1, c0:c1 + 1] += 1.0
    has = (cnt > 0) & ~water_any & (road_d > 7.0)
    tgt = np.where(cnt > 0, acc / np.maximum(cnt, 1.0), h)
    w = has.astype(np.float64) * smoothstep(7.0, 12.0, road_d)
    return h * (1.0 - w) + tgt * w


def level_plazas(g, h, areas, streets, water_any, max_grade=0.03):
    """Praça num plano só: ajusta um plano ao relevo do terreno com inclinação de no máximo 3% e
    emenda em talude até a calçada (o leito das ruas não muda, como nos lotes)."""
    m = np.zeros(g.shape(), bool)
    for st in streets:
        pts = resample(np.asarray(st["pts"], np.float64), g.res * 0.5)
        ix = np.clip(np.rint((pts[:, 0] - g.x0) / g.res).astype(int), 0, g.w - 1)
        iz = np.clip(np.rint((pts[:, 1] - g.z0) / g.res).astype(int), 0, g.h - 1)
        m[iz, ix] = True
    road_d = ndimage.distance_transform_edt(~m) * g.res
    out = h.copy()
    n = 0
    for a in areas:
        if a.get("tipo") != "praca":
            continue
        w, d, rot = float(a["w"]), float(a["d"]), float(a["rot"])
        r = 0.5 * math.hypot(w, d) + 2.0
        c0 = max(0, int((a["x"] - r - g.x0) / g.res)); c1 = min(g.w - 1, int((a["x"] + r - g.x0) / g.res) + 1)
        r0 = max(0, int((a["z"] - r - g.z0) / g.res)); r1 = min(g.h - 1, int((a["z"] + r - g.z0) / g.res) + 1)
        if c1 <= c0 or r1 <= r0:
            continue
        X, Z = np.meshgrid(g.xs[c0:c1 + 1], g.zs[r0:r1 + 1])
        dx, dz = X - a["x"], Z - a["z"]
        cs, sn = math.cos(rot), math.sin(rot)
        lx = dx * cs - dz * sn          # inversa de (x + lx·cos + lz·sin, z − lx·sin + lz·cos)
        lz = dx * sn + dz * cs
        inside = (np.abs(lx) <= w * 0.5) & (np.abs(lz) <= d * 0.5)
        if inside.sum() < 4:
            continue
        win = h[r0:r1 + 1, c0:c1 + 1]
        A = np.c_[np.ones(inside.sum()), dx[inside], dz[inside]]
        coef, *_ = np.linalg.lstsq(A, win[inside], rcond=None)
        gr = math.hypot(coef[1], coef[2])
        if gr > max_grade:
            coef[1:] *= max_grade / gr
        plane = coef[0] + coef[1] * dx + coef[2] * dz
        if float(np.abs(win[inside] - plane[inside]).max()) < 0.4:
            continue
        rd = road_d[r0:r1 + 1, c0:c1 + 1]
        wt = inside * smoothstep(6.0, 10.0, rd) * (~water_any[r0:r1 + 1, c0:c1 + 1])
        out[r0:r1 + 1, c0:c1 + 1] = win * (1.0 - wt) + plane * wt
        n += 1
    return out, n


def smooth_street_ground(g, h, streets, water_any, sigma_m=30.0):
    """Tira as lombadas do chão embaixo das ruas (o carro decolava no alto da ladeira e o pouso
    contava como batida). Média ponderada só pela terra (não puxa a rua para dentro do rio ou do
    mar); rampa reta continua reta, só a curvatura some. Contínuo nos cruzamentos."""
    m = np.zeros(g.shape(), bool)
    for st in streets:
        pts = resample(np.asarray(st["pts"], np.float64), g.res * 0.5)
        ix = np.clip(np.rint((pts[:, 0] - g.x0) / g.res).astype(int), 0, g.w - 1)
        iz = np.clip(np.rint((pts[:, 1] - g.z0) / g.res).astype(int), 0, g.h - 1)
        m[iz, ix] = True
    d = ndimage.distance_transform_edt(~m) * g.res
    land = (~water_any).astype(np.float64)
    sig = sigma_m / g.res
    num = ndimage.gaussian_filter(h * land, sig)
    den = ndimage.gaussian_filter(land, sig)
    hs = np.where(den > 1e-3, num / np.maximum(den, 1e-3), h)
    w = 1.0 - smoothstep(14.0, 40.0, d)
    w[water_any] = 0.0
    return h * (1.0 - w) + hs * w


def slope_of(h, g):
    gz, gx = np.gradient(h, g.res)
    return np.hypot(gx, gz)


# ---------------------------------------------------------------------------------- biomas

def rect_poly(a):
    hw, hd = a["w"] * 0.5, a["d"] * 0.5
    c, s = math.cos(a["rot"]), math.sin(a["rot"])
    return np.array([(a["x"] + lx * c + lz * s, a["z"] - lx * s + lz * c) for lx, lz in ((-hw, -hd), (hw, -hd), (hw, hd), (-hw, hd))])


def street_heights(g, h, wl, pts, flags):
    """Altura das ruas: seguem o chão; na ponte, o tabuleiro liga uma margem à outra."""
    ys = g.sample(h, pts[:, 0], pts[:, 1])
    br = (flags & 2) > 0
    if br.any():
        idx = np.arange(len(pts))
        runs = np.split(idx, np.nonzero(np.diff(br.astype(np.int8)) != 0)[0] + 1)
        for r in runs:
            if not br[r[0]]:
                continue
            a, b = max(r[0] - 1, 0), min(r[-1] + 1, len(pts) - 1)
            deck = np.interp(r, [a, b], [ys[a], ys[b]]) if b > a else ys[r]
            w = g.nearest(wl, pts[r, 0], pts[r, 1])
            ys[r] = np.maximum(deck, np.where(w > -1e8, w + 1.6, -1e9))
    return ys


def build_biomes(src, g, nz, h, info, river_acc, water_lr, city_urban, park_mask, corridor, rng, plan=None, creek_acc=None):
    sea = src["nivel_mar"]
    X, Z = info["X"], info["Z"]
    slope = slope_of(h, g)
    res = g.res
    land = info["land"]
    b = np.full(g.shape(), PASTO, dtype=np.uint8)
    regions = {}
    for r in src["biomas"]["regioes"]:
        m = g.mask_array([fractal(km(r["pontos"]), rng, depth=5, rough=0.2, closed=True)], scale=1) > 0.5
        regions.setdefault(r["tipo"], np.zeros(g.shape(), bool))
        regions[r["tipo"]] |= m
    reg = np.zeros(g.shape(), np.uint8)       # 0 sítios, 1 mata atlântica, 2 cerrado, 3 canavial, 4 lavoura, 5 amazônia
    for i, k in enumerate(["mata_atlantica", "cerrado", "canavial", "lavoura", "floresta_amazonica"]):
        if k in regions:
            reg[regions[k]] = i + 1
    # a transição entre regiões não é uma linha: é uma faixa rasgada, que entra e sai
    jw = np.clip(np.rint(np.arange(g.h)[:, None] + (nz.fbm(X / 2600.0 + 1.0, Z / 2600.0, 3) * 1500.0 + nz.fbm(X / 500.0, Z / 500.0 + 6.0, 3) * 380.0) / res), 0, g.h - 1).astype(np.int64)
    iw = np.clip(np.rint(np.arange(g.w)[None, :] + (nz.fbm(X / 2600.0 - 4.0, Z / 2600.0 + 2.0, 3) * 1500.0 + nz.fbm(X / 500.0 + 3.0, Z / 500.0, 3) * 380.0) / res), 0, g.w - 1).astype(np.int64)
    reg = reg[jw, iw]
    # distância até estrada (o desmate e as roças acompanham as estradas)
    rm = np.ones(g.shape(), bool)
    for rd in (plan.highways if plan is not None else []):
        if rd["cls"] in ("ferrovia", "pista_aviao"):
            continue
        ix = np.clip(np.rint((rd["pts"][:, 0] - g.x0) / res).astype(int), 0, g.w - 1)
        iz = np.clip(np.rint((rd["pts"][:, 1] - g.z0) / res).astype(int), 0, g.h - 1)
        rm[iz, ix] = False
    road_d = ndimage.distance_transform_edt(rm) * res
    city_d = ndimage.distance_transform_edt(~plan.city_mask) * res if plan is not None else np.full(g.shape(), 1e9)
    sl_s = slope_of(ndimage.gaussian_filter(h, 30.0 / res), g)
    # glebas: cada fazenda tem um rumo; dentro dela os talhões são retângulos alinhados
    n_g = int(g.w * g.h * res * res / 1.3e6)
    seeds = np.stack([rng.uniform(g.x0, g.x0 + g.w * res, n_g), rng.uniform(g.z0, g.z0 + g.h * res, n_g)], axis=1)
    wx = X + 180 * nz.fbm(X / 900.0, Z / 900.0, 2)
    wz = Z + 180 * nz.fbm(X / 900.0 + 9, Z / 900.0 - 4, 2)
    _, gid = cKDTree(seeds).query(np.stack([wx.ravel(), wz.ravel()], axis=1))
    gid = gid.reshape(g.shape())
    g_ang = rng.uniform(0, math.pi, n_g)[gid]
    g_off = rng.uniform(0, 1000, n_g)[gid]
    pw = np.array([150.0, 120.0, 420.0, 340.0, 520.0, 260.0])[reg] * rng.uniform(0.75, 1.35, n_g)[gid]
    pl = np.array([240.0, 180.0, 640.0, 620.0, 820.0, 900.0])[reg] * rng.uniform(0.75, 1.35, n_g)[gid]
    u = X * np.cos(g_ang) + Z * np.sin(g_ang) + g_off
    v = -X * np.sin(g_ang) + Z * np.cos(g_ang) + g_off
    iu = np.floor(u / pw).astype(np.int64)
    iv = np.floor(v / pl + (iu % 2) * 0.37).astype(np.int64)
    hsh = (iu * 73856093) ^ (iv * 19349663) ^ (gid.astype(np.int64) * 83492791)
    hsh = (hsh ^ (hsh >> 13)) * 1274126177
    pick = ((hsh ^ (hsh >> 16)) & 0xFFFF) / 65535.0
    pick2 = (((hsh >> 7) ^ (hsh >> 23)) & 0xFFFF) / 65535.0
    gpick = rng.random(n_g)[gid]              # vocação da fazenda inteira
    # --- sítios (resto do estado): pasto, roça, capoeira, eucalipto
    b = np.select([pick < 0.50, pick < 0.66, pick < 0.80, pick < 0.88], [PASTO, LAVOURA, MATA, EUCALIPTO], PASTO).astype(np.uint8)
    b = np.where((gpick < 0.10) & (pick < 0.85), EUCALIPTO, b)          # fazenda de reflorestamento
    m = reg == 1
    mk = np.select([pick < 0.52, pick < 0.80, pick < 0.92], [MATA, PASTO, BANANAL], EUCALIPTO)
    b = np.where(m, mk, b)
    b = np.where(m & (gpick < 0.16) & (pick < 0.8), BANANAL, b)
    m = reg == 2
    mk = np.select([pick < 0.36, pick < 0.72, pick < 0.92], [CERRADO, LAVOURA, PASTO], TERRA)
    b = np.where(m, mk, b)
    m = reg == 3
    mk = np.select([pick < 0.80, pick < 0.86, pick < 0.94], [CANA, TERRA, PASTO], MATA)
    b = np.where(m, mk, b)
    m = reg == 4
    mk = np.select([pick < 0.74, pick < 0.86, pick < 0.94], [LAVOURA, TERRA, CERRADO], PASTO)
    b = np.where(m, mk, b)
    # amazônia: floresta fechada; o desmate vem em espinha de peixe a partir das estradas
    m = reg == 5
    clear = (road_d < 1300.0 + 500.0 * nz.fbm(X / 1500.0, Z / 1500.0, 2)) & (pick < 0.62 * np.exp(-road_d / 900.0) + 0.05)
    b = np.where(m, np.where(clear, np.where(pick2 < 0.78, PASTO, TERRA), AMAZONIA), b)
    # pivôs centrais de irrigação (cerrado e lavoura)
    S = 980.0
    qi = np.floor(X / S).astype(np.int64)
    qj = np.floor(Z / S).astype(np.int64)
    qh = (qi * 92837111) ^ (qj * 689287499)
    qh = (qh ^ (qh >> 15)) * 2246822519
    q1 = ((qh >> 3) & 1023) / 1023.0
    q2 = ((qh >> 13) & 1023) / 1023.0
    q3 = ((qh >> 23) & 1023) / 1023.0
    pcx = (qi + 0.5 + (q1 - 0.5) * 0.2) * S
    pcz = (qi * 0 + qj + 0.5 + (q2 - 0.5) * 0.2) * S
    pr = S * (0.36 + 0.10 * q3)
    dpv = np.hypot(X - pcx, Z - pcz)
    cell_ok = ndimage.uniform_filter((((reg == 2) | (reg == 4)) & (sl_s < 0.09) & (city_d > 400.0) & ~water_lr).astype(np.float32), size=int(1.4 * S / res) | 1) > 0.9
    pivot = cell_ok & (q1 * 0.37 + q3 * 0.63 < 0.55) & (dpv < pr)
    wedge = np.arctan2(Z - pcz, X - pcx) + q2 * 6.28
    b = np.where(pivot, np.where((np.floor(wedge / (math.pi / 2)) % 2 == 0) | (q3 < 0.6), LAVOURA, TERRA), b)
    b = np.where(cell_ok & (q1 * 0.37 + q3 * 0.63 < 0.55) & (dpv >= pr) & (dpv < pr + 26.0), CERRADO, b)
    # relevo manda: encosta forte fica com mata; topo de morro guarda capão
    wild = nz.fbm(X / 1100.0 + 3.0, Z / 1100.0 + 1.0, 3)
    forest = MATA
    steep_lim = np.array([0.20, 0.15, 0.22, 0.20, 0.20, 0.5])[reg] + 0.05 * wild
    nat = np.where(reg == 2, CERRADO, np.where(reg == 5, AMAZONIA, forest))
    b = np.where(sl_s > steep_lim, nat, b)
    b = np.where((wild > 0.34) & (road_d > 500.0) & (reg != 5), nat, b)         # reserva legal / capão
    far = np.minimum(road_d, city_d * 1.1) + 1100.0 * wild + 500.0 * nz.fbm(X / 420.0 + 8.0, Z / 420.0 - 2.0, 3)
    b = np.where((far > 2500.0) & (reg < 2), nat, b)                            # longe de tudo: mato
    b = np.where((far > 3300.0) & (reg == 2) & (pick2 < 0.75), CERRADO, b)
    # mata ciliar ao longo dos rios
    d, hw = river_acc.d, river_acc.v["hw"]
    cil = np.isfinite(d) & (d < hw + 70.0 + 50.0 * (nz.fbm(X / 300.0, Z / 300.0, 2) + 0.5))
    amz = b == AMAZONIA
    b = np.where(cil & ~amz, MATA, b)
    if creek_acc is not None:
        dc = creek_acc.d
        cilc = np.isfinite(dc) & (dc < 24.0 + 34.0 * (nz.fbm(X / 260.0 + 4.0, Z / 260.0, 2) + 0.5))
        b = np.where(cilc & ~amz, MATA, b)
    # campos de altitude e rocha
    b = np.where((h > 1300) & (info["mtn"] > 0.3) & (slope < 0.5), CAMPO_ALTO, b)
    b = np.where(slope > 0.75, ROCHA, b)
    # mangue: baixio perto da foz e das baías abrigadas
    mang = (h < sea + 1.6) & info["land"] & (info["d_land"] < 900) & np.isfinite(d) & (d < hw + 900)
    b = np.where(mang, MANGUE, b)
    # praia
    bw = info["beach_w"]
    beach = info["land"] & (info["d_land"] < bw) & (h < 5.0) & (slope < 0.25)
    b = np.where(beach, AREIA, b)
    b = np.where(beach & (h > 3.0) & (info["d_land"] > bw * 0.7), RESTINGA, b)
    rocky = info["land"] & (info["d_land"] < 60) & (h > 5.0)
    b = np.where(rocky, ROCHA, b)
    # cidade
    b = np.where(city_urban, URBANO, b)
    b = np.where(park_mask, PARQUE, b)
    if plan is not None and plan.areas:
        green = [rect_poly(a) for a in plan.areas if a["tipo"] in ("praca", "cemiterio", "campo_grama")]
        dirt = [rect_poly(a) for a in plan.areas if a["tipo"] == "campo_terra"]
        if green:
            b = np.where(g.mask_array(green, scale=4) > 0.4, PARQUE, b)
        if dirt:
            b = np.where(g.mask_array(dirt, scale=4) > 0.4, TERRA, b)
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


def align_frontages(buildings):
    """Libera os eixos que atravessam a quadra. A ordem dos lotes é a
    mesma no índice espacial, nos interiores e nos jogos salvos.
    """
    tweaks = json.loads((OUT / 'ajustes_viarios.json').read_text())
    origins = {(round(lot['origem'][0], 1), round(lot['origem'][1], 1)): lot for lot in tweaks['lotes']}
    for b in buildings:
        lot = origins.get((round(b['x'], 1), round(b['z'], 1)))
        if not lot or b['kind'] != 2 or math.dist(lot['origem'], (b['x'], b['z'])) > .05:
            continue
        x, z = lot['destino']
        assert (x // CELL, z // CELL) == (b['x'] // CELL, b['z'] // CELL)
        b.update(x=x, z=z, rot=math.radians(lot['frente_graus']))


def render_saved_map(g, info, src, meta, preview):
    """Usa os mesmos trechos e ligações que WorldData carrega, inclusive após corrigir só vias."""
    with Image.open(OUT / "relevo.dat") as relief:
        if relief.size != (g.w, g.h) or g.res != meta["res"]:
            raise ValueError("O relevo salvo e a grade de costa_verde.json divergem")
        rgba = np.asarray(relief.convert("RGBA"))
    hq = rgba[..., 0].astype(np.float32) * 256 + rgba[..., 1]
    h = H_MIN + hq * ((H_MAX - H_MIN) / 65535.0)
    links = json.loads((OUT / "ligacoes.json").read_text())
    hidden = set(links.get("sem_predio", []))
    dropped = set(links.get("sem_via", []))
    additions = {}
    for rid, end, _, _, flat in links["ligacoes"]:
        additions[rid, end] = list(zip(flat[::3], flat[2::3]))

    names = {v["id"]: k for k, v in meta["classes_via"].items()}
    roads, streets = [], []
    for rid, (cls, pts) in enumerate(ligar_pontas.load_roads()):
        if rid in dropped:
            continue
        path = list(reversed(additions.get((rid, 0), [])))
        path.extend((x, z) for x, z, _, _ in pts)
        path.extend(additions.get((rid, 1), []))
        group = streets if cls in (0, 1, 2, 9) else roads
        if group and group[-1]["cls"] == names[cls] and group[-1]["pts"][-1] == path[0]:
            group[-1]["pts"].extend(path[1:])
        else:
            group.append({"cls": names[cls], "pts": path})

    buildings = (dict(x=x, z=z, w=w, d=d, rot=rot, kind=kind)
                 for i, (x, z, w, d, rot, kind) in enumerate(ligar_pontas.load_buildings()) if i not in hidden)
    img = maprender.render(g, h, rgba[..., 2] & 31, rgba[..., 2] & 224, info,
                           None, None, roads, streets, buildings, None, src, meta)
    # Uma partida pode carregar o mapa enquanto o PNG ainda está sendo
    # comprimido. O arquivo visível só muda quando a imagem está completa.
    with TemporaryDirectory(dir=OUT) as scratch:
        tmp = Path(scratch) / "mapa.dat"
        img.save(tmp, format="PNG", optimize=True)
        tmp.replace(OUT / "mapa.dat")
    if preview:
        img.save(preview)
        maprender.render_labeled(img, g, None, src, meta).save(preview.replace(".png", "_nomes.png"))
    log("mapa atualizado com %d ligações" % len(links["ligacoes"]))
    gps.main()
    revestimentos.OUT.write_bytes(revestimentos.build())


def apply_crop(src):
    """Recorte jogável (bloco "recorte" da fonte): o mapa vira o retângulo + margem, com a
    resolução do recorte; a divisa jogável passa a ser o retângulo (a margem é só paisagem);
    cidades, vilas, marcos, lagos e ilhas de fora saem. Rios, rodovias e ferrovias ficam: são
    linhas que atravessam a borda e somem na paisagem."""
    rec = src.get("recorte")
    if not rec:
        return
    x0, z0, x1, z1 = rec["retangulo_km"]
    m = float(rec.get("margem_km", 2.0))
    src["limites_km"] = [x0 - m, z0 - m, x1 + m, z1 + m]
    src["metros_por_pixel"] = float(rec.get("metros_por_pixel", src["metros_por_pixel"]))

    def inside(c, pad=0.0):
        return x0 - pad <= c[0] <= x1 + pad and z0 - pad <= c[1] <= z1 + pad

    def centre(pts):
        a = np.asarray(pts, np.float64)
        return a.mean(axis=0)

    src["cidades"] = [c for c in src["cidades"] if inside(centre(c["contornos"][0] if isinstance(c["contornos"][0][0], list) else c["contornos"]))]
    src["vilas"] = [v for v in src["vilas"] if inside(v["c"])]
    src["marcos"] = [mk for mk in src["marcos"] if inside(mk["c"])]
    src["lagos"] = [lk for lk in src["lagos"] if inside(centre(lk["pontos"]), m)]
    src["ilhas"] = [il for il in src["ilhas"] if inside(centre(il["pontos"] if isinstance(il, dict) else il), m)]
    src["balsas"] = [b for b in src["balsas"] if inside(b["de"]) and inside(b["ate"])]
    # divisa: oeste, norte e leste do retângulo; o sul é o mar
    src["fronteira"] = dict(src["fronteira"], pontos=[[x0, z1 + m + 1.0], [x0, z0], [x1, z0], [x1, z1 + m + 1.0]])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", default="")
    mode = ap.add_mutually_exclusive_group()
    mode.add_argument("--so-mapa", action="store_true", help="redesenha mapa.dat com os dados e ligações já gravados")
    mode.add_argument("--rapido", action="store_true", help="resolução 40 m, para testar")
    ap.add_argument("--despejo", default="", help="salva ruas, prédios e áreas num pickle (para tools/world/zoom.py)")
    ap.add_argument("--so-relevo", default="", help="para depois do relevo e salva um sombreado (teste)")
    args = ap.parse_args()

    src = json.loads((ROOT / "data/world/costa_verde.json").read_text())
    pa_def = json.loads((ROOT / "data/cities/porto_aurora.json").read_text())
    seed = int(src.get("semente", 2026))
    rng = np.random.default_rng(seed)
    nz = Noise(seed)
    apply_crop(src)
    lim = km(src["limites_km"][:2]).tolist() + km(src["limites_km"][2:]).tolist()
    res = float(src["metros_por_pixel"]) * (2 if args.rapido else 1)
    g = Grid(lim[0], lim[1], lim[2], lim[3], res)
    log("grade %d x %d (%.0f m)" % (g.w, g.h, res))

    if args.so_mapa:
        meta = json.loads((OUT / "mundo.json").read_text())
        render_saved_map(g, build_outlines(src, g, nz, rng), src, meta, args.preview)
        return
    import cityplan
    h, info = build_terrain(src, g, nz, rng, pa_def)
    log("relevo base")
    h = erode_terrain(src, g, nz, h, info, rng)

    # largura da praia (a mesma para o bioma e para a cidade, que para atrás da areia)
    info["beach_w"] = (55.0 + 75.0 * (nz.fbm(info["X"] / 900.0, info["Z"] / 900.0, 2) * 0.5 + 0.5)).astype(np.float32)
    # cidades: contornos e bairros (antes dos rios: o plano urbano é aplainado)
    plan = cityplan.CityPlan(src, g, nz, rng, info, PA_RECT)
    main_roads = [catmull(km(r["pontos"]), 25.0) for r in src["rodovias"] if r["classe"] in ("rodovia", "rodovia_dupla", "estrada_terra") and not r.get("elevado")]
    plan.build_districts(h, main_roads)
    h = flatten_cities(h, g, info, plan.city_mask, plan.flat_strength)
    # morros com nome reaparecem por cima do plano (favelas na encosta)
    log("bairros: %d" % len(plan.districts))

    h, rivers, water_r, river_acc = build_rivers(src, g, nz, h, info, rng)
    h, lakes, water_l = build_lakes(src, g, h, info, rivers, rng)
    h, creeks, water_c, creek_acc = build_creeks(src, g, nz, h, info, rivers, river_acc, lakes, water_r | water_l, plan, rng)
    rivers += creeks
    info["creek_water"] = water_c
    info["river_water"] = water_r
    info["lake_water"] = water_l
    water_lr = water_r | water_l | water_c
    water_any = water_lr | info["ocean"]

    if args.so_relevo:
        hs = maprender.hillshade(np.where(info["ocean"], src["nivel_mar"], h), g.res)
        im = np.clip(70 + 190 * np.clip(hs, 0, 1), 0, 255).astype(np.uint8)
        rgb = np.stack([im, im, im], axis=2)
        rgb[water_lr] = (60, 130, 220)
        rgb[info["ocean"]] = (30, 70, 140)
        Image.fromarray(rgb).save(args.so_relevo)
        np.save(args.so_relevo + ".npy", h.astype(np.float32))
        log("relevo salvo")
        return

    # nível d'água em qualquer ponto (para pontes)
    lake_level = np.full(g.shape(), -1e9, np.float32)
    for lk in lakes:
        m = g.mask_array([lk["pts"]], scale=1) > 0.5
        lake_level[m] = lk["nivel"]
    wl_grid = np.where(np.isfinite(river_acc.d) & (river_acc.d < river_acc.v["hw"] + 30), river_acc.v["lv"], -1e9)
    wl_grid = np.maximum(wl_grid, lake_level)
    wl_grid = np.maximum(wl_grid, np.where(np.isfinite(creek_acc.d) & (creek_acc.d < 34), creek_acc.v["lv"], -1e9))
    wl_grid = np.where(info["ocean"], src["nivel_mar"], wl_grid)
    wl_grid = ndimage.grey_dilation(wl_grid, size=(5, 5))

    def levels_fn(pts):
        return np.maximum(g.nearest(wl_grid, pts[:, 0], pts[:, 1]), -1e8)

    # lugares grandes feitos à mão (autódromo, aeroporto, zoológico, campings): chão nivelado
    lug = lugares.load(src)
    h = lugares.flatten(g, h, lug, water_any)
    plan.lugares = lug
    if lug:
        log("lugares: " + ", ".join("%s (%.0f m)" % (a["nome"], a["nivel"]) for a in lug))

    # rodovias, ferrovia, pistas de pouso
    highways = []
    for r in src["rodovias"]:
        highways.append({"nome": r["nome"], "id": r.get("id", ""), "cls": r["classe"], "pts": catmull(km(r["pontos"]), 25.0),
                         "elevado": bool(r.get("elevado", False))})
    for r in src.get("ferrovias", []):
        highways.append({"nome": r["nome"], "cls": "ferrovia", "pts": catmull(km(r["pontos"]), 25.0)})
    for c in src["cidades"]:
        for e in c.get("especiais", []):
            if e["tipo"] == "pista_aviao":
                a, b = km([e["de"]])[0], km([e["ate"]])[0]
                highways.append({"nome": e["nome"], "cls": "pista_aviao", "pts": resample(np.array([a, b]), 25.0), "largura": e["largura"]})
    highways += build_links(src, g, h, info, plan, water_any, highways, rng)
    for a in lug:
        highways += lugares.roads(a)
    block = (water_any | plan.city_mask.astype(bool) | (info["wpa"] > 0.3)).astype(np.uint8)
    vic = gen_vicinais(src, g, h, info, block, rng, nz, [r for r in highways if r["cls"] in ("rodovia", "rodovia_dupla", "estrada_terra")])
    if src.get("recorte"):
        # estrada de fazenda só dentro da divisa (fora é serra fechada)
        def _inside_share(pts):
            ix = np.clip(((pts[:, 0] - g.x0) / g.res).astype(int), 0, g.w - 1)
            iz = np.clip(((pts[:, 1] - g.z0) / g.res).astype(int), 0, g.h - 1)
            return float(info["state"][iz, ix].mean())
        vic = [r for r in vic if _inside_share(np.asarray(r["pts"])) > 0.9]
    if src.get("recorte"):
        # rodovia que vem de fora: o perfil é feito só com o trecho de dentro. Antes o perfil
        # começava lá em cima da serra da borda (~1000 m) e, com a rampa limitada, a estrada
        # chegava a Capim-Santo 745 m acima do chão, em ponte.
        inner_pre = ndimage.distance_transform_edt(info["state"]) * g.res > 30.0
        trimmed = []
        for rd in highways:
            p = np.asarray(rd["pts"])
            ix = np.clip(((p[:, 0] - g.x0) / g.res).astype(int), 0, g.w - 1)
            iz = np.clip(((p[:, 1] - g.z0) / g.res).astype(int), 0, g.h - 1)
            ok = inner_pre[iz, ix]
            if ok.all() or rd["cls"] == "pista_aviao":
                trimmed.append(rd)
                continue
            runs = np.split(np.arange(len(p)), np.nonzero(np.diff(ok.astype(np.int8)) != 0)[0] + 1)
            for r in runs:
                if ok[r[0]] and len(r) >= 3:
                    trimmed.append(dict(rd, pts=p[r]))
        highways = trimmed
    profiled = highways + vic
    for rd in profiled:
        rd["y"], rd["flags"] = road_profile(g, h, water_any, rd["pts"], rd["cls"], levels_fn, rd.get("elevado", False))
        refine_tunnel_mouths(g, h, rd)
    # estrada vicinal não tem túnel: onde precisaria, ela acaba antes (é ramal de fazenda)
    kept = []
    for rd in profiled:
        if rd["cls"] == "vicinal" and (rd["flags"] & 4).any():
            k = int(np.argmax((rd["flags"] & 4) > 0)) - 3
            if k < 8:
                continue
            for key in ("pts", "y", "flags"):
                rd[key] = rd[key][:k]
        kept.append(rd)
    kept_ids = {id(r) for r in kept}
    vic = [r for r in vic if id(r) in kept_ids]
    profiled = kept
    h, corridor = carve_roads(g, h, profiled)
    n_tun = sum(int(((rd["flags"] & 4) > 0).sum()) for rd in profiled)
    log("rodovias: %d, perfis e cortes (%.1f km de túnel)" % (len(highways), n_tun * 25.0 / 1000.0))

    # ruas e prédios das cidades e vilas (sobre o relevo final)
    plan.h = h
    plan.water = water_any
    plan.water_u8 = water_any.astype(np.uint8)
    plan.slope = slope_of(h, g)
    plan.highways = profiled
    plan.wl = wl_grid
    plan.wcls = np.where(info["ocean"] | water_l, 3, np.where(water_r, 2, np.where(water_c, 1, 0))).astype(np.uint8)
    streets, buildings = plan.build_streets_and_buildings()
    # embaixo da via elevada não fica prédio (o tabuleiro e os pilares passam ali; rua passa)
    elev = [r for r in profiled if r.get("elevado")]
    if elev:
        from scipy.spatial import cKDTree as _KD
        ep = np.vstack([resample(np.asarray(r["pts"], np.float64), 4.0) for r in elev])
        tree = _KD(ep)
        hw_e = ROAD_CLASSES["rodovia_dupla"][1]
        keep = []
        for b in buildings:
            d, _ = tree.query([b["x"], b["z"]])
            if d > hw_e + 6.0 + 0.5 * math.hypot(b["w"], b["d"]):
                keep.append(b)
        log("via elevada: %d prédios tirados de baixo do viaduto" % (len(buildings) - len(keep)))
        buildings = keep
    h = smooth_street_ground(g, h, streets, water_any)
    h = terrace_lots(g, h, buildings, streets, water_any)
    h, n_pr = level_plazas(g, h, plan.areas, streets, water_any)
    log("praças niveladas: %d" % n_pr)
    plan.h = h
    farms = plan.build_farms(vic)
    buildings += farms
    # lugares fora das cidades (campings na serra e na orla)
    for a in lug:
        if a.get("feito"):
            continue
        a["dist"] = 0
        lugares.settle(g, h, a, streets, buildings, water_any, others=[o for o in lug if o is not a])
        bs, ars = lugares.contents(a, cityplan.K, cityplan.FL_GLASS)
        hit = lugares.blocked(g, [a], np.array([[b["x"], b["z"]] for b in buildings]).reshape(-1, 2), 10.0) if buildings else []
        buildings = [b for b, k in zip(buildings, hit) if not k] + bs
        plan.areas.extend(ars)
    log("ruas: %d, prédios: %d (sítios %d)" % (len(streets), len(buildings), len(farms)))
    from collections import Counter
    cnt = Counter(cityplan.KIND_NAMES[b["kind"]] for b in buildings)
    log("por tipo: " + ", ".join("%s %d" % kv for kv in cnt.most_common()))
    cnt = Counter(plan.districts[b["dist"] - 1]["cidade"] if b["dist"] else "campo" for b in buildings)
    log("por cidade: " + ", ".join("%s %d" % kv for kv in cnt.most_common()))

    # campo de futebol e pátio de rodoviária são planos: o chão é nivelado debaixo deles
    flat = [a for a in plan.areas if a["tipo"] in ("campo_terra", "campo_grama", "rodoviaria")]
    for a in flat:
        r = 0.5 * math.hypot(a["w"], a["d"]) + 3 * g.res
        c0 = max(0, int((a["x"] - r - g.x0) / g.res))
        c1 = min(g.w, int((a["x"] + r - g.x0) / g.res) + 2)
        r0 = max(0, int((a["z"] - r - g.z0) / g.res))
        r1 = min(g.h, int((a["z"] + r - g.z0) / g.res) + 2)
        sub = Grid(g.xs[c0], g.zs[r0], g.xs[c1 - 1], g.zs[r1 - 1], g.res)
        grown = dict(a, w=a["w"] + 2 * g.res, d=a["d"] + 2 * g.res)
        m = ndimage.gaussian_filter(sub.mask_array([rect_poly(grown)], scale=4), 0.7)
        if m.max() <= 0.05:
            continue
        m = np.clip(m / max(m.max(), 1e-6) * 1.15, 0, 1)
        win = h[r0:r1, c0:c1]
        level = float((win * m).sum() / m.sum())
        h[r0:r1, c0:c1] = np.where(water_any[r0:r1, c0:c1], win, win * (1 - m) + level * m)
    h = lugares.flatten(g, h, lug, water_any, again=True)
    h, n_mouth = fix_tunnel_mouths(g, h, profiled)
    if n_mouth:
        log("bocas de túnel: %d pontos rasos viraram corte aberto" % n_mouth)
    if args.despejo:
        import pickle
        with open(args.despejo, "wb") as f:
            pickle.dump({"streets": [{"pts": s_["pts"], "cls": s_["cls"], "flags": s_["flags"]} for s_ in streets],
                         "roads": [{"pts": r["pts"], "cls": r["cls"]} for r in profiled],
                         "buildings": buildings, "areas": plan.areas, "kinds": cityplan.KIND_NAMES,
                         "rivers": [{"pts": r["pts"], "w": r["w"]} for r in rivers],
                         "lakes": [lk["pts"] for lk in lakes], "coast": info["coast"],
                         "islands": [il["pts"] for il in info["islands"]],
                         "districts": [{"nome": d["nome"], "c": d["c"], "estilo": d["estilo"]} for d in plan.districts]}, f)
    urban, parks = plan.urban_masks(streets, buildings)
    biome, flags = build_biomes(src, g, nz, h, info, river_acc, water_lr, urban, parks, corridor, rng, plan=plan, creek_acc=creek_acc)
    # dentro dos lugares grandes o chão é gramado aberto (sem eucaliptal nem mata em cima da pista)
    for a in lug:
        if a["tipo"] == "camping":
            continue
        m = lugares.reserve_mask(g, [a], 12.0) & (biome != OCEANO) & (biome != LEITO)
        biome[m] = PARQUE if a["tipo"] == "zoologico" else PASTO
    # morros da fatia que saem dela: mata atlântica, como os morros de uma cidade da costa
    pm = info.get("pa_morro")
    if pm is not None:
        biome[pm & (biome != OCEANO) & (biome != LEITO) & (biome != AREIA) & ~urban.astype(bool)] = MATA
    log("biomas")
    beaches = build_beaches(g, h, info, biome, plan, rng)
    log("praias: %d (%.1f km de areia, %d urbanas)" % (len(beaches), sum(len(b["pts"]) for b in beaches) * BEACH_STEP / 1000.0,
                                                    sum(1 for b in beaches if b["urbana"])))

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
    if src.get("recorte"):
        # rodovia que sai do recorte acaba antes da divisa (e nunca dentro de um túnel: o trecho
        # termina no último ponto a céu aberto), em vez de bater na parede da borda
        inner = ndimage.distance_transform_edt(info["state"]) * g.res > 60.0
        clipped = []
        for rd in profiled:
            p = rd["pts"]
            ix = np.clip(((p[:, 0] - g.x0) / g.res).astype(int), 0, g.w - 1)
            iz = np.clip(((p[:, 1] - g.z0) / g.res).astype(int), 0, g.h - 1)
            ok = inner[iz, ix]
            if ok.all():
                clipped.append(rd)
                continue
            idx = np.arange(len(p))
            runs = np.split(idx, np.nonzero(np.diff(ok.astype(np.int8)) != 0)[0] + 1)
            for r in runs:
                if not ok[r[0]]:
                    continue
                a, b = r[0], r[-1]
                while a <= b and (rd["flags"][a] & 4):
                    a += 1
                while b >= a and (rd["flags"][b] & 4):
                    b -= 1
                if b - a + 1 >= 3:
                    clipped.append(dict(rd, pts=p[a:b + 1], y=rd["y"][a:b + 1], flags=rd["flags"][a:b + 1]))
        profiled = clipped
    for rd in profiled:
        ys = rd["y"]
        for pts, yy, fl in chunk_line(rd["pts"], ys, rd["flags"]):
            chunks.append((ROAD_CLASSES[rd["cls"]][0], nid(rd["nome"]), pts, yy, fl, rd.get("largura", 0)))
    for st in streets:
        ys = street_heights(g, h, wl_grid, st["pts"], st["flags"])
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
        align_frontages(buildings)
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
        # divisa jogável do recorte (linha de oeste a leste pelo norte; o jogo ergue parede nela)
        "divisa": [[round(float(p[0]), 1), round(float(p[1]), 1)] for p in resample(np.asarray(info["border"], np.float64), 40.0)] if src.get("recorte") else [],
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
        "areas": [dict({"tipo": a["tipo"], "c": [round(a["x"], 1), round(a["z"], 1)], "w": round(a["w"], 1), "d": round(a["d"], 1),
                        "rot": round(a["rot"], 3), "bairro": a["dist"]},
                       **{k: a[k] for k in ("nome", "predios", "especie", "lago", "coberta") if k in a}) for a in plan.areas],
        "praias": beaches,
        "contagem": {"predios": len(buildings), "vias": len(chunks)},
    }
    if not args.rapido:
        (OUT / "mundo.json").write_text(json.dumps(meta, ensure_ascii=False, separators=(",", ":")))

    # O mapa definitivo usa os dados já gravados com as emendas e exclusões aplicadas.
    if not args.rapido:
        ligar_pontas.main()
        import dunas
        (dunas.WORLD / "dunas.dat").write_bytes(dunas.bake(2026))
        render_saved_map(g, info, src, meta, args.preview)
    elif args.preview:
        img = maprender.render(g, h, biome, flags, info, rivers, lakes, profiled, streets, buildings, plan, src, meta)
        img.save(args.preview)
        maprender.render_labeled(img, g, plan, src, meta).save(args.preview.replace(".png", "_nomes.png"))
    log("pronto")


if __name__ == "__main__":
    main()
