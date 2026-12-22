class_name HorseBuilder
extends RefCounted
## Gera o corpo de um cavalo: malha lisa com esqueleto de 17 ossos (tronco, pescoço, cabeça, dois
## da cauda e três por perna), a partir da raça e da pelagem de `data/horses.json`. O tronco é uma
## superfície de seções (garupa, barriga, peito, cernelha), o pescoço e a cabeça seguem curvas, as
## pernas têm antebraço/gaskin, canela, quartela e casco com as juntas grossas. Crina, topete e
## cauda de pelo, orelhas, olhos, narinas. Pelagens com variação no pelo, pernas mais escuras ou
## calçadas, marcas na cara (estrela, frente aberta, filete), listra de mula, manchas de pampa e o
## rodado do tordilho. Arreio opcional: baixeiro, sela, estribos, barrigueira, cabeçada e rédeas.
## Convenção: cascos em y = 0, de frente para +Z, esquerda do cavalo = +X.

const RAIZ := 0
const PESCOCO := 1
const CABECA := 2
const CAUDA := 3
const CAUDA2 := 4
## pernas: 5 + perna * 3 + (0 = de cima, 1 = canela, 2 = quartela/casco)
const LF := 0
const RF := 1
const LH := 2
const RH := 3
const NAMES := ["raiz", "pescoco", "cabeca", "cauda", "cauda2",
	"perna_de_cima_ed", "canela_ed", "quartela_ed", "perna_de_cima_dd", "canela_dd", "quartela_dd",
	"perna_de_cima_et", "canela_et", "quartela_et", "perna_de_cima_dt", "canela_dt", "quartela_dt"]
const PARENTS := [-1, 0, 1, 0, 3, 0, 5, 6, 0, 8, 9, 0, 11, 12, 0, 14, 15]
const RING := 26
const BASE_H := 1.52     ## cernelha do molde

static var _mat: StandardMaterial3D
static var _mat_hair: StandardMaterial3D


static func leg_bone(leg: int, part: int) -> int:
	return 5 + leg * 3 + part


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.roughness = 0.58
		_mat.rim_enabled = true
		_mat.rim = 0.25
		_mat.rim_tint = 0.6
		_mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return _mat


static func material_hair() -> StandardMaterial3D:
	if _mat_hair == null:
		_mat_hair = StandardMaterial3D.new()
		_mat_hair.vertex_color_use_as_albedo = true
		_mat_hair.roughness = 0.85
		_mat_hair.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat_hair


# ------------------------------------------------------------------ esqueleto

## Juntas do molde (cernelha 1,52 m), em metros, no espaço do cavalo.
static func joints(s: float) -> Array:
	var j: Array = []
	j.resize(NAMES.size())
	j[RAIZ] = Vector3(0, 1.12, 0)
	j[PESCOCO] = Vector3(0, 1.36, 0.50)
	j[CABECA] = Vector3(0, 1.93, 0.93)
	j[CAUDA] = Vector3(0, 1.33, -0.93)
	j[CAUDA2] = Vector3(0, 0.98, -1.03)
	for leg in 4:
		var side := 1.0 if leg % 2 == 0 else -1.0
		var front := leg < 2
		if front:
			j[leg_bone(leg, 0)] = Vector3(0.165 * side, 1.02, 0.50)
			j[leg_bone(leg, 1)] = Vector3(0.155 * side, 0.52, 0.52)
			j[leg_bone(leg, 2)] = Vector3(0.150 * side, 0.20, 0.52)
		else:
			j[leg_bone(leg, 0)] = Vector3(0.175 * side, 1.00, -0.55)
			j[leg_bone(leg, 1)] = Vector3(0.160 * side, 0.58, -0.74)
			j[leg_bone(leg, 2)] = Vector3(0.150 * side, 0.20, -0.70)
	for i in j.size():
		j[i] = (j[i] as Vector3) * s
	return j


static func make_skeleton(s: float) -> Skeleton3D:
	var sk := Skeleton3D.new()
	sk.name = "esqueleto"
	var j := joints(s)
	for i in NAMES.size():
		sk.add_bone(NAMES[i])
		var par: int = PARENTS[i]
		if par >= 0:
			sk.set_bone_parent(i, par)
		var base: Vector3 = j[par] if par >= 0 else Vector3.ZERO
		var rest := Transform3D(Basis.IDENTITY, (j[i] as Vector3) - base)
		sk.set_bone_rest(i, rest)
		sk.set_bone_pose(i, rest)
	return sk


# ------------------------------------------------------------------ aparência

