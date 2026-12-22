extends Node
## godot --headless --path . -- --tool=pintura_test
## Confere compartilhamento, seleção dos vértices de pintura, luzes e
## independência da lataria após uma pancada, sem montar o mundo.

var _fails := 0
var _models := 0
var _meshes := 0
var _vertices := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		if _fails < 10:
			printerr("FALHA: ", what)
		_fails += 1


func _compare(a: Node, b: Node) -> void:
	if a is MeshInstance3D:
		var mesh: Mesh = a.mesh
		_check(mesh == b.mesh, "cópia da malha por cor em " + String(a.name))
		if mesh and mesh.has_meta(VehicleFold.PAINT_META):
			var count := 0
			var mark := VehicleFold.MARK
			for i in mesh.get_surface_count():
				var folded := VehicleFold.is_folded(mesh.surface_get_material(i))
				var arrays := mesh.surface_get_arrays(i)
				if arrays[Mesh.ARRAY_COLOR] == null:
					continue
				var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
				for c in colors:
					var source := absf(c.r - mark.r) < 0.004 and absf(c.g - mark.g) < 0.004 and absf(c.b - mark.b) < 0.004
					var paint := folded and c.a > 0.1 and c.a < 0.9
					if source != paint:
						_check(false, "seleção de pintura em %s, vértice %s" % [a.name, c])
					if paint:
						count += 1
			_check(bool(mesh.get_meta(VehicleFold.PAINT_META)) == (count > 0), "marcação da malha")
			if count:
				_meshes += 1
				_vertices += count
				_check(a.get_instance_shader_parameter("body_tint") == Vector3.RIGHT, "pintura vermelha")
				_check(b.get_instance_shader_parameter("body_tint") == Vector3.BACK, "pintura azul")
	for i in a.get_child_count():
		_compare(a.get_child(i), b.get_child(i))


func _ready() -> void:
	var started := Time.get_ticks_msec()
	var us := 0
	for vd: Dictionary in DB.vehicles.values():
		if vd.get("perfil", vd.get("classe", "")) in VehicleCache.NO_RECOLOR:
			continue
		_models += 1
		var v := Vehicle.new()
		v.setup(vd, Color.RED)
		var t := Time.get_ticks_usec()
		var other := VehicleCache.build(vd, Color.BLUE)
		us += Time.get_ticks_usec() - t
		var before := _vertices
		_compare(v.parts.root, other.root)
		_check(_vertices > before, "sem pintura em " + String(vd.id))
		v.parts.set_lights(4.0, 3.0)
		_check(v.parts.head_mat != other.head_mat and other.head_mat.emission_energy_multiplier == 0.0, "faróis independentes")
		for piece: MeshInstance3D in v.parts.light_nodes:
			_check(piece.get_instance_shader_parameter("head_energy") == 4.0, "farol apagado")
			_check(piece.get_instance_shader_parameter("brake_energy") == 3.0, "freio apagado")
		if _models == 1:
			var body := v.parts.body
			var original := body.mesh
			var point: Vector3 = original.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][0]
			v.damage.deform(point, Vector3.BACK, 0.1, 0.8)
			_check(original == other.body.mesh and original != body.mesh, "o amassado atingiu outro carro")
			_check(body.get_instance_shader_parameter("body_tint") == Vector3.RIGHT, "perdeu tinta após amassar")
		other.root.free()
		v.free()
	_check(_models > 0 and _vertices > 0, "nenhuma pintura testada")
	print("Pintura · %d modelos, %d peças, %d vértices, %.2f ms para copiar em outra cor, %d ms de teste, %d falhas" % [
		_models, _meshes, _vertices, us / 1000.0, Time.get_ticks_msec() - started, _fails])
	get_tree().quit(1 if _fails else 0)
