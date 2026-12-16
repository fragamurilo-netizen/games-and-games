extends Node
## Monta prédios sozinhos e tira fotos (fora, de costas, recortado por andar e de noite).
## xvfb-run godot --path . --rendering-driver vulkan -- --tool=preview_building --id=casa_terrea,bar --out=/tmp/prev
## --fotos=fora,costas,dentro,noite escolhe quais fotos tirar.

var _ids: PackedStringArray = ["casa_terrea"]
var _out := "/tmp/prev"
var _shots: PackedStringArray = ["fora", "costas", "dentro", "noite"]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--id="):
			_ids = a.substr(5).split(",")
		elif a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--fotos="):
			_shots = a.substr(8).split(",")
		elif a.begins_with("--gerar="):
			# interiores gerados: uso:semente:largura:fundo:andares:classe[,...]
			_ids = PackedStringArray()
			for spec_s in a.substr(8).split(","):
				var p := spec_s.split(":")
				var spec := {"uso": p[0], "semente": int(p[1]) if p.size() > 1 else 1, "w": int(p[2]) if p.size() > 2 else 10,
					"d": int(p[3]) if p.size() > 3 else 14, "andares": int(p[4]) if p.size() > 4 else 1, "classe": p[5] if p.size() > 5 else "C"}
				var id := "gerado_%s_%d" % [p[0], spec["semente"]]
				spec["id"] = id
				DB.buildings[id] = InteriorGen.generate(spec)
				_ids.append(id)
	if _ids.size() == 1 and _ids[0] == "todos":
		_ids = PackedStringArray(DB.buildings.keys())
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	var sky := SkyRig.new()
	world.add_child(sky)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	ground.material_override = Mats.surface("grama")
	world.add_child(ground)
	var rig := CameraRig.new()
	world.add_child(rig)
	for id in _ids:
		if not DB.buildings.has(id):
			push_error("prédio desconhecido: " + id)
			continue
		sky.fixed_hour = 15.5
		sky.update_sky()
		var def: Dictionary = DB.buildings[id]
		var index := WorldIndex.new()
		var t0 := Time.get_ticks_msec()
		var b := BuildingBuilder.build(def, {"pos": [0, 0], "rot": 0}, 0, index)
		print("%s: montado em %d ms, %d objetos" % [id, Time.get_ticks_msec() - t0, index.objects.size()])
		world.add_child(b)
		var side := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(80, 0.15, 4)
		side.mesh = sm
		side.position = Vector3(0, 0.075, b.plan.d * 0.5 + 2.2)
		side.material_override = Mats.surface("calcada")
		world.add_child(side)
		var span := maxf(b.plan.w, b.plan.d)
		rig.focus = Vector3(0, b.plan.floors.size() * 1.2, 0)
		rig.yaw_deg = 45.0
		rig.zoom = span * 1.35
		rig._apply(true)
		b.set_cut(-1)
		RenderingServer.global_shader_parameter_set("cv_cut_building", -1.0)
		for i in 4:
			await get_tree().process_frame
		if "fora" in _shots:
			await _shot("%s/%s_fora.png" % [_out, id])
		if "costas" in _shots:
			rig.yaw_deg = 225.0
			rig._apply(true)
			await _shot("%s/%s_costas.png" % [_out, id])
		if "dentro" in _shots:
			rig.yaw_deg = 45.0
			rig.zoom = span * 1.05
			for fi in b.plan.floors.size():
				rig.focus = Vector3(0, b.plan.floor_y(fi), 0)
				rig._apply(true)
				b.set_cut(fi)
				RenderingServer.global_shader_parameter_set("cv_cut_building", float(b.bid))
				RenderingServer.global_shader_parameter_set("cv_focus", Vector3(0, b.plan.floor_y(fi) + 0.1, 0))
				await _shot("%s/%s_dentro%d.png" % [_out, id, fi])
		if "comodos" in _shots:
			# um close de cada cômodo grande (gerados): câmera mais perto, recortada no andar
			rig.yaw_deg = 45.0
			var seen := {}
			var k := 0
			for key in b.rooms:
				var r: Dictionary = b.rooms[key]
				if r.get("externo", false) or (r["cells"] as Array).size() < 6 or seen.has(r["tipo"]) or k >= 8:
					continue
				seen[r["tipo"]] = true
				k += 1
				var fi := int(r["floor"])
				rig.focus = r["center"]
				rig.zoom = 9.0
				rig._apply(true)
				b.set_cut(fi)
				RenderingServer.global_shader_parameter_set("cv_cut_building", float(b.bid))
				RenderingServer.global_shader_parameter_set("cv_focus", (r["center"] as Vector3) + Vector3(0, 0.1, 0))
				await _shot("%s/%s_%s_%d.png" % [_out, id, r["tipo"], fi])
		if "noite" in _shots:
			sky.fixed_hour = 21.0
			sky.update_sky()
			b.set_lights(true)
			await _shot("%s/%s_noite.png" % [_out, id])
		b.queue_free()
		side.queue_free()
		await get_tree().process_frame
	get_tree().quit()


func _shot(path: String) -> void:
	for i in 3:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("foto: ", path)
