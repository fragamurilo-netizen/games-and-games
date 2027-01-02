extends RefCounted
## Capacete de boxe do amador e do sparring, aberto no rosto: uma faixa acolchoada que passa na testa, desce na bochecha e cobre a
## orelha e a nuca, duas tiras no alto e a jugular. É medido na cabeça do próprio atleta, em repouso, e segue o osso da cabeça.
## O relevo e a pintura vêm de tools/modelagem/boxe/capacete.py e o material é o da luva.

const MATERIAL := preload("res://scripts/ui/fight2d/boxing_kit_3d.gdshader")
const RELIEF := preload("res://assets/corpo3d/capacete_boxe.webp")
const PAINT := preload("res://assets/corpo3d/capacete_boxe_cor.webp")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const GLOVE := 6
const TURNS := 48
const TILTS := 26
const LOW := -1.35
## Centro dos raios no molde e espessura do enchimento, em decímetros.
const CENTRE := Vector3(0.52, 7.42, 0.0)

var _far := PackedFloat32Array()
var _c := Vector3.ZERO
var _u := 1.0
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _t := PackedFloat32Array()
var _uv := PackedVector2Array()
var _ix := PackedInt32Array()


static func wear(body: Human3D, r: Rig2D) -> MeshInstance3D:
	return new()._make(body, r)


## Até onde vai a cabeça em cada direção. Vão de malha (boca, olho) leva a média de quem está em volta.
func _measure(body: Human3D) -> void:
	var d := HumanData.get_one()
	_u = body.unit
	# O centro acompanha o crânio deste atleta: o meio da cabeça na altura dos olhos, sem contar o nariz e a orelha.
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for q in d.tris["head"]:
		var v: int = d.rpos[q]
		if absf(d.pos[v].y - CENTRE.y - 0.3) < 0.12:
			lo = lo.min(body.shape_pos[v])
			hi = hi.max(body.shape_pos[v])
	_c = (lo + hi) * 0.5 - Vector3.UP * 0.3 * _u
	_far.resize(TURNS * TILTS)
	var got := PackedByteArray()
	got.resize(TURNS * TILTS)
	for key: String in ["head", "body"]:
		for q in d.tris[key]:
			var v: int = d.rpos[q]
			if d.pos[v].y < 6.0 or absf(d.pos[v].z) > 1.05:
				continue
			var p := body.shape_pos[v] - _c
			var i := posmod(roundi(atan2(p.z, p.x) / TAU * TURNS), TURNS)
			var k := roundi((asin(p.y / maxf(p.length(), 0.001)) - LOW) / (PI * 0.5 - LOW) * (TILTS - 1))
			if k < 0:
				continue
			_far[k * TURNS + i] = maxf(_far[k * TURNS + i], p.length())
			got[k * TURNS + i] = 1
	for turn in 5:
		var next := _far.duplicate()
		for k in TILTS:
			for i in TURNS:
				var total := 0.0
				var weight := 0.0
				for dk in range(-1, 2):
					for di in range(-1, 2):
						var m := clampi(k + dk, 0, TILTS - 1) * TURNS + posmod(i + di, TURNS)
						if _far[m] > 0.0:
							var w := 1.0 / (1.0 + dk * dk + di * di)
							total += w * _far[m]
							weight += w
				if weight > 0.0 and (turn > 2 or _far[k * TURNS + i] == 0.0):
					next[k * TURNS + i] = total / weight
		_far = next


func _reach(a: float, tilt: float) -> float:
	var x := fposmod(a / TAU * TURNS, float(TURNS))
	var y := clampf((tilt - LOW) / (PI * 0.5 - LOW) * (TILTS - 1), 0.0, TILTS - 1.001)
	var i := int(x) % TURNS
	var j := (i + 1) % TURNS
	var k := int(y)
	return lerpf(lerpf(_far[k * TURNS + i], _far[k * TURNS + j], x - floorf(x)), lerpf(_far[(k + 1) * TURNS + i], _far[(k + 1) * TURNS + j], x - floorf(x)), y - k)


