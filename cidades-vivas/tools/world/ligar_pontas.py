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
  tabuleiros  [via, índice do ponto, altura] para cruzamentos de pontes em nível.
  cotas       [via, índice do ponto, altura] para encontros de rodovias e estradas no solo.
  aneis       [primeiro trecho, último, dx, dz, fator UV] para fechar as ruas circulares.
  trechos.dat  UV longitudinal e tangentes nas emendas de uma mesma via de 160 em 160 m.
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
RUA, AVENIDA, VIELA, VICINAL = 0, 1, 2, 8
# distância máxima entre as duas pontas, por classe
MAX_GAP = {RUA: 80.0, AVENIDA: 130.0, VIELA: 40.0}
CALCADA = {RUA: 2.6, AVENIDA: 3.4, VIELA: 0.0, VICINAL: 0.0}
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
        self.low, self.high = float(meta["h_min"]), float(meta["h_max"])
        img = Image.open(io.BytesIO((DIR / "relevo.dat").read_bytes())).convert("RGBA")
        self.w, self.h = img.size
        self.px = img.load()

    def height(self, x, z):
        i = min(max(int(round((x - self.x0) / self.res)), 0), self.w - 1)
        j = min(max(int(round((z - self.z0) / self.res)), 0), self.h - 1)
        red, green = self.px[i, j][:2]
        return self.low + ((red << 8) | green) * (self.high - self.low) / 65535.0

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


def bake_seams(roads, dropped):
    """A divisão para carregar células não interrompe meio-fio, faixa ou textura.
    Cada registro tem a distância inicial e duas tangentes XZ (zero na ponta livre).
    """
    rows = [[0.0] * 5 for _ in roads]
    n = 0
    for rid in range(1, len(roads)):
        cls, pts = roads[rid]
        prev_cls, prev = roads[rid - 1]
        if (rid in dropped or rid - 1 in dropped or cls != prev_cls or len(prev) < 2 or
                len(pts) < 2 or prev[-1][:2] != pts[0][:2]):
            continue
        x, z = pts[0][:2]
        ax, az = x - prev[-2][0], z - prev[-2][1]
        bx, bz = pts[1][0] - x, pts[1][1] - z
        la, lb = math.hypot(ax, az), math.hypot(bx, bz)
        if min(la, lb) < 0.001 or ax * bx + az * bz < 0.5 * la * lb:
            continue
        dx, dz = ax / la + bx / lb, az / la + bz / lb
        length = math.hypot(dx, dz)
        rows[rid][1:3] = rows[rid - 1][3:5] = [dx / length, dz / length]
        rows[rid][0] = rows[rid - 1][0] + sum(math.dist(a[:2], b[:2]) for a, b in zip(prev, prev[1:]))
        n += 1
    with (DIR / "trechos.dat").open("wb") as stream:
        stream.write(struct.pack("<4sI", b"CVT1", len(rows)))
        for row in rows:
            stream.write(struct.pack("<5f", *row))
    print("Emendas contínuas:", n)
    # Em anéis o último trecho volta ao primeiro. Pequeno ajuste no
    # passo do tracejado de oito metros para completar um número inteiro.
    rings = []
    for rid, row in enumerate(rows):
        if not any(row[1:3]):
            first = rid
        if any(row[3:]) or rid == first or roads[rid][0] != RUA:
            continue
        head, tail = roads[first][1], roads[rid][1]
        if head[0][:3] != tail[-1][:3]:
            continue
        a, b = head[1], tail[-2]
        x, z = head[0][:2]
        da = math.dist(a[:2], (x, z))
        db = math.dist(b[:2], (x, z))
        if min(da, db) < 0.001:
            continue
        dx = (a[0] - x) / da + (x - b[0]) / db
        dz = (a[1] - z) / da + (z - b[1]) / db
        mag = math.hypot(dx, dz)
        if mag < math.sqrt(3.0):
            continue
        length = row[0] + sum(math.dist(a[:2], b[:2]) for a, b in zip(tail, tail[1:]))
        rings.append([first, rid, dx / mag, dz / mag, round(length / 8) * 8 / length])
    return rings