## Sorteia a aparência de um cavalo de uma raça (ou usa o que vier em `fixed`).
static func roll(rng: RandomNumberGenerator, breed_id: String, fixed: Dictionary = {}) -> Dictionary:
	var d: Dictionary = DB.horses.get("racas", {}).get(breed_id, {})
	var hr: Array = d.get("cernelha", [1.45, 1.55])
	var coats: Array = d.get("pelagens", ["castanho"])
	var marks: Array = DB.horses.get("marcas_cara", ["nenhuma"])
	var names: Array = DB.horses.get("nomes", ["Sereno"])
	var lk := {
		"raca": breed_id,
		"cernelha": rng.randf_range(float(hr[0]), float(hr[1])),
		"pelagem": coats[rng.randi() % coats.size()],
		"marca": marks[rng.randi() % marks.size()],
		"calcado": rng.randi() % 4,          # 0 nenhum, 1 uma pata, 2 as de trás, 3 as quatro
		"robustez": rng.randf_range(0.9, 1.1),
		"semente": rng.randi(),
		"nome": names[rng.randi() % names.size()],
		"sela": false,
	}
	if breed_id == "quarto_de_milha":
		lk["robustez"] = float(lk["robustez"]) * 1.08
	lk.merge(fixed, true)
	return lk


static func instantiate(lk: Dictionary) -> Node3D:
	var s := float(lk.get("cernelha", 1.52)) / BASE_H
	var root := Node3D.new()
	root.name = "cavalo"
	var sk := make_skeleton(s)
	root.add_child(sk)
	var mi := MeshInstance3D.new()
	mi.name = "malha"
	mi.mesh = build_mesh(lk)
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = sk.create_skin_from_rest_transforms()
	root.set_meta("s", s)
	return root


# ------------------------------------------------------------------ malha

class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var bones := PackedInt32Array()
	var w := PackedFloat32Array()
	var idx := PackedInt32Array()

	func add(p: Vector3, col: Color, bw: Array) -> int:
		var i := v.size()
		v.append(p)
		n.append(Vector3.ZERO)
		c.append(col)
		var tot := 0.0
		for e: Array in bw:
			tot += float(e[1])
		for k in 4:
			if k < bw.size():
				bones.append(int(bw[k][0]))
				w.append(float(bw[k][1]) / maxf(tot, 1e-4))
			else:
				bones.append(0)
				w.append(0.0)
		return i

	func tri(a: int, b: int, cc: int, facing: Vector3) -> void:
		if (v[b] - v[a]).cross(v[cc] - v[a]).dot(facing) > 0.0:
			idx.append_array([a, cc, b])
		else:
			idx.append_array([a, b, cc])

	func normals(from: int) -> void:
		## Normais lisas pelas faces, só dos vértices a partir de `from` (cada parte separada).
		for k in range(0, idx.size(), 3):
			var a := idx[k]
			if a < from:
				continue
			var b := idx[k + 1]
			var cc := idx[k + 2]
			var fn := (v[cc] - v[a]).cross(v[b] - v[a])
			n[a] += fn
			n[b] += fn
			n[cc] += fn
		for i in range(from, v.size()):
			n[i] = n[i].normalized() if n[i].length_squared() > 1e-14 else Vector3.UP

	func arrays() -> Array:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_BONES] = bones
		arr[Mesh.ARRAY_WEIGHTS] = w
		arr[Mesh.ARRAY_INDEX] = idx
		return arr


## Seção: centro, direção do eixo, meia-largura, meia-altura (em cima e embaixo), expoente da
## superelipse (2 = elipse, mais = mais quadrada) e pesos de osso.
static func _sec(c: Vector3, t: Vector3, hw: float, hh: float, bw: Array, hb := -1.0, ex := 2.2) -> Dictionary:
	return {"c": c, "t": t.normalized(), "hw": hw, "hh": hh, "hb": hh if hb < 0.0 else hb, "ex": ex, "bw": bw}


static func _ring_pt(sec: Dictionary, k: int, nseg: int) -> Vector3:
	var t: Vector3 = sec["t"]
	var side := Vector3.RIGHT
	if absf(t.dot(side)) > 0.95:
		side = Vector3.FORWARD
	var up := t.cross(side).normalized()
	side = up.cross(t).normalized()
	var th := TAU * float(k) / float(nseg)
	var cs := cos(th)
	var sn := sin(th)
	var e := 2.0 / float(sec["ex"])
	var x := signf(cs) * pow(absf(cs), e) * float(sec["hw"])
	var y := signf(sn) * pow(absf(sn), e) * (float(sec["hh"]) if sn >= 0.0 else float(sec["hb"]))
	return (sec["c"] as Vector3) + side * x + up * y


static func _mix_bw(a: Array, b: Array, t: float) -> Array:
	var acc := {}
	for e: Array in a:
		acc[int(e[0])] = float(acc.get(int(e[0]), 0.0)) + float(e[1]) * (1.0 - t)
	for e: Array in b:
		acc[int(e[0])] = float(acc.get(int(e[0]), 0.0)) + float(e[1]) * t
	var out: Array = []
	for k: int in acc:
		if float(acc[k]) > 0.001:
			out.append([k, acc[k]])
	out.sort_custom(func(x: Array, y: Array) -> bool: return float(x[1]) > float(y[1]))
	return out.slice(0, 4)