## Ponto a `gap` decímetros da pele, na volta `a` e na altura `h` (decímetros acima do centro).
func _on(a: float, h: float, gap: float) -> Vector3:
	var tilt := atan2(h * _u, 0.9 * _u)
	for i in 3:
		tilt = asin(clampf(h * _u / maxf(0.01, _reach(a, tilt)), -0.98, 0.98))
	return _c + Vector3(cos(a) * cos(tilt), sin(tilt), sin(a) * cos(tilt)) * (_reach(a, tilt) + gap * _u)


static func _bump(x: float, at: float, wide: float) -> float:
	return exp(-pow((x - at) / wide, 2.0))


## Uma grade de pontos vira malha, com a normal pela vizinhança e a folha de relevo nas casas `box` (x0, y0, x1, y1 da folha).
func _sheet(rows: Array, heights: Array, box: Rect2, ring: bool, flip := false) -> void:
	var first := _v.size()
	var w: int = (rows[0] as PackedVector3Array).size()
	for j in rows.size():
		var row: PackedVector3Array = rows[j]
		var up: PackedVector3Array = rows[mini(j + 1, rows.size() - 1)]
		var down: PackedVector3Array = rows[maxi(j - 1, 0)]
		for i in w:
			var along := row[(i + 1) % (w - 1) if ring else mini(i + 1, w - 1)] - row[(i + w - 2) % (w - 1) if ring else maxi(i - 1, 0)]
			var across := up[i] - down[i]
			var out := across.cross(along).normalized() * (-1.0 if flip else 1.0)
			along = along.normalized()
			_v.append(row[i])
			_n.append(out)
			_t.append_array(PackedFloat32Array([along.x, along.y, along.z, 1.0 if flip else -1.0]))
			_uv.append(box.position + box.size * Vector2(float(i) / (w - 1), float(heights[j])))
	for j in rows.size() - 1:
		for i in w - 1:
			var id := first + j * w + i
			_ix.append_array(PackedInt32Array([id, id + w, id + 1, id + 1, id + w, id + w + 1] if flip else [id, id + 1, id + w, id + 1, id + w + 1, id + w]))


## As folhas montadas até aqui, presas a um osso só.
func arrays(bone: int) -> Array:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_TANGENT] = _t
	arr[Mesh.ARRAY_TEX_UV] = _uv
	var tags := PackedVector2Array()
	tags.resize(_v.size())
	tags.fill(Vector2(GLOVE, -1.0))
	arr[Mesh.ARRAY_TEX_UV2] = tags
	arr[Mesh.ARRAY_INDEX] = _ix
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in _v.size():
		bones.append_array(PackedInt32Array([bone, 0, 0, 0]))
		weights.append_array(PackedFloat32Array([1, 0, 0, 0]))
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	return arr


