extends RefCounted
## Louça, comida e talheres locais à cadeira. O cache contém apenas malhas
## imutáveis, compartilhadas por todos os lugares da copa e do jantar.
const B = preload("res://scripts/actors/body/bones.gd")
const Motion = preload("res://scripts/actors/meal_motion.gd")
const SILVER := Color("c4d1d5")
const OAT := Color("fff1c7")
const SAUCE := Color("b53b1d")
const HERB := Color("4b912f")
const GREEN := Color("9acb45")
const DISHES := ["lasanha", "tapioca", "pastel", "pizza", "sushi", "hambúrguer", "hamburguer",
	"salada", "feijoada", "moqueca", "strogonoff", "quibe", "churrasco"]
static var _meshes := {}
static var _paint: StandardMaterial3D
var plate: MeshInstance3D
var food: MeshInstance3D
var fork: MeshInstance3D
var bite: MeshInstance3D
var _recipe := ""


static func _at(x: float, y: float, z: float, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))


static func _ring(m: MeshBatch, radius: float, h: float, width: float, color: Color) -> void:
	var arc := PackedVector3Array()
	var thickness := PackedFloat32Array()
	for k in 41:
		var angle := TAU * k / 40
		arc.append(Vector3(radius * cos(angle), h, radius * sin(angle)))
		thickness.append(width)
	m.tube(arc, thickness, _paint, color, 6)


static func _dishes() -> ArrayMesh:
	var m := MeshBatch.new()
	var china := Color("f6ede1")
	m.cyl(_at(0, 0, 0), 0.084, 0.099, 0.009, _paint, china, 36)
	m.cyl(_at(0, 0.005, 0), 0.095, 0.131, 0.017, _paint, china, 36, false)
	var rings := []
	for section: Vector2 in [Vector2(0.097, 0.009), Vector2(0.107, 0.012), Vector2(0.122, 0.021), Vector2(0.131, 0.022)]:
		var row := PackedVector3Array()
		for k in 36:
			row.append(Vector3(section.x, section.y, 0).rotated(Vector3.UP, k * TAU / 36.0))
		rings.append(row)
	m.loft(rings, _paint, true, false, china, [], Vector3.UP)
	_ring(m, 0.130, 0.022, 0.0023, Color("226674"))
	_ring(m, 0.117, 0.019, 0.0012, Color("cc9953"))
	# Guardanapo dobrado e faca ao lado do prato.
	m.box_at(Vector3(0.165, 0.0025, -0.012), Vector3(0.061, 0.005, 0.212), _paint, Color("d4cbb4"))
	for z in [-0.10, 0.077]:
		m.box_at(Vector3(0.165, 0.0053, z), Vector3(0.061, 0.001, 0.0035), _paint, Color("337477"))
	var steel := Mats.painted(SILVER, 0.28, 0.82)
	m.rbox(_at(0.167, 0.011, -0.063), Vector3(0.015, 0.011, 0.089), 0.003, steel)
	m.rbox(_at(0.164, 0.011, 0.034), Vector3(0.019, 0.005, 0.109), 0.002, steel)
	return m.commit()


static func _utensil() -> ArrayMesh:
	var m := MeshBatch.new()
	var metal := Mats.painted(SILVER, 0.23, 0.83, 0.22)
	m.rbox(_at(0, 0, 0.012), Vector3(0.014, 0.0065, 0.063), 0.003, metal)
	m.tube(PackedVector3Array([Vector3(0, 0, 0.04), Vector3(0, 0, 0.063), Vector3(0, -0.005, 0.081)]),
		PackedFloat32Array([0.004, 0.0031, 0.004]), metal)
	m.rbox(_at(0, -0.005, 0.081), Vector3(0.023, 0.005, 0.014), 0.002, metal)
	for k in 4:
		var x := (k - 1.5) * 0.0064
		m.tube(PackedVector3Array([Vector3(x, -0.005, 0.086), Vector3(x, -0.004, 0.104), Vector3(x, 0, Motion.FORK_LENGTH)]),
			PackedFloat32Array([0.0019, 0.00135, 0.0006]), metal, Color.WHITE, 6)
	return m.commit()


