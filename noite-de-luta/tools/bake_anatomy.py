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


def face_field(sex, region, age, base, triangles, groups):
    """Depth relative to the nasion, in half-widths of the face.

    Landmark numbers refer to HM08. Register *before* interpolating ages to
    keep the orbital rim, subnasale, mouth and chin from drifting. Sampling
    a single half leaves asymmetry and the silhouette to the live rig.
    """
    v = base.copy()
    morph = np.loadtxt(asset(f"targets/macrodetails/{region}-{sex}-{age}.target"))
    v[morph[:, 0].astype(int)] += morph[:, 1:]
    crown = v[list(groups["body"]), 1].max()
    eye = v[list(groups["joint-l-eye"])].mean(axis=0)
    chin = v[5296, 1]
    nasion = v[136, 2]
    half = abs(v[7037, 0])
    height, width = 385, 353
    face = triangles[v[triangles, 1].max(axis=1) >= chin]
    _, visible, depth = render(v, face, np.eye(3), (-1., 1., chin, crown), width, height)
    # Suppress deep hits in the eye sockets, lip seam, and under the jaw.
    # Keep enough of the skull for the light at grazing angles.
    y = np.linspace(crown, chin, height)
    floor = np.interp(y, [chin, v[523, 1], eye[1], crown-.24, crown],
                      [-.46, -.77, -.91, -.83, -1.1])
    z = (depth - nasion) / half
    valid = visible & (z > floor[:, None])
    surface = np.where(valid, z, 0.0)
    surface = gaussian_filter(surface, 3.4) / np.maximum(gaussian_filter(valid.astype(float), 3.4), 1.e-6)
    # A continuous width profile stops the edge of an ear, the neck or
    # a missing triangle from pulling an entire horizontal scanline.
    anchors = [0, .18, .34, .48, .55, .67, .79, .87, .94, 1]
    radius = [.54, .88, .98, .998, 1., .95, .862, .775, .65, .42]
    vv, uu = np.mgrid[0:1:121j, 0:1:49j]
    levels = [crown, eye[1], v[317, 1], v[523, 1], chin]
    assert np.all(np.diff(levels) < 0)
    h = np.interp(vv, [0., .48, .67, .79, 1.], levels)
    row = (crown - h) * ((height-1)/(crown-chin))
    r = gaussian_filter(np.interp(vv, anchors, radius), (2., 0.))
    x = (width-1) * .5 * (1 + uu * half * r)
    sample = map_coordinates(surface, [row, x], order=1)
    # Remove holes at the outer silhouette before the low-pass. The
    # individual editable landmarks provide the high frequencies.
    mask = map_coordinates(valid.astype(float), [row, x], order=1)
    outer = (uu > .64) | (vv < .14) | (vv > .92)
    envelope = -.48 * uu**2 - .34 * np.maximum(0., (.26-vv)/.26)**2
    sample = np.where(outer & (mask < .8), envelope, sample)
    sample = gaussian_filter(sample, (1.64, 1.76))
    # 16-bit fixed point avoids stepping in the derivatives used for lighting.
    data = np.clip(np.rint(sample * 16384.), -32768, 32767).astype("<i2")
    return base64.b64encode(data.tobytes()).decode()


def bake_cranium(vertices, triangles, groups):
    forms = [face_field(sex, region, age, vertices, triangles, groups)
             for sex in ("male", "female") for age in ("young", "old")
             for region in ("african", "asian", "caucasian")]
    data = {"half_width": 49, "height": 121, "forms": forms}
    (OUT/"cranial.json").write_text(json.dumps(data, indent=2)+"\n")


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
    bake_cranium(vertices, triangles, groups)
    if "--face-only" in sys.argv:
        sys.exit(0)
    weights = json.loads(asset("rigs/default_weights.mhw").read_text())["weights"]
    atlas = Image.new("RGB", (7*128, 10*192))
    for side, sex in enumerate(("male","female")):
        anchors = [bake(sex, vertices, triangles, groups, weights, k) for k in (0,.5,1)]
        for step in range(5):
            for col in range(7):
                tile = Image.blend(anchors[step//2][col], anchors[(step+1)//2][col], (step%2)*.5)
                atlas.paste(tile, (col*128, (side+2*step)*192))
    atlas.save(OUT/"body.png")
    fibers()
