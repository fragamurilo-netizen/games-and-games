extends Node
## Joga de verdade e fotografa: --modo=, --seed=, --roteiro=a|b|c|d|p|l|m, --out=, --q=nível. Mede quadros por segundo.
const Leave = preload("res://scripts/reality/leave.gd")
const Game = preload("res://scripts/reality/game.gd")
var g: Node
var out := "user://fotos/jogo/"


func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return d


func view3d(on: bool) -> void:
	get_viewport().disable_3d = not on      # sem tela para ver, pular o tempo não precisa desenhar a casa


func wait(t: float) -> void:
	## Só desenha a casa no fim da espera: bastam alguns quadros para a imagem assentar.
	const FIM := 0.75
	if t > FIM + 0.2 and not get_viewport().disable_3d:
		view3d(false)
		await get_tree().create_timer(t - FIM).timeout
		view3d(true)
		t = FIM
	await get_tree().create_timer(t).timeout


func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + n + ".jpg", 0.9)
	if g.s and g.cam.mode == 0:
		var c: Dictionary = g.s.convs.get(g.cam.conv_id, {})
		print("  camera ", g.cam._kind, " conv ", c.get("inter"), " t0 ", c.get("t0"), " agora ", g.s.now, " t1 ", c.get("t1"), " falas ", c.get("lines", []).size(), " convs ", g.s.convs.size(), " vel ", g.speed, " hold ", g.hold, " skip ", g.skip_to)
	print("  memória: tela %d MB (texturas %d, malhas %d), programa %d MB" % [Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576])
	print("foto ", n, " fps ", Engine.get_frames_per_second(), " dia ", g.s.day() if g.s else 0)


func skip_to(t: float) -> void:
	view3d(false)
	g.skip_to = t
	while g.s.now < t - 1.0:
		if g.hud.cer.visible:
			g.hud.cer._end()
			g.skip_to = t
		elif g.skip_to < 0.0 and g.s.now < t - 1.0:
			g.skip_to = t
		if not g.s.prompt.is_empty():
			_auto_answer()
			g.skip_to = t
		await get_tree().process_frame
	view3d(true)


func _auto_answer() -> void:
	var pr: Dictionary = g.s.prompt
	if g.hud.me._ask != null:
		g.hud.me._ask.queue_free()
		g.hud.me._ask = null
	g.hold = false
	if pr["tipo"] == "prova": g.s.answer(0.6)
	elif pr["tipo"] == "entrevista": g.s.answer("Estou aqui para ganhar.")
	elif pr.has("n"): g.s.answer([pr["opcoes"][0]["id"], pr["opcoes"][1]["id"]])
	else: g.s.answer(pr["opcoes"][0]["id"])


func _ready() -> void:
	out = arg("out", out).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(out)
	if arg("q", "") != "":
		GraphicsQuality.set_level(arg("q", ""))
		GraphicsQuality.apply(get_viewport())
	g = Game.new()
	add_child(g)
	if arg("mem", "") != "":
		_mem()
	g.skip_budget = 400000        # aqui ninguém está vendo: avança o máximo por quadro
	var m := arg("modo", "espectador")
	g.begin({"modo": m, "seed": int(arg("seed", "7")), "regras": {"participantes": int(arg("part", "20")), "dias": int(arg("dias", "90"))}, "jogador": 0 if m == "participante" else -1})
	await wait(float(arg("espera", "5.0")))
	var r := arg("roteiro", "a")
	call("_r_" + r)


## --mem=1: a cada 5 s, onde está a memória (tela, texturas, malhas, objetos), para achar vazamento.
func _mem() -> void:
	while true:
		print("mem %3d s | tela %d MB, texturas %d, malhas %d | programa %d | objetos %d, recursos %d, nós %d | pipelines %d | %s" % [Time.get_ticks_msec() / 1000,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576,
			OS.get_static_memory_usage() / 1048576, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH), "dia %.2f" % (g.s.now / 1440.0) if g.s != null else ""])
		await get_tree().create_timer(5.0, true, false, true).timeout


func _r_a() -> void:
	await shot("a0_chegada")
	await skip_to(1440.0 * 3 + 780)
	g.speed = 1
	await wait(4.0)
	await shot("a1_diretor")
	await wait(6.0)
	await shot("a2_diretor")
	await wait(7.0)
	await shot("a3_diretor")
	g.cam.set_mode(3)
	await wait(1.5)
	await shot("a4_cima")
	await skip_to(1440.0 * 9 + 1400)
	if g.hud.cer.visible: g.hud.cer._end()
	g.speed = 1
	g.cam.set_mode(0)
	await wait(5.0)
	await shot("a5_festa")
	await wait(7.0)
	await shot("a6_festa")
	Leave.close(get_tree())