static func _densify(secs: Array, sub: int) -> Array:
	## Seções intermediárias (Catmull-Rom no centro, interpolação no resto): superfície mais lisa.
	if sub <= 1 or secs.size() < 2:
		return secs
	var out: Array = []
	var n := secs.size()
	for i in n - 1:
		var a: Dictionary = secs[i]
		var b: Dictionary = secs[i + 1]
		var p0: Vector3 = secs[maxi(i - 1, 0)]["c"]
		var p1: Vector3 = a["c"]
		var p2: Vector3 = b["c"]
		var p3: Vector3 = secs[mini(i + 2, n - 1)]["c"]
		for k in sub:
			var t := float(k) / float(sub)
			if k == 0:
				out.append(a)
				continue
			var c := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t)
			var st := smoothstep(0.0, 1.0, t)
			out.append({"c": c, "t": (a["t"] as Vector3).slerp(b["t"], t).normalized(),
				"hw": lerpf(a["hw"], b["hw"], st), "hh": lerpf(a["hh"], b["hh"], st), "hb": lerpf(a["hb"], b["hb"], st),
				"ex": lerpf(a["ex"], b["ex"], t), "bw": _mix_bw(a["bw"], b["bw"], t)})
	out.append(secs[n - 1])
	return out


static func _loft(b: Buf, secs_in: Array, paint: Callable, cap0 := true, cap1 := true, nseg := RING, sub := 3) -> void:
	var secs := _densify(secs_in, sub)
	var from := b.v.size()
	var rows: Array = []
	for sec: Dictionary in secs:
		var row := PackedInt32Array()
		for k in nseg:
			var p := _ring_pt(sec, k, nseg)
			row.append(b.add(p, paint.call(p), sec["bw"]))
		rows.append(row)
	for r in rows.size() - 1:
		var ra: PackedInt32Array = rows[r]
		var rb: PackedInt32Array = rows[r + 1]
		var ca: Vector3 = secs[r]["c"]
		var cb: Vector3 = secs[r + 1]["c"]
		for k in nseg:
			var k2 := (k + 1) % nseg
			var mid := (b.v[ra[k]] + b.v[rb[k2]]) * 0.5
			var facing := mid - (ca + cb) * 0.5
			b.tri(ra[k], ra[k2], rb[k2], facing)
			b.tri(ra[k], rb[k2], rb[k], facing)
	for e: int in ([0] if cap0 else []) + ([secs.size() - 1] if cap1 else []):
		var sec: Dictionary = secs[e]
		var row: PackedInt32Array = rows[e]
		var dir: Vector3 = (sec["t"] as Vector3) * (-1.0 if e == 0 else 1.0)
		var tip := (sec["c"] as Vector3) + dir * minf(float(sec["hw"]), float(sec["hh"])) * 0.55
		var ci := b.add(tip, paint.call(tip), sec["bw"])
		for k in nseg:
			b.tri(ci, row[k], row[(k + 1) % nseg], dir)
	b.normals(from)


static func _blob(b: Buf, c: Vector3, r: Vector3, col: Color, bw: Array, rows := 6, segs := 10) -> void:
	var from := b.v.size()
	var grid: Array = []
	for i in rows + 1:
		var phi := PI * float(i) / float(rows) - PI * 0.5
		var line := PackedInt32Array()
		for k in segs:
			var th := TAU * float(k) / float(segs)
			var p := c + Vector3(cos(phi) * cos(th) * r.x, sin(phi) * r.y, cos(phi) * sin(th) * r.z)
			line.append(b.add(p, col, bw))
		grid.append(line)
	for i in rows:
		for k in segs:
			var k2 := (k + 1) % segs
			var a: int = grid[i][k]
			var bb: int = grid[i][k2]
			var cc: int = grid[i + 1][k2]
			var d: int = grid[i + 1][k]
			var facing := b.v[a] - c
			b.tri(a, bb, cc, facing)
			b.tri(a, cc, d, facing)
	b.normals(from)


static func _strip(b: Buf, pts: Array, widths: Array, dirs: Array, col: Color, bws: Array, thick := 0.012) -> void:
	## Faixa (crina, couro, rédea): pontos, largura e direção da largura em cada ponto.
	var from := b.v.size()
	var rows: Array = []
	for i in pts.size():
		var p: Vector3 = pts[i]
		var wd: Vector3 = (dirs[i] as Vector3) * float(widths[i]) * 0.5
		var nrm := Vector3.UP
		if i < pts.size() - 1:
			nrm = (pts[i + 1] - p).cross(wd).normalized()
		elif i > 0:
			nrm = (p - pts[i - 1]).cross(wd).normalized()
		var off := nrm * thick * 0.5
		rows.append([b.add(p - wd + off, col, bws[i]), b.add(p + wd + off, col, bws[i]),
			b.add(p + wd - off, col, bws[i]), b.add(p - wd - off, col, bws[i])])
	for i in rows.size() - 1:
		var ra: Array = rows[i]
		var rb: Array = rows[i + 1]
		var ctr := (b.v[ra[0]] + b.v[ra[2]] + b.v[rb[0]] + b.v[rb[2]]) * 0.25
		for k in 4:
			var k2 := (k + 1) % 4
			var facing := (b.v[ra[k]] + b.v[rb[k2]]) * 0.5 - ctr
			b.tri(ra[k], ra[k2], rb[k2], facing)
			b.tri(ra[k], rb[k2], rb[k], facing)
	b.normals(from)


