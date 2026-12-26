"""Transfere a malha HM08 CC0 para o esqueleto e o molde de roupas de Cidades Vivas.

Usa NumPy, SciPy e fast-simplification. Recebe o JSON de referência exportado por
check_makehuman, a pasta de fontes HM08 e o caminho de destino (ver docs/ESTILO.md).
A ordem dos vértices e os quadriláteros do grupo body do OBJ são preservados, só
triangulados no sentido horário do Godot. Os LODs só fazem colapsos de aresta.
`atlas` diz de onde vem a pele de cada vértice: 0 corpo, 1 recorte da cabeça, 2 interior
da boca e das órbitas. As coordenadas de textura do OBJ entram em `uv`: os vértices das costuras ganham
cópias no fim da lista (`dup` aponta o original) e a ilha da cabeça é remapeada
para o recorte que tools/content/makehuman_pele.py grava em resolução cheia.
"""
from pathlib import Path
import json
import sys

import fast_simplification
import numpy as np
from scipy import sparse
from scipy.interpolate import RBFInterpolator
from scipy.spatial import cKDTree

from makehuman import frame, head_rect

ref = json.loads(Path(sys.argv[1]).read_text())
folder = Path(sys.argv[2])
out = Path(sys.argv[3])
verts, coords, groups, corners = [], [], {}, {}
for line in (folder / "base.obj").read_text().splitlines():
    if line.startswith("v "):
        verts.append([float(x) for x in line.split()[1:]])
    elif line.startswith("vt "):
        coords.append([float(x) for x in line.split()[1:3]])
    elif line.startswith("g "):
        group = groups.setdefault(line[2:], [])
        corner = corners.setdefault(line[2:], [])
    elif line.startswith("f "):
        group.extend(int(x.split("/")[0]) - 1 for x in line.split()[1:])
        corner.extend(int(x.split("/")[1]) - 1 for x in line.split()[1:])
coords = np.asarray(coords)
v = np.asarray(verts)
for origin in ("african", "asian", "caucasian"):
    t = np.loadtxt(folder / f"{origin}-male-young.target")
    v[t[:, 0].astype(int)] += t[:, 1:] / 3
src = {k[6:]: v[np.unique(ids)].mean(axis=0)
       for k, ids in groups.items() if k.startswith("joint-")}
quad = np.array(groups["body"]).reshape(-1, 4)
quad_uv = np.array(corners["body"]).reshape(-1, 4)
v = v[:quad.max() + 1]
assert len(v) == 13380 and len(quad) == 13378
faces = quad[:, [0, 2, 1, 0, 3, 2]].reshape(-1, 3)
rig = json.loads((folder / "default_weights.mhw").read_text())
assert rig["license"] == "CC0"
count = len(v)
xyz = np.array(ref["xyz"])
joints = np.array(ref["joints"])
nbody = ref["torso"]
hh = ref["hh"]
chin = ref["chin"]
weights = np.zeros((count, 60))
for name, data in rig["weights"].items():
    side = int(name.endswith(".R"))
    tag = name.split(".")[0]
    delta = side * 4
    if tag.startswith("finger"):
        digit, part = map(int, tag[6:].split("-"))
        bone = 30 + 15 * side + 3 * (digit - 1) + part - 1
    else:
        bone = next((i for key, i in [
            ("neck", 3), ("spine01", 2), ("spine02", 2), ("spine", 1), ("breast", 2),
            ("pelvis", 0), ("root", 0), ("jaw", 19), ("clavicle", 5 + delta),
            ("shoulder", 5 + delta), ("upperarm", 6 + delta), ("lowerarm", 7 + delta),
            ("wrist", 8 + delta), ("metacarpal", 8 + delta), ("upperleg", 13 + 3 * side),
            ("lowerleg", 14 + 3 * side), ("foot", 15 + 3 * side), ("toe", 28 + side)
        ] if tag.startswith(key)), 4)
    pairs = np.array(data)
    if not pairs.size:
        continue
    pairs = pairs[pairs[:, 0] < count]
    ids = pairs[:, 0].astype(int)
    weights[ids, bone] += pairs[:, 1]
