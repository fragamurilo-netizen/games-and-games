extends Node
## Câmera em terceira pessoa (tecla V) dentro de casa: sem recorte, sem raio-x, e a câmera nunca fica do outro
## lado de uma parede ou da porta fechada. Gira a câmera em volta do jogador em dois lugares (no
## meio de um cômodo e logo atrás da porta da frente, fechada) e confere cada ângulo.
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
	# volta para a isométrica: o recorte tem de voltar
	var pl: Player = g.player
	if not spots.is_empty():
		pl.global_position = spots[0]["pos"]
	g.camera.view = 0
	await _frames(8 if DisplayServer.get_name() == "headless" else 90)
	if g._cut == null:
		_fail("isométrica dentro de casa sem recorte")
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
	g.camera.view = 1
	g.camera.zoom = 14.0
	g.camera.set_target(pl)
	var headless := DisplayServer.get_name() == "headless"
	await _frames(8 if headless else 90)
	var space: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	for i in YAWS:
		g.camera.yaw_deg = 360.0 * i / YAWS
		if headless:
			# Valida o mesmo ângulo final, sem centenas de quadros de HUD, NPCs e trânsito.
			g.camera._apply(true)
		await _frames(2 if headless else 45)
		var eye: Vector3 = g.camera._anchor
		var cam: Vector3 = g.camera.cam.global_position
		var tag := "%s_%03d" % [nm, int(g.camera.yaw_deg)]
		if g._cut != null:
			_fail("%s: recorte ligado em terceira pessoa" % tag)
		var xr: Variant = RenderingServer.global_shader_parameter_get("cv_xray")
		if xr != null and float(xr) > 0.0:
			_fail("%s: raio-x ligado em terceira pessoa" % tag)
		var q := PhysicsRayQueryParameters3D.create(eye, cam, 1 | Door.LAYER_CAMERA)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			_fail("%s: parede entre o jogador e a câmera (%s)" % [tag, hit["collider"]])
		var info: Dictionary = g.city.index.building_at(cam)
		if info["building"] != b or not bool(info["inside"]):
			_fail("%s: a câmera saiu da casa (%.1f m do jogador)" % [tag, eye.distance_to(cam)])
		print("%s: câmera a %.2f m" % [tag, eye.distance_to(cam)])
		await _shot(tag)