func _r_b() -> void:
	await skip_to(1440.0 * 16 + 900)
	for p: String in ["casa", "relacoes", "historias", "votos", "publico", "redes", "numeros", "cameras", "calendario", "menu"]:
		g.hud.panels.show_panel(p)
		await wait(0.6)
		await shot("b_" + p)
	g.hud.panels.person(g.s.inside[0])
	for v: String in ["perfil", "relacoes", "memorias", "mente", "carreira"]:
		g.hud.panels._view = v
		g.hud.panels._refill()
		await wait(0.4)
		await shot("b_ficha_" + v)
	Leave.close(get_tree())


func _r_c() -> void:
	# deixa as cerimônias aparecerem e fotografa cada cartela
	var seen := {}
	var guard := 0
	while guard < 6000 and g.s.day() < 12:
		guard += 1
		if g.skip_to < 0 and not g.hud.cer.visible:
			g.skip_to = 1440.0 * 12
		if g.hud.cer.visible:
			var c: Control = g.hud.cer
			var k: String = "%s_%d" % [c._kind, c.i]
			if not seen.has(k):
				seen[k] = 1
				await wait(0.45)
				await shot("c_" + k)
			c._advance()
		await get_tree().process_frame
	Leave.close(get_tree())


func _r_d() -> void:
	## Cenas dirigidas: cada par novo, a reação de quem está em volta e o corte da noite.
	await skip_to(1440.0 * 6 + 1260)
	if g.hud.cer.visible: g.hud.cer._end()
	var s: RefCounted = g.s
	var used: Array = []
	for x: Array in [["beijo_longo", true, "romance"], ["amasso", true, "romance"], ["xingar", false, ""], ["dedo_na_cara", false, ""], ["jogar_bebida", false, ""], ["empurrar", false, ""], ["apartar", true, ""], ["noite_juntos", true, "romance"]]:
		var free: Array = s.inside.filter(func(o: int) -> bool: return s.social.available(s.cast[o]) and not o in used)
		if free.size() < 2:
			used.clear()
			free = s.inside.filter(func(o: int) -> bool: return s.social.available(s.cast[o]))
		var a: RefCounted = s.cast[free[0]]
		var b: RefCounted = null
		for o: int in free.slice(1):
			if x[2] == "" or preload("res://scripts/reality/sim/cast_gen.gd").can_attract(a, s.cast[o]):
				b = s.cast[o]
				break
		if b == null:
			print("sem par para ", x[0])
			continue
		used.append_array([a.id, b.id])
		var c: Dictionary = s.social.start(a, b, preload("res://scripts/reality/sim/defs.gd").db().inter_by[x[0]], {}, {"ok": x[1]})
		g.speed = 1
		g.cam.set_mode(0)
		var guard := 0
		while s.now < float(c["t0"]) and guard < 900:
			guard += 1
			await get_tree().process_frame
		for k in 3:
			if g.cam.conv_id != c["id"]:
				g.cam.watch(c["id"])
			await wait(minf(1.3, (float(c["t1"]) - float(c["t0"])) * 1.5 * 0.28))
			await shot("d_%s_%d" % [x[0], k])
	Leave.close(get_tree())


