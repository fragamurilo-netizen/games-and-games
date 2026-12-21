extends Node
## godot --headless --path . -- --tool=anatomia_fauna_test
## Confere o contato com o solo, a passada, a volta da pose distante e o custo de cada bicho.

var _failures := 0
var _peak := 0
var _largest := ""
var _total := 0


func _check(valid: bool, problem: String) -> void:
	if not valid:
		_failures += 1
		printerr(problem)


func _inspect(id: String, variant: int) -> void:
	var a := Animal.new()
	a.setup(null, id, variant, Vector3.ZERO, 73)
	var mesh_count := 0
	var triangles := 0
	for part: MeshInstance3D in a.body.find_children("*", "MeshInstance3D", true, false):
		mesh_count += 1
		var mesh := part.mesh
		_check(mesh.get_surface_count() == 1, id + " tem materiais separados na mesma peça")
		_check(mesh.surface_get_material(0) is ShaderMaterial, id + " perdeu o acabamento")
		var arrays := mesh.surface_get_arrays(0)
		triangles += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			if not normal.is_finite() or normal.length_squared() < 0.91:
				_check(false, id + " tem normal inválida")
				break
	_check(mesh_count <= 7, id + " passou de sete peças")
	if triangles > _peak:
		_peak = triangles
		_largest = id
	_total += triangles
	var legs: Array = a.body.get_meta("pernas")
	var bird: bool = a.def.corpo == "ave"
	for i in legs.size():
		var leg: Node3D = legs[i]
		var part := leg.get_child(0) as MeshInstance3D
		var bottom := leg.position.y + part.mesh.get_aabb().position.y
		_check(absf(bottom) < 0.013, id + " sem apoio no chão · " + str(bottom))
		if not bird and a.def.corpo != "jacare" and i % 2 == 1:
			_check(part.mesh == legs[i - 1].get_child(0).mesh, id + " duplicou a malha do par")
	a.state = Animal.WALK
	a.speed = float(a.def.andar)
	var lifted := false
	for frame in 32:
		a._animate(1.0 / 30.0)
		for leg: Node3D in legs:
			lifted = lifted or leg.scale.y < 0.985
			_check(leg.transform.is_finite() and leg.scale.y > 0.67 and leg.scale.y <= 1.191, id + " perdeu a proporção durante a passada")
	_check(lifted, id + " arrasta os pés")
	a._near_pose = false
	a._animate(0.1)
	for leg: Node3D in legs:
		_check(is_equal_approx(leg.scale.y, 1.0), id + " manteve flexão na pose distante")
	a.state = Animal.IDLE
	a.speed = 0.0
	a._animate(0.1)
	for leg: Node3D in legs:
		_check(is_zero_approx(leg.rotation.x), id + " não voltou ao repouso")
	a.free()


func _ready() -> void:
	var count := 0
	for id: String in DB.animals.especies:
		var variants: Array = DB.animals.especies[id].get("variantes", [])
		for v in maxi(1, variants.size()):
			_inspect(id, v)
			count += 1
	_check(count > 0, "Catálogo vazio")
	print("Anatomia · %d variantes · %d triângulos em média · máximo %d (%s) · %d falhas" % [
		count, _total / maxi(count, 1), _peak, _largest, _failures])
	get_tree().quit(1 if _failures else 0)
