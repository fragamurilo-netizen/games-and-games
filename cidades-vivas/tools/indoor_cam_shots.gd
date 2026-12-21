extends Node
## Gira no cômodo e junto à porta. Nos dois pontos, o controle do jogador
## mantém a projeção ortográfica e só o andar ocupado admite recorte.
##   godot --headless --path . -- --tool=indoor_cam_shots                    (só confere)
##   xvfb-run godot --path . --rendering-driver vulkan -- --tool=indoor_cam_shots --out=/tmp/cam

const YAWS := 8

var _out := ""
var g: Node
var fails := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(nm: String) -> void:
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	await _frames(3)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)


func _fail(msg: String) -> void:
	printerr("FALHA: ", msg)
	fails += 1


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	add_child(g)
	await _frames(30)
	var spots := _spots()
	if spots.is_empty():
		_fail("nenhuma casa térrea com porta achada")
	for s: Dictionary in spots:
		await _check_spot(s["name"], s["pos"], s["building"])
	var rig: CameraRig = g.camera
	rig.reset_view()
	rig._apply(true)
	if rig.pitch_deg != CameraRig.PITCH or rig.cam.projection != Camera3D.PROJECTION_ORTHOGONAL:
		_fail("o comando de restaurar alterou a projeção")
	await _shot("isometrica")
	print("indoor_cam_shots: %d falha(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)


## Um lugar no meio de um cômodo (ponto de sentar) e um logo atrás da porta da frente.
func _spots() -> Array:
	var out: Array = []
	for o: Dictionary in g.city.index.objects:
		if int(o["building"]) < 0 or int(o.get("floor", 0)) != 0:
			continue
		var si: int = g.city.index.free_slot(o)
		if si < 0:
			continue
		var p: Vector3 = o["slots"][si]["approach"] + Vector3(0, 0.05, 0)
		var info: Dictionary = g.city.index.building_at(p + Vector3(0, 0.3, 0))
		if info["building"] == null or not bool(info["inside"]):
			continue
		out.append({"name": "comodo", "pos": p, "building": info["building"]})
		break
	for d: Door in g.doors:
		if d.is_gate or d.building == null:
			continue
		for side: float in [-1.8, 1.8]:
			var p: Vector3 = d.to_global(Vector3(0, 0, side))
			p.y = d.global_position.y + 0.05
			var info: Dictionary = g.city.index.building_at(p + Vector3(0, 0.3, 0))
			if info["building"] == d.building and bool(info["inside"]) and int(info["floor"]) == 0:
				out.append({"name": "porta", "pos": p, "building": d.building, "door": d})
				return out
	return out


func _check_spot(nm: String, pos: Vector3, b: Building) -> void:
	var pl: Player = g.player
	pl.global_position = pos
	pl.velocity = Vector3.ZERO
	var rig: CameraRig = g.camera
	rig.zoom = 14.0
	rig.set_target(pl)
	await _frames(30)
	for i in YAWS:
		rig.yaw_deg = 360.0 * i / YAWS
		rig.pitch_deg = CameraRig.PITCH if i % 2 == 0 else -52.0
		rig.zoom = 14.0 if i % 2 == 0 else rig.zoom_min
		rig._apply(true)
		await _frames(3)
		var tag := "%s_%03d" % [nm, int(rig.yaw_deg)]
		if rig.cam.projection != Camera3D.PROJECTION_ORTHOGONAL or not is_equal_approx(rig.cam.size, rig.zoom):
			_fail("%s perdeu a projeção ou o zoom" % tag)
		if not rig.indoor or g._cut != b or b.cut_level != 0 or (b.roof and b.roof.visible):
			_fail("%s não revelou o térreo ocupado" % tag)
		for neighbor: Building in g.city.buildings:
			if neighbor != b and neighbor.cut_level >= 0:
				_fail("%s revelou outra casa" % tag)
		var center := get_viewport().get_visible_rect().get_center()
		var viewed := rig.ground_point(center, rig.focus.y)
		if viewed.distance_to(rig.focus) > 0.02:
			_fail("%s perdeu o centro do enquadramento" % tag)
		print("%s · zoom %.1f m, inclinação %.1f°" % [tag, rig.zoom, -rig.pitch_deg])
		await _shot(tag)
