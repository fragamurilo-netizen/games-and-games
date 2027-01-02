extends Node3D
## Pera: a prancha redonda presa na parede, o girador e a bexiga de couro que bate nela e volta. Depois do soco ela
## bate três vezes na prancha antes de ficar no ponto de novo.
const M := ArenaBowl.METER
const SWING := 1.18
const HANG := 0.30 * M

var away := Vector2(0, -1) ## para onde ela foge de quem bate
var gap := 0.6 ## segundos entre um soco e o ponto do próximo
var _t := 9.0
var _force := 0.0
var _side := 0.0
var _pivot := Node3D.new()
var _board := Node3D.new()
var _knocks := 3


## `at` é o ponto da parede, `out` o rumo para dentro da sala. A altura se acerta ao atleta em `fit`.
func mount(parent: Node3D, at: Vector3, out: Vector3, tint: Color) -> void:
	parent.add_child(self)
	position = at + out * 0.46 * M
	away = Vector2(-out.x, -out.z)
	add_child(_board)
	_board.position.y = 2.02 * M
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#8A6238")
	wood.roughness = 0.55
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("#2E3238")
	steel.metallic = 0.6
	steel.roughness = 0.45
	_round(_board, Vector3.ZERO, 0.34 * M, 0.045 * M, wood)
	_round(_board, Vector3(0, 0.05 * M, 0), 0.10 * M, 0.05 * M, steel)
	for k: float in [-0.20, 0.20]:
		var side := Vector3(-out.z, 0, out.x) * k * M
		_bar(_board, side + Vector3(0, 0.05 * M, 0) + out * 0.24 * M, side + Vector3(0, 0.05 * M, 0) - out * 0.46 * M, 0.018 * M, steel)
		_bar(_board, side + Vector3(0, 0.05 * M, 0) + out * 0.10 * M, side + Vector3(0, -0.34 * M, 0) - out * 0.46 * M, 0.015 * M, steel)
	_pivot.position.y = -0.045 * M
	_board.add_child(_pivot)
	_bar(_pivot, Vector3.ZERO, Vector3(0, -0.05 * M, 0), 0.010 * M, steel)
	var skin := StandardMaterial3D.new()
	skin.albedo_color = tint
	skin.roughness = 0.36
	skin.metallic_specular = 0.6
	skin.rim_enabled = true
	skin.rim = 0.3
	var pear := MeshInstance3D.new()
	pear.mesh = _pear()
	pear.material_override = skin
	_pivot.add_child(pear)


func _round(parent: Node3D, at: Vector3, r: float, h: float, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 32
	c.rings = 0
	m.mesh = c
	m.material_override = mat
	m.position = at
	parent.add_child(m)


func _bar(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = 1.0
	c.radial_segments = 8
	c.rings = 0
	m.mesh = c
	m.material_override = mat
	parent.add_child(m)
	m.transform = ArenaSet.aim_beam(a, b)


static var _mesh: ArrayMesh


static func _pear() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 15
	var cols := 20
	for y in rows:
		var t := float(y) / (rows - 1)
		# Gota: fina no girador, barriga embaixo.
		var r := (0.014 + 0.094 * pow(sin(PI * pow(t, 1.55)), 0.72)) * M if y > 0 and y < rows - 1 else 0.004 * M
		var h := -(0.035 + 0.265 * t) * M
		for k in cols + 1:
			var a := TAU * k / cols
			st.set_smooth_group(0)
			st.set_uv(Vector2(float(k) / cols, t))
			st.add_vertex(Vector3(cos(a) * r, h, sin(a) * r))
	for y in rows - 1:
		for k in cols:
			var i := y * (cols + 1) + k
			for n: int in [i, i + cols + 1, i + 1, i + 1, i + cols + 1, i + cols + 2]:
				st.add_index(n)
	st.generate_normals()
	_mesh = st.commit()
	return _mesh


## Regula a prancha: a barriga da pera na altura da boca.
func fit(mouth: float) -> void:
	_board.position.y = mouth + 0.255 * M - global_position.y


func belly() -> Vector3:
	return _pivot.to_global(Vector3(0, -0.23 * M, 0))


func rest_point() -> Vector3:
	return global_position + Vector3(0, _board.position.y - 0.045 * M - 0.23 * M, 0)


func punch(force: float, flank: float) -> void:
	_t = 0.0
	_force = force
	_side = flank
	_knocks = 0


## Devolve quantas vezes bateu na prancha neste quadro.
func tick(delta: float) -> int:
	_t += delta / maxf(0.12, gap)
	var heard := 0
	# Três batidas por soco, a 1/6, 3/6 e 5/6 do intervalo; sem outro soco ela vai morrendo.
	while _knocks < 9 and _t > (_knocks * 2.0 + 1.0) / 6.0:
		_knocks += 1
		if _force * exp(-maxf(0.0, _t - 1.0) * 1.4) > 0.25:
			heard += 1
	var fade := exp(-maxf(0.0, _t - 1.0) * 1.9)
	var a := SWING * _force * fade * sin(TAU * 1.5 * minf(_t, 12.0))
	var axis := Vector3(away.y, 0, -away.x).rotated(Vector3.UP, _side * 0.35 * cos(TAU * 0.75 * _t) * fade)
	_pivot.basis = Basis(axis.normalized(), -a) if absf(a) > 0.0005 else Basis.IDENTITY
	return heard
