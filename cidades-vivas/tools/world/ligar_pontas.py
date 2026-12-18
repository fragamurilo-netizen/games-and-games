#!/usr/bin/env python3
"""Liga as pontas de rua do mapa assado que ficam de frente uma para a outra.

O gerador às vezes corta uma rua ou avenida em dois pedaços que param um de frente para o outro
(com um prédio no meio, às vezes). No jogo isso virava dois fins de rua. Este passo lê
data/world/vias.dat e predios.dat e grava data/world/ligacoes.json:

  ligacoes    [via_a, ponta_a, via_b, ponta_b, [x, y, z, x, y, z, ...]]: a ponta_a (0 = primeiro
              ponto, 1 = último) da via_a ganha esses pontos, na ordem a partir dela; o último é a
              ponta_b da via_b. Pontas que se olham ligam em linha reta; pontas lado a lado (o
              gerador às vezes deixa as duas mãos de uma avenida terminarem juntas) ligam numa
              curva em U por fora, como um retorno.
  sem_predio  ids de prédios que ficavam em cima de uma ligação (o jogo não monta mais).
  celulas     "cx,cz" -> vias que passam a cruzar a célula só por causa da ligação.

Roda depois do bake_world.py (que chama este no fim). Sem numpy: só a biblioteca padrão e o PIL.
"""
import io
import json
import math
import struct
import sys
from collections import defaultdict
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
DIR = ROOT / "data" / "world"
CELL = 250.0
HW = [5.2, 8.5, 1.6, 6.0, 11.0, 3.6, 3.0, 30.0, 2.8, 1.2]
RUA, AVENIDA, VIELA = 0, 1, 2
# distância máxima entre as duas pontas, por classe
MAX_GAP = {RUA: 80.0, AVENIDA: 130.0, VIELA: 40.0}
CALCADA = {RUA: 2.6, AVENIDA: 3.4, VIELA: 0.0}
MAX_ANGLE = math.radians(35.0)
# pontas que não se olham (lado a lado ou em L) ligam em curva, só bem perto
MAX_CURVE = {RUA: 50.0, AVENIDA: 70.0, VIELA: 25.0}
MAX_HIDE = 4          # mais prédio que isto no caminho: deixa o fim de rua como está
MAX_HIDE_CURVE = 2
BIG = 45.0            # prédio com lado maior que isto (estádio, galpão grande): não some
# só some prédio comum (casa, sobrado, prédio baixo, comércio, barraco, bloco); igreja, torre,
# palácio, posto, terminal e o resto ficam, e a ligação não sai
COMUNS = {0, 1, 2, 4, 5, 6}
# viela não derruba nada: liga só se o caminho já estiver livre
HIDE_CLS = {RUA, AVENIDA}
# pedaço de rua da cidade solto de tudo (nem começo nem fim): até este comprimento somado ele é
# emendado na via mais perto (de uma ponta dele, até FRAG_REACH m, sem virar mais que FRAG_ANGLE)
# ou, se não der, sai do mapa
FRAG_MAX = 300.0
FRAG_REACH = 55.0
FRAG_ANGLE = math.radians(65.0)
F_AGUA = 64


def load_roads():
    v = (DIR / "vias.dat").read_bytes()
    n = struct.unpack_from("<I", v, 4)[0]
    offs = struct.unpack_from("<%di" % n, v, 8)
    body = 12 + n * 4
    roads = []
    for rid in range(n):
        p = body + offs[rid]
        cls, wd, ni, npt = struct.unpack_from("<BBHH", v, p)
        q = p + 6
        pts = []
        for _ in range(npt):
            x, z, y = struct.unpack_from("<fff", v, q)
            pts.append((x, z, y, v[q + 12]))
            q += 13
        roads.append((cls, pts))
    return roads


def load_buildings():
    pr = (DIR / "predios.dat").read_bytes()
    n = struct.unpack_from("<I", pr, 4)[0]
    out = []
    for i in range(n):
        x, z, w, d, rot, _floors, kind = struct.unpack_from("<ffHHHBB", pr, 8 + i * 24)
        out.append((x, z, w / 10.0, d / 10.0, rot / 65535.0 * math.tau, kind))
    return out


class Water:
    def __init__(self):
        meta = json.loads((DIR / "mundo.json").read_text())
        self.x0, self.z0, self.res = float(meta["x0"]), float(meta["z0"]), float(meta["res"])
        img = Image.open(io.BytesIO((DIR / "relevo.dat").read_bytes())).convert("RGBA")
        self.w, self.h = img.size
        self.px = img.load()

    def at(self, x, z):
        i = min(max(int(round((x - self.x0) / self.res)), 0), self.w - 1)
        j = min(max(int(round((z - self.z0) / self.res)), 0), self.h - 1)
        b = self.px[i, j][2]
        return (b & F_AGUA) != 0 or (b & 31) == 0


