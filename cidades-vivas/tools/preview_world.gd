extends Node
## Monta o mapa de Costa Verde em volta de alguns lugares e tira fotos (ou só mede, sem tela).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan \
##     --resolution 1600x900 -- --tool=preview_world --out=/tmp/mundo
##   godot --headless --path . -- --tool=preview_world --medir     # só tempos por célula
## --lugares=centro_pa,borda_pa  escolhe os lugares; --hora=15.5 muda a hora.

var _out := "/tmp/mundo"
var _hour := 15.5
## --local fotografa só as células vizinhas já carregadas em volta do ponto.
## Útil para comparar o mesmo cruzamento em duas versões sem esperar as células distantes.
var _local := false
## --climas=sol,temporal usa os mesmos efeitos da partida e repete a foto sem mover a câmera.
var _weather := PackedStringArray()
var _measure := false
var _places: PackedStringArray = []
var _hide: PackedStringArray = []

## --ponto=nome:x:z:zoom[:yaw[:hora[:p]]]  acrescenta um lugar avulso (pode repetir); com "p" no fim,
##   a foto sai em perspectiva, da altura de quem anda na rua (zoom 9..70 = perto..longe).
##   Com "a" no fim, dois modelos adultos posam no mesmo ponto para aferir luz e pele.
##   "v" usa a faixa da Av. Gisele Nogueira. Exemplo --ponto=faixa:1050:-1092:8:20:15:v
var PLACES := {
	"centro_pa": {"focus": [0, 0, -40], "zoom": 160.0, "yaw": 45.0, "dist": 260.0},
	"borda_pa": {"focus": [250, 0, -120], "zoom": 120.0, "yaw": 225.0, "dist": 220.0},
	"porto_aurora_alto": {"focus": [700, 0, -900], "zoom": 700.0, "yaw": 45.0, "dist": 900.0},
	"nova_paulania": {"focus": [5735, 0, -11299], "zoom": 220.0, "yaw": 45.0, "dist": 320.0},
	"nova_paulania_rua": {"focus": [5735, 0, -11299], "zoom": 60.0, "yaw": 135.0},
	"serra": {"focus": [-7101, 0, -8470], "zoom": 260.0, "yaw": 315.0, "dist": 380.0},
	"rio_jaraqui": {"focus": [-534, 0, -30302], "zoom": 180.0, "yaw": 45.0, "dist": 300.0},
	"planalto": {"focus": [1321, 0, -22276], "zoom": 220.0, "yaw": 45.0, "dist": 320.0},
	"lago_planalto": {"focus": [3000, 0, -20400], "zoom": 260.0, "yaw": 135.0, "dist": 380.0},
	"ribeira": {"focus": [-4746, 0, -32454], "zoom": 220.0, "yaw": 225.0, "dist": 320.0},
	"favela": {"focus": [-1400, 0, -2600], "zoom": 90.0, "yaw": 45.0},
	"morro_farol": {"focus": [-1500, 0, -900], "zoom": 150.0, "yaw": 45.0, "dist": 240.0},
	"campo_pivos": {"focus": [-9000, 0, -20500], "zoom": 420.0, "yaw": 45.0, "dist": 560.0},
	"canavial": {"focus": [6500, 0, -18000], "zoom": 300.0, "yaw": 45.0, "dist": 420.0},
	"amazonia": {"focus": [8000, 0, -33000], "zoom": 320.0, "yaw": 45.0, "dist": 440.0},
	"noite_pa": {"focus": [400, 0, -600], "zoom": 160.0, "yaw": 45.0, "dist": 260.0, "hour": 21.0},
}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--hora="):
			_hour = float(a.substr(7))
		elif a.begins_with("--lugares="):
			_places = a.substr(10).split(",")
		elif a.begins_with("--esconder="):
			_hide = a.substr(11).split(",")
		elif a.begins_with("--ponto="):
			var q := a.substr(8).split(":")
			if q.size() >= 4:
				var pl := {"focus": [float(q[1]), 0, float(q[2])], "zoom": float(q[3]), "yaw": float(q[4]) if q.size() > 4 else 45.0, "dist": maxf(float(q[3]) * 1.4, 120.0)}
				if q.size() > 5:
					pl["hour"] = float(q[5])
				if q.size() > 6 and "p" in q[6]:
					pl["persp"] = true
				if q.size() > 6 and ("a" in q[6] or "v" in q[6]):
					pl["atores"] = true
					pl["travessia"] = "v" in q[6]
				PLACES[q[0]] = pl
				_places.append(q[0])
		elif a.begins_with("--climas="):
			_weather = a.trim_prefix("--climas=").split(",", false)
		elif a == "--local":
			_local = true
		elif a == "--medir":
			_measure = true
	if _places.is_empty():
		_places = PackedStringArray(PLACES.keys())
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	var sky := SkyRig.new()
	sky.fixed_hour = _hour
	world.add_child(sky)
	var t0 := Time.get_ticks_msec()
	var res := CityBuilder.build(DB.cities["porto_aurora"], world)
	print("fatia de Porto Aurora em %d ms" % (Time.get_ticks_msec() - t0))
	var costa := CostaVerde.new()
	world.add_child(costa)
	if not costa.setup(res.terrain, res.root):
		push_error("mapa de Costa Verde não carregou")
		get_tree().quit(1)
		return
	if _measure:
		_measure_cells(costa)
		get_tree().quit()
		return
	var turf := GrassField.attach(costa, res)
	turf.set_process(false)
	var woods := FarForest.attach(costa)
	woods.set_process(false)
	if _local:
		costa.set_process(false)
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.zoom_max = 2000.0
	var lamps: Array = []
	if not _weather.is_empty():
		var weather := Weather.build(self, 2026)
		weather.regional.setup(weather.cfg.regional, costa.data.meta.cidades, weather.rng.seed)
		for i in 22:
			var lamp := OmniLight3D.new()
			lamp.omni_range = 16.5
			lamp.omni_attenuation = 1.3
			lamp.visible = false
			world.add_child(lamp)
			lamps.append(lamp)
		WeatherFx.build(world, sky)
		Atmosphere.build(world, sky)
	for nm in _places:
		if not PLACES.has(nm):
			continue
		var pl: Dictionary = PLACES[nm]
		var f := Vector3(pl["focus"][0], 0, pl["focus"][2])
		f.y = maxf(costa.ground_height(f.x, f.z), costa.data.sea_level)  # no mar, mira a superfície
		var r := 1 if float(pl["zoom"]) < 300.0 else 2
		if _local:
			var center := CostaVerde.cell_of(f)
			for key: Vector2i in costa.cells.keys():
				if absi(key.x - center.x) > r or absi(key.y - center.y) > r:
					costa._free_cell(key)
		costa.preload_around(f, r)
		costa.focus = f
		# deixa o carregador completar as células de fora
		var tw := Time.get_ticks_msec()
		while not _local and (costa._tasks.size() > 0 or costa._missing() > 0):
			await get_tree().process_frame
			if Time.get_ticks_msec() - tw > 60000:
				break
		sky.fixed_hour = float(pl.get("hour", _hour))
		sky.update_sky()
		rig.distance = float(pl.get("dist", 120.0))
		rig.cam.far = maxf(rig.distance * 4.0, 1500.0)
		rig.focus = f
		rig.yaw_deg = float(pl["yaw"])
		rig.zoom = float(pl["zoom"])
		var photo_lens := bool(pl.get("persp", false))
		rig.set_process(not photo_lens)
		# a foto da rua usa os mesmos efeitos da 1ª e da 3ª pessoa
		rig.outline.visible = not photo_lens
		if Atmosphere.current:
			Atmosphere.current.set_street_view(photo_lens)
		rig._apply(true)
		if photo_lens:
			# Foto técnica de rua, com a altura da 3ª pessoa.
			var k := clampf((rig.zoom - 9.0) / 61.0, 0.0, 1.0)
			var pitch := deg_to_rad(lerpf(-9.0, -32.0, k))
			var basis := Basis.from_euler(Vector3(pitch, deg_to_rad(rig.yaw_deg), 0.0), EULER_ORDER_YXZ)
			var eye := f + Vector3.UP * 1.6 + basis.z * lerpf(5.5, 60.0, k * k)
			rig.cam.set_perspective(52.0, 0.15, 16000.0)
			rig.cam.global_transform = Transform3D(basis, eye)
		RenderingServer.global_shader_parameter_set("cv_focus", f)
		var models: Array[Node3D] = []
		if pl.get("atores", false):
			var crossing := bool(pl.get("travessia", false))
			var across := Vector3(1, 0, 1).normalized()
			var lane := Vector3(1, 0, -1).normalized()
			var start := f + lane * 2.3 if crossing else f
			for i in [0, 3]:
				var actor := HumanBuilder.instantiate(preload("res://tools/preview_people.gd").PEOPLE[i])
				var offset := 0.48 if i == 0 else -0.48
				var foot := start + Vector3(offset, 0.0, -offset)
				if crossing:
					foot += across * (0.6 + offset)
				foot.y = costa.ground_height(foot.x, foot.z) + 0.09
				actor.position = foot
				actor.rotation.y = PI * 0.25 if crossing else deg_to_rad(rig.yaw_deg + (-32.0 if i == 0 else 32.0))
				world.add_child(actor)
				var anim := HumanAnimator.new()
				anim.setup(actor.get_node("esqueleto"), actor.get_meta("j"), i * 37)
				if crossing:
					anim.pedestrian = true
					anim.set_pose("andar", 0.01)
					anim.speed = 1.45
					actor.position -= across * anim.speed * 0.4
				for frame in 12:
					if crossing:
						actor.position += across * anim.speed / 30.0
					anim.update(1.0 / 30.0)
				models.append(actor)
			rig.focus = start + Vector3.UP
			if crossing:
				var car := Vehicle.new()
				car.setup(DB.vehicles["sedan"], Color("265583"))
				world.add_child(car)
				car.set_physics_process(false)
				var spot := start + lane * 5.1 - across * 1.6
				spot.y = costa.ground_height(spot.x, spot.z) + 0.09
				car.position = spot
				car.rotation.y = -PI * 0.25
				car.set_lights(sky.night > 0.3)
				var driver := HumanBuilder.instantiate(preload("res://tools/preview_people.gd").PEOPLE[2])
				car.parts.root.add_child(driver)
				var seat: Dictionary = car.parts.seats[0]
				driver.position = seat.p
				var seated := HumanAnimator.new()
				seated.setup(driver.get_node("esqueleto"), driver.get_meta("j"), 1)
				seated.sit_in_car(seat)
				seated.update(0.1)
				models.append(car)
				rig.focus += lane * 2.6 - across * 0.3
			rig._apply(true)
		for nd in costa.find_children("*", "Node3D", true, false):
			if String(nd.name) in _hide:
				(nd as Node3D).visible = false
		turf.fill(rig.cam, f)
		woods.fill(rig.cam)
		if _weather.is_empty():
			await _shot("%s/%s.png" % [_out, nm])
		else:
			for state: String in _weather:
				if not Weather.current.cfg.estados.has(state):
					push_error("Clima desconhecido na prévia")
					get_tree().quit(2)
					return
				Weather.current._read_station(Vector2(f.x, f.z))
				Weather.current.force_stable(state)
				sky.atmos.light_pollution = Weather.current.local_weather.luz
				sky.update_sky()
				preload("res://scripts/world/street_lights.gd").apply(lamps, f, res.lamps, costa, sky.night)
				await _shot("%s/%s_%s.png" % [_out, nm, state])
		for actor in models:
			actor.free()
		print("  %s: %s · %d células" % [nm, costa.place_name(f), costa.cells.size()])
	print("tempos: ", costa.stats_text())
	get_tree().quit()