weights /= np.maximum(weights.sum(axis=1, keepdims=True), .00001)


def segment(a, b, c, d):
    """Repouso do osso no HM08 e no jogo. Preserva o raio no plano perpendicular."""
    t = (v - a) @ (b - a) / np.dot(b - a, b - a)
    return c + (v - a) @ frame(a, b).T @ frame(c, d) * .098 + t[:, None] * (d - c)


# Repouso original de braços abertos para braços baixos. Mantém os detalhes do rosto,
# das mãos e dos pés do modelo original, inclusive o lado interno das pálpebras.
core = v * .098
core[:, 1] = joints[13, 1] + (v[:, 1] - src["l-upper-leg"][1]) * .101
core[:, 2] -= .018
shape = np.zeros_like(v)
shape += core * weights[:, [0, 1, 2, 3, 5, 9]].sum(axis=1)[:, None]
head = np.copy(v)
key = [*v[[747, 523, 5072, 5054], 1], src["l-eye"][1], v[:, 1].max()]
head[:, 0] *= joints[20, 0] / src["l-eye"][0]
head[:, 1] = chin + np.interp(v[:, 1], key, [0, .212, .3, .355, .498, 1]) * hh
head[:, 1] += np.minimum(v[:, 1] - key[0], 0) * .1
head[:, 2] = (v[:, 2] - src["l-eye"][2]) * .099 + joints[20, 2]
shape += head * (weights[:, 4] + weights[:, 19])[:, None]
for side, mark in enumerate(["l-", "r-"]):
    for base, names in [(6 + 4 * side, ("shoulder", "elbow", "hand")),
                        (13 + 3 * side, ("upper-leg", "knee", "ankle"))]:
        for k in range(2):
            a, b = src[mark + names[k]], src[mark + names[k + 1]]
            i = base + k
            shape += segment(a, b, joints[i], joints[i+1]) * weights[:, i, None]
    wrist, finger = 8 + side * 4, 30 + side * 15
    a = [src[mark + "hand"]]
    b = [joints[wrist]]
    for j in range(5):
        for k in range(4):
            a.append(src[f"{mark}finger-{j+1}-{k+1}"])
            index = finger + 3*j + min(k, 2)
            pt = joints[index]
            if k == 3:
                pt = pt + .76 * (pt - joints[index-1])
            b.append(pt)
    hand = RBFInterpolator(np.array(a), np.array(b), smoothing=.016)(v)
    shape += hand * (weights[:, wrist] + weights[:, finger:finger+15].sum(axis=1))[:, None]
    ankle = 15 + 3*side
    foot = (v - src[mark+"ankle"]) * [.076, .091, .088] + joints[ankle]
    foot[:, 1] = np.maximum(foot[:, 1], .002)
    shape += foot * (weights[:, ankle] + weights[:, 28+side])[:, None]

# Os moldes não são renderizados. Só orientam as variações por idade, genes, roupas e pose.
parts = np.zeros(count, dtype=int)
parts[(weights[:, 4] + weights[:, 19]) > .35] = 1
parts[weights[:, [8,12]].sum(axis=1) + weights[:, 30:].sum(axis=1) > .52] = 2
parts[weights[:, [15,18,28,29]].sum(axis=1) > .45] = 3
controls = np.vstack([xyz, joints])
ids = np.zeros((count, 3), dtype=int)
mix = np.zeros((count, 3))


def bind(sel, pool):
    if not np.any(sel):
        return
    pool = np.array(pool)
    d, idx = cKDTree(controls[pool]).query(shape[sel], k=3)
    ids[sel] = pool[idx]
    w = 1 / (d*d + .00001)
    mix[sel] = w / w.sum(axis=1)[:, None]