static func _bez(a: Vector3, b: Vector3, c: Vector3, t: float) -> Vector3:
	return a.lerp(b, t).lerp(b.lerp(c, t), t)


static func _hash3(p: Vector3, seed_v: int) -> float:
	var s := sin(p.x * 12.9898 + p.y * 78.233 + p.z * 37.719 + float(seed_v % 997) * 0.731) * 43758.5453
	return s - floorf(s)


static func _vnoise3(p: Vector3, seed_v: int) -> float:
	var i := p.floor()
	var f := p - i
	f = f * f * (Vector3(3, 3, 3) - f * 2.0)
	var n000 := _hash3(i, seed_v)
	var n100 := _hash3(i + Vector3(1, 0, 0), seed_v)
	var n010 := _hash3(i + Vector3(0, 1, 0), seed_v)
	var n110 := _hash3(i + Vector3(1, 1, 0), seed_v)
	var n001 := _hash3(i + Vector3(0, 0, 1), seed_v)
	var n101 := _hash3(i + Vector3(1, 0, 1), seed_v)
	var n011 := _hash3(i + Vector3(0, 1, 1), seed_v)
	var n111 := _hash3(i + Vector3(1, 1, 1), seed_v)
	var x0 := lerpf(lerpf(n000, n100, f.x), lerpf(n010, n110, f.x), f.y)
	var x1 := lerpf(lerpf(n001, n101, f.x), lerpf(n011, n111, f.x), f.y)
	return lerpf(x0, x1, f.z)


