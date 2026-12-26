"""Converte os volumes HM08 (MakeHuman, CC0) para a topologia do jogo.

Na raiz do jogo, depois de importar o projeto:
    godot --headless --path . -- --tool=check_makehuman --referencia=/tmp/ref.json
    python3 tools/content/makehuman.py /tmp/ref.json /tmp/mh
A segunda pasta contém base.obj e os 24 *.target listados em docs/ESTILO.md.
Requer NumPy. Não importa o esqueleto, as faces auxiliares ou as texturas do OBJ.
"""
import json
import sys
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parents[2] / "assets/characters/makehuman.tres"


def head_rect(coords, size=2048, step=16):
    """Recorte da ilha da cabeça na textura de pele, [u0, v0, u1, v1] com a origem no alto.

    `coords` são os vt do OBJ (v para cima). A borda anda em blocos de `step` pixels
    da textura de `size`, com folga para o filtro não buscar fora do recorte.
    """
    lo = np.floor((coords.min(axis=0) * size - 6) / step) * step
    hi = np.ceil((coords.max(axis=0) * size + 6) / step) * step
    lo, hi = np.maximum(lo, 0) / size, np.minimum(hi, size) / size
    return np.array([lo[0], 1 - hi[1], hi[0], 1 - lo[1]])


def read_hm(folder, sex, stage):
    verts, groups = [], {}
    for line in (folder / "base.obj").read_text().splitlines():
        if line.startswith("v "):
            verts.append([float(s) for s in line.split()[1:]])
        elif line.startswith("g "):
            group = groups.setdefault(line[2:], [])
        elif line.startswith("f "):
            group.extend(int(s.split("/")[0]) - 1 for s in line.split()[1:])
    v = np.array(verts)
    # Mesmo ponto de partida para todas as pessoas. Os traços individuais são do jogo.
    for name in ("asian", "african", "caucasian"):
        target = np.loadtxt(folder / f"{name}-{sex}-{stage}.target")
        v[target[:, 0].astype(int)] += target[:, 1:] / 3
    joints = {k[6:]: v[np.unique(ids)].mean(axis=0)
              for k, ids in groups.items() if k.startswith("joint-")}
    q = v[np.array(groups["body"]).reshape(-1, 4)]
    # Os índices dos marcos vêm da topologia HM08, idêntica nos oito perfis.
    anchors = [747, 523, 5072, 5054] if sex == "male" else [747, 540, 343, 297]
    landmarks = [*v[anchors, 1], joints["l-eye"][1], q[:, :, 1].max()]
    return np.vstack((q[:, [0, 1, 2]], q[:, [0, 2, 3]])), joints, landmarks


def unit(a):
    return a / np.linalg.norm(a)


class Rays:
    """Interseção raio-triângulo. Pré-calcula arestas e normais uma vez por malha."""
    def __init__(self, tri):
        self.a, b, c = tri.transpose(1, 0, 2)
        self.ab, self.ac = b - self.a, c - self.a
        self.n = np.cross(self.ab, self.ac)

    def hit(self, p, d):
        det = self.n @ d
        t = np.einsum("ij,ij->i", self.a - p, self.n) / np.where(abs(det) > 1e-10, det, np.nan)
        ok = np.flatnonzero(t > 0)
        h = p - self.a[ok] + t[ok, None] * d
        u = np.einsum("ij,ij->i", np.cross(h, self.ac[ok]), self.n[ok])
        v = np.einsum("ij,ij->i", np.cross(self.ab[ok], h), self.n[ok])
        nn = np.einsum("ij,ij->i", self.n[ok], self.n[ok])
        return t[ok[(u >= -1e-12) & (v >= -1e-12) & (u + v <= nn + 1e-12)]]


def section(rays, p, d):
    # Diâmetro, para que a postura do esqueleto original não desloque o centro do anel.
    a, b = rays.hit(p, d), rays.hit(p, -d)
    return (a.min() + b.min()) * 0.5 if a.size and b.size else 0


def frame(a, b):
    axis = unit(b - a)
    side = unit(np.cross([0, 0, 1], axis))
    return np.stack((side, np.cross(axis, side)))


