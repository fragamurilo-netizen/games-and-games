#!/usr/bin/env python3
"""Gera o grafo de navegação de Costa Verde a partir das vias finais do jogo.

Uso: python3 tools/world/gps.py
O custo de cruzar centenas de milhares de segmentos fica aqui, fora da partida.
CVG1: cabeçalho, posições xyz, arestas (a, b, nome e permissões), índice espacial.
"""
from collections import defaultdict, Counter
from pathlib import Path
from tempfile import TemporaryDirectory
import json
import math
import struct

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "data/world"
FORWARD, BACK, WALK = 16, 32, 64
WIDTH = (5.2, 8.5, 1.6, 6.0, 11.0, 3.6, 3.0, 30.0, 2.8, 1.2)
BUCKET = 32


def load():
    meta = json.loads((DATA / "mundo.json").read_text())
    links = json.loads((DATA / "ligacoes.json").read_text())
    excluded = set(links["sem_via"])
    raw = (DATA / "vias.dat").read_bytes()
    count = struct.unpack_from("<I", raw, 4)[0]
    assert count == meta["contagem"]["vias"]
    offsets = struct.unpack_from(f"<{count}I", raw, 8)
    fixes = {(i, j): entry for i, j, *entry in links["cotas"] + links["tabuleiros"]}
    extra = {}
    for i, end, _, _, flat in links["ligacoes"]:
        extra[i, end] = [(*p, 0) for p in zip(flat[::3], flat[2::3], flat[1::3])]
    for i, off in enumerate(offsets):
        at = 12 + 4 * count + off
        cls, _, name, n = struct.unpack_from("<BBHH", raw, at)
        if i in excluded or cls in (6, 7):
            continue
        pts = list(reversed(extra.get((i, 0), ())))
        for j in range(n):
            x, z, h, flags = struct.unpack_from("<fffB", raw, at + 6 + 13*j)
            if (i, j) in fixes:
                values = fixes[i, j]
                h = values[0]
                if len(values) > 1:
                    flags = values[1]
            pts.append((x, z, h, flags))
        pts.extend(extra.get((i, 1), ()))
        mask = 0 if cls in (2, 9) else FORWARD | BACK
        if cls not in (3, 4):
            mask |= WALK
        yield pts, name * 256 + mask + cls

    # Mesmo sentido das faixas de RoadNet. A numeração de nomes da fatia
    # continua a tabela do estado, sem duplicar os nomes no binário.
    first = len(meta["nomes_vias"])
    city = json.loads((ROOT / "data/cities/porto_aurora.json").read_text())
    for i, street in enumerate(city["ruas"]):
        a, b = street["de"], street["ate"]
        f, r = street["faixas"]
        mask = WALK | (FORWARD if f else 0) | (BACK if r else 0)
        yield [(*a, 0, 0), (*b, 0, 0)], (first + i) * 256 + mask + int(f + r >= 4)


def fraction(p, a, b):
    x, z = b[0] - a[0], b[1] - a[1]
    t = ((p[0] - a[0])*x + (p[1] - a[1])*z) / max(x*x + z*z, 1e-12)
    return max(0., min(t, 1.))


def interpolate(a, b, t):
    return tuple(a[i] + (b[i] - a[i])*t for i in range(3))


def simplify(points):
    # Preserva cruzamentos e transições de ponte e túnel. Em curvas, o eixo
    # simplificado fica a até 30 cm da projeção na planta.
    keep = {0, len(points) - 1}
    for i in range(1, len(points) - 1):
        if (points[i][3] ^ points[i-1][3] | points[i][3] ^ points[i+1][3]) & 6:
            keep.add(i)
    order = sorted(keep)
    stack = list(zip(order, order[1:]))
    while stack:
        i, j = stack.pop()
        a, b = points[i], points[j]
        error, mid = 1., None
        for k in range(i + 1, j):
            p = points[k]
            x, z, y = interpolate(a, b, fraction(p, a, b))
            d = max(((p[0]-x)**2 + (p[1]-z)**2) / .09, abs(p[2]-y) / 1.0)
            if d > error:
                mid, error = k, d
        if mid is not None:
            keep.add(mid)
            stack.extend(((i, mid), (mid, j)))
    return [points[i] for i in sorted(keep)]


def tiles(a, b, step):
    for x in range(math.floor(min(a[0], b[0])/step), math.floor(max(a[0], b[0])/step) + 1):
        for z in range(math.floor(min(a[1], b[1])/step), math.floor(max(a[1], b[1])/step) + 1):
            yield x, z


def crossing(a, b, c, d):
    rx, rz = b[0] - a[0], b[1] - a[1]
    sx, sz = d[0] - c[0], d[1] - c[1]
    den = rx*sz - rz*sx
    if abs(den) < 1e-8:
        return
    ux, uz = c[0] - a[0], c[1] - a[1]
    t, u = (ux*sz - uz*sx)/den, (ux*rz - uz*rx)/den
    if 0 <= t <= 1 and 0 <= u <= 1:
        x, z, y = interpolate(a, b, t)
        depth = c[2] + (d[2] - c[2])*u
        if abs(depth - y) <= 2.5:
            return t, u, (x, z, (y + depth)/2)


