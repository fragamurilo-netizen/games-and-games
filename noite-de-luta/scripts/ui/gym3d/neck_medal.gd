extends Node3D
## Medalha de verdade: a fita contorna o peito de quem a usa, balança com o tronco e vai junto quando ele a levanta ou
## morde. Antes de ir para o pescoço, fica pendurada nas mãos de quem entrega.
const Art := preload("res://scripts/ui/amateur/medal_art.gd")
const M := ArenaBowl.METER
const SEG := 13
## Primeiros pontos de cada lado: nuca, lado de trás, ombro. Dali em diante a fita desce pelo peito.
const NAPE := 3
## Comprimento da fita do lado do pescoço até o disco, e largura dela, em metros.
const DROP := 0.25
const WIDE := 0.030
## Grade do peito em repouso: colunas (lado) e linhas (altura), em metros, a partir da base do pescoço.
const COLS := 5
const ROWS := 9
const REACH := 0.11
const TOP := 0.03
const LOW := -0.37

var body: RefCounted ## quem usa
var giver: RefCounted ## quem entrega, enquanto a fita está nas mãos dele
var _skin := PackedFloat32Array()
var _back := -0.08 ## onde a nuca começa
var _ridge := 0.03 ## altura do músculo ao lado do pescoço
var _mesh := ImmediateMesh.new()
var _tape: MeshInstance3D
var _disc := Node3D.new()
var _put := 1.0 ## 0 nas mãos de quem entrega, 1 no pescoço
var _was: Array = []
var _swing := 0.0
var _speed := 0.0
var _last := Vector3.INF


func make(wearer: RefCounted, place: int, ribbon: Color, from: RefCounted = null) -> void:
	body = wearer
	giver = from
	_put = 1.0 if from == null else 0.0
	_read_chest()
	var strip := Image.create(8, 1, false, Image.FORMAT_RGB8)
	var edge := ribbon.lightened(0.10)
	var mid := Color(0.93, 0.92, 0.88) if ribbon.get_luminance() < 0.55 else Color("#1A1A1E")
	for x in 8:
		strip.set_pixel(x, 0, mid if x in [3, 4] else (edge if x in [1, 2, 5, 6] else ribbon.darkened(0.25)))
	var cloth := StandardMaterial3D.new()
	cloth.albedo_texture = ImageTexture.create_from_image(strip)
	cloth.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	cloth.roughness = 0.62
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tape = MeshInstance3D.new()
	_tape.mesh = _mesh
	_tape.material_override = cloth
	add_child(_tape)
	_metal(place)
	add_child(_disc)
	step(0.0)


## Disco com beirada, o octógono da jaula em relevo e a argola por onde passa a fita.
func _metal(place: int) -> void:
	var tone: Color = Art.METAL[clampi(place - 1, 0, 2)]
	var bright := StandardMaterial3D.new()
	bright.albedo_color = tone.lightened(0.06)
	bright.metallic = 0.35
	bright.metallic_specular = 0.9
	bright.roughness = 0.24
	bright.emission_enabled = true
	bright.emission = tone * 0.10
	var deep := bright.duplicate() as StandardMaterial3D
	deep.albedo_color = tone.darkened(0.30)
	var add := func(mesh: Mesh, mat: Material, at: Vector3) -> void:
		var n := MeshInstance3D.new()
		n.mesh = mesh
		n.material_override = mat
		n.position = at * M
		n.rotation.z = -PI * 0.5
		_disc.add_child(n)
	var face := CylinderMesh.new()
	face.top_radius = 0.037 * M
	face.bottom_radius = 0.037 * M
	face.height = 0.005 * M
	face.radial_segments = 40
	face.rings = 1
	add.call(face, deep, Vector3.ZERO)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.0345 * M
	rim.outer_radius = 0.0405 * M
	rim.rings = 40
	rim.ring_segments = 8
	add.call(rim, bright, Vector3.ZERO)
	var cage := CylinderMesh.new()
	cage.top_radius = 0.024 * M
	cage.bottom_radius = 0.027 * M
	cage.height = 0.009 * M
	cage.radial_segments = 8
	cage.rings = 1
	add.call(cage, bright, Vector3.ZERO)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.006 * M
	ring.outer_radius = 0.0095 * M
	ring.rings = 16
	ring.ring_segments = 6
	add.call(ring, bright, Vector3(0, 0.046, 0))


