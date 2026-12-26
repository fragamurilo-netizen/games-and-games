extends Node
## 1ª e 3ª pessoa na partida de verdade: troca de vista, mouse, mira no centro, parede atrás da
## câmera, dentro de casa sem recorte, no carro e volta para a isométrica.
##   godot --headless --path . -- --tool=view_test
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver vulkan \
##     --resolution 1280x720 -- --tool=view_test --out=/tmp/vista [--hora=17] [--so=rua,casa,carro]
## --qualidade=alta escolhe o nível gráfico; --so=custo mede o tempo de placa de vídeo das 3 vistas.

var _out := ""
var _hour := 16.5
var _only := PackedStringArray()
var _bad := 0
var g: Node
var pl: Player
var rig: CameraRig


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
			DirAccess.make_dir_recursive_absolute(_out)
		elif a.begins_with("--hora="):
			_hour = float(a.substr(7))
		elif a.begins_with("--so="):
			_only = a.substr(5).split(",")
		elif a.begins_with("--qualidade="):
			DB.config["grafico"]["qualidade"] = a.substr(12)
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_bad += 1
		push_error("Falha · " + msg)


func _on(part: String) -> bool:
	return _only.is_empty() or part in _only


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		await get_tree().process_frame


func _shot(nm: String) -> void:
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	for i in 6:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	RenderingServer.render_loop_enabled = false
	print("foto: %s (%d s)" % [nm, Time.get_ticks_msec() / 1000])


func _run() -> void:
	# sem placa de vídeo cada quadro custa segundos: só desenha na hora da foto
	RenderingServer.render_loop_enabled = false
	g = load("res://scripts/game_root.gd").new()
	add_child(g)
	pl = g.player
	rig = g.camera
	g.sky.fixed_hour = _hour
	Clock.minutes = floorf(Clock.minutes / 1440.0) * 1440.0 + _hour * 60.0
	await _frames(20)
	_check(rig.view == CameraRig.ISO and rig.cam.projection == Camera3D.PROJECTION_ORTHOGONAL, "a partida de teste começa isométrica")
	if _on("rua"):
		await _street()
	if _on("casa"):
		await _home()
	if _on("carro"):
		await _car()
	if _on("menu"):
		await _menu()
	if "custo" in _only:
		await _cost()
	rig.set_view(CameraRig.ISO)
	await _frames(3)
	_check(rig.cam.projection == Camera3D.PROJECTION_ORTHOGONAL and rig.outline.visible, "volta à isométrica")
	_check(not rig._head_hidden, "cabeça de volta na isométrica")
	print("Vistas em 1ª e 3ª pessoa · %d falhas" % _bad)
	get_tree().quit(1 if _bad else 0)


func _street() -> void:
	rig.cycle_view()
	await _frames(20)
	_check(rig.view == CameraRig.THIRD and rig.cam.projection == Camera3D.PROJECTION_PERSPECTIVE, "V abre a 3ª pessoa")
	var d := rig.cam.global_position.distance_to(pl.global_position + Vector3.UP * 1.5)
	_check(d > 0.3 and d < 4.5, "distância da 3ª pessoa: %.2f m" % d)
	await _shot("01_terceira")
	var yaw := rig.yaw_deg
	rig.look(Vector2(100, 0))
	_check(rig.yaw_deg < yaw, "mouse para a direita olha para a direita")
	rig.look(Vector2(0, -5000))
	_check(is_equal_approx(rig.look_deg, CameraRig.LOOK_MAX), "limite do olhar para o céu")
	rig.look(Vector2(0, 50000))
	_check(is_equal_approx(rig.look_deg, CameraRig.LOOK_MIN), "limite do olhar para o chão")
	rig.look_deg = -4.0
	# anda para onde a câmera olha
	var from := pl.global_position
	var dir := rig.forward_flat()
	Input.action_press("mover_frente")
	await _frames(40)
	var went := pl.global_position - from
	went.y = 0.0
	_check(went.length() > 0.3 and went.normalized().dot(dir) > 0.7, "andar segue o olhar (%.2f m)" % went.length())
	await _shot("02_terceira_andando")
	Input.action_release("mover_frente")
	await _frames(20)
	rig.cycle_view()
	await _frames(20)
	_check(rig.is_first() and rig._head_hidden, "1ª pessoa recolhe a cabeça")
	var eye := rig.cam.global_position.y - pl.global_position.y
	_check(eye > 1.35 and eye < 1.95, "altura dos olhos: %.2f m" % eye)
	_check(pl.global_basis.z.dot(rig.forward_flat()) > 0.99, "corpo acompanha o olhar")
	await _shot("03_primeira")
	for t: Array in [["04_primeira_direita", -90.0, 2.0], ["05_primeira_chao", 0.0, -72.0]]:
		rig.yaw_deg += t[1]
		rig.look_deg = t[2]
		await _shot(t[0])
	rig.look_deg = -3.0
	# arma na mão: o tiro vai para o centro da tela
	var gun := ""
	for id: String in pl.weapons:
		if pl.arsenal.has(id) and (pl.arsenal[id] as Weapon).is_firearm():
			gun = id
			break
	pl.select_weapon(gun)
	pl.aim = true
	await _frames(25)
	var info := pl.aim_info()
	_check(String(info.get("tipo", "")) == "fogo", "mira de arma de fogo")
	var c := rig.cam.unproject_position(info["alvo"])
	_check(c.distance_to(get_viewport().get_visible_rect().size * 0.5) < 6.0, "alvo no centro da tela (%s)" % c)
	await _shot("06_primeira_mira")
	rig.set_view(CameraRig.THIRD)
	await _frames(25)
	await _shot("07_terceira_mira")
	pl.aim = false
	pl.select_weapon("punhos")


