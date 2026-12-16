extends Node
## Monta a fatia de Porto Aurora + o mapa de Costa Verde e tira fotos em lugares do estado.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan \
##   --resolution 1600x900 -- --tool=preview_world --out=/tmp/mundo
## --lugares=centro,borda  escolhe as fotos; --hora=15.5 muda a hora; --medir mede as células.

var _out := "/tmp/mundo"
var _hour := 15.5
var _places: PackedStringArray = []
var _measure := false

const PLACES := {
	"centro": {"focus": [0, 0, -40], "zoom": 200.0, "yaw": 45.0, "dist": 300.0},
	"borda": {"focus": [260, 0, -120], "zoom": 120.0, "yaw": 45.0},
	"borda_norte": {"focus": [0, 0, -300], "zoom": 90.0, "yaw": 225.0},
	"rua_pa": {"focus": [900, 0, -900], "zoom": 60.0, "yaw": 45.0},
	"orla_pa": {"focus": [100, 0, -300], "zoom": 160.0, "yaw": 45.0, "dist": 260.0},
	"nova_paulania": {"focus": [5735, 0, -11299], "zoom": 160.0, "yaw": 45.0, "dist": 260.0},
	"np_rua": {"focus": [5735, 0, -11299], "zoom": 45.0, "yaw": 45.0},
	"serra_azul": {"focus": [-7101, 0, -8470], "zoom": 220.0, "yaw": 45.0, "dist": 360.0},
	"ribeira": {"focus": [-4746, 0, -32454], "zoom": 160.0, "yaw": 45.0, "dist": 260.0},
	"planalto": {"focus": [1321, 0, -22276], "zoom": 160.0, "yaw": 45.0, "dist": 260.0},
	"rio_jaraqui": {"focus": [-534, 0, -30302], "zoom": 160.0, "yaw": 45.0, "dist": 260.0},
	"rio_aurora": {"focus": [-3572, 0, -5430], "zoom": 120.0, "yaw": 45.0},
	"serra": {"focus": [-9611, 0, -24516], "zoom": 260.0, "yaw": 45.0, "dist": 420.0},
	"mapa": {"focus": [0, 0, -15000], "map_zoom": 0.32},
	"mapa_perto": {"focus": [5735, 0, -11299], "map_zoom": 3.0},
	"noite": {"focus": [5735, 0, -11299], "zoom": 90.0, "yaw": 45.0, "hour": 21.0},
}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--hora="):
			_hour = float(a.substr(7))
		elif a.begins_with("--lugares="):
			_places = a.substr(10).split(",")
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
	var res := CityBuilder.build(DB.cities["porto_aurora"], world)
	var costa := CostaVerde.new()
	world.add_child(costa)
	if not costa.setup(res.terrain, res.root):
		push_error("Costa Verde não carregou")
		get_tree().quit(1)
		return
	if _measure:
		await _measure_cells(costa)
		get_tree().quit()
		return
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.zoom_max = 1000.0
	for nm in _places:
		if not PLACES.has(nm):
			continue
		var pl: Dictionary = PLACES[nm]
		if pl.has("map_zoom"):
			await _map_shot(costa, nm, pl)
			continue
		var f := Vector3(pl["focus"][0], 0, pl["focus"][2])
		f.y = costa.ground_height(f.x, f.z) if not costa.in_handmade_slice(f) else 0.0
		costa.preload_around(f, 1)
		costa.focus = f
		# deixa as threads terminarem a coroa de fora
		for i in 240:
			await get_tree().process_frame
			if costa._tasks.is_empty() and i > 20:
				break
		sky.fixed_hour = float(pl.get("hour", _hour))
		sky.update_sky()
		rig.distance = float(pl.get("dist", 160.0))
		rig.cam.far = rig.distance * 6.0
		rig.focus = f
		rig.yaw_deg = float(pl["yaw"])
		rig.zoom = float(pl["zoom"])
		rig._apply(true)
		await _shot("%s/%s.png" % [_out, nm])
	print("[preview_world] ", costa.stats)
	get_tree().quit()


func _map_shot(costa: CostaVerde, nm: String, pl: Dictionary) -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var wm := WorldMap.new()
	layer.add_child(wm)
	wm.setup(null, costa.data)
	wm.visible = true
	wm.center = Vector2(pl["focus"][0], pl["focus"][2])
	wm.zoom = float(pl["map_zoom"])
	wm.queue_redraw()
	await _shot("%s/%s.png" % [_out, nm])
	layer.queue_free()


func _measure_cells(costa: CostaVerde) -> void:
	## Tempo de montagem (thread) e de instância (principal) de células em lugares variados.
	var spots := [[0, -40], [5735, -11299], [-4746, -32454], [1321, -22276], [-9611, -24516], [-3572, -5430]]
	for s: Array in spots:
		var k := CostaVerde.cell_of(Vector3(s[0], 0, s[1]))
		for dk in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			var kk: Vector2i = k + dk
			var t := Time.get_ticks_usec()
			var wc := WorldCell.build(costa.data, costa.veg, kk.x, kk.y)
			var mm := costa._multimesh_buffers(wc)
			var t1 := Time.get_ticks_usec()
			costa._instantiate(kk, wc, mm)
			var t2 := Time.get_ticks_usec()
			print("[medir] célula %s: montar %.0f ms, instanciar %.0f ms, prédios %d, caixas %d" % [kk, (t1 - t) / 1000.0, (t2 - t1) / 1000.0, wc.n_buildings if "n_buildings" in wc else -1, wc.boxes.size()])
			costa._free_cell(kk)
			await get_tree().process_frame


func _shot(path: String) -> void:
	for i in 4:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("foto: ", path)
