extends Node
## godot --headless --path . -- --tool=portas_test

var fails := 0


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		fails += 1


func _ready() -> void:
	_run.call_deferred()


func _car(id: String, tint: Color) -> Vehicle:
	var v := Vehicle.new()
	v.setup(DB.vehicles[id], tint)
	add_child(v)
	return v


## Raio curto cruzando a lateral até a forração. Verifica se o recorte
## deixa um vão real no casco, inclusive na altura da janela.
func _hits_skin(mesh: Mesh, point: Vector3) -> bool:
	var faces := mesh.get_faces()
	var source := point + Vector3.RIGHT * 0.3
	var target := point - Vector3.RIGHT * 0.32
	for k in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(source, target, faces[k], faces[k + 1], faces[k + 2]) != null:
			return true
	return false


func _run() -> void:
	var ids := ["sedan", "hatch", "viatura", "picape", "van_passageiros", "cupe"]
	if "--todos" in OS.get_cmdline_user_args():
		ids.clear()
		for def: Dictionary in DB.vehicles.values():
			if def.get("classe") == "carro":
				ids.append(def.id)
	for id: String in ids:
		var a := _car(id, Color.RED)
		var b := _car(id, Color.BLUE)
		var orig := a.parts.body.mesh
		var collision := a._shape.shape
		var hinge := a.parts.front_door_hinge
		var handle := Vector3(hinge.x, hinge.y - 0.08, a.parts.front_door_rear + 0.14)
		_check(orig == b.parts.body.mesh, id + " sem molde comum")
		var start := Time.get_ticks_usec()
		a.set_front_door(1, 0.5)
		var cut := a.parts.body.mesh
		print(id, " primeiro recorte em ", (Time.get_ticks_usec() - start) / 1000.0, " ms")
		var door := a.parts.body.get_node("porta_esquerda") as MeshInstance3D
		var half := door.transform * handle
		var window := false
		for i in door.mesh.get_surface_count():
			var mat := door.mesh.surface_get_material(i)
			if mat is ShaderMaterial and mat.shader == preload("res://assets/shaders/vehicle_glass.gdshader"):
				window = true
		_check(window, id + " sem vidro móvel")
		if id in ["sedan", "hatch", "viatura", "cupe"]:
			for h: float in [hinge.y - 0.18, hinge.y + 0.14]:
				var point := Vector3(hinge.x, h, lerpf(a.parts.front_door_rear, hinge.z, 0.35))
				_check(_hits_skin(orig, point) and _hits_skin(door.mesh, point) and not _hits_skin(cut, point),
					id + " lateral ausente ou duplicada a %.2f m" % h)
		_check(cut != orig and b.parts.body.mesh == orig and b.parts.body.get_child_count() == 0, id + " alterou a cópia")
		_check(half.x > handle.x and (door.transform * hinge).is_equal_approx(hinge), id + " pivô da esquerda errado")
		a.set_front_door(1, 1)
		_check((door.transform * handle).x > half.x, id + " sem progressão")
		b.set_front_door(-1, 1)
		var passenger := b.parts.body.get_node("porta_direita") as MeshInstance3D
		handle.x *= -1
		_check((passenger.transform * handle).x < handle.x, id + " abre para dentro")
		_check(b.parts.body.mesh == cut, id + " não reutilizou o recorte")
		a.set_front_door(1, 0)
		_check(a.parts.body.mesh == orig and a.parts.body.get_child_count() == 0, id + " fechamento incompleto")
		_check(a._shape.shape == collision and b.parts.body.mesh == cut, id + " mudou colisão ou a outra cópia")
		b.set_front_door(-1, 0)
		_check(b.parts.body.mesh == orig, id + " fechamento da direita")
		if id == "sedan":
			a.set_front_door(1, 0.85)
			a.set_front_door(-1, 0.4)
			var before := (a.parts.body.get_node("porta_esquerda") as MeshInstance3D).transform
			a.damage.deform(handle, Vector3.RIGHT, 0.05, 0.45)
			var after := (a.parts.body.get_node("porta_esquerda") as MeshInstance3D).transform
			_check(before.is_equal_approx(after), "a batida mudou o ângulo da porta")
			a.set_front_door(1, 0)
			_check(a.parts.body.get_child_count() == 2, "o motorista fechou a porta do passageiro")
			a.set_front_door(-1, 0)
			_check(a.parts.body.mesh != orig and b.parts.body.mesh == orig, "amassado perdido ou compartilhado")
		a.free()
		b.free()
	print("Portas dianteiras: ", fails, " falhas")
	get_tree().quit(1 if fails else 0)