def level_road_ends(roads, dropped):
    """Mesma cota nas pontas de estradas em nível. Não unir túneis,
    viadutos nem passagens em níveis diferentes que coincidem em planta.
    """
    refs = defaultdict(list)
    for rid, (cls, pts) in enumerate(roads):
        if rid in dropped or cls not in (3, 4, 5, VICINAL) or len(pts) < 2:
            continue
        for index in (0, len(pts) - 1):
            x, z, y, flag = pts[index]
            if not flag & 6:
                refs[x, z].append((rid, index, y))
    fixes = []
    for group in refs.values():
        heights = [p[2] for p in group]
        if 0.001 < max(heights) - min(heights) <= 1:
            common = round(sum(heights) / len(heights), 4)
            fixes.extend([rid, index, common] for rid, index, _ in group)
    return fixes


def level_highways(roads, dropped, ground, fixes, links, junctions):
    """Regulariza o greide inclusive nas cabeceiras. Os níveis mínimos das
    pontes são preservados; o desnível é absorvido pelos acessos. A transição
    entre duas rampas também é limitada para a pista não formar uma quina.
    """
    refs = defaultdict(list)
    levels = {}
    edges, bends, ends = [], [], []
    corrected = {(rid, i): y for rid, i, y in fixes}
    last = None
    previous = None
    for rid, (cls, pts) in enumerate(roads):
        if rid in dropped or cls not in (3, 4) or len(pts) < 2:
            continue
        grade = 0.10 if cls == 3 else 0.08
        if last != pts[0][:2]:
            previous = None
        for i, p in enumerate(pts):
            key = p[:2]
            refs[key].append((rid, i))
            levels[key] = max(levels.get(key, -math.inf), corrected.get((rid, i), p[2]))
            if i in (0, len(pts) - 1) and not p[3] & 6:
                ends.append((key, HW[cls]))
            if i:
                distance = math.dist(last, key)
                if distance <= 0.001:
                    continue
                edges.append((last, key, grade * distance))
                if previous is not None:
                    bends.append((previous, last, key, math.dist(previous, last), distance))
                previous = last
            last = key
    # Patamar no cruzamento. A primeira fileira de asfalto da via de
    # acesso não pode chegar vários metros acima ou abaixo da principal.
    shared = [p for p, entries in refs.items() if len(entries) > 1
              and any(i == 0 for rid, i in entries)
              and any(0 < i < len(roads[rid][1]) - 1 for rid, i in entries)]
    # Duas extremidades que já dividem o mesmo pavimento.
    ends = [(p, hw) for p, hw in ends if len(refs[p]) == 1]
    for i, (a, wa) in enumerate(ends):
        for b, wb in ends[:i]:
            if math.dist(a, b) <= wa + wb and abs(levels[a] - levels[b]) <= 6:
                edges.append((a, b, 0.0))
                shared.extend((a, b))
    for center in shared:
        for point in levels:
            if 0 < math.dist(center, point) < 45:
                edges.append((center, point, 0.0))
    for _ in range(120):
        delta = 0.0
        for a, b, limit in edges:
            if levels[b] > levels[a]:
                a, b = b, a
            diff = levels[a] - limit - levels[b]
            if diff > 0:
                delta = max(delta, diff)
                levels[b] += diff
        for a, b, c, da, db in bends:
            limit = (levels[a] * db + levels[c] * da - 0.018 * da * db) / (da + db)
            if levels[b] < limit:
                delta = max(delta, limit - levels[b])
                levels[b] = limit
        if delta < 0.00001:
            break
    for key, entries in refs.items():
        y = round(levels[key], 4)
        for rid, i in entries:
            p = roads[rid][1][i]
            if abs(y - corrected.get((rid, i), p[2])) < 0.001:
                continue
            flag = p[3]
            if not flag & 2 and y - p[2] > 1.0:
                rise = y - ground.height(*key)
                if rise > -9.0:
                    flag &= ~4
                if rise > 9.0:
                    flag |= 2
            fixes.append([rid, i, y, flag])
            corrected[rid, i] = y
    # As entradas em T devem encontrar a cota do leito já regularizado.
    targets = {(a, e): (rid, i) for a, e, rid, i in junctions}
    for a, e, _, _, coords in links:
        if (a, e) not in targets:
            continue
        rid, i = targets[a, e]
        if (rid, i) not in corrected and (rid, i + 1) not in corrected:
            continue
        u, v = roads[rid][1][i:i+2]
        t = math.dist(u[:2], (coords[-3], coords[-1])) / math.dist(u[:2], v[:2])
        coords[-2] = round(corrected.get((rid, i), u[2]) * (1 - t) + corrected.get((rid, i + 1), v[2]) * t, 3)
    return fixes