static func _garnish(m: MeshBatch, x: float, z: float) -> void:
	for k in 8:
		var angle := k * 2.4
		m.sphere(_at(x + cos(angle)*0.021, 0.008 + k*0.002, z + sin(angle)*0.022, -angle),
			Vector3(0.026, 0.007, 0.013), _paint, GREEN if k%2 else HERB, 4, 7)
	for k in 3:
		m.sphere(_at(x - 0.022 + k*0.017, 0.023, z - 0.022 + 0.016*(k%2)), Vector3.ONE * 0.012, _paint, Color("ed4827"), 4, 8)


static func _rice(m: MeshBatch, x: float, z: float) -> void:
	m.sphere(_at(x, 0.005, z), Vector3(0.048, 0.035, 0.05), _paint, OAT, 5, 10, 0.0, 1.0)
	for k in 29:
		var t := 2.4 * k
		var r := sqrt(k / 30.0)
		m.sphere(_at(x + cos(t)*0.047*r, 0.005 + 0.035*sqrt(1-r*r), z + sin(t)*0.049*r, t),
			Vector3(0.007, 0.003, 0.003), _paint, HERB if k%11 == 1 else Color("fff8e9"), 3, 5)


static func _recipe_color(key: String) -> Color:
	match key:
		"feijoada": return Color("612f20")
		"moqueca": return Color("f58b28")
		"strogonoff": return Color("dd8c42")
		"quibe", "churrasco": return Color("a45431")
		"salada": return GREEN
		"sushi": return Color("fc845a")
		"tapioca": return OAT
	return Color("e5a049")


static func _serving(key: String, on_fork: bool) -> ArrayMesh:
	var m := MeshBatch.new()
	var sauce := _recipe_color(key)
	if on_fork:
		m.sphere(_at(0, 0.005, 0), Vector3(0.011, 0.008, 0.015), _paint, sauce, 4, 8)
		m.sphere(_at(0.002, 0.011, 0.003), Vector3(0.006, 0.003, 0.005), _paint, HERB, 3, 6)
		return m.commit()
	match key:
		"sushi":
			for i in 6:
				var x := (i%3-1) * 0.052
				var z := -0.029 if i<3 else 0.028
				m.cyl(_at(x,0,z),0.022,0.022,0.031,_paint,Color("21352d"),14)
				m.cyl(_at(x,0.031,z),0.019,0.019,0.003,_paint,OAT,14)
				m.cyl(_at(x,0.034,z),0.011,0.011,0.003,_paint,sauce,9)
		"pizza":
			m.cyl(_at(0,0,0),0.1,0.10,0.016,_paint,Color("c1752d"),26)
			m.cyl(_at(0,0.016,0),0.092,0.094,0.007,_paint,Color("f8c451"),26)
			_ring(m, 0.095, 0.017, 0.008, sauce)
			for k in 11:
				var r := 0.072 if k<7 else 0.03
				m.cyl(_at(sin(k*2.7)*r,0.023,cos(k*2.7)*r),0.014,0.013,0.002,_paint,SAUCE,10)
		"lasanha", "tapioca", "pastel":
			for i in 5:
				m.rbox(_at(-0.023,0.005 + i*0.009,-0.009),Vector3(0.099,0.011,0.122),0.005,_paint,sauce if i%2 == 0 else SAUCE)
			_garnish(m,0.056,0.014)
		"hambúrguer", "hamburguer":
			for i in 4:
				m.cyl(_at(0,i*0.013,0),0.068,0.069,0.014,_paint,[sauce,HERB,Color("844427"),Color("f0a029")][i],17)
			m.sphere(_at(0,0.052,0),Vector3(0.071,0.033,0.069),_paint,sauce,6,18,0.0,1.0)
		"salada":
			_garnish(m,-0.04,-0.03)
			_garnish(m,0.04,-0.022)
			_garnish(m,0,0.046)
		_:
			_rice(m, -0.045, -0.012)
			_garnish(m, 0.003, 0.054)
			for k in 3:
				m.rbox(_at(0.033, 0.012, k*0.029-0.046, 0.16), Vector3(0.077,0.022,0.026),0.009,_paint,sauce)
				for j in 4:
					m.box_at(Vector3(0.007+j*0.015, 0.023, k*0.029-0.043),Vector3(0.004,0.001,0.016),_paint,sauce.darkened(0.42),0.45)
	return m.commit()