## Quanto o peito avança em cada ponto da grade, medido na malha de quem usa.
func _read_chest() -> void:
	_skin.resize(COLS * ROWS)
	_skin.fill(-INF)
	var h: Human3D = body.body
	var neck: Vector3 = h.rest_pos[Body3D.B_CHEST]
	var k := 1.0 / (M / float(body.root.scale.y))
	var nape := 0.0
	var ridge := -0.05
	for v: Vector3 in h.shape_pos:
		var p := (v - neck) * k
		var side := absf(p.z)
		if p.y > 0.02 and p.y < 0.07 and side < 0.03:
			nape = minf(nape, p.x)
		if side > 0.066 and side < 0.084 and p.x > -0.06 and p.x < 0.02 and p.y < 0.10:
			ridge = maxf(ridge, p.y)
		if p.x < -0.02 or p.y > TOP + 0.02 or p.y < LOW - 0.02 or absf(p.z) > REACH + 0.02:
			continue
		var c := clampi(roundi((p.z / REACH * 0.5 + 0.5) * (COLS - 1)), 0, COLS - 1)
		var r := clampi(roundi((TOP - p.y) / (TOP - LOW) * (ROWS - 1)), 0, ROWS - 1)
		_skin[r * COLS + c] = maxf(_skin[r * COLS + c], p.x)
	for r in ROWS:
		for c in COLS:
			if _skin[r * COLS + c] == -INF:
				_skin[r * COLS + c] = _skin[(r - 1) * COLS + c] if r > 0 else 0.03
	_back = maxf(nape, -0.14)
	_ridge = clampf(ridge, -0.02, 0.09)


func _front(y: float, z: float) -> float:
	var c := clampf((z / REACH * 0.5 + 0.5) * (COLS - 1), 0.0, COLS - 1.001)
	var r := clampf((TOP - y) / (TOP - LOW) * (ROWS - 1), 0.0, ROWS - 1.001)
	var i := int(r) * COLS + int(c)
	return lerpf(lerpf(_skin[i], _skin[i + 1], c - int(c)), lerpf(_skin[i + COLS], _skin[i + COLS + 1], c - int(c)), r - int(r))


## Vai das mãos de quem entrega para o pescoço.
func drop() -> void:
	_was = _rows()
	giver = null
	_put = 0.0


## Os dois lados da fita: listas de [ponto, para onde a fita olha], no mundo; por último o disco.
func _rows() -> Array:
	var ahead2: Vector2 = body.facing()
	var ahead := Vector3(ahead2.x, 0, ahead2.y)
	if giver != null:
		var g2: Vector2 = giver.facing()
		var g := Vector3(g2.x, 0, g2.y)
		var a: Vector3 = giver.hands[0]
		var b: Vector3 = giver.hands[1]
		var low := (a + b) * 0.5 - Vector3(0, DROP * M, 0)
		var out: Array = [[], []]
		for s in 2:
			var top: Vector3 = a if s == 0 else b
			for i in SEG + 1:
				var t := float(i) / SEG
				out[s].append([top.lerp(low, t) + g * 0.03 * M * sin(t * PI), g])
		out.append([low - Vector3(0, 0.046 * M, 0), g])
		return out
	var h: Human3D = body.body
	var neck: Vector3 = h.rest_pos[Body3D.B_CHEST]
	var unit := M / float(body.root.scale.y)
	var root: Transform3D = body.root.transform
	var thick := 0.020 if body.rig.outfit == "walk" else 0.006
	var held := 0.0
	var spot := Vector3.ZERO
	if String(body.act) in ["ergue", "morde"]:
		held = smoothstep(0.05, 0.36, float(body.act_t))
		spot = (body.hands[0] as Vector3) + ahead * 0.030 * M + Vector3(0, 0.050 * M, 0)
	var out: Array = [[], []]
	var tip := Vector3.ZERO
	var way := ahead
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		var collar := Vector3.ZERO
		for i in SEG + 1:
			var t := float(i - NAPE) / (SEG - NAPE)
			var spot2 := Vector3.ZERO
			var n := Vector3.RIGHT
			match i:
				0:
					spot2 = Vector3(_back - thick, _ridge + 0.012, 0)
					n = Vector3(-1.0, 0.25, 0.0)
				1:
					spot2 = Vector3(_back * 0.72 - thick * 0.6, _ridge + 0.014, 0.050 * flank)
					n = Vector3(-0.7, 0.6, 0.45 * flank)
				2:
					spot2 = Vector3(_back * 0.18, _ridge + thick * 0.8, 0.074 * flank)
					n = Vector3(-0.05, 0.9, 0.42 * flank)
				_:
					var y := lerpf(minf(_ridge - 0.012, TOP), TOP - 0.03 - DROP, t)
					var z := flank * lerpf(0.072, 0.008, pow(t, 0.9))
					spot2 = Vector3(_front(y, z) + thick, y, z)
					n = Vector3(1.0, 0.7 * (1.0 - smoothstep(0.0, 0.18, t)), 0.3 * flank * (1.0 - smoothstep(0.0, 0.4, t)))
			var p: Vector3 = root * h.at(Body3D.B_CHEST, neck + spot2 * unit)
			n = (root.basis * (h.at(Body3D.B_CHEST, neck + n) - h.at(Body3D.B_CHEST, neck))).normalized()
			if i == NAPE + 1:
				collar = p
			elif i > NAPE + 1:
				# Tronco para a frente: a fita pende da gola em vez de colar na barriga.
				var fall := Vector3(collar.x, p.y, collar.z)
				if (fall - p).dot(ahead) > 0.0:
					p = Vector3(fall.x, p.y, fall.z) + (p - fall).slide(ahead)
				p += ahead.cross(Vector3.UP) * _swing * (t - 0.3) * 0.12 * M
			if held > 0.0 and i > NAPE:
				var straight := (out[s][NAPE][0] as Vector3).lerp(spot + Vector3(0, 0.030 * M, 0) + ahead.cross(Vector3.UP) * flank * 0.004 * M, t)
				p = p.lerp(straight, held)
			out[s].append([p, n])
		tip += p_end(out[s]) * 0.5
	out.append([(tip - Vector3(0, 0.046 * M, 0) + ahead * 0.004 * M).lerp(spot, held), way])
	return out