static func build_mesh(lk: Dictionary) -> ArrayMesh:
	var s := float(lk.get("cernelha", 1.52)) / BASE_H
	var fat := float(lk.get("robustez", 1.0))
	var coat: Dictionary = DB.horses.get("pelagens", {}).get(String(lk.get("pelagem", "castanho")), {})
	var c_base := Color.html(String(coat.get("pelo", "#6b3a1e")))
	var c_mane := Color.html(String(coat.get("crina", "#1a110c")))
	var c_legs := Color.html(String(coat.get("pernas", "#211510")))
	var var_k := float(coat.get("variacao", 0.1))
	var dapple := bool(coat.get("rodado", false))
	var stripe := bool(coat.get("listra", false))
	var patches := Color.html(String(coat["manchas"])) if coat.has("manchas") else Color(0, 0, 0, 0)
	var seed_v := int(lk.get("semente", 7))
	var mark := String(lk.get("marca", "nenhuma"))
	var socks := int(lk.get("calcado", 0))
	var white := Color(0.93, 0.91, 0.87)
	var J := joints(s)
	# pintura do pelo por posição (no espaço do cavalo)
	var paint := func(p: Vector3) -> Color:
		var q := p / s
		var col := c_base
		# sombra natural: barriga e parte de dentro mais escuras, lombo mais claro
		col = col.darkened(clampf((1.05 - q.y) * 0.35, 0.0, 0.18))
		col = col.lightened(clampf((q.y - 1.35) * 0.25, 0.0, 0.06))
		var nz := _vnoise3(q * 3.2, seed_v)
		col = col.lerp(col.lightened(0.25) if nz > 0.5 else col.darkened(0.25), absf(nz - 0.5) * var_k * 2.0)
		if dapple:
			var dn := _vnoise3(q * 9.0, seed_v + 3)
			col = col.lerp(c_base.lightened(0.35), smoothstep(0.55, 0.75, dn) * 0.6)
			col = col.lerp(c_base.darkened(0.35), clampf((0.75 - q.y) * 1.2, 0.0, 0.5))
		if patches.a > 0.0 and q.y > 0.5:
			var pn := _vnoise3(q * Vector3(1.5, 1.8, 1.4), seed_v + 11)
			col = col.lerp(patches, smoothstep(0.48, 0.56, pn))
		if stripe and q.y > 1.3 and q.z < 0.45 and q.z > -0.9:
			col = col.lerp(c_mane, smoothstep(0.06, 0.02, absf(q.x)) * 0.85)
		# pernas: escurecem abaixo do joelho; calçado (meia branca) por perna
		if q.y < 0.62 and absf(q.z - 0.5) < 0.3 or q.y < 0.66 and absf(q.z + 0.72) < 0.3:
			var leg_dark := smoothstep(0.62, 0.38, q.y)
			col = col.lerp(c_legs, leg_dark)
			var is_front := q.z > 0.0
			var is_left := q.x > 0.0
			var sock := false
			match socks:
				1: sock = is_front and is_left
				2: sock = not is_front
				3: sock = true
			if sock and q.y < 0.30 and q.y > 0.07:
				col = white
		# casco
		if q.y < 0.075:
			col = Color(0.16, 0.14, 0.12) if c_legs.v < 0.5 or not (socks == 3) else Color(0.55, 0.5, 0.42)
		return col
	var head_paint := func(p: Vector3) -> Color:
		var q := p / s
		var col: Color = paint.call(p)
		# focinho escuro e macio
		var muzzle := smoothstep(1.27, 1.40, q.z)
		col = col.lerp(Color(0.12, 0.1, 0.09), muzzle * 0.7)
		var front := q.z > 1.0 and q.y > 1.5
		match mark:
			"estrela":
				if Vector2(q.x, q.y - 1.86).length() < 0.045 and q.z > 1.03 and front:
					col = white
			"frente_aberta":
				if absf(q.x) < 0.04 + (q.z - 1.0) * 0.05 and q.z > 1.0 and q.z < 1.38 and front:
					col = white.lerp(col, muzzle * 0.3)
			"filete":
				if absf(q.x) < 0.016 and q.z > 1.05 and q.z < 1.33 and front:
					col = white
		return col
	var hair_col := func(_p: Vector3) -> Color:
		return c_mane

	var b := Buf.new()
	var wr := [[RAIZ, 1.0]]
	var wn := [[PESCOCO, 1.0]]
	var wh := [[CABECA, 1.0]]
	# ---- tronco: do traseiro ao peito
	var tr := Vector3.BACK
	var body := [
		_sec(Vector3(0, 1.21, -0.99) * s, tr, 0.07 * s * fat, 0.09 * s, wr),
		_sec(Vector3(0, 1.19, -0.94) * s, tr, 0.19 * s * fat, 0.23 * s, wr, 0.24 * s),
		_sec(Vector3(0, 1.17, -0.84) * s, tr, 0.27 * s * fat, 0.29 * s, wr, 0.33 * s, 2.4),
		_sec(Vector3(0, 1.15, -0.66) * s, tr, 0.305 * s * fat, 0.33 * s, wr, 0.36 * s, 2.5),
		_sec(Vector3(0, 1.13, -0.44) * s, tr, 0.30 * s * fat, 0.32 * s, wr, 0.33 * s, 2.4),
		_sec(Vector3(0, 1.11, -0.18) * s, tr, 0.315 * s * fat, 0.31 * s, wr, 0.34 * s, 2.3),
		_sec(Vector3(0, 1.12, 0.10) * s, tr, 0.32 * s * fat, 0.32 * s, wr, 0.35 * s, 2.3),
		_sec(Vector3(0, 1.15, 0.34) * s, tr, 0.29 * s * fat, 0.35 * s, wr, 0.37 * s, 2.3),
		_sec(Vector3(0, 1.15, 0.52) * s, tr, 0.235 * s * fat, 0.33 * s, [[RAIZ, 0.85], [PESCOCO, 0.15]], 0.36 * s, 2.3),
		_sec(Vector3(0, 1.12, 0.66) * s, tr, 0.17 * s * fat, 0.27 * s, [[RAIZ, 0.7], [PESCOCO, 0.3]], 0.28 * s, 2.2),
		_sec(Vector3(0, 1.10, 0.73) * s, tr, 0.09 * s * fat, 0.15 * s, [[RAIZ, 0.6], [PESCOCO, 0.4]], 0.15 * s),
	]
	_loft(b, body, paint)
	# cernelha (o morrinho da cernelha) e músculo da garupa
	_blob(b, Vector3(0, 1.43, 0.36) * s, Vector3(0.12 * fat, 0.09, 0.22) * s, paint.call(Vector3(0, 1.45, 0.36) * s), wr)
	for sd: float in [1.0, -1.0]:
		_blob(b, Vector3(0.15 * sd * fat, 1.15, -0.72) * s, Vector3(0.16, 0.26, 0.26) * s, paint.call(Vector3(0.2 * sd, 1.15, -0.7) * s), wr, 6, 12)
		_blob(b, Vector3(0.16 * sd * fat, 1.02, 0.48) * s, Vector3(0.11, 0.22, 0.14) * s, paint.call(Vector3(0.2 * sd, 1.02, 0.48) * s), wr, 6, 12)
	# ---- pescoço: da cernelha à nuca, mais fundo embaixo (garganta)
	var n0 := Vector3(0, 1.28, 0.52) * s
	var n1 := Vector3(0, 1.62, 0.78) * s
	var n2 := Vector3(0, 1.90, 0.93) * s
	var neck: Array = []
	var nk := 7
	for i in nk + 1:
		var t := float(i) / nk
		var c := _bez(n0, n1, n2, t)
		var tg := _bez(n0, n1, n2, minf(t + 0.05, 1.0)) - _bez(n0, n1, n2, maxf(t - 0.05, 0.0))
		var bw := [[RAIZ, maxf(1.0 - t * 3.0, 0.0)], [PESCOCO, 1.0 - absf(t - 0.4)], [CABECA, maxf(t - 0.8, 0.0) * 4.0]]
		neck.append(_sec(c, tg, lerpf(0.17, 0.085, t) * s * fat, lerpf(0.30, 0.10, t) * s, bw, lerpf(0.22, 0.12, t) * s, 2.1))
	_loft(b, neck, paint, false, false)
	# ---- cabeça: nuca → bochecha → chanfro → focinho
	var h0 := Vector3(0, 1.93, 0.92) * s
	var hd := Vector3(0, -0.62, 0.79).normalized()
	var head := [
		_sec(h0 - hd * 0.04 * s, hd, 0.085 * s, 0.11 * s, wh, 0.12 * s),
		_sec(h0 + hd * 0.06 * s, hd, 0.105 * s, 0.10 * s, wh, 0.17 * s, 2.3),
		_sec(h0 + hd * 0.17 * s, hd, 0.11 * s, 0.085 * s, wh, 0.15 * s, 2.5),
		_sec(h0 + hd * 0.30 * s, hd, 0.085 * s, 0.075 * s, wh, 0.09 * s, 2.6),
		_sec(h0 + hd * 0.42 * s, hd, 0.07 * s, 0.07 * s, wh, 0.075 * s, 2.5),
		_sec(h0 + hd * 0.52 * s, hd, 0.075 * s, 0.07 * s, wh, 0.08 * s, 2.3),
		_sec(h0 + hd * 0.58 * s, hd, 0.06 * s, 0.055 * s, wh, 0.06 * s),
	]
	_loft(b, head, head_paint)
	# orelhas, olhos, narinas
	var up_h := hd.cross(Vector3.RIGHT).normalized()
	for sd: float in [1.0, -1.0]:
		var e0 := h0 + Vector3(0.055 * sd, 0.07, -0.02) * s
		var ear := [
			_sec(e0, Vector3(0.25 * sd, 1, -0.15), 0.032 * s, 0.022 * s, wh),
			_sec(e0 + Vector3(0.02 * sd, 0.07, -0.01) * s, Vector3(0.2 * sd, 1, -0.1), 0.026 * s, 0.018 * s, wh),
			_sec(e0 + Vector3(0.03 * sd, 0.13, 0.0) * s, Vector3(0.1 * sd, 1, 0.05), 0.008 * s, 0.006 * s, wh),
		]
		_loft(b, ear, head_paint, true, true, 8)
		var eye := h0 + hd * 0.13 * s + up_h * 0.035 * s + Vector3(0.098 * sd, 0, 0) * s
		_blob(b, eye, Vector3(0.02, 0.022, 0.026) * s, Color(0.05, 0.035, 0.03), wh, 5, 8)
		var nos := h0 + hd * 0.55 * s + up_h * 0.01 * s + Vector3(0.04 * sd, 0, 0) * s
		_blob(b, nos, Vector3(0.016, 0.022, 0.012) * s, Color(0.04, 0.03, 0.03), wh, 4, 8)
	# ---- crina: faixa que sai da crista do pescoço e cai para o lado esquerdo
	var mpts: Array = []
	var mw: Array = []
	var md: Array = []
	var mbw: Array = []
	var nd := _densify(neck, 2)
	for i in range(1, nd.size()):
		var sec: Dictionary = nd[i]
		var t := float(i) / float(nd.size() - 1)
		var tg: Vector3 = sec["t"]
		var up := tg.cross(Vector3.RIGHT).normalized()
		var crest: Vector3 = (sec["c"] as Vector3) + up * float(sec["hh"]) * 1.02
		var side_pt: Vector3 = (sec["c"] as Vector3) + Vector3.RIGHT * float(sec["hw"]) * 1.05 + up * float(sec["hh"]) * 0.15
		var dir := (side_pt - crest).normalized()
		var wdt := lerpf(0.17, 0.12, t) * s
		mpts.append(crest + dir * wdt * 0.5 + Vector3.RIGHT * 0.012 * s)
		mw.append(wdt)
		md.append(dir)
		mbw.append(sec["bw"])
	_strip(b, mpts, mw, md, c_mane, mbw, 0.035 * s)
	# topete (franja na testa)
	_strip(b, [h0 + Vector3(0, 0.06, 0.01) * s, h0 + hd * 0.12 * s + up_h * 0.095 * s],
		[0.07 * s, 0.05 * s], [Vector3.RIGHT, Vector3.RIGHT], c_mane, [wh, wh], 0.02 * s)
	# ---- cauda: tronco curto e pelo que abre para baixo
	var tail_pts := [Vector3(0, 1.33, -0.95) * s, Vector3(0, 1.22, -1.04) * s, Vector3(0, 0.98, -1.08) * s, Vector3(0, 0.70, -1.08) * s, Vector3(0, 0.46, -1.05) * s]
	var tail: Array = []
	var tail_bw := [[[CAUDA, 1.0]], [[CAUDA, 1.0]], [[CAUDA, 0.4], [CAUDA2, 0.6]], [[CAUDA2, 1.0]], [[CAUDA2, 1.0]]]
	var tail_r := [0.05, 0.075, 0.095, 0.11, 0.06]
	for i in tail_pts.size():
		var tg: Vector3 = tail_pts[mini(i + 1, tail_pts.size() - 1)] - tail_pts[maxi(i - 1, 0)]
		tail.append(_sec(tail_pts[i], tg, float(tail_r[i]) * s, float(tail_r[i]) * 0.7 * s, tail_bw[i]))
	_loft(b, tail, hair_col, true, true, 12)
	# ---- pernas
	for leg in 4:
		var side := 1.0 if leg % 2 == 0 else -1.0
		var front := leg < 2
		var top: Vector3 = J[leg_bone(leg, 0)]
		var knee: Vector3 = J[leg_bone(leg, 1)]
		var fet: Vector3 = J[leg_bone(leg, 2)]
		var hoof := Vector3(fet.x, 0.0, fet.z + 0.06 * s)
		var b0 := [[leg_bone(leg, 0), 1.0]]
		var b1 := [[leg_bone(leg, 1), 1.0]]
		var b2 := [[leg_bone(leg, 2), 1.0]]
		var secs: Array = []
		var down := Vector3.DOWN
		if front:
			secs.append(_sec(top + Vector3(0, 0.08, 0.02) * s, down, 0.10 * s, 0.14 * s, b0))
			secs.append(_sec(top.lerp(knee, 0.35), knee - top, 0.075 * s, 0.085 * s, b0))
			secs.append(_sec(top.lerp(knee, 0.8), knee - top, 0.055 * s, 0.06 * s, b0))
			secs.append(_sec(knee + Vector3(0, 0.02, 0) * s, down, 0.058 * s, 0.062 * s, [[leg_bone(leg, 0), 0.4], [leg_bone(leg, 1), 0.6]], -1.0, 2.6))
		else:
			secs.append(_sec(top + Vector3(0, 0.06, 0.05) * s, down, 0.12 * s, 0.17 * s, b0))
			secs.append(_sec(top.lerp(knee, 0.4), knee - top, 0.085 * s, 0.11 * s, b0))
			secs.append(_sec(top.lerp(knee, 0.85), knee - top, 0.06 * s, 0.075 * s, b0))
			secs.append(_sec(knee + Vector3(0, 0.0, -0.01) * s, down, 0.055 * s, 0.08 * s, [[leg_bone(leg, 0), 0.4], [leg_bone(leg, 1), 0.6]], -1.0, 2.4))
		secs.append(_sec(knee.lerp(fet, 0.3), fet - knee, 0.04 * s, 0.045 * s, b1, -1.0, 2.4))
		secs.append(_sec(knee.lerp(fet, 0.8), fet - knee, 0.038 * s, 0.045 * s, b1, -1.0, 2.4))
		secs.append(_sec(fet + Vector3(0, 0.01, -0.005) * s, down, 0.05 * s, 0.058 * s, [[leg_bone(leg, 1), 0.5], [leg_bone(leg, 2), 0.5]]))
		secs.append(_sec(fet.lerp(hoof, 0.45) + Vector3(0, 0, 0.012) * s, hoof - fet, 0.04 * s, 0.042 * s, b2))
		# casco: mais largo embaixo
		secs.append(_sec(Vector3(hoof.x, 0.075 * s, hoof.z - 0.01 * s), down, 0.048 * s, 0.05 * s, b2, -1.0, 2.3))
		secs.append(_sec(Vector3(hoof.x, 0.005 * s, hoof.z), down, 0.062 * s, 0.068 * s, b2, -1.0, 2.3))
		_loft(b, secs, paint)
		# boleto: tufo de pelo atrás
		_blob(b, fet + Vector3(0, -0.01, -0.035) * s, Vector3(0.035, 0.03, 0.03) * s, c_legs.darkened(0.1), b2, 4, 8)
	# ---- arreio
	if bool(lk.get("sela", false)):
		_tack(b, s, fat, int(lk.get("semente", 7)))
	elif bool(lk.get("cabresto", true)):
		_halter(b, s, hd, up_h, h0, Color(0.42, 0.18, 0.12))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b.arrays())
	mesh.surface_set_material(0, material())
	return mesh