def seg_cross(p, p2, q, q2):
    rx, rz = p2[0] - p[0], p2[1] - p[1]
    sx, sz = q2[0] - q[0], q2[1] - q[1]
    den = rx * sz - rz * sx
    if abs(den) < 1e-9:
        return None
    t = ((q[0] - p[0]) * sz - (q[1] - p[1]) * sx) / den
    u = ((q[0] - p[0]) * rz - (q[1] - p[1]) * rx) / den
    if 0.0 <= t <= 1.0 and 0.0 <= u <= 1.0:
        return t
    return None


def bezier(a, da, b, db, d):
    """Curva da ponta a (saindo na direção da) até a ponta b (chegando contra db), pontos a cada ~2,5 m
    (mais espaçado, a calçada de fora abria em dente nas quinas da curva fechada)."""
    k = min(max(d * 0.6, 8.0), 45.0)
    p0, p3 = (a[0], a[1]), (b[0], b[1])
    p1 = (a[0] + da[0] * k, a[1] + da[1] * k)
    p2 = (b[0] + db[0] * k, b[1] + db[1] * k)
    approx = d + 2 * k
    n = max(2, int(approx / 2.5))
    out = []
    for i in range(1, n + 1):
        t = i / n
        u = 1 - t
        x = u * u * u * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t * t * t * p3[0]
        z = u * u * u * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t * t * t * p3[1]
        out.append((x, z))
    return out


def min_radius(pts):
    r = 1e9
    for i in range(1, len(pts) - 1):
        a, b, c = pts[i - 1], pts[i], pts[i + 1]
        v1 = (b[0] - a[0], b[1] - a[1])
        v2 = (c[0] - b[0], c[1] - b[1])
        l1, l2 = math.hypot(*v1), math.hypot(*v2)
        if l1 < 1e-6 or l2 < 1e-6:
            continue
        cosang = max(-1.0, min(1.0, (v1[0] * v2[0] + v1[1] * v2[1]) / (l1 * l2)))
        ang = math.acos(cosang)
        if ang > 1e-4:
            r = min(r, (l1 + l2) * 0.5 / ang)
    return r


def seg_hits_rect(ax, az, bx, bz, hx, hz):
    t0, t1 = 0.0, 1.0
    for a, dv, h in ((ax, bx - ax, hx), (az, bz - az, hz)):
        if abs(dv) < 1e-9:
            if abs(a) > h:
                return False
        else:
            u, w = (-h - a) / dv, (h - a) / dv
            if u > w:
                u, w = w, u
            t0, t1 = max(t0, u), min(t1, w)
            if t0 > t1:
                return False
    return True


