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


## Cantos chanfrados na frente e no verso. Cada faixa acompanha o giro
## das mãos e tem espessura para continuar legível na câmera lateral.
func _sign_face(w: float, h: float, z: float, rim: float, ink: Material) -> void:
	var ring := PackedVector3Array([
		Vector3(-w+rim,h,z),Vector3(w-rim,h,z),Vector3(w,h-rim,z),Vector3(w,-h+rim,z),
		Vector3(w-rim,-h,z),Vector3(-w+rim,-h,z),Vector3(-w,-h+rim,z),Vector3(-w,h-rim,z)])
	var v := PackedVector3Array()
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%8]
		var dz := Vector3.BACK * (0.086 if z < 0.01 else 0.024)
		v.append_array([Vector3(0,0,z),a,b,a,a-dz,b,b,a-dz,b-dz])
		if z < 0.01:
			v.append_array([Vector3(0,0,z)-dz,b-dz,a-dz])
	var mesh := ArrayMesh.new()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = v
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	_piece(_frame,mesh,ink,Vector3.ZERO)


func prepare(color: Color) -> void:
	_frame = Node3D.new()
	add_child(_frame)
	_tint = _finish(Color("#F5F1E7"), true)
	_empty = _finish(Color("#464B55"), true)
	var dark := _finish(Color("#101521"),true)
	var ink := _finish(color,true)
	_sign_face(1.11,0.882,0.0,0.265,_tint)
	_sign_face(1.066,0.839,0.018,0.243,ink)
	_sign_face(0.993,0.78,0.037,0.216,dark)
	_box(_frame, Vector3(1.58,0.292,0.023), ink, Vector3(0,0.644,0.055))
	_word(Label3D.new(),I18n.t("ROUND"),0.27,0.647,OrgLook.ink_on(color))
	_word(number,"",1.22,-0.067,Color.WHITE)
	for sd in [-1.,1.]:
		_box(_frame,Vector3(0.073,0.59,0.016),ink,Vector3(0.94*sd,-0.06,0.05))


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
	position = (a+b)*0.5 + upright*0.446 + front*0.235
	var drop := float((pair.rig as Rig2D).pose.get("show_drop", 0.0))
	if drop > 0.0:
		# Numa mão só: pendurada pela borda de cima, um pouco torta, de frente para a câmera.
		var turned := Basis(Vector3.UP, 0.0).rotated(Vector3.BACK, 0.10)
		basis = Basis(basis.get_rotation_quaternion().slerp(turned.get_rotation_quaternion(), drop))
		position = position.lerp(a - basis.y * 0.80 + basis.z * 0.16, drop)
	_frame.scale.x = 1.0 if drop > 0.5 else clampf((a.distance_to(b) + 0.31)/2.22,0.96,1.22)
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
