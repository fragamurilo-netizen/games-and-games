extends SceneTree
## Filma um pedaço da noite de luta sem desenhar o que não vai para o arquivo: o fim da luta (comemoração, replay,
## anúncio, cinturão, entrevista) e o intervalo. É a ferramenta de olhar as cenas de `tv_scenes_3d.gd`.
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --script res://tools/cenas_filme.gd -- --dir=/tmp/f --caso=ko_costas
##   [--de=0 --ate=12 --cada=0.25] [--parte=0/3] [--w=640 --h=360] [--q=2] [--semente=5] [--fem] [--jeito=show] [--vitoria=8]
##   [--cinturao] [--tv] [--div=M77] [--forward: abra com --rendering-method forward_plus]
## Casos: ko_costas ko_cara ko_desaba ko_apaga ko_corpo ko_perna ko_em_pe ko_segue ko_saida tko_chao fin decisao empate intervalo canto
## medica entrada cerimonia. Na `entrada` o tempo é o da caminhada inteira (o azul primeiro) e `--ent=festa,capuz` diz como
## entram o vermelho e o azul. Na `cerimonia` ele começa no locutor e vai até depois do gongo; `--rito=grito,ajoelha`.
## `--acordado` e `--apagado` dizem se quem caiu no nocaute perdeu a consciência; sem eles vale a conta do jogo.
## `--fita` num nocaute ou finalização pula a comemoração e abre direto na reprise do fim: o tempo conta dela.
## `--equipe` pula também a reprise: o tempo conta do abraço da equipe. `--voltas=3` guarda cada quadro de mais três lados,
## dando a volta em quem está em cena, para conferir o contato entre os corpos.
## No caso `fin`, `--sub=mata_leao --guarda=costas` escolhe a finalização.
## `--foto` na `cerimonia` abre a ficha dos dois com a foto ou o retrato, e não com o modelo 3D.
## `--parte=i/n` divide os quadros entre n processos: rode todos ao mesmo tempo na mesma pasta.
## `--raio` não filma: mede cada quadro do trecho com `raio_x.gd` e escreve a lista de defeitos. Roda com `--headless`.
## `--olha=nome:de:ate`, junto do `--raio`, escreve quadro a quadro onde estão cabeça, quadril, mãos e pés daquela pessoa.

var _next := 0
var _ray: RefCounted


## Um quadro medido, no lugar do quadro filmado.
func _measure(view: FightView3D, t: float) -> void:
	if _ray == null:
		_ray = preload("res://tools/raio_x.gd").new()
		_ray.watching = _arg("olha", "").split(":", false)
	_ray.step(view, t, 1.0 / 60.0)


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _portraits_read() -> void:
	var until := Time.get_ticks_msec() + 60000
	while not HumanPortrait._queue.is_empty() and Time.get_ticks_msec() < until:
		await process_frame
	await process_frame


func _has(k: String) -> bool:
	return ("--" + k) in OS.get_cmdline_user_args()


## O canto do boxe na tela do intervalo, sem luta aberta (`corner_ring.gd`): `--trata=ferro` fecha no rosto.
func _ring_corner(dir: String, frame: Vector2, w: GameWorld, fa: Fighter, fb: Fighter, from: float, to: float, every: float) -> void:
	var host: Control = preload("res://scripts/ui/fight2d/corner_ring.gd").new()
	host.size = frame
	root.add_child(host)
	host.setup(w, fa, fb, "title", 3)
	host.hurt(0, {"cut": 0.7, "swelling": 0.5, "bruise": 0.5}, 0.8)
	await process_frame
	host.stage.set_process(false)
	host.view.set_process(false)
	RenderingServer.render_loop_enabled = false
	var clock := 0.0
	while clock < to:
		if clock > 1.5 and _arg("trata", "") != "" and host.view._tv.corner.treat < 0:
			host.view.corner_open(0)
			host.view.corner_tool(_arg("trata", "ferro"))
			host.view.corner_aim(Vector2(0.5, 0.35), 1.0)
		host.stage._process(1.0 / 60.0)
		host.view._process(1.0 / 60.0)
		clock += 1.0 / 60.0
		if clock >= from + _next * every:
			RenderingServer.render_loop_enabled = true
			await process_frame
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%04d_%05.2f_%s.png" % [dir, _next, clock, host.view._scene])
			RenderingServer.render_loop_enabled = false
			_next += 1
	quit()


