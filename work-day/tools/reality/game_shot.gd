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
	g.begin({"modo": m, "seed": int(arg("seed", "7")), "regras": {"participantes": int(arg("part", "20")), "dias": 90}, "jogador": 0 if m == "participante" else -1})
	await wait(5.0)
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
	for o: int in s.inside:
		if o != s.player and s.social.available(s.cast[o]):
			var b: Vector3 = s.pos_at(s.cast[o])
			s.player_go(s.space.stand_near(b, 1.1, 0.3), s.cast[o].room, 0.0)
			break
	g.speed = 1
	await wait(1.2)
	await shot("p1_perto")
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