func _r_p() -> void:
	await shot("p0")
	var s: RefCounted = g.s
	var me: RefCounted = s.cast[s.player]
	await skip_to(1440.0 + 780)
	if me.conv >= 0 and s.convs.has(me.conv):
		await skip_to(s.convs[me.conv]["t1"] + 0.1)
	for o: int in s.inside:
		if o != s.player and s.social.available(s.cast[o]) and s.cast[o].trip.is_empty():
			var b: Vector3 = s.pos_at(s.cast[o])
			s.player_go(s.space.stand_near(b, 1.1, 0.3), s.cast[o].room, 0.0)
			var st: Dictionary = g.stage.state(me, g.avatars)
			st["warp"] = true
			g.avatars[me.id].tick(st, 0.0, 0.0)
			break
	g.speed = 1
	await wait(1.2)
	await shot("p1_perto")
	if g.cam.cam.position.distance_to(g.avatars[s.player].head_pos()) < 0.4: print("FALHA de distância da câmera")
	g.cam.set_mode(3)
	if g.cam.mode != 5: print("FALHA de câmera privada")
	g.cam.set_mode(6)
	await wait(0.5)
	if g.avatars[s.player].visible: print("FALHA de primeira pessoa")
	g.cam.set_mode(5)
	await wait(0.6)
	if g.hud.me.near >= 0:
		g.hud.me.talk_to(g.hud.me.near)
		await wait(0.5)
		await shot("p2_conversa")
		g.hud.me._free_text("oi, tudo bem? me conta da sua família")
		await wait(5.0)
		await shot("p3_falando")
	g.hud.me._activities()
	await wait(0.4)
	await shot("p4_atividades")
	g.hud.me.close()
	view3d(false)
	g.skip_to = 1440.0 * 8
	while s.prompt.is_empty() and s.day() < 9:
		if g.hud.cer.visible: g.hud.cer._end()
		if g.skip_to < 0: g.skip_to = 1440.0 * 8
		await get_tree().process_frame
	view3d(true)
	await wait(4.0)
	await shot("p5_pedido_" + str(s.prompt.get("tipo", "nada")))
	view3d(false)
	while s.prompt.get("tipo", "") != "voto" and s.day() < 9:
		if not s.prompt.is_empty(): _auto_answer()
		if g.hud.cer.visible: g.hud.cer._end()
		if g.skip_to < 0: g.skip_to = 1440.0 * 8
		await get_tree().process_frame
	view3d(true)
	await wait(0.5)
	await shot("p6_voto")
	Leave.close(get_tree())


func _r_l() -> void:
	## Liberdade do participante: caixa de escrever, menu de ações e uma série de ordens escritas.
	var s: RefCounted = g.s
	var me: RefCounted = s.cast[s.player]
	await skip_to(1440.0 + 800)
	g.cam.sight.finish()
	for o: int in s.inside:
		if o != s.player and s.social.available(s.cast[o]) and s.cast[o].room == "A":
			s.player_go(s.space.stand_near(s.pos_at(s.cast[o]), 1.3, 0.3), s.cast[o].room, 0.0)
			break
	g.speed = 1
	await wait(3.0)
	await shot("l0_terceira")
	var only := arg("so", "")
	if only == "":
		g.hud.me.anything()
		await wait(0.6)
		await shot("l1_caixa")
		g.hud.me.close()
		g.hud.me.actions()
		await wait(0.6)
		await shot("l2_menu")
		g.hud.me.close()
	var n := 0
	for t: String in arg("frases", "sobe na mesa da sala e dança|deita no chão|joga água em alguém|apaga a luz|acende a luz|quebra um copo|fica de cabeça pra baixo|dá tchau pra câmera|toca violão|beija o rosto de alguém").split("|"):
		n += 1
		g.hud.me._command(t)
		var guard := 0
		while guard < 500 and (me.act.get("id", "") != "livre" or me.act.has("indo") or not me.trip.is_empty()) and me.conv < 0:
			guard += 1
			await get_tree().process_frame
		await wait(2.4)
		await shot("l%02d_%s" % [n + 9, t.validate_filename().replace(" ", "_").left(24)])
		print("  ", t, " -> ", me.act.get("id", ""), " ", me.act.get("livre", ""), " sala ", me.room)
		s.acts.drop(me)
		await wait(0.6)
	Leave.close(get_tree())


func _r_m() -> void:
	## Momentos da casa como o diretor mostra, sem a interface: --horas=8.5,13,17.5,21 --por=3 --dia=4 [--cena=id] [--hud=1]
	var s: RefCounted = g.s
	var dia := int(arg("dia", "4"))
	var cena := arg("cena", "")
	print("  pronto para pular, ", Time.get_ticks_msec(), " ms")
	for h: String in arg("horas", "8.5,13,17.5,21").split(","):
		g.hud.visible = true
		await skip_to(1440.0 * dia + float(h) * 60.0)
		print("  chegou às ", h, ", ", Time.get_ticks_msec(), " ms")
		g.hud.visible = arg("hud", "0") == "1"
		if g.hud.cer.visible: g.hud.cer._end()
		g.speed = 1
		g.cam.set_mode(0)
		if cena != "":
			for id: String in cena.split(","):
				print("  cena ", id, " -> ", s.acts.cenas.start(s.acts.cenas.by[id]))
				for k in int(arg("por", "3")):
					await wait(3.2)
					await shot("m_%s_%s_%d" % [h.replace(".", "_"), id, k])
			continue
		for k in int(arg("por", "3")):
			await wait(3.0 if k == 0 else 4.5)
			await shot("m_%s_%d" % [h.replace(".", "_"), k])
	Leave.close(get_tree())


