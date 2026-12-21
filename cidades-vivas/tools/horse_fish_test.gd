extends Node
## Cavalos e pesca na partida de verdade: acha o cavalo do jogador, assobia (ele vem), monta,
## sobe os andamentos (confere a velocidade de cada um), vira, salta, gasta fôlego, desmonta e
## escova; manadas aparecem nos pastos do mapa; um tiro espanta os cavalos soltos. Depois vai
## para a ponta do píer, arremessa, fisga, briga com o peixe recolhendo em pulsos e vende o
## que pegou. Falha com mensagem clara se algo não funcionar. Com --out salva fotos.
##   godot --headless --path . -- --tool=horse_fish_test
##   xvfb-run -a godot --path . --rendering-driver vulkan -- --tool=horse_fish_test --out=/tmp/cp

var _out := ""
var g: Node
var _fail: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _ground_wait(at: Vector3) -> float:
	## Chão com colisão em `at`: a célula carrega em outra linha, então espera ela montar
	## (sem isso o cavalo ou o jogador iam para altura infinita e a física quebrava).
	for i in 600:
		var gy := HorseHerds.ground_at(g.player.get_world_3d(), at)
		if gy != INF:
			return gy
		await get_tree().process_frame
	return INF


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(nm: String) -> void:
	await _frames(3)
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("  ok  ", msg)
	else:
		print("  FALHOU  ", msg)
		_fail.append(msg)