## A caminhada, a escada, a volta e o canto. Cada processo filma um trecho seguido, a partir de um segundo antes dele.
func _walk(dir: String, st: FightStage2D, view: FightView3D, from: float, to: float, every: float, part: PackedStringArray) -> void:
	st.add_beat(_b("round", -1, "solto", {"n": 1}))
	var all := int((to - from) / every) + 1
	var a := all * int(part[0]) / int(part[1])
	var b := all * (int(part[0]) + 1) / int(part[1])
	var dt := 1.0 / 60.0
	for warm in 4000:
		st._process(dt)
		view._process(dt)
		if st._wk != null:
			break
	if _has("casa"):
		# `--casa` filma a abertura da arena: o tempo é o dela.
		var open := 0
		while st._wk != null and st._wk.opening():
			st._process(dt)
			view._process(dt)
			if st._wk.house >= from + open * every - 0.0001:
				await _keep(dir, view, open, st._wk.house, "casa")
				open += 1
		quit()
		return
	st._wk.house = st._wk.house_s
	st._wk.t = maxf(0.0, from + a * every - 1.0)
	var n := a
	while n < b and st._wk != null:
		st._process(dt)
		view._process(dt)
		if st._wk == null:
			break
		if _has("diario"):
			print("%5.2f %s" % [st._wk.t, view._tv.walk._now])
		if _has("raio") and st._wk.t >= from:
			_measure(view, st._wk.t)
		if st._wk.t >= from + n * every - 0.0001:
			if not _has("diario") and not _has("raio"):
				await _keep(dir, view, n, st._wk.t, view._tv.walk._now if view._tv.walks() else view._scene)
			n += 1
	if _ray != null:
		_ray.report(" ".join(OS.get_cmdline_user_args()))
	print("quadros ", n - a)
	quit()


## O locutor, a apresentação de cada um, a encarada e o gongo, sem a caminhada antes.
func _ceremony(dir: String, st: FightStage2D, view: FightView3D, from: float, to: float, every: float, part: PackedStringArray) -> void:
	st.add_beat(_b("round", -1, "solto", {"n": 1}))
	var all := int((to - from) / every) + 1
	var a := all * int(part[0]) / int(part[1])
	var b := all * (int(part[0]) + 1) / int(part[1])
	var dt := 1.0 / 60.0
	while st._act.is_empty():
		st._process(dt)
	var clock := 0.0
	var n := a
	while n < b:
		st._process(dt)
		# A vista só precisa do último segundo antes do trecho: o resto é contagem do palco.
		if clock >= from + a * every - 1.0:
			view._process(dt)
		if _has("diario") and roundi(clock * 60.0) % 15 == 0:
			print("%5.2f loc=%.2f p=%.3f cena=%s on=%s plano=%s clima=%s luva=%d/%d %s" % [clock, st._loc_t, st._intro_p(), view._scene, view._tv.on,
				view._tv.opening._shot, view._tv.opening._stare, st._greet.mode, st._greet.rusher, _caption(st)])
		if _has("raio") and clock >= from:
			_measure(view, clock)
		if clock >= from + n * every - 0.0001:
			if not _has("diario") and not _has("raio"):
				await _keep(dir, view, n, clock, "%s_p%.2f" % [view._scene, st._intro_p()])
			n += 1
		clock += dt
	if _ray != null:
		_ray.report(" ".join(OS.get_cmdline_user_args()))
	print("quadros ", n - a)
	quit()