func _card(k: int, n: String) -> void:
	## Vai até a cartela `k` da apresentação aberta e fotografa depois que a passagem acabou.
	var c: Control = g.hud.cer
	while c.visible and c.i < k:
		c._advance()
	if c.visible:
		await wait(1.6)
		await shot(n)


func _r_x() -> void:
	## Uma prova por execução, para caber na memória: --cena=conversa|briga|festa|confessionario|entrada|eliminacao|flashback|melhores|final [--dia=] [--conta=2]
	var s: RefCounted = g.s
	var cena := arg("cena", "conversa")
	var dia := int(arg("dia", "4"))
	g.cam.sight.finish()
	if cena == "entrada":
		g.hud.cer.entrance()
		await _card(0, "x_entrada_0")
		await _card(2, "x_entrada_1")
		Leave.close(get_tree())
		return
	if cena in ["eliminacao", "flashback", "paredao", "lider", "imunidade", "roda_verdade", "final"]:
		var want := "eliminacao" if cena == "flashback" else cena
		view3d(false)
		var guard := 0
		while guard < 60000 and not (g.hud.cer.visible and g.hud.cer._kind == want and s.day() >= dia):
			guard += 1
			if g.hud.cer.visible:
				g.hud.cer._end()
			if not s.prompt.is_empty():
				_auto_answer()
			g.skip_to = s.now + 1440.0
			await get_tree().process_frame
		view3d(true)
		for k: String in arg("cartas", "0").split(","):
			await _card(int(k), "x_%s_%s" % [cena, k])
		Leave.close(get_tree())
		return
	if cena == "festa":
		await skip_to(1440.0 * dia + 600.0)
		for a: Dictionary in s.agenda:
			if a["etapa"] == "festa":
				await skip_to(float(a["abs"]) - 0.5)
				break
	else:
		await skip_to(1440.0 * dia + float(arg("horas", "18.5")) * 60.0)
	if g.hud.cer.visible: g.hud.cer._end()
	g.stop_skip()
	g.speed = 1
	g.cam.set_mode(0)
	if cena == "melhores":
		g.hud.cer._week()
		await _card(0, "x_melhores_0")
		await _card(1, "x_melhores_1")
		Leave.close(get_tree())
		return
	if cena == "festa":
		view3d(false)
		while s.party == "":
			await get_tree().process_frame
		await get_tree().create_timer(2.0).timeout
		view3d(true)
		await wait(0.5)
		await shot("x_festa_abre")
		await wait(1.0)
		g.hud.close_opening()
		await skip_to(s.now + 90.0)
		g.stop_skip()
		g.cam.show_place("F")
		await wait(4.0)
		await shot("x_festa_pista")
		var la: Array = s.inside.filter(func(o: int) -> bool: return s.cast[o].room == "F")
		if not la.is_empty():
			g.cam.show_people(la, "rodizio", 0.4, 2.4)
	elif cena == "confessionario":
		view3d(false)
		for o: int in s.inside:
			if s.social.available(s.cast[o]):
				s.do_activity(s.cast[o], "confessionario")
				print("  ", s.cast[o].apelido, " vai: ", s.cast[o].act.get("id", ""), " ocupado ", s.inside.filter(func(q: int) -> bool: return s.cast[q].room == "C"))
				if str(s.cast[o].act.get("id", "")) != "confessionario":
					continue
				var n := 0
				while n < 600 and str(s.cast[o].act.get("id", "")) == "confessionario" and s._trip_left(s.cast[o]) > 0.0:
					n += 1
					await get_tree().process_frame
				print("  ação ", s.cast[o].act, " viagem ", s.cast[o].trip.size(), " agora ", s.now, " corpo a ", g.avatars[o].position.distance_to(s.pos_at(s.cast[o])))
				print("  no confessionário: ", s.cast[o].apelido, " em ", n, " quadros")
				g.cam.tv._open({"key": "p%d" % o, "v": 9.0, "who": [o], "room": "C", "calor": 0.55, "conv": -1})
				break
		g.stop_skip()
		view3d(true)
	elif cena in ["conversa", "briga"]:
		var free: Array = s.inside.filter(func(o: int) -> bool: return s.social.available(s.cast[o]))
		free.sort_custom(func(x: int, y: int) -> bool: return s.pos_at(s.cast[x]).distance_to(s.pos_at(s.cast[free[0]])) < s.pos_at(s.cast[y]).distance_to(s.pos_at(s.cast[free[0]])))
		if free.size() > 1:
			var c: Dictionary = s.social.start(s.cast[free[0]], s.cast[free[1]], preload("res://scripts/reality/sim/defs.gd").db().inter_by[arg("inter", "xingar" if cena == "briga" else "elogiar")], {}, {"ok": cena != "briga"})
			view3d(false)
			while not c.is_empty() and s.now < float(c["t0"]):
				await get_tree().process_frame
			view3d(true)
			g.cam.watch(c["id"])
	for k in int(arg("conta", "3")):
		await wait(float(arg("passo", "2.6")))
		await shot("x_%s_%d" % [cena, k])
	Leave.close(get_tree())