func _measure_cells(costa: CostaVerde) -> void:
	## Monta algumas células de cada tipo de lugar, sem thread, e mostra o tempo de cada uma.
	var spots := {
		"PA centro": Vector3(600, 0, -900), "PA favela": Vector3(-1400, 0, -2600),
		"Nova Paulânia": Vector3(5735, 0, -11299), "Serra Azul": Vector3(-7101, 0, -8470),
		"Planalto": Vector3(1321, 0, -22276), "Ribeira": Vector3(-4746, 0, -32454),
		"campo": Vector3(-3000, 0, -15000), "mata": Vector3(-12000, 0, -20000),
	}
	var worst := 0.0
	for nm: String in spots:
		var p: Vector3 = spots[nm]
		var k := CostaVerde.cell_of(p)
		var t := Time.get_ticks_usec()
		var wc := WorldCell.build(costa.data, costa.veg, k.x, k.y)
		var mm := costa._multimesh_buffers(wc)
		var ms_b := (Time.get_ticks_usec() - t) / 1000.0
		t = Time.get_ticks_usec()
		costa._instantiate(k, wc, mm)
		var ms_i := (Time.get_ticks_usec() - t) / 1000.0
		var nplants := 0
		for sp: String in wc.plants:
			nplants += (wc.plants[sp] as Array).size()
		print("%-14s célula %s: montar %6.1f ms, virar nó %5.1f ms · %d tri vias, %d tri prédios, %d plantas, %d caixas" % [
			nm, k, ms_b, ms_i, wc.roads.idx.size() / 3, wc.facades.idx.size() / 3, nplants, wc.boxes.size()])
		worst = maxf(worst, ms_i)
	print("pior tempo na thread principal: %.1f ms" % worst)
	# a tela de mapa monta com os dados (e as células em 2D)
	var sm := StateMap.new()
	add_child(sm)
	sm.setup(self, costa)
	var t2 := Time.get_ticks_usec()
	var m2 := StateMap.cell_mesh(costa, CostaVerde.cell_of(spots["PA favela"]))
	print("mapa: %d rótulos, célula 2D em %.1f ms (%s)" % [sm._labels.size(), (Time.get_ticks_usec() - t2) / 1000.0, "ok" if m2 else "vazia"])


func _shot(path: String) -> void:
	for i in (3 if _local else 6):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("foto: ", path)