def level_crossings(roads, dropped):
    """Encontros entre tabuleiros urbanos no mesmo nível. Propaga a maior cota do
    cruzamento até reencontrar o perfil original, com rampa máxima de 10%.
    O nó pela coordenada inclui também as duas cópias de cada emenda de célula.
    """
    import heapq

    grid = defaultdict(list)
    refs = defaultdict(list)
    costs = defaultdict(list)
    anchors = set()
    edges = set()
    count = 0

    def connect(a, b, cost):
        costs[a].append((b, cost))
        costs[b].append((a, cost))

    for rid, (cls, pts) in enumerate(roads):
        if rid in dropped or cls not in (RUA, AVENIDA):
            continue
        for i, p in enumerate(pts):
            if p[3] & 2:
                refs[p[:3]].append((rid, i))
        for a, b in zip(pts, pts[1:]):
            if not a[3] & b[3] & 2:
                continue
            a, b = a[:3], b[:3]
            length = math.dist(a[:2], b[:2])
            connect(a, b, length * 0.1)
            seen = set()
            for gx in range(math.floor(min(a[0], b[0])/32), math.floor(max(a[0], b[0])/32)+1):
                for gz in range(math.floor(min(a[1], b[1])/32), math.floor(max(a[1], b[1])/32)+1):
                    bucket = grid[gx, gz]
                    for oid, u, v in bucket:
                        if rid == oid or (oid, u, v) in seen:
                            continue
                        seen.add((oid, u, v))
                        t = seg_cross(a, b, u, v)
                        if t is None:
                            continue
                        s = seg_cross(u, v, a, b)
                        if s is None or abs((a[2]+t*(b[2]-a[2])) - (u[2]+s*(v[2]-u[2]))) > 2.5:
                            continue   # desnível de viaduto
                        dot = (b[0]-a[0])*(v[0]-u[0]) + (b[1]-a[1])*(v[1]-u[1])
                        if abs(dot) > 0.94*length*math.dist(u[:2], v[:2]):
                            continue   # continuação da mesma via
                        connect(a, b, 0.0)
                        connect(a, u, 0.0)
                        connect(a, v, 0.0)
                        anchors.update((a, b, u, v))
                        # Mantém a plataforma plana até a borda da via transversal.
                        for p, s0, width in ((a, t * length, HW[roads[oid][0]]),
                                             (b, (1-t) * length, HW[roads[oid][0]]),
                                             (u, s * math.dist(u[:2], v[:2]), HW[cls]),
                                             (v, (1-s) * math.dist(u[:2], v[:2]), HW[cls])):
                            if s0 < width + 0.8:
                                edges.add(p)
                        count += 1
                    bucket.append((rid, a, b))

    for p in edges:
        costs[p] = [(q, 0.0) for q, cost in costs[p]]
    heights = {p: p[2] for p in anchors}
    queue = [(-y, p) for p, y in heights.items()]
    heapq.heapify(queue)
    while queue:
        neg, p = heapq.heappop(queue)
        if -neg < heights[p]:
            continue
        for q, cost in costs[p]:
            y = -neg - cost
            if y > heights.get(q, q[2]):
                heights[q] = y
                heapq.heappush(queue, (-y, q))
    fixes = sorted([rid, i, round(y, 4)] for p, y in heights.items() for rid, i in refs[p])
    print("Pontes urbanas: %d cruzamentos, %d pontos nivelados" % (count, len(fixes)))
    return fixes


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
    dropped = set()
    def check(poly, cls, skip_ids, curve, max_hide, exact=False):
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
                if oid in skip_ids or oid in dropped:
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
                        if exact:
                            # Frente reta em T. O teste anterior arredondava as
                            # pontas e barrava até fachadas atrás da esquina.
                            dx, dz = lb[0] - la[0], lb[1] - la[1]
                            length = math.hypot(dx, dz)
                            if length < .001:
                                continue
                            dx, dz = dx / length, dz / length
                            hw, hd = w * .5, dd * .5
                            along = -(la[0] * dx + la[1] * dz)
                            aside = abs(la[0] * dz - la[1] * dx)
                            margin = abs(dx) * hw + abs(dz) * hd
                            if along < -margin or along > length + margin:
                                continue
                            if aside > grow + abs(dz) * hw + abs(dx) * hd:
                                continue
                            if min(abs(la[0]), abs(lb[0])) > hw + grow * abs(dz) and la[0] * lb[0] > 0:
                                continue
                            if min(abs(la[1]), abs(lb[1])) > hd + grow * abs(dx) and la[1] * lb[1] > 0:
                                continue
                            return "predio", []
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
    def is_seam(rid, end, p):
        other = rid + (1 if end else -1)
        return (0 <= other < len(roads) and other not in dropped and
                roads[other][1] and p[:2] == roads[other][1][0 if end else -1][:2])

    junctions = []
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
                if is_seam(rid, which, e) or e[3] & 4:
                    continue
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
                    best.append((d, rid, which, oid, q, y, cls, j))
        best.sort(key=lambda b_: b_[0])
        made = 0
        tried = set()
        for d, rid, which, oid, q, y, cls, j in best:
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
            junctions.append([rid, which, oid, j])
            add_cells(poly, rid, HW[cls] + CALCADA[cls] + 0.3)
            made += 1
            frag_links += 1
        if made == 0:
            dropped.update(comps[k])

    # A conexão em T é resolvida uma vez para todas as células, GPS e tráfego.
    # Um mesmo nó pode ter flag de cruzamento e ainda estar a metros do outro eixo.
    # Não prolongar cortes de 160 m, nem confundir ferrovia ou pista de pouso com rua.
    linked_ends = {(a, ea) for a, ea, *_ in links} | {(b, eb) for _, _, b, eb, _ in links if b >= 0}
    reached = defaultdict(int)
    new_segments = defaultdict(list)
    def record_segment(a, b):
        for gx in range(math.floor(min(a[0], b[0]) / B), math.floor(max(a[0], b[0]) / B) + 1):
            for gz in range(math.floor(min(a[1], b[1]) / B), math.floor(max(a[1], b[1]) / B) + 1):
                new_segments[gx, gz].append((a, b))

    for rid, ei, _, _, flat in links:
        a = roads[rid][1][-1 if ei else 0][:2]
        for i in range(0, len(flat), 3):
            b = (flat[i], flat[i+2])
            record_segment(a, b)
            a = b

    # Vicinais geradas até o acostamento da estrada principal: completar só o
    # acesso curto, sem redesenhar o perfil da estrada principal.
    reach_by_class = {RUA: 88.0, AVENIDA: 115.0, VIELA: 38.0, VICINAL: 16.0}
    pending = []
    recovered = defaultdict(int)

    def overlaps_link(a, q):
        return any(seg_cross(a, q, u, v) is not None
                   for gx in range(math.floor(min(a[0], q[0])/B), math.floor(max(a[0], q[0])/B)+1)
                   for gz in range(math.floor(min(a[1], q[1])/B), math.floor(max(a[1], q[1])/B)+1)
                   for u, v in new_segments.get((gx, gz), ()))

    for rid, (cls, pts) in enumerate(roads):
        if cls not in reach_by_class or rid in dropped or len(pts) < 2:
            continue
        reach = reach_by_class[cls]
        for ei, (e, prev) in enumerate(((pts[0], pts[1]), (pts[-1], pts[-2]))):
            if (rid, ei) in linked_ends or e[3] & 6:
                continue
            # Ignora as emendas sem percorrer todos os segmentos da vizinhança.
            if is_seam(rid, ei, e):
                continue
            x, z, y, flags = e
            length = math.dist(e[:2], prev[:2])
            if length < 0.1:
                continue
            dx, dz = (x-prev[0])/length, (z-prev[1])/length
            a = (x, z)
            ahead = (x + reach*dx, z + reach*dz)
            choices = []
            touches = False
            for oid, j in segs_near(x, z, reach):
                oc, other = roads[oid]
                if oid == rid or oid in dropped or oc in (6, 7, 9) or (cls != VIELA and oc == VIELA):
                    continue
                u, v = other[j], other[j+1]
                if (u[3] | v[3]) & 6:
                    continue
                d, q, t = segd(a, u, v)
                if d < 0.5 and abs(u[2]+(v[2]-u[2])*t-y) < 2.5:
                    touches = True
                    break
                if d > reach:
                    continue
                hit = seg_cross(a, ahead, u, v)
                if hit is not None and hit > 0.001:
                    d = hit * reach
                    q = x + dx*d, z + dz*d
                    _, q, t = segd(q, u, v)
                if d < 0.5 or d > reach:
                    continue
                cosine = ((q[0]-x)*dx + (q[1]-z)*dz) / d
                if cosine < (0.38 if d < 22.0 else 0.78):
                    continue
                # Para uma curva moderada, pode atingir também a extremidade
                # de outro trecho. Não unir duas paralelas com uma diagonal longa.
                if hit is None and d > 22 and t not in (0.0, 1.0):
                    continue
                ty = u[2] + (v[2]-u[2])*t
                if abs(ty-y) > 0.65 + d*0.085 or (cls == VICINAL and abs(ty-y) > 0.1 * d):
                    continue
                choices.append((d * (2.1 - 1.1*cosine), d, oid, q, ty, j))
            if touches:
                continue
            for _, d, oid, q, ty, j in sorted(choices)[:8]:
                if any(water.at(x+(q[0]-x)*k/steps, z+(q[1]-z)*k/steps)
                       for steps in [max(2, math.ceil(d / 4))] for k in range(1, steps)):
                    continue
                # A ligação ocupa também a largura da rua. Sem demolir novas casas.
                why, block = check([a, q], cls, (rid, oid), False, 0)
                if why in ("predio_grande", "muitos_predios") and d <= 25.0:
                    pending.append((a, q, cls, rid, ei, oid, j, ty))
                if why or block or overlaps_link(a, q):
                    continue
                links.append([rid, ei, -1, -1, [round(q[0], 3), round(ty, 3), round(q[1], 3)]])
                junctions.append([rid, ei, oid, j])
                record_segment(a, q)
                add_cells([a, q], rid, 68.0 if cls == VICINAL else HW[cls] + CALCADA[cls] + 0.3)
                reached[cls] += 1
                break
    # As avenidas geradas param antes da borda da região desenhada à mão.
    # Só prolongar a ponta voltada para a continuação real da mesma avenida.
    city = json.loads((ROOT / "data/cities/porto_aurora.json").read_text())
    pa = json.loads((DIR / "mundo.json").read_text())["fatia_porto_aurora"]
    used = {(a, e) for a, e, *_ in links} | {(b, e) for _, _, b, e, _ in links if b >= 0}
    for street in city["ruas"]:
        for q, other in ((street["de"], street["ate"]), (street["ate"], street["de"])):
            if min(abs(q[k % 2] - border) for k, border in enumerate(pa)) > 12.:
                continue
            length = math.dist(q, other)
            aim = ((q[0] - other[0])/length, (q[1] - other[1])/length)
            choices = []
            for rid, _ in segs_near(*q, 30.):
                cls, pts = roads[rid]
                if rid in dropped or cls not in (AVENIDA, RUA) or len(pts) < 2:
                    continue
                for side, (a, b) in enumerate(((pts[0], pts[1]), (pts[-1], pts[-2]))):
                    if (rid, side) in used or a[3] & 6 or is_seam(rid, side, a):
                        continue
                    dist = math.dist(q, a[:2])
                    if not .5 < dist < 30.:
                        continue
                    if sum((a[k] - q[k])*aim[k] for k in (0, 1)) < dist * .995:
                        continue
                    if sum((b[k] - a[k])*aim[k] for k in (0, 1)) < math.dist(b[:2], a[:2])*.98:
                        continue
                    choices.append((dist, rid, side, a))
            if choices:
                _, rid, side, a = min(choices)
                # A rua da fatia tem cota de referência zero no RoadNet. No
                # renderer e na física o asfalto urbano segue o relevo local.
                links.append([rid, side, -1, -1, [q[0], 0., q[1]]])
                used.add((rid, side))
                add_cells([a[:2], q], rid, HW[roads[rid][0]] + CALCADA[roads[rid][0]] + .3)
    # Segunda passagem sem alterar os eixos já aprovados. Encaixa o
    # retângulo real do passeio nos trechos curtos junto às fachadas.
    for a, q, cls, rid, ei, oid, j, ty in pending:
        if (rid, ei) in used or overlaps_link(a, q):
            continue
        why, _ = check([a, q], cls, (rid, oid), False, 0, exact=True)
        if why:
            continue
        dx, dz = q[0] - a[0], q[1] - a[1]
        w = HW[cls] / math.hypot(dx, dz)
        if any(water.at(a[0] + t * dx - dz * k, a[1] + t * dz + dx * k)
               for t in (0., .25, .5, .75, 1.) for k in (-w, w)):
            continue
        links.append([rid, ei, -1, -1, [round(q[0], 3), round(ty, 3), round(q[1], 3)]])
        junctions.append([rid, ei, oid, j])
        used.add((rid, ei))
        record_segment(a, q)
        add_cells([a, q], rid, 68.0 if cls == VICINAL else HW[cls] + CALCADA[cls] + 0.3)
        recovered[cls] += 1

    # As transversais da Orla têm um cruzamento intermediário antes da
    # avenida. Mantê-lo aberto em vez de terminar nas duas faces da quadra.
    tweaks = json.loads((DIR / "ajustes_viarios.json").read_text())
    for pair in tweaks["corredores"]:
        rid, ei = pair["via"], pair["ponta"]
        oid, side = pair["continua"], pair["lado"]
        if max(rid, oid) >= len(roads):
            continue
        p, t = roads[rid][1][-ei], roads[oid][1][-side]
        if math.dist(p[:2], pair["origem"]) > .05 or math.dist(t[:2], pair["destino"]) > .05:
            continue
        # A nova travessia termina no eixo já corrigido do cruzamento,
        # inclusive se a outra face recebeu uma pequena extensão.
        target = next((row for row in junctions if row[:2] == [oid, side]), None)
        if target and target[2] == rid:
            # A avenida já alcançou esta ponta. Prolongar a rua estreita
            # até a avenida evita recobrir as duas pistas com outro leito.
            links[:] = [row for row in links if row[:2] != [oid, side]]
            junctions.remove(target)
            target = None
        if target is not None:
            flat = next(row[4] for row in links if row[:2] == [oid, side])
            t = (flat[-3], flat[-1], flat[-2])
        dest = target[2] if target else oid
        poly = [p[:2], t[:2]]
        why, _ = check(poly, roads[rid][0], (rid, oid, dest, pair['cruza']), False, 0, exact=True)
        if why:
            raise ValueError(f"Corredor {rid} → {oid} obstruído por {why}")
        links[:] = [row for row in links if row[:2] != [rid, ei]]
        junctions[:] = [row for row in junctions if row[:2] != [rid, ei]]
        if target:
            junctions.append([rid, ei, *target[2:]])
        flat = [round(t[0], 3), round(t[2], 3), round(t[1], 3)]
        links.append([rid, ei, -1 if target else oid, -1 if target else side, flat])
        add_cells(poly, rid, HW[roads[rid][0]] + CALCADA[roads[rid][0]] + .3)
    # A Travessa 130 contorna a quadra até o início da Rua 42. A rua de
    # destino já tem um retorno, por isso referenciamos seu segmento original.
    for pair in tweaks.get("curvas", []):
        rid, ei = pair["via"], pair["ponta"]
        oid, side = pair["continua"], pair["lado"]
        if max(rid, oid) >= len(roads) or rid in dropped or oid in dropped:
            continue
        p, q = roads[rid][1][-ei], roads[oid][1][-side]
        if math.dist(p[:2], pair["origem"]) > .05 or math.dist(q[:2], pair["destino"]) > .05:
            continue
        if any(row[:2] == [rid, ei] or row[2:4] == [rid, ei] for row in links):
            continue
        a, b = pair["controle"]
        poly = [p[:2]]
        flat = []
        for step in range(1, 17):
            t = step / 16
            u = 1 - t
            x, z = (u**3*p[i] + 3*u*u*t*a[i] + 3*u*t*t*b[i] + t**3*q[i] for i in (0, 1))
            poly.append((x, z))
            flat.extend((round(x, 3), round(u*p[2] + t*q[2], 3), round(z, 3)))
        cls = roads[rid][0]
        why, _ = check(poly, cls, (rid, oid), True, 0, exact=True)
        if why or min_radius(poly) < 12.0:
            raise ValueError(f"Curva {rid} → {oid} inválida ({why or 'raio'})")
        links.append([rid, ei, -1, -1, flat])
        junctions.append([rid, ei, oid, len(roads[oid][1]) - 2 if side else 0])
        add_cells(poly, rid, HW[cls] + CALCADA[cls] + .3)
    print("Conexões recuperadas junto às fachadas:", dict(recovered))
    print("Novas entradas em T por classe:", dict(reached))
    out = {
        "aneis": bake_seams(roads, dropped),
        "cotas": level_highways(roads, dropped, water, level_road_ends(roads, dropped), links, junctions),
        "entroncamentos": junctions,
        "tabuleiros": level_crossings(roads, dropped),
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
