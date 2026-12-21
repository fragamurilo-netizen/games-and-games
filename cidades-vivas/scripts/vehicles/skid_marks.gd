class_name SkidMarks
extends Node3D
## Marcas de pneu no asfalto: uma fita escura por roda traseira enquanto o pneu queima
## (Chassis.burning). As fitas ficam no chão, clareiam com o tempo e as mais velhas dão lugar às
## novas. Uma só peça para o mundo todo, criada na primeira marca.

const STEP := 0.3               ## metros entre dois pontos da fita
const MAX_POINTS := 60          ## depois disso começa outra fita
const MAX_RIBBONS := 90
const LIFE := 75.0              ## segundos até sumir
const LIFT := 0.018

static var current: SkidMarks
static var _mat: StandardMaterial3D

var _ribbons: Array = []        # [MeshInstance3D, segundo em que parou de crescer]
var _t := 0.0


class Ribbon:
	var node: MeshInstance3D
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var last := Vector3.INF


class Trail:
	var ribbons: Array = [null, null]

	func stop() -> void:
		ribbons = [null, null]


## Chamado a cada passo pelo veículo dirigido. Só faz algo se o pneu está queimando.
static func track(v: Vehicle) -> void:
	var heat := v.chassis.burning()
	if heat < 0.12 or v.air_borne():
		if v.skid:
			v.skid.stop()
		return
	if not is_instance_valid(current) or not current.is_inside_tree():
		current = SkidMarks.new()
		current.name = "MarcasDePneu"
		v.get_tree().root.add_child(current)
	if v.skid == null:
		v.skid = Trail.new()
	var c := v.chassis
	var n := 1 if v.two_wheels() else 2
	for i in n:
		var side := 0.0 if n == 1 else (1.0 if i == 0 else -1.0)
		var at := v.global_transform * (v.tilt_basis() * Vector3(side * c.track * 0.5, 0.0, -c.b))
		current._extend(v.skid, i, at, 0.05 if n == 1 else 0.1, heat)


static func _material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.vertex_color_use_as_albedo = true
		_mat.albedo_color = Color(0.02, 0.02, 0.022)
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.render_priority = -1
	return _mat


func _extend(trail: Trail, i: int, at: Vector3, half: float, heat: float) -> void:
	var r: Ribbon = trail.ribbons[i]
	if r != null and not is_instance_valid(r.node):
		r = null
	if r == null:
		r = _start(at)
		trail.ribbons[i] = r
		return
	var step := at - r.last
	if step.length_squared() < STEP * STEP:
		return
	if step.length_squared() > 9.0:             # teleporte ou troca de lugar: não risca o caminho
		trail.ribbons[i] = _start(at)
		return
	var side := Vector3(-step.z, 0.0, step.x).normalized() * half
	var up := Vector3.UP * LIFT
	var origin := r.node.position
	var alpha := Color(1, 1, 1, 0.2 + 0.5 * heat)
	if r.verts.is_empty():
		r.verts.append_array([r.last + side + up - origin, r.last - side + up - origin])
		r.cols.append_array([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0)])
	r.verts.append_array([at + side + up - origin, at - side + up - origin])
	r.cols.append_array([alpha, alpha])
	r.last = at
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = r.verts
	arr[Mesh.ARRAY_COLOR] = r.cols
	var mesh := r.node.mesh as ArrayMesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arr)
	mesh.surface_set_material(0, _material())
	for e: Array in _ribbons:
		if e[0] == r.node:
			e[1] = _t
	if r.verts.size() >= MAX_POINTS * 2:
		trail.ribbons[i] = _start(at)


func _start(at: Vector3) -> Ribbon:
	var r := Ribbon.new()
	r.node = MeshInstance3D.new()
	r.node.mesh = ArrayMesh.new()
	r.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.node.position = at
	r.last = at
	add_child(r.node)
	_ribbons.append([r.node, _t])
	while _ribbons.size() > MAX_RIBBONS:
		(_ribbons.pop_front()[0] as Node).queue_free()
	return r


func _process(delta: float) -> void:
	_t += delta
	for e: Array in _ribbons.duplicate():
		var age := _t - float(e[1])
		if age > LIFE:
			_ribbons.erase(e)
			(e[0] as Node).queue_free()
		else:
			(e[0] as GeometryInstance3D).transparency = smoothstep(LIFE * 0.4, LIFE, age)
