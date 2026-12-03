"""Bake the 2D fighter lighting from MakeHuman HM08 (CC0). Requires numpy, scipy, Pillow.

Run from the game directory: python tools/bake_anatomy.py /tmp/makehuman-cache
Only the rendered skin surfaces used by the game are exported.
"""
import base64
import json
import sys
from pathlib import Path
from urllib.request import urlretrieve

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates

CACHE = Path(sys.argv[1])
CACHE.mkdir(parents=True, exist_ok=True)
OUT = Path(__file__).resolve().parents[1] / "assets/anatomy"
SOURCE = ("https://raw.githubusercontent.com/makehumancommunity/makehuman/"
          "a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data/")


def asset(path):
    local = CACHE / Path(path).name
    if not local.exists():
        urlretrieve(SOURCE + path, local)
    return local


def mesh():
    vertices, triangles, groups = [], [], {}
    for line in asset("3dobjs/base.obj").read_text().splitlines():
        fields = line.split()
        if fields[:1] == ["v"]:
            vertices.append(list(map(float, fields[1:])))
        elif fields[:1] == ["g"]:
            group = fields[1]
            groups[group] = set()
        elif fields[:1] == ["f"]:
            ids = [int(f.split("/")[0]) - 1 for f in fields[1:]]
            groups[group].update(ids)
            if group == "body":
                triangles.extend([ids[0], ids[i], ids[i + 1]] for i in range(1, len(ids) - 1))
    return np.array(vertices), np.array(triangles), groups


def normal(v):
    return v / np.maximum(1e-10, np.linalg.norm(v, axis=-1, keepdims=True))


def render(vertices, triangles, basis, bounds, width, height):
    """Orthographic z-buffer with interpolated surface normals and depth-based occlusion."""
    points = vertices @ np.array(basis).T
    xmin, xmax, ymin, ymax = bounds
    scale = (height - 1) / (ymax - ymin)
    xy = np.stack([(points[:, 0] - xmin) * (width - 1) / (xmax - xmin),
                   (ymax - points[:, 1]) * scale], axis=1)
    abc = points[triangles]
    normals = np.cross(abc[:, 1] - abc[:, 0], abc[:, 2] - abc[:, 0])
    # Projection coordinates can form a left-handed basis.
    normals *= np.sign(np.linalg.det(basis))
    vertex_normals = np.zeros_like(points)
    for corners in triangles.T:
        np.add.at(vertex_normals, corners, normals)
    vertex_normals = normal(vertex_normals)
    depth = np.full((height, width), -np.inf)
    surface = np.zeros((height, width, 3))
    for tri in triangles[normals[:, 2] > 0]:
        a, b, c = xy[tri]
        low = np.maximum(0, np.floor(np.minimum(np.minimum(a, b), c))).astype(int)
        high = np.minimum([width-1, height-1], np.ceil(np.maximum(np.maximum(a, b), c))).astype(int)
        if (high < low).any():
            continue
        xs, ys = low
        xe, ye = high + 1
        yy, xx = np.ogrid[ys:ye, xs:xe]
        bx, by = b - a
        cx, cy = c - a
        det = bx*cy - by*cx
        if abs(det) < 1.e-8:
            continue
        u = ((xx-a[0])*cy - (yy-a[1])*cx) / det
        v = ((yy-a[1])*bx - (xx-a[0])*by) / det
        w = 1-u-v
        z = w*points[tri[0], 2] + u*points[tri[1], 2] + v*points[tri[2], 2]
        region = depth[ys:ye, xs:xe]
        mask = (np.minimum(np.minimum(u, v), w) >= -1.e-6) & (z > region)
        region[mask] = z[mask]
        surface[ys:ye, xs:xe][mask] = (np.stack([w[mask], u[mask], v[mask]], axis=1)
                                         @ vertex_normals[tri])
    visible = np.isfinite(depth)
    iy, ix = distance_transform_edt(~visible, return_distances=False, return_indices=True)
    depth = depth[iy, ix]
    n = normal(surface[iy, ix])
    key = normal(np.array([-.62, .64, .46]))
    diffuse = np.maximum(0, n @ key)
    fill = np.maximum(0, n @ normal(np.array([.85, .25, -.2])))
    spec = np.maximum(0, n @ normal(key + [0, 0, 1])) ** 20
    cavity = np.maximum(0, gaussian_filter(depth, scale*.075) - depth)
    lum = (.51 + .63*diffuse + .19*fill + .14*spec) * np.exp(-1.8*cavity)
    return lum, visible, depth