def body_target(ref, tri, joints):
    rays = Rays(tri)
    scale = tri[:, :, 1].max() - tri[:, :, 1].min()
    height = ref["height"]
    points, bones = np.array(ref["body"]), np.array(ref["joints"])
    delta = np.zeros_like(points)

    def move(i, vec, radius):
        r = np.linalg.norm(vec)
        if radius:
            # Resguarda volume de músculos, gordura, encaixe das roupas e das costuras.
            distance = np.clip(radius / scale - r / height, -0.17 * r / height, 0.17 * r / height)
            delta[i] = unit(vec) * distance

    # Entre os quadris e as axilas. Não desloca costuras nem o ponto da virilha.
    for row in ref["T"][1:8]:
        center = points[row].mean(axis=0)
        t = (center[1] - bones[13, 1]) / (bones[6, 1] - bones[13, 1])
        p = (1 - t) * joints["l-upper-leg"] + t * joints["l-shoulder"]
        p[0] = 0
        front, back = rays.hit(p, [0, 0, 1]), rays.hit(p, [0, 0, -1])
        if not front.size or not back.size:
            continue
        p[2] += (front.min() - back.min()) / 2
        for i in row:
            vec = points[i] - center
            vec[1] = 0
            hits = rays.hit(p, unit(vec))
            if hits.size:
                move(i, vec, hits.min())

    # No HM08 o braço está aberto e o antebraço avança. Transfere raio no plano local
    # do osso, não a posição absoluta, e deixa os pulsos e os tornozelos livres.
    for key, bone, names in [("A", 6, ("shoulder", "elbow", "hand")),
                             ("L", 13, ("upper-leg", "knee", "ankle"))]:
        chain = np.array([joints["l-" + name] for name in names])
        for row, other in zip(ref[key][0][1:-1], ref[key][1][1:-1]):
            center = points[row].mean(axis=0)
            k = int(center[1] < bones[bone + 1, 1])
            a, b = bones[bone + k:bone + k + 2]
            u, v = chain[k:k + 2]
            t = np.clip((center - a) @ (b - a) / np.sum((b - a) ** 2), 0, 1)
            p = u + (v - u) * t
            basis = frame(a, b).T @ frame(u, v)
            for i, mirror in zip(row, other):
                vec = points[i] - center
                move(i, vec, section(rays, p, unit(vec @ basis)))
                delta[mirror] = delta[i] * [-1, 1, 1]
    return delta


def face_target(ref, tri, joints, landmarks):
    # Marcos na linha média do HM08 em decímetros: queixo, boca, base e ponta do
    # nariz, olhos, coroa. A profundidade é relativa à linha do ouvido.
    size = landmarks[-1] - landmarks[0]
    ear = joints["l-eye"][2] - .303 * size
    rays = Rays(tri[(tri[:, :, 1].max(axis=1) > landmarks[0]) &
                    (tri[:, :, 2].max(axis=1) > ear)])
    head = np.array(ref["head"])
    delta = np.zeros(len(head))
    # Só compara com os triângulos que cobrem o ponto no plano frontal.
    lower, upper = rays.a.copy(), rays.a.copy()
    for edge in (rays.ab, rays.ac):
        lower = np.minimum(lower, rays.a + edge)
        upper = np.maximum(upper, rays.a + edge)
    for i, (x, y, z) in enumerate(head):
        if z < 0.09 or not 0.0 < y < 0.82:
            continue
        h = np.interp(y, ref["landmarks"], landmarks)
        ok = (x * size >= lower[:, 0]) & (x * size <= upper[:, 0]) & (h >= lower[:, 1]) & (h <= upper[:, 1])
        a = rays.a[ok]
        local = Rays(np.stack((a, a + rays.ab[ok], a + rays.ac[ok]), axis=1))
        hit = local.hit([x * size, h, ear], np.array([0, 0, 1]))
        if hit.size:
            delta[i] = np.clip(hit.max() / size - z, -.036, .036)
    # Dissipa o deslocamento antes da junção com o pescoço, das têmporas e dos
    # globos oculares. O encaixe de pálpebras e o movimento de piscar ficam intactos.
    for axis in (0, 1):
        d = delta.reshape(-1, 64)
        delta = ((np.roll(d, 1, axis) + 2 * d + np.roll(d, -1, axis)) / 4).ravel()
    x, y, z = head.T
    eyes = np.hypot(abs(x) - .137, y - .498)
    delta *= np.clip((eyes - .076) / .052, 0, 1) * np.clip((z - .1) / .14, 0, 1)
    delta *= np.clip(y / .06, 0, 1) * np.clip((.82 - y) / .12, 0, 1)
    # Os quatro primeiros anéis pertencem à união com o pescoço.
    delta[:4 * 64] = 0
    return delta


def main():
    ref = json.loads(Path(sys.argv[1]).read_text())
    lines = ['[gd_resource type="Resource" format=3]', '', '[resource]']
    for key, profile in ref.items():
        sex, stage = key.split("_")
        tri, joints, landmarks = read_hm(Path(sys.argv[2]), "male" if sex == "m" else "female", stage)
        body = body_target(profile, tri, joints)
        face = face_target(profile, tri, joints, landmarks)
        ids = np.flatnonzero(abs(face) > .0001)
        for name, kind, data in [("body", "Vector3", body.ravel()), ("ids", "Int32", ids),
                                  ("face", "Float32", face[ids])]:
            numbers = ", ".join(f"{round(n, 6) + 0:g}" for n in data)
            lines.append(f"metadata/{name}_{key} = Packed{kind}Array({numbers})")
    OUT.write_text("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
