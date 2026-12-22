extends Node
## Fotos da interface: abertura, HUD a pé com destino marcado, pausa, celular, dirigindo com o
## velocímetro e a rota do GPS, roda de armas aberta, câmera inclinada e a mira das armas (chão
## vazio, mirando, pessoa, espingarda, recarga, parede no caminho, carro no caminho, granada perto e
## além do alcance). Sem --out só confere que nada quebra (velocímetro marca, rota existe, roda
## abre e fecha, câmera inclina, mira aparece, parede vira X, granada tem arco).
##   xvfb-run godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=hud_shots --out=/tmp/hud
## Com --so_mira pula direto para as fotos da mira. --so_menus captura a pausa e os serviços.

var _out := ""
var _only_aim := false
var _only_menus := false
var g: Node
var _failures := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a == "--so_mira":
			_only_aim = true
		elif a == "--so_menus":
			_only_menus = true
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(nm: String) -> void:
	await _frames(3)
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)


func _fail(msg: String) -> void:
	_failures += 1
	printerr("ERROR: " + msg)


func _menus(hud: Hud, phone: Phone) -> void:
	hud.toggle_pause()
	await _shot("01b_pausa")
	if not get_tree().paused or not hud._resume.has_focus():
		_fail("pausa sem foco em Continuar")
	hud._switch_section(3)
	await _shot("01b2_pausa_mensagens")
	if hud._log_box.get_child_count() == 0:
		_fail("aba Mensagens vazia")
	hud._switch_section(0)
	hud._show_settings()
	for i in [3, 4]:
		hud._preferences._select_tab(i)
		await _shot("01b3_opcoes_aba%d" % i)
	hud._preferences.close()
	hud._phone_from_pause()
	await _shot("01c_celular")
	if not phone.visible or not get_tree().paused or hud.pause.visible:
		_fail("abertura do celular pelo menu de pausa")
	var saldo := Game.money
	var inicial := phone.snapshot()
	for id in ["camera", "ajustes", "rango", "bico", "saude"]:
		phone._open(id)
		if id in Phone.DAILY_APPS:
			await _shot("01d_" + id)
			if "daily" in g and g.daily:
				if phone._body.text.is_empty() or phone._action.text != g.daily.action_for(id):
					_fail("serviço incorreto em " + id)
		phone._back()
	if Game.money != saldo or phone.snapshot() != inicial:
		_fail("apenas consultar um aplicativo alterou a partida")
	phone._open("notas")
	phone._notes.insert_text_at_caret("Passeio pelo litoral.")
	await _frames(2)
	if not String(phone.snapshot().notas).ends_with("Passeio pelo litoral."):
		_fail("o texto das notas não foi para o salvamento")
	phone.restore(inicial)
	phone.hide_phone()
	if get_tree().paused:
		_fail("o jogo continuou em pausa ao fechar o celular")
	var options: Array = g.destinations()
	hud.show_taxi_menu(true, options)
	await _shot("01e_taxi")
	if hud._taxi_buttons.size() != options.size() or not get_viewport().get_visible_rect().encloses(hud.taxi_panel.get_global_rect()):
		_fail("destinos do táxi fora da tela")
	hud.show_taxi_menu(false, [])