## O anúncio do vencedor. `--como=DEC|EMP|KO|TKO|FIN|medical`, `--papeleta=dividida|unanime|iguais|majoritaria`, `--vence=0|1`,
## `--cinturao` (com `--ainda`, quem vence defende o título) e `--respeito` para começar no cumprimento.
func _verdict(dir: String, st: FightStage2D, view: FightView3D, from: float, to: float, every: float, part: PackedStringArray) -> void:
	var dt := 1.0 / 60.0
	var how := _arg("como", "DEC")
	var side := -1 if how == "EMP" else int(_arg("vence", "0"))
	var cards: Array = {"dividida": [[29, 28], [28, 29], [29, 28]], "unanime": [[30, 27], [29, 28], [30, 26]], "iguais": [[30, 27], [30, 27], [30, 27]],
		"majoritaria": [[29, 28], [28, 28], [29, 28]], "empate": [[29, 28], [28, 29], [28, 28]]}[_arg("papeleta", "empate" if how == "EMP" else "dividida")]
	var list := []
	for j in 3:
		list.append([["Sal Prado", "Ana Couto", "Ivo Reis"][j], cards[j][side if side == 1 else 0], cards[j][0 if side == 1 else 1]])
	st.production = 2
	st._replayed = true
	st.decision(side)
	st._reel.clear()
	st.replay = {}
	st._method = how
	var f: Fighter = st._fgt[maxi(0, side)]
	st.result_info = {"side": side, "name": f.display_name(), "method": {"DEC": "Decisão", "EMP": "Empate", "KO": "Nocaute (direto)", "TKO": "Nocaute técnico"}.get(how, "Finalização"),
		"cards": list if how in ["DEC", "EMP"] else [], "round": 2, "secs": 73, "rounds": 3}
	var caption := ""
	if _has("cinturao"):
		caption = "E AINDA CAMPEÃO!" if _has("ainda") else "E O NOVO CAMPEÃO!"
		st.result_info.caption = caption
	st.announce(_has("cinturao"), caption)
	if not _has("respeito"):
		st._after = FightStage2D.AFTER_S
	var all := int((to - from) / every) + 1
	var a := all * int(part[0]) / int(part[1])
	var b := all * (int(part[0]) + 1) / int(part[1])
	var clock := 0.0
	var n := a
	while n < b:
		st._process(dt)
		if clock >= from + a * every - 1.0:
			view._process(dt)
		if _has("diario") and roundi(clock * 60.0) % 15 == 0:
			print("%5.2f ann=%.2f t=%.2f on=%s plano=%s placar=%s" % [clock, st._ann, st.verdict_time(), view._tv.on, view._tv.verdict._shot, st._verdict.get("cards", [])])
		if _has("raio") and clock >= from:
			_measure(view, clock)
		if clock >= from + n * every - 0.0001:
			if not _has("diario") and not _has("raio"):
				await _keep(dir, view, n, clock, "%s_%.1f" % [view._tv.verdict._shot if view._tv.on == "veredito" else view._tv.on, st.verdict_time()])
			n += 1
		clock += dt
	if _ray != null:
		_ray.report(" ".join(OS.get_cmdline_user_args()))
	print("quadros ", n - a)
	quit()


static func _caption(st: FightStage2D) -> String:
	return st._caption if st._caption_t > 0.0 else ""


func _keep(dir: String, view: FightView3D, n: int, t: float, word: String) -> void:
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image().get_region(Rect2i(Vector2i.ZERO, Vector2i(view.size))) if _has("tv") else view._vp.get_texture().get_image()
	img.save_png("%s/%04d_%05.2f_%s.png" % [dir, n, t, word])
	RenderingServer.render_loop_enabled = false


## O mesmo instante visto de outros lados.
func _around(dir: String, view: FightView3D, n: int, t: float, word: String) -> void:
	var more := int(_arg("voltas", "0"))
	if more <= 0:
		return
	var cam := view._cam
	var was := cam.global_transform
	var off := view._cam_pos - view._cam_look
	for i in more:
		var at := view._cam_look + off.rotated(Vector3.UP, TAU * (i + 1) / (more + 1))
		cam.look_at_from_position(at, view._cam_look)
		await process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		view._vp.get_texture().get_image().save_png("%s/%04d_%05.2f_%s_v%d.png" % [dir, n, t, word, i + 1])
	cam.global_transform = was