func _home() -> void:
	var b: Building = null
	for it: Building in g.city.buildings:
		if str(it.lot.get("predio", "")) == "padaria":
			b = it
	if b == null:
		_check(false, "padaria não encontrada")
		return
	pl.global_position = b.entrance_inside + Vector3(0, 0.2, 0)
	rig.set_view(CameraRig.THIRD)
	rig.set_target(pl)
	await _frames(30)
	_check(rig.indoor, "jogador dentro do prédio")
	_check(g._cut == null, "sem recorte em 3ª pessoa")
	var worst := 0
	for i in 8:
		rig.yaw_deg = i * 45.0
		rig.look_deg = -10.0
		await _frames(6)
		var q := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3.UP * 1.45, rig.cam.global_position, 1 | Door.LAYER_CAMERA)
		if not pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			worst += 1
		if i in [1, 5]:
			await _shot("10_casa_terceira_%d" % i)
	_check(worst == 0, "câmera atravessou parede em %d de 8 ângulos" % worst)
	rig.set_view(CameraRig.FIRST)
	await _shot("11_casa_primeira")
	rig.set_view(CameraRig.ISO)
	await _frames(4)
	_check(g._cut == b, "recorte volta na isométrica")


func _car() -> void:
	var car: Vehicle = null
	for v: Vehicle in g.traffic.parked:
		if is_instance_valid(v) and v.kind in ["sedan", "hatch", "suv"]:
			car = v
			break
	if car == null:
		_check(false, "nenhum carro estacionado")
		return
	pl.global_position = car.exit_point()
	await _frames(5)
	rig.set_view(CameraRig.THIRD)
	pl._try_enter_vehicle()
	for i in 240:
		if pl.mode == Player.DRIVE:
			break
		await _frames(1)
	_check(pl.mode == Player.DRIVE, "entrou no carro")
	await _frames(20)
	await _shot("20_carro_terceira")
	rig.set_view(CameraRig.FIRST)
	await _frames(10)
	var local := car.to_local(rig.cam.global_position)
	_check(absf(local.x) < 1.0 and local.y > 0.7 and local.y < 2.2, "olhos dentro do carro %s" % local)
	_check(car.global_basis.z.dot(rig.forward_flat()) > 0.95, "vista para a frente do carro")
	await _shot("21_carro_primeira")
	rig.look_deg = -28.0
	await _shot("22_carro_painel")
	rig.look_deg = -7.0
	var h := car.rotation.y
	var start := car.global_position
	Input.action_press("pedal_frente")
	await _frames(50)
	Input.action_press("mover_esq", 0.6)
	await _frames(35)
	Input.action_release("mover_esq")
	Input.action_release("pedal_frente")
	_check(car.global_position.distance_to(start) > 1.0, "o carro andou (%.1f m)" % car.global_position.distance_to(start))
	_check(absf(wrapf(car.rotation.y - h, -PI, PI)) < 0.02 or car.global_basis.z.dot(rig.forward_flat()) > 0.8, "a vista acompanha a curva")
	await _shot("23_carro_andando")


func _menu() -> void:
	rig.set_view(CameraRig.FIRST)
	await _frames(3)
	var look := rig.get_children().filter(func(n: Node) -> bool: return n is LookInput)[0] as LookInput
	_check(look.wanted() or not look._focused, "mouse preso durante o jogo")
	g.hud.toggle_pause()
	await get_tree().process_frame
	_check(not look.wanted(), "mouse solto na pausa")
	g.hud._show_settings()
	await _shot("30_opcoes")
	g.hud._hide_settings()
	g.hud.toggle_pause()


func _cost() -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.render_loop_enabled = true
	for v in 3:
		rig.set_view(v)
		for i in 90:
			await get_tree().process_frame
		var gpu := 0.0
		var t0 := Time.get_ticks_usec()
		for i in 240:
			await get_tree().process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		print("custo %s: quadro %.1f ms, placa de vídeo %.1f ms" % [CameraRig.VIEWS[v], (Time.get_ticks_usec() - t0) / 240000.0, gpu / 240.0])
	RenderingServer.render_loop_enabled = false