# O molde dos braços fica próximo ao tórax. Separa por região anatômica para não
# amarrar o cotovelo à cintura nem uma coxa à outra.
native = np.array(ref["bones"]).reshape(-1, 4)
native_w = np.array(ref["weights"]).reshape(-1, 4)
strongest = native[np.arange(len(native)), native_w.argmax(axis=1)]
labels = np.argmax(weights, axis=1)
for i in range(19):
    sel = (parts == 0) & (labels == i)
    near = [0,1,2,3,5,9,13,16]
    for group in ([6,7,8], [10,11,12], [13,14,15], [16,17,18]):
        if i in group:
            near = group + ([0,1] if group[0] >= 13 else [group[0]-1])
    bind(sel, np.flatnonzero(np.isin(strongest[:nbody], near)))
bind(parts == 1, np.arange(nbody, len(xyz)))
for side in range(2):
    fingers = np.arange(30+side*15, 45+side*15)
    sx = (v[:, 0] > 0) == (side == 0)
    bind((parts == 2) & sx, len(xyz) + np.r_[8+side*4, fingers])
    bind((parts == 3) & sx, len(xyz) + np.array([15+side*3,28+side,14+side*3]))
assert np.allclose(mix.sum(axis=1), 1)

# Ajuste suave ao molde da costura, com as malhas de roupa preservadas por fora.
edges = np.vstack([quad[:, [k, (k+1) % 4]] for k in range(4)])
adj = sparse.csr_matrix((np.ones(len(edges)), edges.T), shape=(count,count))
adj = sparse.diags(1 / np.maximum(np.array(adj.sum(axis=1)).ravel(),1)) @ adj
fitted = np.einsum("ij,ijk->ik",mix, controls[ids])
offset = np.where((parts == 0)[:, None], fitted - shape, 0)
for _ in range(6):
    offset = adj @ offset * .67 + offset * .33
shape += offset
sel = parts == 0
shape[sel] = .55 * fitted[sel] + .45 * shape[sel]
for _ in range(2):
    shape[sel] = .66 * shape[sel] + .34 * (adj @ shape)[sel]
# O vestuário usa os pesos do molde de cada zona. Copiá-los sobre a HM08 evita que
# manga e braço se separem durante a animação. Falanges conservam seus pesos originais.
local = np.zeros((len(controls), 60))
for k in range(4):
    local[np.arange(len(native)), native[:, k]] += native_w[:, k]
transferred = np.einsum("ij,ijk->ik",mix,local[ids])
weights[parts <= 1] = transferred[parts <= 1]

# --- boca que abre. O molde do jogo tem a boca fechada e daria o mesmo peso aos dois lábios,
# que esticariam juntos. A costura entre o rosto e o interior da boca marca a linha de contato:
# dali para baixo (lábio, gengiva e fundo) vai com a mandíbula, dali para cima fica na cabeça,
# com a mudança diluída em quatro anéis de faces e nos cantos da boca.
uv_edges = np.vstack([quad_uv[:, [k, (k+1) % 4]] for k in range(4)])
_, isle_vt = sparse.csgraph.connected_components(
    sparse.csr_matrix((np.ones(len(uv_edges)), uv_edges.T), shape=(len(coords), len(coords))), directed=False)
isles = [set() for _ in range(count)]
for q, t in zip(quad.ravel().tolist(), quad_uv.ravel().tolist()):
    isles[q].add(int(isle_vt[t]))
face_isle = isle_vt[quad_uv[np.argmax(v[quad].mean(axis=1)[:, 1]), 0]]
inner = {i for i in set(isle_vt[quad_uv.ravel()].tolist()) if i != face_isle
         and all(parts[q] == 1 for q, t in zip(quad.ravel(), quad_uv.ravel()) if isle_vt[t] == i)}
bag = max(inner, key=lambda i: np.ptp(v[[q for q in range(count) if i in isles[q]], 0]))
lip_line = np.array([q for q in range(count) if bag in isles[q] and face_isle in isles[q]])
neighbors = [[] for _ in range(count)]
for a, b in edges.tolist():
    neighbors[a].append(b)
    neighbors[b].append(a)
ring = np.full(count, 99)
ring[lip_line] = 0
front = lip_line.tolist()
for step in range(1, 5):
    front = [b for a in front for b in neighbors[a] if ring[b] == 99 and bag not in isles[b]]
    ring[front] = step