func _r_estudio() -> void:
	await skip_to(1440.0 * 2 + 1060)
	if g.hud.cer.visible: g.hud.cer._end()
	g.speed = 0
	for id: String in ["producao", "edicao", "redes", "reprises"]:
		g.hud.panels.show_panel(id)
		await wait(0.55)
		await shot(id)
	var at: float = g.s.now
	for kind: String in ["dialogo", "confessionario"]:
		for clip: Dictionary in g.s.story.clips + g.s._day_evs:
			if kind == "dialogo" and clip["d"].get("trecho", []).is_empty(): continue
			if kind == "confessionario" and (clip["tipo"] != kind or clip["d"].get("txt", []).is_empty()): continue
			g.play_clip(clip)
			await wait(1.4)
			print("reprise ", g.replay.cast, " camera ", g.cam.cam.position, " alvo ", g.cam._look)
			await shot("reprise_" + kind)
			if g.replay != null: g.replay.finish()
			if g.s.now != at: print("FALHA: o relógio avançou durante a reprise")
			await wait(0.4)
			break
	g.hud.panels.close()
	g.speed = 1
	await wait(1.5)
	await shot("retorno")
	Leave.close(get_tree())


func _r_final() -> void:
	if g.mode == "sandbox":
		g.hud.panels.person(0)
		g.hud.panels._view = "ajustes"
		g.hud.panels._refill()
		await wait(0.55)
		await shot("sandbox")
		g.hud.panels.close()
	g.hud.panels.show_panel("menu")
	var initial: float = g.s.now
	await wait(0.6)
	if initial != g.s.now: print("FALHA no menu de pausa")
	g.hud.panels.close()
	view3d(false)
	g.skip("final")
	while not g.s.finished and g.skip_to > 0 and not g.hold:
		await get_tree().process_frame
	if not g.s.finished or g.s.champion < 0 or not g.hud.cer.visible:
		print("FALHA no avanço até a final no dia ", g.s.day())
		Leave.close(get_tree(), 1)
		return
	print("Final no dia ", g.s.day(), " com ", g.s.out_order.size(), " colocações e vencedor ", g.s.champion)
	view3d(true)
	await wait(0.55)
	await shot("final")
	g.hud.cer._end()
	await wait(0.65)
	await shot("retrospectiva")
	Leave.close(get_tree())


func _r_casa_hd() -> void:
	g.speed = 0
	g.cam.set_process(false)
	g.house.set_cutaway(false)
	g.house.set_daylight(14.5)
	g.cam.cam.fov = 65
	g.cam.cam.look_at_from_position(Vector3(22.2, 1.65, 16.9), Vector3(30, 0.85, 11.0))
	g.hud.hide()
	var stream: Node = g.house.finishes
	print("grupos ", stream.surfaces.keys())
	for theme_name: String in ["Original", "Orla", "Mata", "Noite", "Solar"]:
		stream.select(theme_name)
		if theme_name != "Original":
			stream.set_process(false)
			stream.focus("S", int(arg("px", "1024")))
			var deadline := Time.get_ticks_msec() + 45000
			while Time.get_ticks_msec() < deadline:
				stream.pump()
				var ready := true
				for key: String in stream.wanted:
					if stream.loaded.get(key, {}).get("active", 0) != stream.wanted[key]: ready = false
				if ready: break
				OS.delay_msec(10)
			print(theme_name, " carregados ", stream.loaded.size(), " falhas ", stream.failed, " detalhe ", stream.resolution)
		await wait(0.3)
		await shot("casa_" + theme_name)
	g.hud.show()
	g.hud.panels.show_panel("producao")
	await wait(0.5)
	await shot("central")
	Leave.close(get_tree())


