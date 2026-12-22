extends Node
## Fotos das praças do mapa gerado, montando só as células que cada uma toca (abre rápido).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan \
##     --resolution 1600x900 -- --tool=preview_pracas --praca=23,35 --out=/tmp/pracas
## --praca = números em "areas" do mundo.json (sem isso, todas); --vistas=alto,jogo,rua,topo;
## --hora=16; --lista só escreve o tipo e o tamanho de cada uma.

const VIEWS := {
	"alto": [96.0, 0.0], "jogo": [38.0, 0.0], "rua": [16.0, 1.0], "topo": [100.0, 0.0],
}

var _out := "/tmp/pracas"
var _hour := 15.5
var _ids := PackedInt32Array()
var _views := PackedStringArray(["alto"])
var _list := false
var _zoom := 0.0
var _yaw := 45.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var value := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--out": _out = value
			"--hora": _hour = float(value)
			"--zoom": _zoom = float(value)
			"--yaw": _yaw = float(value)
			"--vistas": _views = value.split(",", false)
			"--lista": _list = true
			"--praca":
				for id in value.split(",", false):
					_ids.append(int(id))
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	var sky := SkyRig.new()
	sky.fixed_hour = _hour
	world.add_child(sky)
	var costa := CostaVerde.new()
	world.add_child(costa)
	if not costa.setup(null, null):
		push_error("mapa não carregou")
		get_tree().quit(1)
		return
	costa.set_process(false)
	var areas: Array = costa.data.meta["areas"]
	if _ids.is_empty():
		for i in areas.size():
			if areas[i]["tipo"] == "praca":
				_ids.append(i)
	if _list:
		for i in _ids:
			var t := Time.get_ticks_usec()
			var p := PracaPlan.of_meta(areas[i], costa.data)
			print("%3d %-8s %5.1f x %5.1f  %2d objetos %3d plantas %2d luzes  %.0f ms  (%d, %d)" % [i, p.tema, p.hw * 2, p.hd * 2, p.objetos.size(), p.plantas.size(), p.luzes.size(), (Time.get_ticks_usec() - t) / 1000.0, p.origem.x, p.origem.z])
		get_tree().quit()
		return
	var turf := GrassField.attach(costa, null)
	turf.set_process(false)
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.zoom_max = 400.0
	rig.set_process(false)
	rig._apply(true)
	Atmosphere.build(world, sky)
	sky.update_sky()
	for i in _ids:
		var plan := PracaPlan.of_meta(areas[i], costa.data)
		var keep := {}
		for p: Vector2 in PracaPlan.rect(Vector2.ZERO, plan.hw * 2.0 + 30.0, plan.hd * 2.0 + 30.0):
			keep[CostaVerde.cell_of(plan.world(p))] = true
		for k: Vector2i in costa.cells.keys():
			if not keep.has(k):
				costa._free_cell(k)
		for k: Vector2i in keep:
			if not costa.cells.has(k):
				var wc := WorldCell.build(costa.data, costa.veg, k.x, k.y)
				costa._instantiate(k, wc, costa._multimesh_buffers(wc))
		for view: String in _views:
			await _photo(costa, turf, rig, plan, view, "%s/%03d_%s_%s.png" % [_out, i, plan.tema, view])
	get_tree().quit()


func _photo(costa: CostaVerde, turf: GrassField, rig: CameraRig, plan: PracaPlan, view: String, path: String) -> void:
	var f := plan.origem if view in ["alto", "topo"] else plan.world(plan.inicio)
	f.y = costa.ground_height(f.x, f.z)
	costa.focus = f
	rig.focus = f
	rig.distance = 160.0
	rig.yaw_deg = _yaw
	rig.zoom = _zoom if _zoom > 0.0 else float(VIEWS[view][0]) * (maxf(plan.hw, 26.0) / 38.0 if view in ["alto", "topo"] else 1.0)
	rig._apply(true)
	if view == "topo":
		rig.cam.global_transform = Transform3D(plan.base * Basis(Vector3.RIGHT, -PI * 0.5), f + Vector3.UP * 150.0)
	elif view == "rua":
		var look := (plan.origem - plan.world(plan.inicio)).normalized()
		if plan.coreto != Vector2.INF:
			look = (plan.world(plan.coreto) - plan.world(plan.inicio)).normalized()
		var eye := f - look * 7.0 + Vector3.UP * 1.75
		rig.cam.set_perspective(58.0, 0.1, 6000.0)
		rig.cam.look_at_from_position(eye, eye + look * 10.0 + Vector3.DOWN * 0.5)
	RenderingServer.global_shader_parameter_set("cv_focus", f)
	turf.fill(rig.cam, f)
	for k in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print(path)