def split():
    # Mesma regra do StreetGraph, inclusive nos cruzamentos em desnível.
    grid = defaultdict(list)
    segs = []
    cuts = defaultdict(list)
    ends = []
    for rid, (pts, mode) in enumerate(load()):
        line = simplify(pts)
        for i, (a, b) in enumerate(zip(line, line[1:])):
            if (a[0]-b[0])**2 + (a[1]-b[1])**2 < .0001:
                continue
            index = len(segs)
            segs.append((a, b, mode, rid))
            if i == 0:
                ends.append((a, index))
            if i == len(line) - 2:
                ends.append((b, index))
            seen = set()
            for k in tiles(a, b, BUCKET):
                for j in grid[k]:
                    if j in seen:
                        continue
                    seen.add(j)
                    c, d, other, road = segs[j]
                    if road == rid or (a[3] & b[3] & 4) or (c[3] & d[3] & 4):
                        continue
                    hit = crossing(a, b, c, d)
                    if hit:
                        t, u, p = hit
                        cuts[index].append((t, p))
                        cuts[j].append((u, p))
                grid[k].append(index)
    # Pontas em T que encostam no bordo sem cruzar o eixo. Não ligar
    # ruas paralelas nem inventar passagem em desnível.
    tees = []
    for p, i in ends:
        a, b, mode, road = segs[i]
        if p[3] & 4 or any(math.dist(pt, p[:3]) < 1. for _, pt in cuts[i]):
            continue
        best, closest = 12., None
        gx, gz = math.floor(p[0]/BUCKET), math.floor(p[1]/BUCKET)
        for x in range(gx - 1, gx + 2):
            for z in range(gz - 1, gz + 2):
                for j in grid.get((x, z), ()):
                    c, d, dest, other = segs[j]
                    if other == road or (c[3] & d[3] & 4):
                        continue
                    t = fraction(p, c, d)
                    q = interpolate(c, d, t)
                    dist = math.hypot(q[0]-p[0], q[1]-p[1])
                    if dist < best and dist <= WIDTH[dest & 15] + .15 and abs(p[2]-q[2]) <= 2.5:
                        best, closest = dist, (j, t, q)
        if closest:
            j, t, q = closest
            cuts[j].append((t, q))
            if best > .05:
                tees.append((p, q, mode) if p == b else (q, p, mode))
    for i, (a, b, mode, _) in enumerate(segs):
        prev = a
        for _, point in sorted(cuts.get(i, ())):
            yield prev, point, mode
            prev = point
        yield prev, b, mode
    yield from tees


def main():
    positions, edges = [], []
    lookup = defaultdict(list)
    buckets = defaultdict(list)
    def node(p):
        key = (round(p[0]*4), round(p[1]*4))
        for n in lookup[key]:
            if abs(positions[n][1]-p[2]) <= 2.5:
                return n
        n = len(positions)
        lookup[key].append(n)
        positions.append((p[0], p[2], p[1]))
        return n

    for a, b, meta in split():
        i, j = node(a), node(b)
        if i == j:
            continue
        for x, z in tiles(a, b, 96):
            buckets[x + 4096*z].append(len(edges))
        edges.append((i, j, meta))

    def components(mask):
        parents = list(range(len(positions)))

        def find(i):
            while parents[i] != i:
                parents[i] = parents[parents[i]]
                i = parents[i]
            return i

        for a, b, meta in edges:
            if meta & mask:
                parents[find(a)] = find(b)
        return [find(i) for i in range(len(positions))]

    # A BR-417 termina na margem do Jaraqui. Há uma travessia cadastrada,
    # não uma pista sobre o rio. Ligue os acessos da rede principal de cada
    # margem, sem confundir becos isolados com a entrada do terminal.
    roads = components(FORWARD | BACK)
    sizes = Counter(roads)
    world = json.loads((DATA / "mundo.json").read_text())
    terminals = []
    for index, ferry in enumerate(world["balsas"]):
        landing = []
        for side in ["de", "ate"]:
            x, z = ferry[side]
            nearby = [(i, math.hypot(a - x, b - z)) for i, (a, _, b) in enumerate(positions)
                      if sizes[roads[i]] > 1 and abs(a-x) < 200 and abs(b-z) < 200]
            if nearby:
                # Primeiro a rede com maior cobertura dentro do raio do terminal.
                i, _ = min(nearby, key=lambda it: (-sizes[roads[it[0]]], it[1]))
                landing.append(i)
        if len(landing) == 2:
            edges.append((*landing, index * 256 + FORWARD + BACK + WALK + 10))
            # O balcão de embarque e a placa do mapa usam os mesmos pontos da
            # rota. Salva também o sentido de saída para desembarcar dirigindo.
            stops = []
            for point in landing:
                adj = [b if a == point else a for a, b, m in edges
                       if point in (a, b) and (m & 15) != 10
                       and ((a == point and m & FORWARD) or (b == point and m & BACK))]
                origin = positions[point]
                neighbor = max((positions[i] for i in adj), key=lambda v: math.dist(v, origin))
                yaw = math.atan2(neighbor[0] - origin[0], neighbor[2] - origin[2])
                stops.append([round(float(v), 4) for v in (*origin, yaw)])
            terminals.append({"id": index, "acessos": stops})
    (DATA / "terminais.json").write_text(json.dumps(terminals, indent=2) + "\n")

    car, walk = components(FORWARD | BACK), components(WALK)
    keys, offsets, ids = sorted(buckets), [0], []
    for k in keys:
        ids.extend(buckets[k])
        offsets.append(len(ids))
    out = DATA / "gps.dat"
    with TemporaryDirectory(dir=DATA) as scratch:
        tmp = Path(scratch) / out.name
        with tmp.open("wb") as f:
            f.write(struct.pack("<4sIIII", b"CVG1", len(positions), len(edges), len(keys), len(ids)))
            for p in positions:
                f.write(struct.pack("<fff", *p))
            for e in edges:
                f.write(struct.pack("<III", *e))
            for values in (keys, offsets, ids, car, walk):
                f.write(struct.pack(f"<{len(values)}i", *values))
        tmp.replace(out)
    print("GPS:", len(positions), "nós,", len(edges), "trechos,", out.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