func _press(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _tap(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await _idle(3)
	var ev2 := InputEventAction.new()
	ev2.action = action
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await _idle(3)


func _idle(n: int) -> void:
	## Os eventos de entrada só chegam no quadro de processo (não no de física).
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	var pl: Player = g.player
	if g.camera.outline and RenderingServer.get_current_rendering_method() != "forward_plus":
		g.camera.outline.visible = false
	await _frames(30)
	print("== cavalos")
	var hh: HorseHerds = g.horses
	_check(hh != null and hh.mine != null, "o jogador tem um cavalo (%s)" % (hh.mine.display_name if hh and hh.mine else "-"))
	if hh == null or hh.mine == null:
		_end()
		return
	var mine: Horse = hh.mine
	print("  pasto do cavalo: %s (jogador em %s)" % [hh.player_horse_home(), pl.global_position])
	# assobio: longe, chega a galope de trás
	var msg := hh.whistle(pl)
	_check(mine.mode == Horse.FOLLOW, "assobio chama o cavalo (%s)" % msg)
	var d0 := mine.global_position.distance_to(pl.global_position)
	for i in 40:
		await _frames(30)
		if mine.mode != Horse.FOLLOW:
			break
	var d1 := mine.global_position.distance_to(pl.global_position)
	_check(d1 < 6.0, "cavalo chegou perto (%.1f m → %.1f m)" % [d0, d1])
	g.camera.zoom = 9.0
	await _shot("01_cavalo_chegou")
	# monta num pasto aberto perto do piquete do cavalo (o piquete é cercado: não dá para galopar)
	var pasture := hh.open_pasture_near(hh.player_horse_home(), 6000.0) if hh.player_horse_home() != Vector3.INF else Vector3.INF
	if pasture != Vector3.INF and g.costa:
		g.costa.preload_around(pasture, 1)
		var py: float = await _ground_wait(pasture)
		_check(py != INF, "chão no pasto aberto %s" % pasture)
		mine.global_position = Vector3(pasture.x, (py if py != INF else pasture.y) + 0.3, pasture.z)
		mine.mode = Horse.FREE
		await _frames(20)
	pl.global_position = mine.global_position + mine.global_transform.basis.x * 1.2
	await _frames(5)
	print("  cavalo em %s, no chão %s, pode montar %s, distância %.1f" % [mine.global_position, mine.is_on_floor(), mine.can_mount(), pl.global_position.distance_to(mine.global_position)])
	await _tap("veiculo")
	_check(pl.mode == Player.RIDE and pl.horse == mine, "F monta o cavalo")
	await _frames(20)
	await _shot("02_montado")
	# anda para frente em cada andamento
	var fwd: Vector3 = -g.camera.forward_flat()
	_press("mover_frente", true)
	var gaits := mine.gaits()
	var last_speed := 0.0
	for gi in gaits.size():
		await _frames(150)
		var want := mine.gait_speed(gaits[gi])
		_check(absf(mine.speed - want) < want * 0.35 or mine.speed > last_speed, "%s: %.1f m/s (esperado ~%.1f)" % [gaits[gi], mine.speed, want])
		last_speed = mine.speed
		if gi == 2:
			await _shot("03_galope")
		if gi < gaits.size() - 1:
			await _tap("correr")
	var st0 := mine.stamina
	await _frames(240)
	_check(mine.stamina < st0, "corrida gasta fôlego (%.2f → %.2f)" % [st0, mine.stamina])
	await _shot("04_corrida")
	# salto
	await _tap("freio_mao")
	await _frames(8)
	_check(mine.anim.state == "salto" or mine.global_position.y > 0.0, "Espaço salta")
	await _frames(40)
	# vira para a direita
	_press("mover_frente", false)
	_press("mover_dir", true)
	var h0 := mine.heading
	await _frames(90)
	_press("mover_dir", false)
	_check(absf(wrapf(mine.heading - h0, -PI, PI)) > 0.5, "vira para onde a seta aponta")
	for i in 4:
		await _tap("agachar")
	await _frames(200)
	_check(mine.speed < 0.6, "sem tecla o cavalo para (%.2f m/s)" % mine.speed)
	await _tap("veiculo")
	_check(pl.mode == Player.FOOT and pl.horse == null, "F desmonta")
	await _frames(10)
	var b0 := mine.bond
	pl.global_position = mine.global_position + mine.global_transform.basis.x * 1.3
	await _frames(5)
	pl._groom(mine)
	_check(mine.bond > b0, "escovar aumenta o vínculo (%.3f → %.3f)" % [b0, mine.bond])
	await _frames(20)
	await _shot("05_escovar")
	await _frames(130)
	# assobio de perto, com o cavalo fechado no piquete dele: sai pela porteira
	var mp: Dictionary = hh._player_paddock
	if not mp.is_empty() and g.costa:
		var mc := Vector3(float(mp["x"]), 0, float(mp["z"]))
		# Reposiciona os dois antes do próximo quadro. Se o jogador continuar no
		# pasto distante, o mapa pode descarregar o piquete durante a espera.
		g.costa.preload_around(mc, 1)
		var out := HorseHerds.paddock_gate(mp, 25.0)
		var my: float = await _ground_wait(mc)
		var oy: float = await _ground_wait(out)
		if my == INF or oy == INF:
			_check(false, "chão no piquete do cavalo e na saída da porteira")
		else:
			mine.global_position = Vector3(mc.x, my + 0.3, mc.z)
			mine.mode = Horse.FREE
			pl.global_position = Vector3(out.x, oy + 0.5, out.z)
			await _frames(10)
			hh.whistle(pl)
			# até 10 s de jogo (passos de física, que é onde o cavalo anda)
			for i in 20:
				for k in 30:
					await get_tree().physics_frame
				if mine.mode != Horse.FOLLOW:
					break
			_check(not HorseHerds.in_paddock(mine.global_position, mp) and mine.global_position.distance_to(pl.global_position) < 8.0,
				"assobio tira o cavalo do piquete pela porteira (%.1f m do jogador)" % mine.global_position.distance_to(pl.global_position))
	# cavalos nos piquetes: vai até o piquete com cavalos mais perto e espera as células
	var pq := hh.nearest_paddock_with_horses(hh.player_horse_home() if hh.player_horse_home() != Vector3.INF else pl.global_position, 6000.0)
	var home := Vector3(float(pq["x"]), 0, float(pq["z"])) if not pq.is_empty() else Vector3.INF
	if home != Vector3.INF and g.costa:
		g.costa.preload_around(home, 1)
		var gate := HorseHerds.paddock_gate(pq, 4.0)
		var gy: float = await _ground_wait(gate)
		_check(gy != INF, "chão na porteira do piquete com cavalos")
		pl.global_position = Vector3(gate.x, (gy if gy != INF else 0.0) + 0.5, gate.z)
		hh._t = 0.0
		await _frames(90)
		var wild := 0
		for h: Horse in hh.all_horses():
			if h != mine and HorseHerds.in_paddock(h.global_position, pq):
				wild += 1
		print("  piquete em %s com %d cavalo(s) previsto(s)" % [home, int(pq["cavalos"])])
		_check(wild > 0, "cavalos dentro do piquete (%d)" % wild)
		if wild > 0:
			var near := hh.nearest(home, 600.0)
			for h: Horse in hh.all_horses():
				if h != mine and HorseHerds.in_paddock(h.global_position, pq):
					near = h
					break
			g.camera.set_target(near)
			g.camera.zoom = 18.0
			await _frames(30)
			await _shot("06_manada")
			Bus.noise.emit(near.global_position + Vector3(8, 0, 0), 45.0, "disparo", pl)
			await _frames(5)
			_check(near.mode == Horse.FLEE, "tiro espanta o cavalo do piquete")
			# bala de verdade (Ballistics) acerta o cavalo: perde vida
			var victim: Horse = null
			for h: Horse in hh.all_horses():
				if h != mine and h != near and h.mode != Horse.DEAD and h.is_on_floor() and not h._frozen and h.global_position.distance_to(near.global_position) < 200.0:
					victim = h
					break
			if victim:
				var hp0 := victim.health
				var at := victim.global_position + Vector3(0, 1.1 * victim.s, 0)
				var from := at + Vector3(0.8, 3.0, 0.2)
				var tr := Ballistics.trace(pl.get_world_3d(), from, (at - from).normalized(), 20.0, 10.0, 30.0, 0.0, "bala", "tiro", pl)
				for hit: Dictionary in tr.get("acertos", []):
					print("    bala: %s em %s" % [hit.get("tipo", "?"), hit.get("alvo", null)])
				_check(victim.health < hp0, "bala acerta o cavalo (%.0f → %.0f de vida)" % [hp0, victim.health])
			await _frames(60)
			await _shot("07_manada_fugindo")
			g.camera.set_target(pl)
	else:
		print("  (sem mapa grande: pulando manadas)")
	print("== pesca")
	if g.piers.is_empty():
		_check(false, "píer construído")
		_end()
		return
	var pier: Pier = g.piers[0]
	var x := float(pier.def["x"])
	var z_end := float(pier.def["z0"]) + float(pier.def["comprimento"]) + 4.0
	pl.global_position = Vector3(x, pier.deck_y + 0.3, z_end)
	pl.rotation.y = 0.0     # de frente para +Z (o mar)
	g.camera.set_target(pl)
	g.camera.zoom = 14.0
	await _frames(30)
	_check(absf(pl.global_position.y - pier.deck_y) < 0.6, "jogador pisa no píer (y %.2f, deque %.2f)" % [pl.global_position.y, pier.deck_y])
	var spot := Fishing.find_spot(pl)
	_check(not spot.is_empty(), "água de pesca na frente do píer (%s)" % spot.get("tipo", "-"))
	await _shot("08_pier")
	_check(String(pl.prompt).contains("Pescar"), "aviso 'E Pescar' (%s)" % pl.prompt)
	await _tap("interagir")
	_check(pl.mode == Player.FISH, "E começa a pescar")
	var f: Fishing = pl.fishing
	var caught := 0
	for attempt in 6:
		if not await _wait_state(f, [Fishing.READY], 200):
			print("  vara não ficou pronta (estado %d)" % f.state)
			continue
		await _attack_down()
		await _frames(30)
		await _attack_up()
		if not await _wait_state(f, [Fishing.WAIT], 150):
			print("  arremesso não caiu na água (estado %d)" % f.state)
			continue
		if attempt == 0:
			await _shot("09_boia")
		f._wait = 0.0
		var bit := await _wait_state(f, [Fishing.BITE], 30)
		_check(bit, "peixe morde (%s)" % f.fish.get("nome", "?"))
		await _attack_tap()
		var hooked := await _wait_state(f, [Fishing.FIGHT], 10)
		_check(hooked, "clique fisga")
		if not hooked:
			continue
		if attempt == 0:
			await _shot("10_briga")
		# briga: recolhe enquanto a tensão está baixa, solta quando sobe
		var held := false
		for i in 3000:
			if f.state != Fishing.FIGHT:
				break
			var want := f.tension < 0.7
			if want != held:
				held = want
				if want:
					await _attack_down()
				else:
					await _attack_up()
			else:
				await _frames(1)
		if held:
			await _attack_up()
		if f.cooler.size() > caught:
			caught = f.cooler.size()
			print("  pegou: %s" % JSON.stringify(f.cooler[-1]))
			if caught >= 2:
				break
		else:
			print("  escapou (estado %d)" % f.state)
	_check(caught >= 1, "peixe na caixa de isopor (%d)" % caught)
	await _shot("11_pegou")
	await _tap("interagir")
	_check(pl.mode == Player.FOOT, "E para de pescar")
	var money0 := Game.money
	if caught > 0:
		pl._sell_fish()
		_check(Game.money > money0 and f.cooler.is_empty(), "vende o peixe (+R$ %d)" % (Game.money - money0))
	_end()


func _wait_state(f: Fishing, states: Array, max_frames: int) -> bool:
	for i in max_frames:
		if f.state in states:
			return true
		await _frames(1)
	return f.state in states


func _release_attack() -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = "atacar"
	ev.pressed = false
	return ev


func _attack_down() -> void:
	var ev := InputEventAction.new()
	ev.action = "atacar"
	ev.pressed = true
	Input.action_press("atacar")
	Input.parse_input_event(ev)
	await _idle(2)


func _attack_up() -> void:
	Input.action_release("atacar")
	Input.parse_input_event(_release_attack())
	await _idle(2)


func _attack_tap() -> void:
	await _attack_down()
	await _frames(2)
	await _attack_up()


func _end() -> void:
	if _fail.is_empty():
		print("cavalos e pesca: tudo certo")
		get_tree().quit(0)
	else:
		print("cavalos e pesca: %d falha(s)" % _fail.size())
		for m in _fail:
			print("  - ", m)
		get_tree().quit(1)