func _run() -> void:
	if _only_aim or _only_menus:
		g = load("res://scripts/game_root.gd").new()
		g.name = "Jogo"
		add_child(g)
		if _only_menus:
			g.hud.intro.visible = false
			await _frames(6)
			await _menus(g.hud, g.phone)
			_finish("pausa e serviços")
			return
		await _frames(40)
		await _crosshair(g.player, g.hud)
		_finish("mira")
		return
	# abertura sozinha
	var title := TitleScreen.new()
	add_child(title)
	await _frames(150)
	await _shot("00_abertura")
	title._sel = 2
	title._activate()
	await _frames(5)
	await _shot("00b_opcoes")
	title.options_panel.close()
	var picker := StartPicker.new()
	title.add_child(picker)
	await _frames(3)
	picker._pick_place(2)
	picker._pick_hour(2)
	await _shot("00c_onde_comecar")
	if picker.choice() != {"inicio": "rodoviaria", "hora_inicio": 20.0}:
		_fail("escolha de início errada: %s" % picker.choice())
	title.queue_free()
	await _frames(2)
	# partida
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	var pl: Player = g.player
	var hud: Hud = g.hud
	await _frames(40)
	# destino longe, do outro lado da cidade
	var far := Vector3.ZERO
	var bd := 0.0
	for st: Dictionary in g.city.bus_stops:
		var d: float = (st["pos"] as Vector3).distance_to(pl.global_position)
		if d > bd:
			bd = d
			far = st["pos"]
	hud.set_waypoint(far)
	hud.toast("Polícia chegando!", "crime")
	hud.toast("Aperte E perto de uma porta para entrar. Segure E para arrombar.", "info")
	hud.toast("Comprou Café coado  −R$ 6", "dinheiro")
	hud.toast("Assalto: +R$ 180", "dinheiro")
	hud.set_prompt("E  Interagir     F  Entrar no veículo     T  Chamar táxi")
	g.crime.wanted = 2
	await _frames(70)
	await _shot("01_a_pe")
	if hud.route.size() < 2 or hud.route_len <= 0.0:
		_fail("rota do GPS vazia")
	print("rota: %d pontos, %.0f m" % [hud.route.size(), hud.route_len])
	# arma na mão: cartão com ícone e munição
	pl.give_weapon("pistola")
	pl.select_weapon("pst_tapajos_t9")
	hud.toast("Polícia chegando!", "crime")
	await _frames(16)
	hud.show_saved()
	await _frames(4)
	await _shot("01a_arma_e_salvo")
	# tela de volta depois de apagar
	var picked := {}
	hud.show_down("morto", g.down_options("morto"), func(o: Dictionary) -> void: picked.merge(o))
	await _frames(4)
	await _shot("01a2_voce_apagou")
	hud.down_screen._choose(0)
	await _frames(2)
	if picked.is_empty() or get_tree().paused:
		_fail("tela de volta não devolveu a escolha")
	g.crime.wanted = 0
	await _menus(hud, g.phone)
	# roda de armas
	Input.action_press("roda_armas")
	# A roda usa segundos sem dilatação. Doze quadros duram menos que HOLD acima de 66 FPS.
	await get_tree().create_timer(WeaponWheel.HOLD + 0.04, true, false, true).timeout
	if not hud.wheel.is_open:
		_fail("segurar Tab não abriu a roda de armas")
	hud.wheel.warp_hover(2)
	await _shot("02_roda_armas")
	hud.wheel.close(false)
	Input.action_release("roda_armas")
	await _frames(2)
	if absf(Engine.time_scale - 1.0) > 0.01:
		_fail("roda fechou e o tempo não voltou ao normal")
	# dirigindo
	var car: Vehicle = null
	for v: Vehicle in g.traffic.parked:
		if is_instance_valid(v) and v.kind in ["sedan", "hatch", "suv"]:
			car = v
			break
	if car:
		pl.global_position = car.exit_point()
		await _frames(5)
		pl._try_enter_vehicle()
		for frame in 180:
			if pl.mode != Player.BOARDING:
				break
			await get_tree().physics_frame
		car.set_lights(true)
		# põe o carro numa faixa comprida e livre, apontado para frente (+Z é a frente)
		for e: RoadNet.Edge in g.traffic.net.edges:
			if e.kind == 0 and e.length > 90.0 and e.vehicles.is_empty():
				var a := e.pts[0]
				var b := e.pts[e.pts.size() - 1]
				var dir := (b - a).normalized()
				car.global_transform = Transform3D(Basis.looking_at(-dir), a + dir * 6.0 + Vector3(0, 0.05, 0))
				pl.global_position = car.global_position
				g.camera.set_target(pl)
				break
		await _frames(5)
		var top := 0.0
		# acelera de verdade (o Player lê a entrada e dirige o carro)
		Input.action_press("pedal_frente")
		for i in 240:
			top = maxf(top, hud.speedo.kmh)
			await get_tree().process_frame
			if hud.speedo.kmh > 45.0:
				break
		await _shot("03_dirigindo")
		Input.action_release("pedal_frente")
		print("velocímetro: máx %d km/h; agora %d km/h, marcha %s, giro %.2f" % [int(top), int(hud.speedo.kmh), hud.speedo.gear, hud.speedo.rpm])
		if not hud.speedo.visible or top < 5.0:
			_fail("velocímetro não apareceu ou não marcou")
		Input.action_press("freio_mao")
		for frame in 180:
			if car.can_board():
				break
			await get_tree().physics_frame
		Input.action_release("freio_mao")
		pl._exit_vehicle()
		for frame in 120:
			if pl.mode != Player.BOARDING:
				break
			await get_tree().physics_frame
		await _frames(5)
	# câmera inclinada e girada com o mouse
	g.camera.orbit(Vector2(-160, -60))
	await _frames(40)
	await _shot("04_camera_baixa")
	print("câmera: inclinação %.1f°, giro %.1f°" % [g.camera.pitch_deg, g.camera.yaw_deg])
	if absf(g.camera.pitch_deg - CameraRig.PITCH) < 5.0:
		_fail("câmera não inclinou")
	g.camera.orbit(Vector2(0, 150))
	await _frames(40)
	await _shot("05_camera_alta")
	g.camera.reset_view()
	await _frames(30)
	if absf(g.camera.pitch_deg - CameraRig.PITCH) > 0.1:
		_fail("Home não voltou a câmera ao padrão")
	# mapa com o destino marcado
	if g.state_map:
		g.state_map.open()
		await _frames(5)
		await _shot("06_mapa_destino")
		g.state_map.close()
		await _frames(3)
	await _crosshair(pl, hud)
	_finish("interface")