static func _node(parent: Node3D, label: String, mesh: ArrayMesh) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = label
	inst.mesh = mesh
	parent.add_child(inst)
	return inst


func clear() -> void:
	if is_instance_valid(plate):
		plate.hide()
		fork.hide()


func sync(parent: Node3D, anim: HumanAnimator) -> void:
	if anim.pose != "comer":
		clear()
		return
	if not _meshes.has("plate"):
		_paint = Mats.vertex_colored(0.54).duplicate()
		_paint.vertex_color_is_srgb = true
		_meshes.plate = _dishes()
		_meshes.fork = _utensil()
	if not is_instance_valid(plate):
		plate = _node(parent, "Prato", _meshes.plate)
		fork = _node(parent, "Garfo", _meshes.fork)
		food = _node(plate, "Refeicao", null)
		bite = _node(fork, "Garfada", null)
		_recipe = ""
	var meal := anim.meal
	var key := meal.dish.to_lower()
	if key not in DISHES:
		key = ""
	if food.mesh == null or _recipe != key:
		_recipe = key
		if not _meshes.has("food_" + key):
			_meshes["food_" + key] = _serving(key, false)
			_meshes["bite_" + key] = _serving(key, true)
		food.mesh = _meshes["food_" + key]
		bite.mesh = _meshes["bite_" + key]
	plate.show()
	plate.position = meal.plate
	food.position.y = 0.009
	food.visible = meal.portion > 0.02
	food.scale = Vector3.ONE * pow(maxf(meal.portion, 0.001), 0.40)
	var hand := anim.sk.get_bone_global_pose(B.MAO_D)
	var center := hand * Motion.grip_offset(anim.H)
	fork.visible = anim._blend > 0.79
	fork.transform = Transform3D(meal.fork, center)
	bite.position.z = Motion.FORK_LENGTH - 0.009
	bite.visible = meal.bite > 0.025
	bite.scale = Vector3.ONE * maxf(meal.bite, 0.001)


## Origem no meio do copo, de modo que a borda gire junto aos lábios.
static func drinkware(mug: bool) -> ArrayMesh:
	var key := "mug" if mug else "cup"
	if _meshes.has(key):
		return _meshes[key]
	var m := MeshBatch.new()
	var shell := Mats.painted(Color("18757c") if mug else Color("e5ebec"), 0.28, 0.0, 0.45)
	var trim := Mats.painted(Color("eddfbd"), 0.26)
	var radius := 0.036 if mug else 0.033
	m.cyl(_at(0,-0.044,0),0.034 if mug else 0.024,radius,0.088,shell,Color.WHITE,20,false)
	m.cyl(_at(0,-0.044,0),0.034 if mug else 0.024,0.034 if mug else 0.024,0.002,shell,Color.WHITE,20)
	m.cyl(_at(0,0.042,0),radius+0.001,radius+0.001,0.003,trim,Color.WHITE,20)
	m.cyl(_at(0,0.045,0),radius-0.002,radius-0.002,0.0005,Mats.painted(Color("492711") if mug else Color("b3d8ef"),0.16),Color.WHITE,20)
	if mug:
		var arc := PackedVector3Array()
		var width := PackedFloat32Array()
		for i in 13:
			var t := i*PI / 12
			arc.append(Vector3(-0.033-0.027*sin(t),0.024*cos(t),0))
			width.append(0.0048)
		m.tube(arc,width,shell)
	_meshes[key] = m.commit()
	return _meshes[key]
