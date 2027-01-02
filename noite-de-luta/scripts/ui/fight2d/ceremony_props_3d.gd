extends Node3D
## A placa usa as duas palmas computadas na pose. O eixo entre as mãos
## dá o balanço do objeto. O número não gira para seguir a câmera.
## A placa do round: um octógono regular e claro, de uns 61 cm de lado a lado, com o número grande e escuro.
const APOTHEM := 1.09
const THICK := 0.045
var number := Label3D.new()
var _frame: Node3D
var _used := -1


static func _finish(color: Color, flat := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.71
	if flat:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func _piece(group: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = mat
	piece.position = pos
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.layers = 2
	group.add_child(piece)
	return piece


static func _box(group: Node3D, dim: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = dim
	return _piece(group, shape, mat, pos)


func _word(label: Label3D, text: String, height: float, y: float, ink: Color, widest := 1.5) -> void:
	label.font = UfcTv.heavy()
	label.font_size = 260
	label.pixel_size = height / 260.0
	label.text = text
	var wide := UfcTv.heavy().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 260).x * label.pixel_size
	label.pixel_size *= minf(1.0, widest / maxf(wide, 0.001))
	label.outline_size = 0
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.modulate = ink
	label.position = Vector3(0, y, 0.012)
	label.layers = 2
	add_child(label)


static func _corner(apothem: float, i: int, z: float) -> Vector3:
	var a := PI / 8.0 + i * PI / 4.0
	return Vector3(cos(a), sin(a), 0.0) * apothem / cos(PI / 8.0) + Vector3(0, 0, z)


## A chapa: frente, verso e a espessura na borda.
func _plate(ink: Material) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i in 8:
		var a := _corner(APOTHEM, i, 0.0)
		var b := _corner(APOTHEM, i + 1, 0.0)
		var d := Vector3(0, 0, -THICK)
		v.append_array([Vector3.ZERO, b, a, d, a + d, b + d, a, b, a + d, b, b + d, a + d])
		var side := ((a + b) * 0.5).normalized()
		for k in 12:
			n.append(Vector3.BACK if k < 3 else (Vector3.FORWARD if k < 6 else side))
	_solid(v, n, ink)


## O filete: um contorno fino, paralelo à borda.
func _line(outer: float, wide: float, ink: Material) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i in 8:
		var a := _corner(outer, i, 0.006)
		var b := _corner(outer, i + 1, 0.006)
		var c := _corner(outer - wide, i, 0.006)
		var d := _corner(outer - wide, i + 1, 0.006)
		v.append_array([a, c, b, b, c, d])
		for k in 6:
			n.append(Vector3.BACK)
	_solid(v, n, ink)


func _solid(v: PackedVector3Array, n: PackedVector3Array, ink: Material) -> void:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = v
	data[Mesh.ARRAY_NORMAL] = n
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	_piece(_frame, mesh, ink, Vector3.ZERO)


## `house` é a marca da organização, na etiqueta de cima; `night`, o nome do evento, embaixo.
func prepare(color: Color, house := "", night := "") -> void:
	_frame = Node3D.new()
	add_child(_frame)
	var paper := _finish(Color("#F3F4F6"))
	paper.roughness = 0.5
	# A arena é escura e a placa precisa ser lida do outro lado dela.
	paper.emission_enabled = true
	paper.emission = Color("#F3F4F6") * 0.30
	_plate(paper)
	_line(0.80, 0.014, _finish(Color("#8E939C"), true))
	var label := house if house != "" else I18n.t("ROUND")
	var mark := Label3D.new()
	_word(mark, label.to_upper(), 0.20, 0.93, OrgLook.ink_on(color), 0.72)
	var wide := UfcTv.heavy().get_string_size(mark.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 260).x * mark.pixel_size
	_box(_frame, Vector3(wide + 0.10, 0.20, 0.008), _finish(color, true), Vector3(0, 0.93, 0.002))
	_word(number, "", 1.22, 0.0, Color("#14181F"))
	_word(Label3D.new(), night.to_upper(), 0.13, -0.925, Color("#2A303A"), 0.78)


func hold(pair: Dictionary, n: int) -> void:
	var a: Vector3 = pair.na_hand
	var b: Vector3 = pair.fa_hand
	var right := (a-b).normalized()
	if right.x < 0:
		right = -right
	# Quando há troca de lado, a palma mais próxima passa para o outro
	# canto da placa sem inverter a leitura da frente do objeto.
	if absf(right.x) < 0.35:
		right = Vector3.RIGHT
	var front := right.cross(Vector3.UP).normalized()
	var upright := front.cross(right)
	basis = Basis(right,upright,front)
	position = (a+b)*0.5 + upright*0.446 + front*0.235
	var drop := float((pair.rig as Rig2D).pose.get("show_drop", 0.0))
	if drop > 0.0:
		# Numa mão só: pendurada pela borda de cima, um pouco torta, de frente para a câmera.
		var turned := Basis(Vector3.UP, 0.0).rotated(Vector3.BACK, 0.10)
		basis = Basis(basis.get_rotation_quaternion().slerp(turned.get_rotation_quaternion(), drop))
		position = position.lerp(a - basis.y * 0.80 + basis.z * 0.16, drop)
	if _used == n:
		return
	number.text = str(n)
	_used = n


static func _tube(parent: Node3D, mat: Material, at: Vector3, h: float, top: float, bottom: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 1
	mesh.height = h
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	_piece(parent, mesh, mat, at)


## Conjunto montado uma vez por banco. O balde fica do lado externo do
## canto, fora da área de apoio dos pés e do caminho do treinador.
static func corner(seat: Node3D, sd: float, color: Color) -> void:
	var black := _finish(Color("#19232E"))
	var band := _finish(color)
	var water := _finish(Color("#AACCDC"))
	var cloth := _finish(Color("#F4F1E7"))
	var foot := Vector3(0.98*sd,0,0.87)
	_tube(seat,black,foot+Vector3.UP*0.51,1.02,0.58,0.42)
	_tube(seat,band,foot+Vector3.UP*0.98,0.083,0.61,0.61)
	_tube(seat,black,foot+Vector3.UP*1.02,0.04,0.54,0.54)
	_box(seat,Vector3(0.54,0.13,0.65),cloth,foot+Vector3(0,1.08,0.32))
	_box(seat,Vector3(0.54,0.84,0.10),cloth,foot+Vector3(0,0.71,0.59))
	_box(seat,Vector3(0.54,0.063,0.11),band,foot+Vector3(0,0.43,0.59))
	var flask := Vector3(0.22*sd,0,1.08)
	_tube(seat,water,flask+Vector3.UP*0.36,0.72,0.146,0.146)
	_tube(seat,band,flask+Vector3.UP*0.33,0.235,0.15,0.15)
	_tube(seat,black,flask+Vector3.UP*0.742,0.094,0.16,0.16)
	_tube(seat,band,flask+Vector3.UP*0.816,0.105,0.053,0.07)