static func _b(type: String, side: int, pos: String, data: Dictionary = {}) -> Dictionary:
	var parts := pos.split(":")
	var b := {"r": 1, "t": 12.3, "type": type, "side": side, "pos": parts[0], "g": parts[1] if parts.size() > 1 else "",
		"top": int(parts[2]) if parts.size() > 2 else -1, "cage": false, "dist": 1}
	b.merge(data, true)
	return b


static func beats(caso: String) -> Array:
	var style := caso.trim_prefix("ko_")
	match caso:
		"medica":
			return [{"wait": 0.5}, _b("medico", 1, "solto", {"stop": true, "live": true}), _b("fim", 0, "solto", {"m": "TKO", "medical": true})]
		"fin":
			return [_b("queda", 0, "chao:guarda:0", {"k": "dupla", "ok": true}), {"wait": 1.2},
				_b("fin", 0, "chao:montada:0", {"sub": "armlock", "lock": true}),
				_b("fim", 0, "chao:montada:0", {"m": "FIN", "sub": "armlock"})]
		"tko_chao":
			# A queda, os socos por cima e a parada na lona.
			var out := [_b("queda", 0, "chao:guarda:0", {"k": "dupla", "ok": true}), {"wait": 1.2}]
			for i in 4:
				out.append(_b("gnp", 0, "chao:montada:0", {"k": ["soco", "cotovelo", "soco", "soco"][i], "z": "head", "hit": true, "dmg": 1.1, "gk": "soco"}))
			return out + [_b("fim", 0, "chao:montada:0", {"m": "TKO", "ko": "chao", "gk": "soco"})]
		"decisao", "empate", "intervalo":
			return [_b("golpe", 0, "solto", {"k": "jab", "z": "head", "hit": true, "dmg": 0.4}), _b("golpe", 1, "solto", {"k": "direto", "z": "head", "hit": true, "dmg": 0.5})]
	var more := {}
	if style == "segue":
		style = "costas"
		more = {"follow": 3, "shock": 1.2}
	elif style == "saida":
		style = "apaga"
		more = {"walk": true, "shock": 2.0}
	var k: String = {"costas": "direto", "cara": "gancho", "desaba": "uppercut", "apaga": "chute_alto", "corpo": "chute_corpo", "perna": "chute_baixo", "em_pe": "gancho"}.get(style, "direto")
	var z := "body" if style == "corpo" else ("leg" if style == "perna" else "head")
	if "--acordado" in OS.get_cmdline_user_args() or "--apagado" in OS.get_cmdline_user_args():
		more["awake"] = "--acordado" in OS.get_cmdline_user_args()
	return [_b("golpe", 0, "solto", {"k": "jab", "z": "head", "hit": true, "dmg": 0.4}),
		_b("golpe", 0, "solto", {"k": k, "z": z, "hit": true, "dmg": 2.0, "dist": 2, "rock": [0.0, 0.8]}),
		_b("fim", 0, "solto", {"m": "TKO" if style == "em_pe" else "KO", "ko": style}.merged(more))]