ring[[q for q in range(count) if bag in isles[q]]] = 0
half = np.abs(v[lip_line, 0]).max()
# A linha de contato é um laço: de um canto da boca ao outro, um caminho corre pelo lábio de
# cima e o outro pelo de baixo. Com a boca fechada os dois têm quase a mesma altura, então o
# lado sai da ligação da malha (dois caminhos entre os cantos), não da altura de cada vértice.
on_line = set(lip_line.tolist())


def path(start, goal, blocked):
    parent = {start: start}
    queue = [start]
    for a in queue:
        for b in neighbors[a]:
            if b in on_line and b not in parent and b not in blocked:
                parent[b] = a
                queue.append(b)
    assert goal in parent, "linha dos lábios aberta"
    out = [goal]
    while out[-1] != start:
        out.append(parent[out[-1]])
    return out


left, right = lip_line[np.argmin(v[lip_line, 0])], lip_line[np.argmax(v[lip_line, 0])]
first = path(left, right, set())
second = path(left, right, set(first[1:-1]))


# A costura fica por dentro dos lábios, onde eles já se afastam: o caminho mais alto é o de cima.
upper, lower = (first, second) if v[first, 1].mean() > v[second, 1].mean() else (second, first)
assert v[upper, 1].mean() - v[lower, 1].mean() > .1 * np.ptp(v[lip_line, 1])
side = np.zeros(count, dtype=int)
side[upper[1:-1]] = 1
side[lower[1:-1]] = -1
queue = upper[1:-1] + lower[1:-1]
for a in queue:
    for b in neighbors[a]:
        if side[b] == 0:
            side[b] = side[a]
            queue.append(b)
below = side < 0
amount = np.array([1, 1, 1, .7, .35] + [0] * 95)[ring] * np.sqrt(np.clip(1 - (np.abs(v[:, 0]) / half) ** 2, 0, 1))
both = weights[:, 4] + weights[:, 19]
jaw = weights[:, 19] + (np.where(below, .92 * both, 0) - weights[:, 19]) * amount
weights[:, 19] = jaw
weights[:, 4] = both - jaw
# Sombra de dentro da boca: a face interna dos lábios escurece até a linha de contato.
shade = np.array([.8, .6, .3] + [0] * 97)[ring] * (ring < 99)
shade[[q for q in range(count) if bag in isles[q] and face_isle not in isles[q]]] = 0
bones = np.argsort(-weights,axis=1)[:, :4]
weights = np.take_along_axis(weights,bones,axis=1)
weights /= weights.sum(axis=1,keepdims=True)
assert np.isfinite(weights).all()

# Para cada colapso do simplificador guardamos o índice sobrevivente original. Assim
# todos os níveis compartilham exatamente os mesmos ossos, atributos e vértices.
def lod(ratio):
    _, _, collapse = fast_simplification.simplify(v,faces,target_reduction=ratio,return_collapses=True)
    remap = np.arange(count)
    for keep, drop in reversed(collapse):
        remap[drop] = remap[keep]
    result = remap[faces]
    return result[(result[:, 0] != result[:, 1]) & (result[:, 0] != result[:, 2]) & (result[:, 1] != result[:, 2])]


# --- costuras da textura. O primeiro par (vértice, vt) fica no índice original e
# os demais viram cópias no fim. `tex[i]` é o vt de cada entrada da lista final.
pair = {}
source = list(range(count))
tex = [-1] * count
for q, t in zip(quad.ravel().tolist(), quad_uv.ravel().tolist()):
    if (q, t) in pair:
        continue
    if tex[q] < 0:
        tex[q] = t
        pair[(q, t)] = q
    else:
        pair[(q, t)] = len(source)
        source.append(q)
        tex.append(t)
assert min(tex) >= 0
edges_uv = np.vstack([quad_uv[:, [k, (k+1) % 4]] for k in range(4)])
_, island_of_vt = sparse.csgraph.connected_components(
    sparse.csr_matrix((np.ones(len(edges_uv)), edges_uv.T), shape=(len(coords), len(coords))), directed=False)