func _r_tv() -> void:
	await skip_to(1440.0 * 2 + 1060)
	if g.hud.cer.visible: g.hud.cer._end()
	g.speed = 0
	var top_id := 0
	var reel := []
	for p: RefCounted in g.s.cast:
		var edit: Array = g.s.story.highlights(p.id)
		if edit.size() > reel.size():
			top_id = p.id
			reel = edit
	g.hud.panels.highlights_for(top_id)
	await wait(0.5)
	await shot("trajetorias")
	if not reel.is_empty():
		var wet: float = g.house.surface_wetness()
		var time: float = g.s.now
		g.play_clip(reel[0], reel.slice(1))
		while g.replay != null:
			var scene: Dictionary = g.replay.playlist[g.replay.scene_index]
			if g.house._wx != g.s.weather_at(scene.abs): print("FALHA no clima gravado")
			g.replay.seek(g.replay.lines.size())
		if g.s.now != time or g.hud.panels.open_id != "trajetorias" or wet != g.house.surface_wetness(): print("FALHA no retorno à trajetória")
		print("trajetória verificada ", reel.size())
	else:
		print("FALHA sem trajetória")
	g.hud.panels.show_panel("episodios")
	await wait(0.6)
	await shot("episodios")
	var at: float = g.s.now
	var seen := 0
	for day: Dictionary in g.s.story.days:
		var clips := []
		for ev: Dictionary in day.evs:
			if ev.d.has("palco") and not ev.d.trecho.is_empty() or (ev.tipo == "confessionario" and not ev.d.txt.is_empty()):
				clips.append(ev)
		if clips.size() < 2: continue
		g.play_clip(clips[0], clips.slice(1))
		while g.replay != null:
			await wait(0.45)
			if seen < 2: await shot("cena_%02d" % seen)
			if g.replay != null: g.replay.seek(g.replay.lines.size())
			seen += 1
		break
	if g.s.now != at or seen < 2 or g.hud.panels.open_id != "episodios": print("FALHA no retorno ao episódio")
	print("cenas verificadas ", seen)
	if arg("modelo", "") == "testar": await _test_interview()
	g.hud.panels.close()
	g.open_menu()
	await wait(1.2)
	await shot("abertura")
	g.menu._swap("nova")
	g.menu.screen.show_step(1)
	await wait(0.65)
	await shot("regras")
	g.menu._swap("opcoes")
	await wait(0.65)
	await shot("opcoes")
	Leave.close(get_tree())


func _test_interview() -> void:
	if not g.offline.launch():
		print("FALHA ao iniciar modelo")
		return
	while g.offline.pid > 0 and not g.offline.online: await get_tree().process_frame
	if not g.offline.online:
		print("FALHA no carregamento")
		return
	g.hud.panels.show_panel("producao")
	for i: int in g.s.inside:
		var p: RefCounted = g.s.cast[i]
		if p.busy or p.conv >= 0 or p.act.get("id", "") == "dormir" or p.mem.is_empty(): continue
		g.hud.panels._call(i)
		var view: Node = g.hud.panels._body
		var ask: LineEdit = view.find_child("PerguntaDaProducao", true, false)
		ask.text = "Qual foi sua reação quando isso aconteceu?"
		await wait(0.5)
		await shot("pauta")
		for b: Button in view.find_children("*", "Button", true, false):
			if b.text == "Perguntar":
				print("pergunta ", ask.text, " modo ", g.s.cfg.get("modo"))
				b.pressed.emit()
				print("solicitações ", g.refiner.busy)
		while g.refiner.busy > 0: await get_tree().process_frame
		if not g.s.events[-1].d.has("repregunta"): print("FALHA na entrevista")
		else: print("entrevista ", g.s.events[-1].d.txt[-1])
		await wait(0.4)
		await shot("entrevista")
		return
	print("FALHA sem entrevistado")


func _r_acordo() -> void:
	const D = preload("res://scripts/reality/sim/defs.gd")
	var s: RefCounted = g.s
	g.speed = 0
	var a: RefCounted = s.cast[s.player]
	var b: RefCounted = s.cast[1]
	for i in 160:
		if g.avatars[b.id].ready_body() and g.avatars[a.id].ready_body(): break
		await get_tree().process_frame
	for p: RefCounted in [a, b]:
		p.idade = 31
		p.orientacao = "b"
		p.drunk = 0.0
		p.emo[1] = 0.0
		p.emo[3] = 0.0
		if not p.act.is_empty(): s._end_act(p)
		s.space.leave(p)
		p.trip = {}
		p.busy = false
		var other: RefCounted = b if p == a else a
		p.kissed[other.id] = 1
		for col: int in [D.ATRA, D.INTI, D.CONF]: p.rel[other.id][col] = 0.86
	s.cfg.adulto = true
	s.now = 1310.0
	for person: RefCounted in s.cast: person.last_upd = s.now
	if not s.player_options(b.id).any(func(x: Dictionary) -> bool: return x.id == "noite_juntos"):
		print("FALHA na opção de convite")
		Leave.close(get_tree(), 1)
		return
	g.hud.me._cat = "romance"
	g.hud.me.talk_to(b.id)
	await wait(1.0)
	await shot("romance")
	g.hud.me._choose("noite_juntos")
	await wait(0.6)
	await shot("convite")
	g.hud.me.close()
	Leave.close(get_tree())