func _initialize() -> void:
	OS.low_processor_usage_mode = false
	var W := int(_arg("w", "640"))
	var H := int(_arg("h", "360"))
	var dir := _arg("dir", "/tmp/cena")
	var caso := _arg("caso", "ko_costas")
	var from := float(_arg("de", "0"))
	var to := float(_arg("ate", "12"))
	var every := float(_arg("cada", "0.25"))
	var part := _arg("parte", "0/1").split("/")
	DirAccess.make_dir_recursive_absolute(dir)
	AppSettings.fight_quality = int(_arg("q", "2"))
	AppSettings.cinema = true
	AppSettings.tv_full = false
	AppSettings.versus_face = 2 if _has("foto") else 0
	seed(int(_arg("semente", "5")))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await process_frame
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "5"))
	var fem := _has("fem")
	var div := _arg("div", "F57" if fem else "M77")
	var fa := FighterGenerator.make(w, div, 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, div, 72.0, 0, false, "USA")
	if _arg("vitoria", "") != "":
		fa.look["victory"] = int(_arg("vitoria", "0"))
	fa.record.merge({"w": 14, "l": 2, "d": 0, "ko_w": 8, "sub_w": 3, "dec_w": 3}, true)
	if caso == "canto":
		await _ring_corner(dir, Vector2(W, H), w, fa, fb, from, to, every)
		return
	if _arg("rito", "") != "":
		fa.look["ritual"] = _arg("rito", "").get_slice(",", 0)
		fb.look["ritual"] = _arg("rito", "").get_slice(",", 1)
	if _has("cinturao") and caso == "cerimonia":
		w.champions[div] = fa.id
	if _arg("ent", "") != "":
		fa.look["entrance"] = _arg("ent", "").get_slice(",", 0)
		fb.look["entrance"] = _arg("ent", "").get_slice(",", 1)
	# No jogo o retrato dos dois e o de quem leva a placa já foram lidos quando a luta começa; sem isto o filme mostra o rosto da ficha.
	for f: Fighter in [fa, fb]:
		HumanPortrait.ensure(f, w)
	await _portraits_read()
	var st := FightStage2D.new()
	if _has("boxe"):
		st.setup_boxing(w, fa, fb)
	else:
		st.setup(w, fa, fb)
	st.production = 2
	st.bout_info = {"event": "CagePulse 1", "div": "Meio-médio", "slot": _arg("vaga", "Luta principal"), "rounds": 3, "title": _has("cinturao")}
	st.set_scorebug({"a": fa.last, "b": fb.last, "ta": "", "tb": "", "title": "", "rounds": 3})
	st.size = Vector2(W, H)
	st.heated = _has("rixa")
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	if _arg("jeito", "x") != "x":
		for r: Rig2D in st.rigs:
			r.manner["cele"] = _arg("jeito", "")
	# Direto para a luta: a apresentação tem o seu próprio filme (`noite_filme.gd`).
	st.intro = caso in ["entrada", "cerimonia"]
	if _has("cinturao") and caso == "anuncio":
		w.champions[div] = fa.id if _has("ainda") else fb.id
	st.walkout = caso == "entrada"
	var host := Control.new()
	root.add_child(host)
	var view := FightView3D.new()
	view.setup(st, st._org, st.logo)
	view.size = Vector2(W, H)
	host.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	await _portraits_read()
	view._hud.visible = _has("tv")
	RenderingServer.render_loop_enabled = false
	if caso == "entrada":
		await _walk(dir, st, view, from, to, every, part)
		return
	if caso == "cerimonia":
		await _ceremony(dir, st, view, from, to, every, part)
		return
	if caso == "anuncio":
		await _verdict(dir, st, view, from, to, every, part)
		return
	var list := beats(caso)
	if caso == "fin" and _arg("sub", "") != "":
		# `--sub=mata_leao --guarda=costas` troca a finalização e a posição em que ela sai.
		for b: Dictionary in list:
			if b.has("sub"):
				b.merge({"sub": _arg("sub", ""), "g": _arg("guarda", "montada")}, true)
	st.add_beat(_b("round", -1, "solto"))
	var clock := -1.0
	var ended := false
	var wait := 1.0
	var dt := 1.0 / 60.0
	var shots := 0
	var guard := 0
	while guard < 60 * 90:
		guard += 1
		if _arg("trata", "") != "":
			# A mão do jogador passeando pelo rosto, como no controle.
			if view._tv.corner.treat < 0:
				view.corner_open(0)
				view.corner_tool(_arg("trata", "ferro"))
			view.corner_aim(Vector2(sin(guard * 0.021) * 0.7, cos(guard * 0.013) * 0.7), 0.5 + 0.5 * sin(guard * 0.05))
		st._process(dt)
		view._process(dt)
		if wait > 0.0:
			wait -= dt
		elif not list.is_empty() and st._act.is_empty() and st._queue.is_empty():
			var b: Dictionary = list.pop_front()
			if b.has("wait"):
				wait = b.wait
			else:
				st.add_beat(b)
		if not ended and list.is_empty() and st._act.is_empty() and st._queue.is_empty() and caso in ["decisao", "empate", "intervalo"]:
			ended = true
			if caso == "intervalo":
				# `--corte` e `--inchaco` machucam o rosto do vermelho; `--medico=ok|para|olho` chama o médico para ele.
				if _has("corte"):
					st.rigs[0].cut = 0.8
				if _has("inchaco"):
					st.rigs[0].swelling = 0.8
				st._strain = [0.8, 0.5]
				st.add_beat(_b("fim_round", -1, "solto", {"n": 1, "rs": []}))
				var call := _arg("medico", "")
				if call != "":
					st.add_beat(_b("medico", 0, "solto", {"stop": call == "para", "eye": call == "olho"}))
					if call == "para":
						st.add_beat(_b("fim", 1, "solto", {"m": "TKO", "medical": true}))
			else:
				st.result_info = {"side": 0, "name": fa.last, "method": "DEC", "cards": [["Sal Prado", 29, 28], ["Ana Couto", 28, 29], ["Ivo Reis", 30, 27]]}
				st.decision(0 if caso == "decisao" else -1)
				st.announce(_has("cinturao"), "E O NOVO CAMPEÃO!" if _has("cinturao") else "")
			clock = 0.0
		elif not ended and st._ended and _has("equipe"):
			if st._end_t > st._stop_time() + 1.0:
				st._act = {}
				st._replayed = true
				view._tv.finish._aid = {}
				ended = true
				clock = 0.0
		elif not ended and st._ended and _has("fita"):
			if st._end_t > st._stop_time() + 1.0 and not st._replayed:
				st._act = {}
				st.roll_finish()
				if _has("diario"):
					print("tomadas ", st.replay.win.map(func(take: Array) -> String: return "%s %.1f" % [take[5], ReplayPlan.seconds(take)]))
				ended = true
				clock = 0.0
		elif not ended and st._ended:
			ended = true
			clock = 0.0
		elif ended and not st._ann_on and st._ended and clock > 1.0 and st.idle():
			# Como na tela da luta: o anúncio só é pedido depois do lance e da reprise.
			st.result_info = {"side": 0, "name": fa.last, "method": "Nocaute técnico" if st._method in ["TKO", "medical"] else st._method, "round": 1, "secs": 73}
			st.announce(_has("cinturao"), "E O NOVO CAMPEÃO!" if _has("cinturao") else "")
		if _has("diario") and guard % 15 == 0 and clock >= 0.0:
			print("%5.2f ato=%s %.2f cena=%s fita=%d/%s visivel=%s ann=%.2f replay=%d" % [clock, st._act.get("type", "-"), float(st._act.get("p", 0.0)), view._scene, st._hist.size(), st._replayed, st.is_visible_in_tree(), st._ann, st.replay.size()], " dist=%.1f fov=%.0f on=%s plano=%s" % [view._cam_pos.distance_to(view._cam_look), view._cam.fov, view._tv.on, view._tv.finish.shot()])
		if clock < 0.0:
			continue
		if _has("raio") and clock >= from:
			_measure(view, clock)
		if _has("diario") or _has("raio"):
			clock += dt
			if clock > to:
				break
			continue
		if clock >= from + _next * every - 0.0001:
			if _next % int(part[1]) == int(part[0]):
				RenderingServer.render_loop_enabled = true
				await process_frame
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var word := st.replay_shot() if st.on_tape() else view._scene
				if view._tv.playing() != null and word == "cena":
					word = view._tv.playing().cue().replace(":", "-")
				view._vp.get_texture().get_image().save_png("%s/%04d_%05.2f_%s.png" % [dir, _next, clock, word]) if not _has("tv") \
					else root.get_texture().get_image().get_region(Rect2i(0, 0, W, H)).save_png("%s/%04d_%05.2f_%s.png" % [dir, _next, clock, word])
				await _around(dir, view, _next, clock, word)
				RenderingServer.render_loop_enabled = false
				shots += 1
			_next += 1
			if from + _next * every > to:
				break
		clock += dt
	if _ray != null:
		_ray.report(" ".join(OS.get_cmdline_user_args()))
	print("quadros ", shots)
	quit()