def main(perto=None):
    roads = load_roads()
    blds = load_buildings()
    water = Water()
    B = 32.0
    seg_grid = defaultdict(list)
    for rid, (cls, pts) in enumerate(roads):
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            for gx in range(math.floor(min(a[0], b[0]) / B), math.floor(max(a[0], b[0]) / B) + 1):
                for gz in range(math.floor(min(a[1], b[1]) / B), math.floor(max(a[1], b[1]) / B) + 1):
                    seg_grid[(gx, gz)].append((rid, i))
    bld_grid = defaultdict(list)
    for bi, b in enumerate(blds):
        bld_grid[(math.floor(b[0] / B), math.floor(b[1] / B))].append(bi)

    def segs_near(x, z, r):
        out = set()
        for gx in range(math.floor((x - r) / B), math.floor((x + r) / B) + 1):
            for gz in range(math.floor((z - r) / B), math.floor((z + r) / B) + 1):
                out.update(seg_grid.get((gx, gz), ()))
        return out

    # pontas soltas: sem marca de cruzamento, ponte ou túnel, longe de qualquer outra via
    ends = []   # (rid, which, x, z, y, dx, dz, cls)
    for rid, (cls, pts) in enumerate(roads):
        if cls not in MAX_GAP or len(pts) < 2:
            continue
        for which in (0, 1):
            e = pts[0] if which == 0 else pts[-1]
            if e[3] & 7:
                continue
            touch = False
            for (oid, j) in segs_near(e[0], e[1], HW[cls] + 9):
                if oid == rid:
                    continue
                a, b = roads[oid][1][j], roads[oid][1][j + 1]
                dx, dz = b[0] - a[0], b[1] - a[1]
                l2 = dx * dx + dz * dz
                t = 0.0 if l2 < 1e-9 else max(0.0, min(1.0, ((e[0] - a[0]) * dx + (e[1] - a[1]) * dz) / l2))
                if math.hypot(a[0] + dx * t - e[0], a[1] + dz * t - e[1]) < HW[cls] + 8.0:
                    touch = True
                    break
            if touch:
                continue
            pv = pts[1] if which == 0 else pts[-2]
            dx, dz = e[0] - pv[0], e[1] - pv[1]
            ln = math.hypot(dx, dz)
            if ln < 0.1:
                continue
            ends.append((rid, which, e[0], e[1], e[2], dx / ln, dz / ln, cls))
    end_grid = defaultdict(list)
    for k, e in enumerate(ends):
        end_grid[(math.floor(e[2] / B), math.floor(e[3] / B))].append(k)

    # pares de pontas que se olham, da mesma classe, mais perto primeiro
    cand = []
    for k, a in enumerate(ends):
        gap = MAX_GAP[a[7]]
        for gx in range(math.floor((a[2] - gap) / B), math.floor((a[2] + gap) / B) + 1):
            for gz in range(math.floor((a[3] - gap) / B), math.floor((a[3] + gap) / B) + 1):
                for m in end_grid.get((gx, gz), ()):
                    if m <= k:
                        continue
                    b = ends[m]
                    if b[0] == a[0] or b[7] != a[7]:
                        continue
                    vx, vz = b[2] - a[2], b[3] - a[3]
                    d = math.hypot(vx, vz)
                    if d < 1.0 or d > gap:
                        continue
                    ca = (a[5] * vx + a[6] * vz) / d
                    cb = -(b[5] * vx + b[6] * vz) / d
                    if abs(b[4] - a[4]) > 1.0 + d * 0.06:
                        continue
                    if ca >= math.cos(MAX_ANGLE) and cb >= math.cos(MAX_ANGLE):
                        cand.append((0, d, k, m))
                    elif d <= MAX_CURVE[a[7]] and ca > -0.2 and cb > -0.2:
                        # as duas apontam para o lado da outra ou para a frente (nunca para trás)
                        cand.append((1, d, k, m))
    def check(poly, cls, skip_ids, curve, max_hide):
        """Motivo para não ligar por este caminho (ou None) e os prédios que saem."""
        # nada de água no caminho
        if any(water.at(poly[i][0] + (poly[i + 1][0] - poly[i][0]) * t, poly[i][1] + (poly[i + 1][1] - poly[i][1]) * t)
               for i in range(len(poly) - 1) for t in (0.25, 0.5, 0.75)):
            return "agua", []
        # não cruza outra via no meio do caminho
        crosses = False
        for i in range(len(poly) - 1):
            s0, s1 = poly[i], poly[i + 1]
            for (oid, j) in segs_near((s0[0] + s1[0]) / 2, (s0[1] + s1[1]) / 2, math.dist(s0, s1) / 2 + HW[cls] + 2):
                if oid in skip_ids:
                    continue
                q, q2 = roads[oid][1][j], roads[oid][1][j + 1]
                t = seg_cross(s0, s1, (q[0], q[1]), (q2[0], q2[1]))
                if t is not None and (i > 0 or t > 0.02) and (i < len(poly) - 2 or t < 0.98):
                    crosses = True
                    break
                # nem passa colada no leito de outra via (curva por cima da rua do lado)
                if curve:
                    dx, dz = q2[0] - q[0], q2[1] - q[1]
                    l2 = dx * dx + dz * dz
                    for pt in (s0, s1):
                        tt = 0.0 if l2 < 1e-9 else max(0.0, min(1.0, ((pt[0] - q[0]) * dx + (pt[1] - q[1]) * dz) / l2))
                        if math.hypot(q[0] + dx * tt - pt[0], q[1] + dz * tt - pt[1]) < HW[cls] + HW[roads[oid][0]] + 1.0 and pt not in (poly[0], poly[-1]):
                            crosses = True
                            break
                if crosses:
                    break
            if crosses:
                break
        if crosses:
            return "cruza_via", []
        # prédios que ficam em cima do leito e da calçada da ligação
        grow = HW[cls] + CALCADA[cls] + 0.3
        block = []
        big = False
        xs = [p_[0] for p_ in poly]
        zs = [p_[1] for p_ in poly]
        for gx in range(math.floor((min(xs) - 40) / B), math.floor((max(xs) + 40) / B) + 1):
            for gz in range(math.floor((min(zs) - 40) / B), math.floor((max(zs) + 40) / B) + 1):
                for bi in bld_grid.get((gx, gz), ()):
                    x, z, w, dd, rot, kind = blds[bi]
                    c, s = math.cos(rot), math.sin(rot)

                    def loc(px, pz):
                        ux, uz = px - x, pz - z
                        return (ux * c - uz * s, ux * s + uz * c)
                    for i in range(len(poly) - 1):
                        la, lb = loc(*poly[i]), loc(*poly[i + 1])
                        if seg_hits_rect(la[0], la[1], lb[0], lb[1], w / 2 + grow - 0.6, dd / 2 + grow - 0.6):
                            block.append(bi)
                            if max(w, dd) > BIG or kind not in COMUNS or cls not in HIDE_CLS:
                                big = True
                            break
        if big or len(block) > max_hide:
            return ("predio_grande" if big else "muitos_predios"), []
        return None, block

    def add_cells(poly, rid, grow):
        # células por onde a ligação passa (com folga da largura): a via precisa aparecer lá
        for i in range(len(poly) - 1):
            steps = max(2, int(math.dist(poly[i], poly[i + 1]) / 8.0))
            for t in range(steps + 1):
                px = poly[i][0] + (poly[i + 1][0] - poly[i][0]) * t / steps
                pz = poly[i][1] + (poly[i + 1][1] - poly[i][1]) * t / steps
                for ox in (-grow, 0.0, grow):
                    for oz in (-grow, 0.0, grow):
                        extra[(math.floor((px + ox) / CELL), math.floor((pz + oz) / CELL))].add(rid)

    cand.sort()
    used = set()
    links, hidden = [], set()
    extra = defaultdict(set)
    skipped = defaultdict(int)
    kinds = [0, 0]
    for curve, d, k, m in cand:
        if k in used or m in used:
            continue
        a, b = ends[k], ends[m]
        pa, pb = (a[2], a[3]), (b[2], b[3])
        if curve:
            path = bezier((a[2], a[3]), (a[5], a[6]), (b[2], b[3]), (b[5], b[6]), d)
            if min_radius([pa] + path) < HW[a[7]] * 1.2 + 4.0:
                skipped["curva_fechada"] += 1
                continue
        else:
            path = [pb]
        poly = [pa] + path
        why, block = check(poly, a[7], (a[0], b[0]), curve, MAX_HIDE_CURVE if curve else MAX_HIDE)
        if why:
            skipped[why] += 1
            continue
        grow = HW[a[7]] + CALCADA[a[7]] + 0.3
        used.add(k)
        used.add(m)
        hidden.update(block)
        flat = []
        for i, pt in enumerate(path):
            y = a[4] + (b[4] - a[4]) * (i + 1) / len(path)
            flat += [round(pt[0], 3), round(y, 3), round(pt[1], 3)]
        links.append([a[0], a[1], b[0], b[1], flat])
        kinds[curve] += 1
        add_cells(poly, a[0], grow)
    # ---- pedaços soltos: ruas da cidade que não chegam em via nenhuma, nem por uma ligação
    par = list(range(len(roads)))

    def find(x):
        while par[x] != x:
            par[x] = par[par[x]]
            x = par[x]
        return x

    def union(a_, b_):
        a_, b_ = find(a_), find(b_)
        if a_ != b_:
            par[a_] = b_

    def segd(p_, q0, q1):
        dx, dz = q1[0] - q0[0], q1[1] - q0[1]
        l2 = dx * dx + dz * dz
        t = 0.0 if l2 < 1e-9 else max(0.0, min(1.0, ((p_[0] - q0[0]) * dx + (p_[1] - q0[1]) * dz) / l2))
        return math.hypot(q0[0] + dx * t - p_[0], q0[1] + dz * t - p_[1]), (q0[0] + dx * t, q0[1] + dz * t), t

    for rid, (cls, pts) in enumerate(roads):
        for i, p_ in enumerate(pts):
            for (oid, j) in segs_near(p_[0], p_[1], 14):
                if oid == rid or find(oid) == find(rid):
                    continue
                oc, op = roads[oid]
                if abs(op[j][2] - p_[2]) > 6 and (p_[3] & 6 or op[j][3] & 6):
                    continue
                if segd(p_, op[j], op[j + 1])[0] < HW[oc] + 1.5:
                    union(rid, oid)
                elif i < len(pts) - 1 and seg_cross((p_[0], p_[1]), (pts[i + 1][0], pts[i + 1][1]),
                                                    (op[j][0], op[j][1]), (op[j + 1][0], op[j + 1][1])) is not None:
                    union(rid, oid)
    for l in links:
        union(l[0], l[2])
    comps = defaultdict(list)
    for rid in range(len(roads)):
        comps[find(rid)].append(rid)

    def rlen(rid):
        pts = roads[rid][1]
        return sum(math.dist(pts[i][:2], pts[i + 1][:2]) for i in range(len(pts) - 1))
    comp_len = {k: sum(rlen(r) for r in c) for k, c in comps.items()}
    small = {k for k, c in comps.items() if comp_len[k] < FRAG_MAX and all(roads[r][0] in MAX_GAP for r in c)}
    linked_ends = {(l[0], l[1]) for l in links} | {(l[2], l[3]) for l in links}
    dropped = set()
    frag_links = 0
    for k in sorted(small, key=lambda k_: comp_len[k_]):
        best = []
        for rid in comps[k]:
            cls, pts = roads[rid]
            if len(pts) < 2:
                continue
            for which in (0, 1):
                if (rid, which) in linked_ends:
                    continue
                e = pts[0] if which == 0 else pts[-1]
                pv = pts[1] if which == 0 else pts[-2]
                fx, fz = e[0] - pv[0], e[1] - pv[1]
                fl_ = math.hypot(fx, fz)
                if fl_ < 0.1:
                    continue
                fx, fz = fx / fl_, fz / fl_
                # ponta que já encosta em outra via do mesmo pedaço não é ponta solta
                for (oid, j) in segs_near(e[0], e[1], FRAG_REACH + 12):
                    if find(oid) == k or find(oid) in small:
                        continue
                    oc, op = roads[oid]
                    if oc in (6, 7) or (op[j][3] | op[j + 1][3]) & 6:
                        continue
                    d, q, t = segd(e, op[j], op[j + 1])
                    if d < 1.0 or d > FRAG_REACH:
                        continue
                    vx, vz = (q[0] - e[0]) / d, (q[1] - e[1]) / d
                    if vx * fx + vz * fz < math.cos(FRAG_ANGLE):
                        continue
                    y = op[j][2] + (op[j + 1][2] - op[j][2]) * t
                    if abs(y - e[2]) > 1.0 + d * 0.06:
                        continue
                    best.append((d, rid, which, oid, q, y, cls))
        best.sort(key=lambda b_: b_[0])
        made = 0
        tried = set()
        for d, rid, which, oid, q, y, cls in best:
            if (rid, which) in tried or made >= 2:
                continue
            e = roads[rid][1][0] if which == 0 else roads[rid][1][-1]
            poly = [(e[0], e[1]), q]
            why, block = check(poly, cls, (rid, oid), False, 2)
            if why:
                continue
            tried.add((rid, which))
            hidden.update(block)
            links.append([rid, which, -1, -1, [round(q[0], 3), round(y, 3), round(q[1], 3)]])
            add_cells(poly, rid, HW[cls] + CALCADA[cls] + 0.3)
            made += 1
            frag_links += 1
        if made == 0:
            dropped.update(comps[k])

    out = {
        "_doc": "Gerado por tools/world/ligar_pontas.py: pontas de rua que se olham, ligadas (veja o cabeçalho do script).",
        "ligacoes": links,
        "sem_predio": sorted(hidden),
        "sem_via": sorted(dropped),
        "celulas": {"%d,%d" % k: sorted(v) for k, v in sorted(extra.items())},
    }
    (DIR / "ligacoes.json").write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")))
    by_cls = defaultdict(int)
    for l in links:
        by_cls[roads[l[0]][0]] += 1
    print("pontas soltas: %d · pares possíveis: %d · ligações: %d (%d retas, %d em curva, %d de pedaço solto) %s · prédios tirados: %d · deixados: %s"
          % (len(ends), len(cand), len(links), kinds[0], kinds[1], frag_links, dict(by_cls), len(hidden), dict(skipped)))
    print("pedaços soltos: %d (até %.0f m); %d ligados, %d vias tiradas (%.0f m de rua)"
          % (len(small), FRAG_MAX, len(small) - len({find(r) for r in dropped}), len(dropped), sum(rlen(r) for r in dropped)))
    if perto:
        qx, qz = perto
        for l in links:
            if math.hypot(l[4][-3] - qx, l[4][-1] - qz) < 150:
                print("  perto:", l)


if __name__ == "__main__":
    main((float(sys.argv[1]), float(sys.argv[2])) if len(sys.argv) > 2 else None)