func _finish(area: String) -> void:
	print("fotos da %s ok" % area if _failures == 0 else "%s com %d falha(s)" % [area, _failures])
	get_tree().quit(0 if _failures == 0 else 1)


# ------------------------------------------------------------------ mira das armas

## Primeira superfície larga a 1,2 m do chão a partir de `o`, em 48 direções, que
## satisfaz `ok(colisor, material)` entre 3 e `max_d` metros. [ponto, direção] ou [].
func _find_cover(o: Vector3, max_d: float, ok: Callable) -> Array:
	var space: PhysicsDirectSpaceState3D = (g.player as Player).get_world_3d().direct_space_state
	var best: Array = []
	var bd := INF
	for i in 48:
		var a := TAU * i / 48.0
		var d := Vector3(sin(a), 0, cos(a))
		var from := o + Vector3(0, 1.2, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + d * max_d, Ballistics.MASK_SHOT & ~2)
		q.exclude = [(g.player as Player).get_rid()]
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			continue
		var p: Vector3 = hit["position"]
		var dist := from.distance_to(p)
		if dist < 3.0 or dist >= bd:
			continue
		if not ok.call(hit["collider"], Ballistics.material_of(hit["collider"], p, d)):
			continue
		# O ponto de origem visual é a mão do personagem. Uma quina tangente
		# ao eixo do corpo ou um poste estreito não serve de parede para a foto.
		var side := d.cross(Vector3.UP) * 0.55
		var wide := true
		for offset: Vector3 in [side, -side, Vector3.UP * 0.32]:
			q.from = from + offset
			q.to = p + offset + d * 1.0
			var edge := space.intersect_ray(q)
			if edge.is_empty() or edge.collider != hit.collider or (edge.position as Vector3).distance_to(p) > 1.2:
				wide = false
				break
		if wide:
			bd = dist
			best = [p, d]
	return best


func _aim_at(pl: Player, p: Vector3, aim: bool) -> void:
	pl.aim = aim
	pl.aim_point = Vector3(p.x, pl.global_position.y, p.z)
	var f := pl.aim_point - pl.global_position
	if f.length() > 0.1:
		pl.rotation.y = atan2(f.x, f.z)
	await _frames(20)


## Enquadra o jogador e o ponto `p` juntos (câmera no meio, afastada o bastante).
func _frame(pl: Player, p: Vector3) -> void:
	if _mid == null:
		_mid = Node3D.new()
		g.add_child(_mid)
	_mid.global_position = pl.global_position.lerp(Vector3(p.x, pl.global_position.y, p.z), 0.5)
	g.camera.set_target(_mid)
	g.camera.zoom = maxf(14.0, pl.global_position.distance_to(p) * 1.05)


var _mid: Node3D