def rectify(lum, mask, output_size):
    """Normalize each scanline so game geometry controls the silhouette."""
    height, width = lum.shape
    valid = mask.any(axis=1)
    left = np.argmax(mask, axis=1)
    right = width - 1 - np.argmax(mask[:, ::-1], axis=1)
    rows = np.arange(height)
    left = np.interp(rows, rows[valid], left[valid])
    right = np.interp(rows, rows[valid], right[valid])
    y, u = np.mgrid[0:height, 0:width]
    x = left[:, None] + u/(width-1)*(right-left)[:, None]
    values = map_coordinates(lum, [y, x], order=1)
    rgb = np.stack([values**.84, values, values**1.09], axis=2)
    return Image.fromarray(np.uint8(np.clip(rgb / 1.28, 0, 1)*255)).resize(output_size, Image.Resampling.LANCZOS)


def bake(sex, base, triangles, groups, weights, definition):
    v = base.copy()
    names = [(f"{region}-{sex}-young", 1/3) for region in ("asian", "african", "caucasian")]
    names.append((f"universal-{sex}-young-maxmuscle-averageweight", .12 + .85 * definition))
    names.append((f"universal-{sex}-young-averagemuscle-maxweight", .57 * (1 - definition)**2))
    for name, amount in names:
        target = np.loadtxt(asset(f"targets/macrodetails/{name}.target"))
        v[target[:, 0].astype(int)] += amount * target[:, 1:]
    def joint(name):
        return v[list(groups["joint-" + name])].mean(axis=0)
    def select(prefixes, threshold=.36, side=None):
        total = np.zeros(len(v))
        for name, pairs in weights.items():
            if name.startswith(prefixes) and (side is None or name.endswith(side)):
                data = np.array(pairs)
                total[data[:, 0].astype(int)] += data[:, 1]
        return triangles[total[triangles].mean(axis=1) >= threshold]

    male = sex == "male"
    chin, crown = (6.84, 9.12) if male else (5.58, 7.71)
    head = triangles[v[triangles, 1].max(axis=1) > chin]
    shoulder, elbow, hand = (joint(name) for name in ("l-shoulder", "l-elbow", "l-hand"))
    hip, ankle = joint("l-upper-leg"), joint("l-ankle")
    torso = select(("spine", "breast", "clavicle", "neck", "pelvis", "shoulder"), .33)
    trunk_top = shoulder[1]+(.75 if male else .69)
    trunk_bottom = hip[1]+.22
    tiles = []
    for angle in (0, 57, 92, 134):
        a = np.deg2rad(angle)
        basis = [[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]]
        light, visible, _ = render(v, torso, basis, (-2.8, 2.8, trunk_bottom, trunk_top), 260, 280)
        tiles.append(rectify(light, visible, (128, 192)))
    for bones, upper, lower in [(("upperarm","lowerarm","shoulder","wrist"), shoulder, hand),
                                (("upperleg","lowerleg"), hip, ankle)]:
        axis = normal(upper-lower)
        right = normal(np.cross(axis, [0, 0, 1]))
        basis = [right, axis, normal(np.cross(right, axis))]
        limb = select(bones, .32, ".L")
        center = (upper+lower)/2
        extent = np.linalg.norm(upper-lower)/2
        light, visible, _ = render(v-center, limb, basis, (-1.25, 1.25, -extent, extent), 144, 300)
        tiles.append(rectify(light, visible, (128, 192)))
    # Skin in profile for the head in the ring. Keep the plane linear so the
    # existing nose, jaw, ears and hair silhouette can follow the same vertices.
    zmin, zmax = (-.48, 1.70) if male else (-.56, 1.54)
    light, visible, _ = render(v, head, [[0,0,1],[0,1,0],[-1,0,0]],
                               (zmin, zmax, chin, crown), 160, 192)
    tiles.append(Image.fromarray(np.uint8(np.clip(light / 1.28, 0, 1)*255)).convert("RGB").resize((128,192)))
    return tiles