static func _halter(b: Buf, s: float, hd: Vector3, up_h: Vector3, h0: Vector3, col: Color) -> void:
	## Cabresto de corda/couro: focinheira e testeira.
	var wh := [[CABECA, 1.0]]
	var nose_c := h0 + hd * 0.40 * s
	var top_c := h0 + hd * 0.02 * s
	for ring: Array in [[nose_c, 0.085, 0.09], [top_c, 0.095, 0.13]]:
		var c: Vector3 = ring[0]
		var pts: Array = []
		var ws: Array = []
		var ds: Array = []
		var bws: Array = []
		for k in 13:
			var th := TAU * float(k) / 12.0
			pts.append(c + Vector3.RIGHT * cos(th) * float(ring[1]) * s + up_h * sin(th) * float(ring[2]) * s)
			ws.append(0.022 * s)
			ds.append(hd)
			bws.append(wh)
		_strip(b, pts, ws, ds, col, bws, 0.008 * s)


static func _tack(b: Buf, s: float, fat: float, seed_v: int) -> void:
	var wr := [[RAIZ, 1.0]]
	var leather := Color(0.30, 0.17, 0.09)
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var blanket_cols := [Color(0.45, 0.1, 0.08), Color(0.12, 0.2, 0.35), Color(0.18, 0.28, 0.14), Color(0.55, 0.42, 0.25), Color(0.15, 0.13, 0.12)]
	var blanket: Color = blanket_cols[r.randi() % blanket_cols.size()]
	# baixeiro (manta) sobre o lombo, caindo dos lados
	var pts: Array = []
	var ws: Array = []
	var ds: Array = []
	var bws: Array = []
	for i in 9:
		var th := lerpf(-1.25, 1.25, float(i) / 8.0)
		pts.append(Vector3(sin(th) * 0.33 * fat, 1.12 + cos(th) * 0.345, 0.08) * s)
		ws.append(0.62 * s)
		ds.append(Vector3.BACK)
		bws.append(wr)
	_strip(b, pts, ws, ds, blanket, bws, 0.02 * s)
	# sela: assento, patilha (atrás) e cabeça da sela (na frente), abas dos lados
	var seat := [
		_sec(Vector3(0, 1.49, -0.17) * s, Vector3.BACK, 0.17 * s * fat, 0.06 * s, wr, 0.02 * s, 3.0),
		_sec(Vector3(0, 1.48, -0.10) * s, Vector3.BACK, 0.20 * s * fat, 0.035 * s, wr, 0.02 * s, 3.0),
		_sec(Vector3(0, 1.475, 0.08) * s, Vector3.BACK, 0.20 * s * fat, 0.03 * s, wr, 0.02 * s, 3.0),
		_sec(Vector3(0, 1.49, 0.24) * s, Vector3.BACK, 0.16 * s * fat, 0.05 * s, wr, 0.02 * s, 3.0),
		_sec(Vector3(0, 1.52, 0.29) * s, Vector3.BACK, 0.09 * s, 0.07 * s, wr, 0.02 * s, 2.5),
	]
	_loft(b, seat, func(_p: Vector3) -> Color: return leather.lightened(0.05))
	_blob(b, Vector3(0, 1.60, 0.30) * s, Vector3(0.035, 0.06, 0.035) * s, leather.darkened(0.2), wr, 4, 8)
	for sd: float in [1.0, -1.0]:
		var fl: Array = []
		var fw: Array = []
		var fd: Array = []
		var fb: Array = []
		for i in 5:
			var th := lerpf(0.85, 1.3, float(i) / 4.0)
			fl.append(Vector3(sd * sin(th) * 0.35 * fat, 1.12 + cos(th) * 0.37, 0.06) * s)
			fw.append(0.36 * s)
			fd.append(Vector3.BACK)
			fb.append(wr)
		_strip(b, fl, fw, fd, leather, fb, 0.012 * s)
		# loro (correia) e estribo
		var top := Vector3(sd * 0.26 * fat, 1.42, 0.12) * s
		var st := Vector3(sd * 0.36 * fat, 0.86, 0.12) * s
		_strip(b, [top, top.lerp(st, 0.5), st], [0.035 * s, 0.035 * s, 0.035 * s], [Vector3.BACK, Vector3.BACK, Vector3.BACK], leather.darkened(0.15), [wr, wr, wr], 0.006 * s)
		var stirrup: Array = []
		var sw: Array = []
		var sdirs: Array = []
		var sb: Array = []
		for k in 9:
			var th := PI * float(k) / 8.0
			stirrup.append(st + Vector3(sd * 0.0, -sin(th) * 0.11, cos(th) * 0.065) * s)
			sw.append(0.05 * s)
			sdirs.append(Vector3.RIGHT)
			sb.append(wr)
		_strip(b, stirrup, sw, sdirs, Color(0.55, 0.55, 0.52), sb, 0.012 * s)
	# barrigueira
	var g: Array = []
	var gw: Array = []
	var gd: Array = []
	var gb: Array = []
	for i in 13:
		var th := lerpf(1.05, TAU - 1.05, float(i) / 12.0)
		g.append(Vector3(sin(th) * 0.325 * fat, 1.12 + cos(th) * 0.35, 0.30) * s)
		gw.append(0.07 * s)
		gd.append(Vector3.BACK)
		gb.append(wr)
	_strip(b, g, gw, gd, Color(0.5, 0.45, 0.38), gb, 0.01 * s)
	# cabeçada e rédeas
	var h0 := Vector3(0, 1.93, 0.92) * s
	var hd := Vector3(0, -0.62, 0.79).normalized()
	var up_h := hd.cross(Vector3.RIGHT).normalized()
	_halter(b, s, hd, up_h, h0, leather.darkened(0.25))
	for sd: float in [1.0, -1.0]:
		var bit := h0 + hd * 0.47 * s + Vector3(0.075 * sd, 0, 0) * s - up_h * 0.05 * s
		var hand := Vector3(0.07 * sd, 1.62, 0.40) * s
		var mid := bit.lerp(hand, 0.5) + Vector3(0, -0.12, 0) * s
		var rp: Array = []
		var rw: Array = []
		var rd: Array = []
		var rb: Array = []
		for i in 9:
			var t := float(i) / 8.0
			rp.append(_bez(bit, mid, hand, t))
			rw.append(0.016 * s)
			rd.append(Vector3.RIGHT)
			rb.append([[CABECA, 1.0 - t], [PESCOCO, minf(t, 1.0 - t)], [RAIZ, t]])
		_strip(b, rp, rw, rd, leather.darkened(0.3), rb, 0.008 * s)