func _r_lacos() -> void:
	var s: RefCounted = g.s
	g.speed = 0
	for i in 160:
		if g.avatars[0].ready_body() and g.avatars[1].ready_body(): break
		await get_tree().process_frame
	if s.player < 0:
		g.cam._wander()
		await wait(1.0)
		await shot("convivencia")
	s.strat.after_vote({1: 0}, true)
	s.cer._favor(0, 2, 0.6)
	if s.player < 0:
		const Def = preload("res://scripts/reality/sim/defs.gd")
		var a: RefCounted = s.cast[1]
		var b: RefCounted = s.cast[0]
		var c: Dictionary = s.social.start(a, b, Def.db().inter_by.pedir_desculpa, {}, {"ok": true})
		if c.lines.size() != 4:
			print("FALHA nas falas contextuais")
			Leave.close(get_tree(), 1)
			return
		s.now = c.lines[0].t + 0.12
		for actor: RefCounted in [a, b]:
			var st: Dictionary = g.stage.state(actor, g.avatars)
			st.warp = true
			g.avatars[actor.id].tick(st, 0.1, 0.1)
		g.cam.set_mode(0)
		g.cam.conv_id = c.id
		g.cam._next = 20.0
		await wait(0.65)
		await shot("dupla")
		s.now = c.lines[1].t + 0.1
		g.cam._t = 2.5
		await wait(0.8)
		await shot("escuta")
		s.now = c.t1
		s.social.finish(c)
		s.now += 225
		var help: Dictionary = s.social.start(a, b, Def.db().inter_by.ajudar_tarefa, {}, {"ok": true})
		s.now = help.t1
		s.social.finish(help)
		if b.ties[1].fase != "reparo": print("FALHA na atitude")
		g.hud.panels.show_panel("historias")
		await wait(0.4)
		await shot("historias")
		g.hud.panels.close()
	if s.player >= 0:
		g.hud.me.talk_to(1)
		await wait(0.5)
		await shot("conversa")
		g.hud.me._tie_options(1)
		await wait(0.5)
		await shot("escolha")
		g.hud.me.close()
		g.hud.panels.person(1)
		g.hud.panels._view = "lacos"
		g.hud.panels._refill()
		if g.hud.panels._view == "lacos": print("FALHA em sigilo")
		g.hud.panels.close()
	g.hud.panels.person(0)
	g.hud.panels._view = "lacos"
	g.hud.panels._refill()
	await wait(1.0)
	await shot("lacos")
	g.hud.panels.close()
	Leave.close(get_tree())


func _r_versoes() -> void:
	var s: RefCounted = g.s
	g.speed = 0
	for step in 300:
		if g.avatars[0].ready_body() and g.avatars[1].ready_body() and g.avatars[2].ready_body(): break
		await get_tree().process_frame
	var p: RefCounted = s.cast[0]
	var other: RefCounted = s.cast[1]
	if s.player == 0:
		g.hud.me._cat = "estrategia"
		g.hud.me.talk_to(other.id)
		await wait(0.8)
		await shot("sondagem")
		g.hud.me.close()
		g.hud.panels.person(1)
		g.hud.panels._view = "versoes"
		g.hud.panels._refill()
		if g.hud.panels._view == "versoes": print("FALHA em sigilo")
		g.hud.panels.close()
	var gossip: int = s.social.add_info("falou_mal", 3, 4, true, 0.77, false, [2, 3])
	s.social.learn(p, gossip, 0.73, 2)
	var vote: int = s.social.add_info("quer_votar", 1, 0, false, 0.75, true, [])
	s.infos[vote].autor = 2
	s.social.learn(p, vote, 0.64, 2)
	for take in 2:
		g.hud.panels.person(0)
		g.hud.panels._view = "versoes"
		g.hud.panels._refill()
		await wait(1.0)
		await shot("relatos" if take == 0 else "duvida")
		g.hud.panels.close()
		if take == 1: break
		if s.player == 0: g.hud.me.ask_about(1, "ouvir", vote)
		else: s.accounts.start(p, other, "ouvir", vote)
		g.speed = 0
		if not s.convs.has(p.conv):
			print("FALHA ao iniciar conversa")
			Leave.close(get_tree(), 1)
			return
		var c: Dictionary = s.convs[p.conv]
		print("versão ", c.versao)
		for i in 2:
			s.now = c.lines[i].t + 0.46
			for actor: RefCounted in [p, other]:
				var st: Dictionary = g.stage.state(actor, g.avatars)
				st.warp = true
				g.avatars[actor.id].tick(st, 0.1, 0.1)
			if s.player < 0:
				g.cam.set_mode(0)
				g.cam.conv_id = c.id
				g.cam._next = 20.0
				g.cam._t = 2.5 if i == 1 else 0.0
			await wait(0.9)
			await shot("pergunta" if i == 0 else "resposta")
		s.now = c.t1
		s.social.finish(c)
	Leave.close(get_tree())