island = island_of_vt[tex].tolist()
variants = [[i] for i in range(count)]
for i in range(count, len(source)):
    variants[source[i]].append(i)
split = np.array([pair[(q, t)] for q, t in zip(quad.ravel().tolist(), quad_uv.ravel().tolist())]).reshape(-1, 4)
faces_split = split[:, [0, 2, 1, 0, 3, 2]].reshape(-1, 3)
borrowed = {}
trees = {}


def borrow(vertex, isle):
    """Vértice sem cópia na ilha do triângulo: usa a coordenada do vizinho mais perto dela."""
    if (vertex, isle) not in borrowed:
        if isle not in trees:
            members = np.array([i for i in range(len(source)) if island[i] == isle])
            trees[isle] = (members, cKDTree(v[[source[i] for i in members]]))
        members, tree = trees[isle]
        near = int(members[tree.query(v[vertex])[1]])
        borrowed[(vertex, isle)] = len(source)
        variants[vertex].append(len(source))
        source.append(vertex)
        tex.append(tex[near])
        island.append(isle)
    return borrowed[(vertex, isle)]


def textured(tris):
    """Escolhe a cópia de cada canto para o triângulo de um LOD ficar numa ilha só."""
    out = []
    for tri in tris.tolist():
        best, cost = None, 1e9
        for a in variants[tri[0]]:
            for b in variants[tri[1]]:
                for c in variants[tri[2]]:
                    ua, ub, uc = coords[tex[a]], coords[tex[b]], coords[tex[c]]
                    k = np.abs(ua-ub).sum() + np.abs(ub-uc).sum() + np.abs(uc-ua).sum()
                    k += 10 * (len({island[a], island[b], island[c]}) - 1)
                    if k < cost:
                        best, cost = [a, b, c], k
        isles = [island[i] for i in best]
        if len(set(isles)) > 1:
            main = max(set(isles), key=isles.count)
            best = [i if island[i] == main else borrow(source[i], main) for i in best]
        out.append(best)
    return np.array(out)


levels = (faces_split, textured(lod(.56)), textured(lod(.84)))
source = np.array(source)
uv = coords[tex] * [1, -1] + [0, 1]
top = int(np.argmax(v[:, 1]))
rect = head_rect(coords[island_of_vt == island[top]])
atlas = (np.array(island) == island[top]).astype(int)
uv[atlas == 1] = (uv[atlas == 1] - rect[:2]) / (rect[2:] - rect[:2])
ids, mix, rest, parts = ids[source], mix[source], (shape - fitted)[source], parts[source]
shade = shade[source]
# Ilhas soltas dentro da cabeça (céu da boca e fundo das órbitas): 2, pintadas de escuro no jogo.
for isle in set(island):
    members = np.array(island) == isle
    if isle != island[top] and (parts[members] == 1).all():
        atlas[members] = 2
bones, weights = bones[source], weights[source]

lines = ['[gd_resource type="Resource" format=3]', '', '[resource]']
def add(name,kind,data):
    values = ", ".join(str(x) for x in data.astype(np.int32).ravel()) if kind in ("Int32","Byte") else ", ".join(f"{x:.7g}" for x in data.ravel())
    lines.append(f"metadata/{name} = Packed{kind}Array({values})")


add("ids","Int32",ids)
add("mix","Vector3",mix)
add("rest","Vector3",rest)
add("parts","Byte",parts)
add("bones","Int32",bones)
add("weights","Float32",weights)
add("uv","Vector2",uv)
add("atlas","Byte",atlas)
add("shade","Float32",shade)
add("dup","Int32",source[count:])
for level,indices in enumerate(levels):
    mask = parts[indices]
    fixed = (mask != 0).all(axis=1)
    feet = (mask == 3).all(axis=1)
    add(f"fixed{level}","Int32",indices[fixed & ~feet])
    add(f"feet{level}","Int32",indices[feet])
    add(f"body{level}","Int32",indices[~fixed])
    print(level, len(indices), np.bincount(parts), shape.min(axis=0), shape.max(axis=0), len(source), len(borrowed))
out.write_text("\n".join(lines) + "\n")
