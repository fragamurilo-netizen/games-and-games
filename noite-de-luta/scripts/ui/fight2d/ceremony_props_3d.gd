extends Node3D
## A placa usa as duas palmas computadas na pose. O eixo entre as mãos
## dá o balanço do objeto. O número não gira para seguir a câmera.
var number := Label3D.new()
var ticks: Array[MeshInstance3D] = []
var _frame: Node3D
var _used := -1
var _total := -1
var _tint: StandardMaterial3D
var _empty: StandardMaterial3D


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


func _word(label: Label3D, text: String, height: float, y: float, ink: Color) -> void:
	label.font = UfcTv.heavy()
	label.font_size = 130
	label.pixel_size = height/130.0
	label.text = text
	label.outline_size = 0
	label.modulate = ink
	label.position = Vector3(0,y,0.099)
	label.layers = 2
	add_child(label)


func prepare(color: Color) -> void:
	_frame = Node3D.new()
	add_child(_frame)
	_tint = _finish(Color("#F5F1E7"), true)
	_empty = _finish(Color("#464B55"), true)
	var dark := _finish(Color("#101521"),true)
	var ink := _finish(color,true)
	_box(_frame, Vector3(2.22,1.63,0.073), _tint, Vector3.ZERO)
	_box(_frame, Vector3(2.13,1.54,0.027), dark, Vector3(0,0,0.047))
	_box(_frame, Vector3(2.13,0.35,0.023), ink, Vector3(0,0.593,0.070))
	_word(Label3D.new(),I18n.t("ROUND"),0.29,0.59,OrgLook.ink_on(color))
	_word(number,"",1.16,-0.124,Color.WHITE)


func hold(pair: Dictionary, n: int, total: int) -> void:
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
	position = (a+b)*0.5 + upright*0.48 + front*0.071
	_frame.scale.x = clampf((a.distance_to(b) + 0.31)/2.22,0.85,1.63)
	if _used == n and _total == total:
		return
	number.text = str(n)
	_used = n
	_total = total
	while ticks.size() < total:
		ticks.append(_box(self, Vector3(0.15,0.061,0.021),_empty,Vector3.ZERO))
	for i in ticks.size():
		ticks[i].visible = i < total
		ticks[i].position = Vector3((i-0.5*(total-1))*minf(0.219,1.8/total),-0.655,0.078)
		ticks[i].material_override = _tint if i < n else _empty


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


## Construção tardia. Só quem recebeu o título leva a plaqueta, os dois
## medalhões laterais e o nome da casa. As demais lutas não pagam esse custo.
static func relief(parent: Node3D, brand: String) -> Node3D:
	var ring := Node3D.new()
	parent.add_child(ring)
	var gold := _finish(Color("#F5BF51"))
	gold.roughness = 0.28
	gold.metallic = 0.32
	var enamel := _finish(Color("#17151B"))
	var inset := _finish(Color("#FBDF95"),true)
	var dark := _finish(Color("#1B1211"),true)
	var stud := SphereMesh.new()
	stud.radial_segments = 8
	stud.rings = 4
	stud.radius = 0.027
	stud.height = 0.054
	var plate := CylinderMesh.new()
	plate.radial_segments = 8
	plate.rings = 1
	plate.top_radius = 0.235
	plate.bottom_radius = 0.28
	plate.height = 0.10
	for sd in [-1.0,1.0]:
		var wing := Node3D.new()
		ring.add_child(wing)
		wing.position = Vector3(0.74*sd,0,0.18)
		wing.rotation.y = sd * 1.19
		var edge := _piece(wing,plate,gold,Vector3.ZERO)
		edge.rotation.x = PI*0.5
		var inside := _piece(wing,plate,enamel,Vector3(0,0,0.05))
		inside.rotation.x = PI*0.5
		inside.scale = Vector3.ONE * 0.78
		var inset_plate := _piece(wing,plate,gold,Vector3(0,0,0.08))
		inset_plate.rotation.x = PI*0.5
		inset_plate.scale = Vector3.ONE*0.51
		for i in 3:
			_piece(ring,stud,inset,Vector3(0.423*sd,(i-1)*0.104,0.786))
		_box(ring,Vector3(0.22,0.02,0.024),dark,Vector3(0,0.173*sd,0.845))
		_piece(ring,stud,inset,Vector3(0,0.339*sd,0.794))
	var tag := Label3D.new()
	tag.text = brand if brand.length() <= 6 and not brand.is_empty() else "MMA"
	tag.font = UfcTv.heavy()
	tag.font_size = 128
	tag.outline_size = 0
	tag.layers = 2
	tag.pixel_size = minf(0.00238,0.61/maxf(1.0,tag.font.get_string_size(tag.text,HORIZONTAL_ALIGNMENT_LEFT,-1,128).x))
	tag.modulate = Color("#140C0A")
	tag.position.z = 0.863
	ring.add_child(tag)
	return ring