def face_field(sex, region, base, triangles, groups):
    """Signed displacement from the cranial envelope, in registered landmark space."""
    v = base.copy()
    morph = np.loadtxt(asset(f"targets/macrodetails/{region}-{sex}-young.target"))
    v[morph[:, 0].astype(int)] += morph[:, 1:]
    scalp = v[list(groups["body"]), 1].max()
    eye = v[list(groups["joint-l-eye"])].mean(axis=0)
    jaw = v[list(groups["joint-jaw"])].mean(axis=0)
    chin = jaw[1] - .19
    face = triangles[v[triangles, 1].max(axis=1) >= chin]
    _, mask, z = render(v, face, np.eye(3), (-1.22, 1.22, chin, scalp), 273, 321)
    yy = np.linspace(scalp, chin, len(z))
    threshold = np.interp(yy, [chin, jaw[1]+.18, eye[1], scalp-.35, scalp],
                           [jaw[2]-.36, jaw[2]-.75, eye[2]-.76, .22, -.2])
    mask &= z > threshold[:, None]
    left = mask.argmax(axis=1)
    right = z.shape[1]-1-mask[:, ::-1].argmax(axis=1)
    valid = mask.any(axis=1)
    rows = np.arange(len(z))
    left = np.interp(rows, rows[valid], left[valid])
    right = np.interp(rows, rows[valid], right[valid])
    u, v_frac = np.meshgrid(np.linspace(0, 1, 73), np.linspace(0, 1, 89))
    nose_y = eye[1] - .42
    mouth_y = jaw[1]+.25
    y = np.interp(v_frac, [0, .48, .67, .79, 1], [scalp, eye[1], nose_y, mouth_y, chin])
    row = (scalp-y)/(scalp-chin)*(len(z)-1)
    x = np.interp(row, rows, left)*(1-u) + np.interp(row, rows, right)*u
    registered = map_coordinates(z, [row,x], order=1)
    relief = registered - gaussian_filter(registered, (9, 9))
    data = np.uint8(np.clip(np.rint(128+relief*345), 0, 255))
    return base64.b64encode(data.tobytes()).decode()


def fibers():
    """Grow strand bundles along a direction field and light their curved tangents."""
    rng = np.random.default_rng(117)
    n = 256
    atlas = Image.new("RGB", (3*n, 2*n))
    for kind in range(6):
        plate = Image.new("L", (n, n), 86)
        draw = ImageDraw.Draw(plate)
        for i in range(1900 if kind != 5 else 10000):
            x0, y0 = rng.uniform(-60,n+40), rng.uniform(-60,n+25)
            slope = .18*np.sin(x0*.021)+.32*np.cos(y0*.012)
            length = rng.uniform(27,95) if kind < 5 else rng.uniform(2,8)
            phase = .032*x0+.013*y0+rng.normal(0,.29)
            t = np.linspace(0,length,max(5,int(length/2)))
            x = x0 + slope*t + [2.,7.,7.,4.,8.,.55][kind]*np.sin(t*[.03,.08,.21,.40,.16,.16][kind]+phase)
            y = y0 + t + ([0,.5,4.,3.2,2.,0][kind])*np.cos(t*[0,.08,.21,.4,.16,0][kind]+phase)
            shade = rng.uniform(78,160)
            for j in range(1,len(t)):
                tangent = (x[j]-x[j-1])/max(.5,abs(y[j]-y[j-1]))
                gloss = np.exp(-((tangent+.38)/.44)**2)*np.sin(j*np.pi/len(t))
                draw.line((x[j-1], y[j-1], x[j], y[j]), fill=int(shade+gloss*67), width=1)
        atlas.paste(plate.convert("RGB"), (kind%3*n,kind//3*n))
    atlas.save(OUT/"fibers.png")


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    vertices, triangles, groups = mesh()
    weights = json.loads(asset("rigs/default_weights.mhw").read_text())["weights"]
    atlas = Image.new("RGB", (7*128, 10*192))
    faces = []
    for side, sex in enumerate(("male","female")):
        faces.extend(face_field(sex, region, vertices, triangles, groups)
                     for region in ("african", "asian", "caucasian"))
        anchors = [bake(sex, vertices, triangles, groups, weights, k) for k in (0,.5,1)]
        for step in range(5):
            for col in range(7):
                tile = Image.blend(anchors[step//2][col], anchors[(step+1)//2][col], (step%2)*.5)
                atlas.paste(tile, (col*128, (side+2*step)*192))
    atlas.save(OUT/"body.png")
    (OUT/"cranial.json").write_text(json.dumps({"width":73,"height":89,"forms":faces}))
    fibers()