func _r_encontro() -> void:
	var s: RefCounted = g.s
	g.speed = 0
	for step in 300:
		if g.avatars[0].ready_body() and g.avatars[1].ready_body(): break
		await get_tree().process_frame
	var p: RefCounted = s.cast[0]
	var other: RefCounted = s.cast[1]
	other.loc = p.loc + Vector3.RIGHT
	other.room = p.room
	g.hud.me._together(other.id)
	await wait(0.6)
	await shot("escolha")
	g.hud.me.close()
	g.speed = 0
	s.encounters.invite(other, p, {"tipo": "sofa"})
	if s.prompt.get("tipo") != "encontro":
		print("FALHA ao pedir companhia ", p.room, " ", p.act, " ", other.act)
		Leave.close(get_tree(), 1)
		return
	await wait(0.6)
	await shot("convite")
	g.hud.me._answer(1)
	g.speed = 0
	var c: Dictionary = s.convs[p.conv]
	for i in 3:
		if i == 2:
			s.now = c.t1
			s.social.finish(c)
			s.now = p.act.juntos + 1.0
		else:
			s.now = c.lines[i].t + 0.46
		for actor: RefCounted in [p, other]:
			var st: Dictionary = g.stage.state(actor, g.avatars)
			st.warp = true
			g.avatars[actor.id].tick(st, 0.1, 0.1)
		await wait(1.1)
		await shot(["pergunta", "resposta", "juntos"][i])
	s.now = p.act.ate
	s._end_act(p)
	s._end_act(other)
	g.hud.panels.person(1)
	g.hud.panels._view = "lacos"
	g.hud.panels._refill()
	if g.hud.panels._view == "lacos": print("FALHA em sigilo")
	g.hud.panels.close()
	g.hud.panels.person(0)
	g.hud.panels._view = "lacos"
	g.hud.panels._refill()
	await wait(0.9)
	await shot("lacos")
	Leave.close(get_tree())


func _r_palco() -> void:
	var s: RefCounted = g.s
	g.speed = 0
	s.now = 21.2 * 60
	s.flags.festa_tema = preload("res://scripts/reality/sim/lineup.gd").program(4, 3)
	g.skip_to = s.now + 1.0
	s.cer.begin({"etapa": "festa", "k": -1})
	g.skip_to = -1.0
	for i in mini(7, s.inside.size()):
		s.do_activity(s.cast[i], "dj" if i == 0 else "dancar")
	s.now += 12.0
	for i in mini(7, s.inside.size()):
		var st: Dictionary = g.stage.state(s.cast[i], g.avatars)
		st.warp = true
		g.avatars[i].tick(st, 0.1, 0.1)
	for frame in 300:
		if g.avatars[6].ready_body(): break
		await get_tree().process_frame
	s.now = lerpf(s.party_def.inicio, s.party_until, 0.38)
	preload("res://scripts/reality/sim/lineup.gd").step(s)
	g.cam.set_mode(0)
	g._party_view()
	await wait(1.5)
	print("plano ", g.cam.label, "  ", g.cam._kind, "  ", g._music)
	await shot("pista")
	await wait(1.7)
	await shot("palco")
	g.hud.panels.show_panel("producao")
	await wait(0.6)
	await shot("producao")
	for button: Button in g.hud.panels.find_children("*", "Button", true, false):
		if button.text != "Agendar atração": continue
		var selectors := button.get_parent()
		selectors.get_child(0).select(5)
		selectors.get_child(1).select(4)
		selectors.get_child(1).item_selected.emit(4)
		button.pressed.emit()
		if s.flags.get("festa_tema", {}).get("id") != "tour_5_4": print("FALHA no agendamento")
		var container := button.get_parent()
		while container != null and not container is ScrollContainer: container = container.get_parent()
		if container != null: container.scroll_vertical = 10000
		await wait(0.5)
		await shot("agenda")
		break
	Leave.close(get_tree())
