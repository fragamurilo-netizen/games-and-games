extends Node
## Regressão visual/técnica sem tocar os saves. Rodar com HOME/XDG isolados:
## godot --headless --path work-day -- --tool=npc_visual_test
## --baseline compara os mesmos modelos na versão anterior; --full confere o elenco inteiro.
## Headless não prova aparência, desempenho de GPU ou ausência de artefatos em movimento.

var failures: Array[String] = []
var reports: Array = []
var baseline := false

func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		push_error(label)

func _ready() -> void:
	baseline = "--baseline" in OS.get_cmdline_user_args()
	var save_before := JSON.stringify(NpcStore.load_all())
	for name: String in ["character", "character_wear"]:
		var shader: Shader = load("res://assets/shaders/%s.gdshader" % name)
		check(shader != null, "shader " + name)
		check(shader.get_shader_uniform_list().size() >= 9, "compiled shader metadata " + name)
	HumanBuilder.warm_up()
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		DB.use_company(cid)
		var layout := OfficeLayout.new()
		layout.build(DB.office)
		var cast := NpcStore.base_cast(DB.company, layout)
		check(cast.size() == int(DB.company["total_funcionarios"]), cid + " elenco completo")
		var selected: Array = range(cast.size()) if "--full" in OS.get_cmdline_user_args() else [0, 1, cast.size() / 2, cast.size() - 1]
		for index: int in selected:
			var person: Dictionary = cast[index]
			var p: Dictionary = (person["aparencia"] as Dictionary).duplicate(true)
			p["idade"] = person["idade"]
			p["sexo"] = person["sexo"]
			p["nome"] = person["nome"]
			var before := Time.get_ticks_msec()
			var arrays := HumanBuilder.build_arrays(p)
			var records: Array = []
			for surface: Dictionary in arrays["surfaces"]:
				var a: Array = surface["arrays"]
				var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
				check(vertices.size() == normals.size(), cid + " normal count")
				for i in vertices.size():
					check(vertices[i].is_finite() and normals[i].is_finite(), cid + " finite vertex")
					var total := weights[i * 4] + weights[i * 4 + 1] + weights[i * 4 + 2] + weights[i * 4 + 3]
					check(absf(total - 1.0) < 0.001, cid + " skin weights")
				records.append({"vertices": vertices.size(), "geometry": hash(vertices), "normals": hash(normals),
					"bones": hash(a[Mesh.ARRAY_BONES]), "weights": hash(weights), "indices": hash(a[Mesh.ARRAY_INDEX]),
					"uv": hash(a[Mesh.ARRAY_TEX_UV]), "uv2": hash(a[Mesh.ARRAY_TEX_UV2])})
			var body := HumanBuilder.assemble(HumanBuilder.finish(arrays))
			var skeleton: Skeleton3D = body.get_node("esqueleto")
			check(skeleton.get_bone_count() == HumanBuilder.Bn.TOTAL, cid + " skeleton unchanged")
			if not baseline:
				var mesh: MeshInstance3D = skeleton.get_node("malha")
				check(is_equal_approx(float(mesh.get_instance_shader_parameter("body_height")), float(arrays["j"]["H"])), "height uniform")
			reports.append({"company": cid, "id": person["id"], "name": person["nome"], "height": arrays["j"]["H"],
				"surfaces": records, "bones": skeleton.get_bone_count(), "build_ms": Time.get_ticks_msec() - before})
			body.free()
			await get_tree().process_frame
		await test_editor(cid, cast[0])
	check(JSON.stringify(NpcStore.load_all()) == save_before, "preview must not write saves")
	print("NPC_VISUAL_REPORT=", JSON.stringify({"baseline": baseline, "models": reports, "failures": failures}))
	get_tree().quit(0 if failures.is_empty() else 1)

func test_editor(cid: String, person: Dictionary) -> void:
	var editor := NpcEditor.new()
	add_child(editor)
	editor.open_person(cid, person.duplicate(true), false)
	for i in 5000:
		if editor._body != null and editor._job == null:
			break
		await get_tree().create_timer(0.01).timeout
	check(editor._body != null, cid + " preview built")
	check(editor._tabs.get_tab_count() == 7, cid + " seven tabs")
	var titles: Array[String] = []
	for i in editor._tabs.get_tab_count():
		titles.append(editor._tabs.get_tab_title(i))
	check(titles == ["Quem é", "Corpo", "Rosto e cabelo", "Roupa", "Jeito", "Vida", "História"], cid + " tabs preserved")
	if not baseline and editor._body != null:
		var original := JSON.stringify(editor.data)
		editor._focus_preview(true)
		check(editor._face_cam and not editor._auto_turn, "portrait pauses spin")
		editor._set_preview_angle(PI * 0.5)
		check(is_equal_approx(editor._turn.rotation.y, PI * 0.5), "profile preset")
		editor._set_preview_angle(PI)
		check(is_equal_approx(absf(editor._turn.rotation.y), PI), "back preset")
		var wheel := InputEventMouseButton.new()
		wheel.pressed = true
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		var distance_before := editor._cam.position.z
		editor._on_view_input(wheel)
		check(editor._cam.position.z < distance_before, "zoom in")
		for i in 40:
			editor._on_view_input(wheel)
		check(is_equal_approx(editor._zoom, 1.6), "zoom upper clamp")
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		for i in 60:
			editor._on_view_input(wheel)
		check(is_equal_approx(editor._zoom, 0.7), "zoom lower clamp")
		editor._reset_preview()
		check(not editor._face_cam and is_equal_approx(editor._zoom, 1.0), "reset preview")
		editor._drag = true
		var release := InputEventMouseButton.new()
		release.button_index = MOUSE_BUTTON_LEFT
		editor._input(release)
		check(not editor._drag, "release outside viewport")
		check(JSON.stringify(editor.data) == original, "camera does not alter NPC data")
		# Mesmo enquadramento relativo para os extremos de altura aceitos pelo editor.
		var original_j: Dictionary = editor._body.get_meta("j")
		for h: float in [1.45, 2.05]:
			editor._body.set_meta("j", {"H": h})
			editor._place_cam()
			check(is_equal_approx(editor._cam.position.z / h, 2.15), "height-aware camera")
		editor._body.set_meta("j", original_j)
		editor._place_cam()
		# Fechar enquanto o novo corpo está em construção não abandona a thread.
		editor._start_build()
	remove_child(editor)
	editor.free()
	await get_tree().process_frame