static func p_end(rows: Array) -> Vector3:
	return rows[-1][0]


func step(delta: float) -> void:
	if body == null or not is_instance_valid(body.root):
		return
	# O disco atrasa um pouco quando o peito se mexe.
	var chest: Vector3 = body.chest_at
	if _last != Vector3.INF and delta > 0.0:
		var ahead: Vector2 = body.facing()
		var side := Vector3(ahead.x, 0, ahead.y).cross(Vector3.UP)
		var push := clampf((chest - _last).dot(side) / delta, -6.0, 6.0)
		_speed += (-_swing * 60.0 - _speed * 5.0 - push * 7.0) * minf(delta, 0.033)
		_swing = clampf(_swing + _speed * minf(delta, 0.033), -0.5, 0.5)
	_last = chest
	var rows := _rows()
	if _put < 1.0 and giver == null:
		_put = minf(1.0, _put + delta * 3.4)
		var w := smoothstep(0.0, 1.0, _put)
		for s in 2:
			for i in SEG + 1:
				rows[s][i][0] = (_was[s][i][0] as Vector3).lerp(rows[s][i][0], w)
		rows[2][0] = (_was[2][0] as Vector3).lerp(rows[2][0], w)
	_mesh.clear_surfaces()
	for s in 2:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var before := Vector3.ZERO
		for i in SEG + 1:
			var p: Vector3 = rows[s][i][0]
			var n: Vector3 = rows[s][i][1]
			var along: Vector3 = (rows[s][mini(i + 1, SEG)][0] as Vector3) - (rows[s][maxi(i - 1, 0)][0] as Vector3)
			var across := along.cross(n)
			across = across.normalized() if across.length() > 0.0001 else Vector3.UP
			# Sem virar do avesso entre a nuca e o peito.
			if before != Vector3.ZERO and across.dot(before) < 0.0:
				across = -across
			before = across
			across *= WIDE * 0.5 * M
			for k: float in [-1.0, 1.0]:
				_mesh.surface_set_normal(n)
				_mesh.surface_set_uv(Vector2(0.5 + 0.5 * k, float(i) / SEG))
				_mesh.surface_add_vertex(p + across * k)
		_mesh.surface_end()
	var face: Vector3 = rows[2][1]
	_disc.position = rows[2][0]
	_disc.basis = Basis(face, Vector3.UP, face.cross(Vector3.UP)).orthonormalized()
