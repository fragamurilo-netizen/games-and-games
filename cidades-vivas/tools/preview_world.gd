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
var _measure := false
var _places: PackedStringArray = []
var _hide: PackedStringArray = []

## --ponto=nome:x:z:zoom[:yaw[:hora[:p]]]  acrescenta um lugar avulso (pode repetir); com "p" no fim,
##   a foto sai em perspectiva, da altura de quem anda na rua (zoom 9..70 = perto..longe).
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
				if q.size() > 6 and q[6] == "p":
					pl["persp"] = true
				PLACES[q[0]] = pl
				_places.append(q[0])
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
	if _local:
		costa.set_process(false)
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.zoom_max = 2000.0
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
		rig.view = 1 if pl.get("persp", false) else 0
		rig._apply(true)
		RenderingServer.global_shader_parameter_set("cv_focus", f)
		for nd in costa.find_children("*", "Node3D", true, false):
			if String(nd.name) in _hide:
				(nd as Node3D).visible = false
		await _shot("%s/%s.png" % [_out, nm])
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
