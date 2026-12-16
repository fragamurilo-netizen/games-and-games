extends Node
## Monta a cidade e tira fotos de lugares marcados (visão geral, orla, praça, cruzamento, noite).
## xvfb-run godot --path . --rendering-driver vulkan -- --tool=preview_city --out=/tmp/cidade
## --lugares=geral,orla  escolhe as fotos; --hora=15.5 muda a hora.

var _out := "/tmp/cidade"
var _city := "porto_aurora"
var _hour := 15.5
var _places: PackedStringArray = []

const PLACES := {
	"geral": {"focus": [0, 0, -40], "zoom": 330.0, "yaw": 45.0, "dist": 400.0},
	"orla": {"focus": [0, 0, 30], "zoom": 70.0, "yaw": 45.0},
	"padaria": {"focus": [-14, 0, 14], "zoom": 34.0, "yaw": 45.0},
	"praca": {"focus": [1, 0, -85], "zoom": 60.0, "yaw": 45.0},
	"cruzamento": {"focus": [-35, 0, 30], "zoom": 40.0, "yaw": 45.0},
	"esquina": {"focus": [35, 0, -45], "zoom": 34.0, "yaw": 135.0},
	"praia": {"focus": [-60, 0, 62], "zoom": 60.0, "yaw": 225.0},
	"farol": {"focus": [-200, 6, 50], "zoom": 90.0, "yaw": 315.0},
	"noite": {"focus": [0, 0, 22], "zoom": 60.0, "yaw": 45.0, "hour": 21.0},
	"escola": {"focus": [-68, 0, -46], "zoom": 36.0, "yaw": 45.0},
	"calcada": {"focus": [-62, 0, -38], "zoom": 22.0, "yaw": 45.0},
	"onibus": {"focus": [-68, 0, 24], "zoom": 30.0, "yaw": 45.0},
	"quadra_s2": {"focus": [1, 0, -9], "zoom": 75.0, "yaw": 45.0},
	"quadra_n3": {"focus": [67, 0, -85], "zoom": 80.0, "yaw": 45.0},
	"quadra_s1": {"focus": [-68, 0, -9], "zoom": 75.0, "yaw": 135.0},
	"bairro": {"focus": [0, 0, -45], "zoom": 200.0, "yaw": 45.0, "dist": 300.0},
}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--cidade="):
			_city = a.substr(9)
		elif a.begins_with("--hora="):
			_hour = float(a.substr(7))
		elif a.begins_with("--lugares="):
			_places = a.substr(10).split(",")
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
	var res := CityBuilder.build(DB.cities[_city], world)
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.zoom_max = 1000.0
	for i in 3:
		await get_tree().process_frame
	for nm in _places:
		if not PLACES.has(nm):
			continue
		var pl: Dictionary = PLACES[nm]
		sky.fixed_hour = float(pl.get("hour", _hour))
		sky.update_sky()
		_set_night_lamps(res.root, sky.fixed_hour > 18.0 or sky.fixed_hour < 6.0)
		for b: Building in res.buildings:
			b.set_lights(sky.fixed_hour > 18.0 or sky.fixed_hour < 6.0)
		rig.distance = float(pl.get("dist", 120.0))
		rig.cam.far = rig.distance * 2.5
		rig.focus = Vector3(pl["focus"][0], pl["focus"][1], pl["focus"][2])
		rig.yaw_deg = float(pl["yaw"])
		rig.zoom = float(pl["zoom"])
		rig._apply(true)
		await _shot("%s/%s.png" % [_out, nm])
	get_tree().quit()


func _set_night_lamps(root: Node, on: bool) -> void:
	for n in root.get_children():
		if n.has_meta("night_emissive") and n is MultiMeshInstance3D:
			var mm := (n as MultiMeshInstance3D).multimesh
			var mat := (mm.mesh as PrimitiveMesh).material as StandardMaterial3D
			if mat:
				mat.emission_energy_multiplier = 4.0 if on else 0.0


func _shot(path: String) -> void:
	for i in 4:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("foto: ", path)
