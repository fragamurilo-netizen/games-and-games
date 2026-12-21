extends Node
## godot --headless --path . -- --tool=surf_wave_test
## Usa o fundo de Porto Aurora sem montar os prédios ou depender de uma GPU.

class Coast extends CostaVerde:
	func bed_height(_x: float, _z: float) -> float:
		return -7.0


var _errors := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		push_error("surf: " + reason)
		_errors += 1


func _run() -> void:
	var host := Node3D.new()
	add_child(host)
	var terrain := Terrain.new()
	terrain.setup(DB.cities["porto_aurora"]["relevo"], [])
	var oc := Ocean.build(terrain, host, {"relevo": {"mar_area": [-128, -4, 128, 236]}})
	oc.set_process(false)
	oc.set_condition("agitado")
	oc.step(0.0)
	_check(oc.peaks.size() == 2, "picos da orla ausentes")
	for i in oc.peaks.size():
		_test_peak(oc, i)
	_test_board(oc, host)
	_test_seam(oc)
	host.queue_free()
	await get_tree().process_frame
	print("RESULTADO: ", "ok" if _errors == 0 else "falhou")
	get_tree().quit(1 if _errors else 0)


func _test_peak(oc: Ocean, index: int) -> void:
	var peak: Vector4 = oc.peaks[index]
	var side := 1.0 if index == 0 else -1.0
	var high := 0.0
	var best := 0.0
	var err := 0.0
	var active := false
	var dry := true
	var max_face := 0.0
	for i in 900:
		oc.t = i * 0.08
		var w := oc.eval_wave(peak.x, peak.y)
		var at := Vector2(peak.x, peak.y) + (w["off"] as Vector2)
		# Mesmo vértice deslocado pelo material e amostrado pela prancha.
		var sample := oc.surf_sample(at.x, at.y)
		err = maxf(err, absf(float(sample["height"]) - (oc.sea_level + oc.tide + float(w["eta"]))))
		max_face = maxf(max_face, sample["face"])
		if float(w["break"]) > 0.5 and float(w["eta"]) > high:
			best = oc.t
			high = w["eta"]
			active = true
		if absf(float(w["psi"])) > 1.9 and float(w["break"]) > 0.01:
			dry = false
	oc.t = best
	oc.step(0.0)
	var now := oc.surf_sample(peak.x, peak.y)
	var early := oc.eval_wave(peak.x - side * 5.0, peak.y)
	var late := oc.eval_wave(peak.x + side * 5.0, peak.y)
	print("Pico ", peak, " crista ", best, " s, amplitude ", high, " m, direção ", now["dir"], " erro ", err, " m")
	_check(active and dry, "quebra fora da crista ou ausente")
	_check(err < 0.025, "prancha e malha separadas por mais de 2,5 cm")
	_check(max_face > 0.7, "parede insuficiente para o drop")
	_check(float(early["psi"]) > float(late["psi"]) + 0.25, "crista não progressiva")
	_check((now["peel"] as Vector2).x * side > 0.5, "lado da quebra invertido")
	_check(oc.mat_near.get_shader_parameter("bake") == oc.bake_tex, "mapa de refração trocado")
	_check(is_equal_approx(float(oc.mat_near.get_shader_parameter("ocean_time")), best), "relógios divergentes")


func _test_board(oc: Ocean, host: Node3D) -> void:
	var board := Vehicle.new()
	board.setup(DB.vehicles["prancha_fun"], Color.WHITE)
	host.add_child(board)
	var ride := SurfRide.new()
	var peak: Vector4 = oc.peaks[0]
	var dt := 1.0 / 30.0
	var caught := false
	var longest := 0.0
	var drift := 0.0
	for attempt in 8:
		oc.t = attempt * 11.0
		ride.start(board, Vector3(peak.x, 0.0, peak.y + 12.0), PI)
		_check(not ride.takeoff_ready(), "aviso de drop com prancha parada")
		for i in 420:
			oc.step(dt)
			var dir: Vector2 = oc.surf_sample(ride.pos.x, ride.pos.z)["dir"]
			var shore := Vector3(dir.x, 0.0, dir.y)
			var yaw := atan2(shore.x, shore.z) - deg_to_rad(43.0)
			var turn := clampf(angle_difference(ride.heading, yaw) * 2.5, -1.0, 1.0)
			ride.step(dt, shore, turn, 0.7, ride.takeoff_ready(), true, false)
			if ride.event == "dropou":
				caught = true
			if ride.state == SurfRide.STAND:
				longest = maxf(longest, ride.ride_info()["t"])
				drift = maxf(drift, absf(board.global_position.y - oc.height_at(ride.pos.x, ride.pos.z)))
				if longest >= 3.0:
					break
			if ride.done or ride.state == SurfRide.WIPEOUT:
				break
		if longest >= 3.0:
			break
	print("Remada com aviso de drop, ", longest, " s em pé, desvio ", drift, " m")
	_check(caught and longest > 1.5, "aviso de levantar não acompanha a janela de remada")
	_check(drift < 0.01, "centro da prancha fora da água")
	_check(oc._wake_count > 0, "prancha sem rastro")


func _test_seam(oc: Ocean) -> void:
	# Compara altura e deriva ao atravessar a borda da textura física e
	# também onde a água regional começa a receber as ondas do vento.
	var region := Coast.new()
	oc.terrain.region = region
	var sea := ShaderMaterial.new()
	sea.shader = load("res://assets/shaders/water_world.gdshader")
	oc.connect_world_sea(sea)
	oc.step(0.0)
	for margin in [0.0, 12.0, 40.0, 64.0, 100.0]:
		var z := oc.area.end.y + float(margin)
		var w := oc.surf_sample(0.0, z)
		_check(absf(float(w["height"]) - oc.height_at(0, z)) < 0.001, "desnível na emenda da baía")
		_check((w["velocity"] as Vector3).distance_to(oc.velocity_at(0, z)) < 0.001, "deriva divergente na baía")
		_check(absf(oc.height_at(0, z + 0.01) - oc.height_at(0, z - 0.01)) < 0.02, "degrau na borda do mar")
		if margin == 40.0:
			_check(absf(float(w["height"]) - oc.sea_level) < 0.001, "emenda fora do nível médio")
		if margin >= 40.0:
			_check(w["break"] == 0.0 and w["peel"] == Vector2.ZERO, "mar de fora herdou a quebra da orla")
	_check(sea.get_shader_parameter("tide") == oc.mat_near.get_shader_parameter("tide"), "marés diferentes")
	oc.terrain.region = null
	region.free()