func _crosshair(pl: Player, hud: Hud) -> void:
	var ch: HudCrosshair = hud.crosshair
	Clock.paused = true
	pl.aim_lock = true
	g.camera.set_target(pl)
	g.camera.zoom = 14.0
	pl.give_weapon("pst_tapajos_t9", false)
	pl.give_weapon("esp_cruzeiro_bomba", false)
	pl.give_weapon("granada", false)
	pl._set_weapon("pst_tapajos_t9")
	var o := pl.global_position
	var fwd := Vector3(0, 0, 1)
	# 1. chão vazio, andando sem mirar; depois mirando (linha do cano e distância)
	await _aim_at(pl, o + fwd * 7.0, false)
	await _shot("07_mira_chao")
	if not ch.visible or String(ch._info.get("tipo", "")) != "fogo":
		_fail("mira não apareceu com a pistola na mão")
	var gap_free := ch._gap
	await _aim_at(pl, o + fwd * 7.0, true)
	await _shot("08_mira_mirando")
	print("mira: abertura %.1f px solta, %.1f px mirando" % [gap_free, ch._gap])
	if ch._gap >= gap_free:
		_fail("mirar não fechou a mira")
	# 2. alguém na mira (adulto parado a 6 m)
	# o adulto visível mais perto, na rua (fora de prédio e de veículo)
	var nb: NpcBody = null
	var nd := INF
	for i in 40:
		for b: NpcBody in g.npcs.bodies.values():
			# A carona pode reposicionar o corpo enquanto a câmera enquadra a foto.
			if b.person.state == Person.RIDE or not b.person.ride.is_empty() or not b.person.swim.is_empty() or b.person.fear >= 0.3 or b.ragdoll != null:
				continue
			var dd := b.global_position.distance_to(o)
			if b.is_visible_in_tree() and b.person.is_adult() and b.person.alive() and b.person.bid < 0 and dd < nd:
				nd = dd
				nb = b
		if nb:
			break
		await _frames(5)
	if nb:
		var tp := o + Vector3(1.5, 0, 6.0)
		nb.person.pos = tp
		nb.person.state = Person.ACT
		nb.person.goal = {"act": "parado", "bid": -1, "floor": 0}
		nb.person.pose = "em_pe"
		nb.person.path = PackedVector3Array()
		nb.person.yaw = PI
		nb.person.act_until = Clock.minutes + 600.0
		nb.global_position = tp
		await _frames(10)
		await _aim_at(pl, nb.global_position, true)
		await _shot("09_mira_pessoa")
		if ch._info.get("pessoa") == null:
			_fail("mira não prendeu na pessoa (a %.1f m do ponto)" % Vector2(nb.global_position.x - pl.aim_point.x, nb.global_position.z - pl.aim_point.z).length())
		nb.person.pos = o + Vector3(-30, 0, -30)
		nb.global_position = nb.person.pos
	# 3. espingarda (anel) sem mirar
	pl._set_weapon("esp_cruzeiro_bomba")
	await _aim_at(pl, o + fwd * 8.0, false)
	await _shot("10_mira_espingarda")
	if not bool(ch._info.get("chumbo", false)):
		_fail("espingarda não virou anel")
	# 4. recarregando (metade)
	pl._set_weapon("pst_tapajos_t9")
	var w: Weapon = pl.arsenal["pst_tapajos_t9"]
	w.reload_len = 2.0
	w.reload_t = 1.0
	await _aim_at(pl, o + fwd * 7.0, false)
	w.reload_t = 1.0
	await _frames(1)
	await _shot("11_mira_recarga")
	if float(ch._info.get("recarga", -1.0)) < 0.0:
		_fail("arco de recarga não apareceu")
	w.reload_t = 0.0
	# 5. parede (alvenaria) entre o cano e o alvo: X onde a bala para
	var wall := _find_cover(o, 45.0, func(c: Object, m: String) -> bool: return m in ["alvenaria", "concreto"] and not c is Vehicle)
	if wall.is_empty():
		print("mira: nenhuma parede perto do começo, foto da parede pulada")
	else:
		_frame(pl, wall[0])
		await _aim_at(pl, (wall[0] as Vector3) + (wall[1] as Vector3) * 3.0, true)
		await _shot("12_mira_parede")
		print("mira parede: bloqueio %s" % str(ch._info.get("bloqueio")))
		if ch._info.get("bloqueio", Vector3.INF) == Vector3.INF:
			_fail("parede no caminho não virou X")
		g.camera.set_target(pl)
		g.camera.zoom = 14.0
	# 6. carro no caminho: vidro e lataria a bala atravessa (anéis), motor segura (X)
	var car: Vehicle = null
	var cd := INF
	for v: Vehicle in g.traffic.parked:
		if is_instance_valid(v) and v.global_position.distance_to(o) < cd:
			cd = v.global_position.distance_to(o)
			car = v
	if car:
		var side := car.global_transform.basis.x.normalized()
		pl.global_position = car.global_position + side * 5.0
		await _frames(5)
		await _aim_at(pl, car.global_position - side * 4.0, true)
		await _shot("13_mira_carro")
		print("carro a %.1f m, de %s para %s" % [cd, str(ch._info.get("de")), str(ch._info.get("alvo"))])
		print("mira carro: atravessa %d, bloqueio %s" % [(ch._info.get("atravessa", []) as Array).size(), str(ch._info.get("bloqueio"))])
		pl.global_position = o
		g.camera.set_target(pl)
		g.camera.zoom = 14.0
		await _frames(5)
	# 7. granada: arco e círculo; além do alcance, vermelho no alcance máximo
	pl._set_weapon("granada")
	await _aim_at(pl, o + fwd * 9.0, false)
	await _shot("14_mira_granada")
	if String(ch._info.get("tipo", "")) != "arremesso" or (ch._info.get("arco", PackedVector3Array()) as PackedVector3Array).size() < 3:
		_fail("granada sem arco na mira")
	var gw: Weapon = pl.arsenal["granada"]
	_frame(pl, o + fwd * gw.reach())
	await _aim_at(pl, o + fwd * (gw.reach() + 15.0), false)
	await _shot("15_mira_granada_longe")
	if not bool(ch._info.get("longe", false)):
		_fail("granada além do alcance não ficou vermelha")
	var land: Vector3 = ch._info["alvo"]
	print("granada: cai a %.1f m (alcance %.1f m), parede %s" % [Vector2(land.x - o.x, land.z - o.z).length(), gw.reach(), str(ch._info.get("parede"))])
	pl.aim_lock = false
	pl.aim = false
	Clock.paused = false