func _make(body: Human3D, r: Rig2D) -> MeshInstance3D:
	_measure(body)
	var fine := Quality.of("corpo") >= Quality.HIGH
	var cols := 72 if fine else 48
	# Corte da faixa: forro, borda de baixo arredondada, enchimento cheio no meio, borda de cima, forro.
	var cut := [[0.0, 0.03], [0.03, 0.14], [0.08, 0.235], [0.18, 0.275], [0.34, 0.285], [0.5, 0.285], [0.66, 0.285], [0.82, 0.265], [0.92, 0.215], [0.97, 0.13], [1.0, 0.03]]
	if not fine:
		cut = [cut[0], cut[1], cut[2], cut[4], cut[6], cut[8], cut[9], cut[10]]
	var rows := []
	for c: Array in cut:
		var row := PackedVector3Array()
		for i in cols + 1:
			var a := TAU * (float(i) / cols - 0.5)
			var side := absf(a)
			# Na testa acima da sobrancelha; na bochecha desce até a altura da boca; atrás, até a base do crânio.
			var low := lerpf(0.26, -0.56, smoothstep(0.56, 0.86, side))
			low += 0.10 * smoothstep(1.25, 1.75, side) - 0.02 * smoothstep(2.2, 3.0, side)
			var high := 0.84 - 0.15 * smoothstep(0.6, 1.9, side)
			var v := float(c[0])
			var pad := float(c[1]) * (1.0 + 0.22 * _bump(side, 1.0, 0.26) * smoothstep(0.75, 0.2, v)) + 0.10 * r.hair_bulk_under_gear() * smoothstep(0.35, 0.9, v)
			row.append(_on(a, lerpf(low, high, v), pad))
		rows.append(row)
	_sheet(rows, cut.map(func(c: Array) -> float: return float(c[0])), Rect2(4.5 / 1024.0, 4.5 / 512.0, 1015.0 / 1024.0, 375.0 / 512.0), true)
	var box := Rect2(4.5 / 1024.0, 388.5 / 512.0, 1015.0 / 1024.0, 119.0 / 512.0)
	var parts := 20 if fine else 12
	# Tiras do alto: uma da testa à nuca, outra de orelha a orelha.
	for turned in 2:
		rows = []
		for e: Array in [[-0.19, 0.035], [-0.17, 0.085], [0.17, 0.085], [0.19, 0.035]]:
			var row := PackedVector3Array()
			for i in parts + 1:
				var s := lerpf(-1.0, 1.0, float(i) / parts) * 0.88
				var dir := Vector3(sin(s), cos(s), 0.0)
				if turned:
					dir = Vector3(0.0, cos(s), sin(s))
				var off := Vector3(0, 0, float(e[0])) if turned == 0 else Vector3(-float(e[0]), 0, 0)
				var at := dir * _reach(atan2(dir.z, dir.x), asin(clampf(dir.y, -1.0, 1.0)))
				at += off * _u
				var a := atan2(at.z, at.x)
				var tilt := asin(clampf(at.y / at.length(), -1.0, 1.0))
				row.append(_c + at.normalized() * (_reach(a, tilt) + (float(e[1]) + 0.02 * turned + 0.10 * r.hair_bulk_under_gear()) * _u))
			rows.append(row)
		_sheet(rows, [0.0, 0.05, 0.95, 1.0], box, false)
	# Jugular: de um lado ao outro por baixo do queixo.
	rows = []
	for e: Array in [[-0.13, 0.05], [-0.115, 0.10], [0.115, 0.10], [0.13, 0.05]]:
		var row := PackedVector3Array()
		for i in parts + 1:
			var s := lerpf(-1.0, 1.0, float(i) / parts)
			# Plano inclinado: da frente da orelha à ponta de baixo do queixo.
			var dir := Vector3(0.10 + 0.42 * (1.0 - s * s), -0.42 - 0.62 * sqrt(maxf(0.0, 1.0 - s * s)), s * 0.86)
			var at := dir.normalized()
			var a := atan2(at.z, at.x)
			var tilt := asin(at.y)
			row.append(_c + at * (_reach(a, tilt) + float(e[1]) * _u) + Vector3(-float(e[0]) * _u, 0, 0))
		rows.append(row)
	_sheet(rows, [0.0, 0.05, 0.95, 1.0], box, false, true)
	var arr := arrays(Human3D.B_HEAD)
	var gear := ArrayMesh.new()
	gear.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := ShaderMaterial.new()
	m.shader = MATERIAL
	m.set_shader_parameter("relief", RELIEF)
	m.set_shader_parameter("paint", PAINT)
	m.set_shader_parameter("leather", r.glove)
	m.set_shader_parameter("panel", r.glove.darkened(0.14))
	m.set_shader_parameter("welt", r.glove_trim if r.glove_trim.a > 0.5 else Color("#17181C"))
	m.set_shader_parameter("thread", Color("#1A1A1E") if r.glove.get_luminance() > 0.62 else Color("#E9E5DA"))
	m.set_shader_parameter("tape", Color("#2B2A2C"))
	var mi := body._instance(gear, m)
	mi.name = "Capacete"
	WalkHat3D._press(body, true)
	return mi
