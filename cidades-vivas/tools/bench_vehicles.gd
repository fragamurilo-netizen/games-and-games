extends Node
## Banco de prova dos veículos: estaciona uma frota (carros, ônibus, caminhões, motos, bicicletas)
## em fileiras, com a câmera do jogo no meio, e compara o molde como o VehicleBuilder monta
## ("separado", uma chamada de desenho por material) com o molde dobrado pelo VehicleFold
## ("junto"). Mede chamadas de desenho (com sombra), triângulos e tempo de quadro; tira uma foto
## de cada jeito. Com --hora=21 acende os faróis (confere farol e lanterna no material dobrado).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan \\
##     --resolution 1600x900 -- --tool=bench_vehicles --foto=/tmp/frota
##   godot --headless --path . -- --tool=bench_vehicles   (só o tempo de montar)

const CLASSES := ["carro", "onibus", "caminhao", "moto", "bicicleta"]

var _n := 48
var _frames := 120
var _shot := ""
var _zoom := 40.0
var _hour := 15.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			_n = int(a.substr(4))
		elif a.begins_with("--quadros="):
			_frames = int(a.substr(10))
		elif a.begins_with("--foto="):
			_shot = a.substr(7)
		elif a.begins_with("--zoom="):
			_zoom = float(a.substr(7))
		elif a.begins_with("--hora="):
			_hour = float(a.substr(7))
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	var sky := SkyRig.new()
	sky.fixed_hour = _hour
	world.add_child(sky)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(240, 240)
	ground.mesh = pm
	ground.material_override = Mats.surface("asfalto")
	world.add_child(ground)
	var defs: Array = []
	for vd: Dictionary in DB.vehicles.values():
		if String(vd.get("classe", "")) in CLASSES:
			defs.append(vd)
	defs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["id"]) < String(b["id"]))
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.focus = Vector3(0, 0.5, 0)
	rig.zoom = _zoom
	rig.yaw_deg = 45.0
	rig._apply(true)
	var night := _hour >= 19.0 or _hour < 6.0
	var res := {}
	for mode: String in ["separado", "junto"]:
		VehicleFold.enabled = mode == "junto"
		VehicleCache.clear()
		var holder := Node3D.new()
		world.add_child(holder)
		var t0 := Time.get_ticks_msec()
		var cols := 8
		for i in _n:
			var vd: Dictionary = defs[i % defs.size()]
			var col := Color.from_hsv(fposmod(i * 0.618, 1.0), 0.55, 0.75)
			var p := VehicleCache.build(vd, col)
			var gx := i % cols
			var gz := i / cols
			p.root.position = Vector3((gx - cols * 0.5 + 0.5) * 5.5, 0, (gz - _n / cols * 0.5 + 0.5) * 9.0)
			p.root.rotation.y = PI * 0.5 if gz % 2 == 0 else -PI * 0.5
			holder.add_child(p.root)
			p.set_dirt([0.0, 0.3, 0.7][i % 3])
			if night:
				p.set_lights(3.0, 0.9)
		var build_ms := Time.get_ticks_msec() - t0
		for k in 10:
			await get_tree().process_frame
		var times: Array = []
		var last := Time.get_ticks_usec()
		for f in _frames:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
		times.sort()
		var r := {
			"montagem_ms": build_ms,
			"quadro_media_ms": snappedf(_mean(times), 0.01),
			"quadro_mediana_ms": snappedf(times[times.size() / 2], 0.01),
			"superficies_por_veiculo": snappedf(_surfaces(holder) / float(_n), 0.1),
		}
		if DisplayServer.get_name() != "headless":
			var vp := get_viewport()
			r["chamadas"] = vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			r["chamadas_sombra"] = vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			r["triangulos"] = vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
			if _shot != "":
				var path := "%s_%s.png" % [_shot, mode]
				vp.get_texture().get_image().save_png(path)
				print("foto: ", path)
		res[mode] = r
		print("FROTA %-8s %s" % [mode, JSON.stringify(r)])
		holder.free()
	VehicleFold.enabled = true
	VehicleCache.clear()
	print("BENCH ok")
	get_tree().quit(0)


func _surfaces(n: Node) -> int:
	var s := 0
	if n is MeshInstance3D and (n as MeshInstance3D).mesh and (n as Node3D).is_visible_in_tree():
		s += (n as MeshInstance3D).mesh.get_surface_count()
	for c in n.get_children():
		s += _surfaces(c)
	return s


func _mean(a: Array) -> float:
	var s := 0.0
	for x: float in a:
		s += x
	return s / maxi(a.size(), 1)
