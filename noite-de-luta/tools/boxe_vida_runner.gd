extends "res://tools/modos_cenas_runner.gd"
## Fotos das duas carreiras de boxe: a criação e cada parada da semana, jogando no automático até chegar nela.
## --runner=boxe_vida_runner --out=DIR [--so=porta,criar,boxeador,empresario,luta] [--paradas=camp,ringue,…] [--semente=7] [--lingua=en]
const Boxer := preload("res://scripts/systems/boxing_life/boxer.gd")
const Office := preload("res://scripts/systems/boxing_life/office.gd")
const Deal := preload("res://scripts/systems/boxing_life/deal.gd")

var _seed := 7
var _stops := PackedStringArray()


func _options() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--semente="):
			_seed = int(a.substr(10))
		elif a.begins_with("--paradas="):
			_stops = a.substr(10).split(",")
		elif a.begins_with("--lingua="):
			I18n.apply(a.substr(9))


func _criar() -> void:
	_options()
	for role: String in ["boxeador", "empresario"]:
		UIManager.goto("menu")
		await _frames(2)
		UIManager.push("box_start", {"role": role, "seed": _seed, "path": "user://foto-%s.cpb" % role})
		var s: Variant = UIManager.current()
		await _frames(3)
		await _snap("vida-origem-" + role)
		s.step = 1
		s.refresh()
		await _frames(4)
		await _snap("vida-criar-" + role)


func _world(kind: GDScript) -> Variant:
	var g: Variant = kind.new()
	g.build(_seed, "BRA")
	while g.warm(40) < 1.0:
		pass
	return g


## A porta das carreiras antes de começar qualquer uma, com as duas em andamento e a volta para dentro de cada uma.
func _porta() -> void:
	_options()
	var files := {"boxeador": "user://foto-porta-b.cpb", "empresario": "user://foto-porta-e.cpb"}
	for path: String in files.values() + ["user://foto-porta.cpb"]:
		for end: String in ["", ".bak"]:
			if FileAccess.file_exists(path + end):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path + end))
	UIManager.goto("menu")
	await _frames(2)
	UIManager.push("boxing", {"path": "user://foto-porta.cpb", "seed": 78, "lives": files})
	var s: Variant = UIManager.current()
	print("PORTA abre em ", s.tab)
	s._navigate("career")
	await _frames(5)
	await _snap("vida-porta-vazia")
	var b: Variant = _world(Boxer)
	b.begin({"first": "Caio", "last": "Bittencourt", "nick": "Trovão", "nation": "BRA", "city": "Santos", "div": 1, "origin": "selecao", "talent": "fenomeno", "amateur": false, "hero": {}})
	for i in 160:
		if b.past(b.player).size() >= 4 and not b.bout_of(b.player).is_empty():
			break
		_walk(b, "depois" if b.flags.get("depois", false) else String(b.stop().kind))
	b.save(files.boxeador)
	var e: Variant = _world(Office)
	e.begin({"first": "Lia", "last": "Monteiro", "nation": "BRA", "city": "Santos", "origin": "ginasio", "fem": true, "seed": 41})
	e.save(files.empresario)
	UIManager.goto("menu")
	await _frames(2)
	UIManager.push("boxing", {"path": "user://foto-porta.cpb", "seed": 78, "lives": files})
	s = UIManager.current()
	print("PORTA com carreiras abre em ", s.tab)
	await _frames(5)
	await _snap("vida-porta")
	for role: String in files:
		s.doors._open(role)
		await _frames(4)
		print("PORTA entrou em ", UIManager.current().screen_name, " ", UIManager.current()._heading())
		UIManager.back()
		await _frames(3)
		print("PORTA voltou para ", UIManager.current().screen_name, " ", UIManager.current().tab)
	s._navigate("choose")
	s._start(s.league.ladder[2][10])
	await _frames(3)
	print("PORTA rápida em ", s.tab)
	UIManager.handle_back()
	await _frames(5)
	print("PORTA volta da rápida para ", UIManager.current().screen_name, " ", UIManager.current().tab)
	await _snap("vida-porta-tres")


func _want(key: String) -> bool:
	return _stops.is_empty() or _stops.has(key)


func _boxeador() -> void:
	_options()
	var g: Variant = _world(Boxer)
	g.begin({"first": "Caio", "last": "Bittencourt", "nick": "Trovão", "nation": "BRA", "city": "Santos", "div": 1, "origin": "projeto", "talent": "fenomeno", "amateur": true, "hero": {}})
	var path := "user://foto-boxeador.cpb"
	UIManager.goto("menu")
	await _frames(2)
	UIManager.push("box_life", {"league": g, "path": path})
	var s: Variant = UIManager.current()
	var done := {}
	var left := (_stops.size() if not _stops.is_empty() else 99)
	for i in 900:
		var kind := "depois" if g.flags.get("depois", false) else String(g.stop().kind)
		if kind == "depois" and g.last.get("amateur", false):
			kind = "depois_amador"
		if kind == "livre" and g.phase == "amador":
			kind = "livre_amador"
		if kind == "torneio":
			g.cup_bout()
			kind = "ringue_amador"
		if not done.has(kind):
			done[kind] = true
			if _want(kind):
				s._home()
				await _frames(4)
				await _snap("vida-" + kind)
				left -= 1
				if kind == "propostas":
					s.open_page("proposta", {"deal": g.offers[0]})
					await _frames(4)
					await _snap("vida-negociar")
				elif kind == "luta":
					g.weigh(g.bout_of(g.player))
					s.refresh()
					await _frames(4)
					await _snap("vida-pesou")
				elif kind == "evento":
					pass
		if left <= 0:
			break
		_walk(g, kind)
	for page: Array in [["mundo", "ranking"], ["ficha", "ficha"], ["vida", "vida"]]:
		if _want(page[1]):
			s._home(page[0])
			RenderingServer.render_loop_enabled = true
			await _frames(40 if page[1] == "ficha" else 6)
			RenderingServer.render_loop_enabled = false
			await _snap("vida-" + page[1])


## A resposta padrão para cada parada, só para o tempo andar.
func _walk(g: Variant, kind: String) -> void:
	match kind:
		"depois", "depois_amador": g.flags.erase("depois")
		"evento":
			var sc: Dictionary = g.scene()
			for i in (sc.opts as Array).size():
				if sc.opts[i].on:
					g.answer(i)
					break
		"ringue_amador", "ringue":
			var out: Array = g.play_out(g.pending)
			g.finish(out[0], out[1])
		"depois_torneio":
			if (g.flags.get("medalhas", []) as Array).size() >= 1 or g.me().age(g.w.week) > 19.0:
				var deals: Array = g.pro_offers()
				g.turn_pro(deals[0] if not deals.is_empty() else {})
			else:
				g.stay_amateur()
		"empresario": g.hire_agent(g.agent_offers()[0])
		"luta": g.stage(g.bout_of(g.player))
		"ano": g.open_year()
		"propostas": g.accept(g.offers[0])
		"livre", "livre_amador", "camp": g.advance(true)


func _empresario() -> void:
	_options()
	var g: Variant = _world(Office)
	g.begin({"first": "Lia", "last": "Monteiro", "nation": "BRA", "city": "Santos", "origin": "ginasio", "fem": true, "seed": 41})
	g.balance += 30000
	UIManager.goto("menu")
	await _frames(2)
	UIManager.push("box_office", {"league": g, "path": "user://foto-empresario.cpb"})
	var s: Variant = UIManager.current()
	var done := {}
	var left := (_stops.size() if not _stops.is_empty() else 99)
	for page: Array in [["garimpo", "garimpo"], ["casa", "casa"], ["sala", "sala"]]:
		if _want(page[1]):
			if page[0] == "garimpo":
				g.time_left = 9
				g.scout("amador")
				g.scout("noitada")
			s._home(page[0])
			await _frames(5)
			await _snap("vida-chefe-" + page[1])
			left -= 1
	if _want("achado") and not g.board.is_empty():
		s._home("garimpo")
		s.open_page("achado", {"id": int(g.board[0].id)})
		await _frames(5)
		await _snap("vida-chefe-achado")
		left -= 1
	if _want("contrato") and not g.board.is_empty():
		s._open_contract(int(g.board[0].id), false)
		await _frames(5)
		await _snap("vida-chefe-contrato")
		left -= 1
	g.room = 2
	for page: Array in [["atleta", {"id": int(g.stable[0])}], ["equipe", {}], ["endereco", {}], ["promotoras", {}], ["noite", {}], ["treinadores", {"id": int(g.stable[0])}]]:
		if _want(page[0]):
			s._home()
			s.open_page(page[0], page[1])
			await _frames(5)
			await _snap("vida-chefe-" + page[0])
			left -= 1
	for i in 1200:
		if left <= 0:
			break
		var at: Dictionary = {"kind": "depois"} if g.flags.get("depois", false) else g.stop()
		var kind := String(at.kind)
		if kind == "mesa" and not g.offers.is_empty():
			kind = "mesa_cheia"
		if not done.has(kind):
			done[kind] = true
			if _want(kind):
				s._home()
				await _frames(4)
				await _snap("vida-chefe-" + kind)
				left -= 1
				if kind == "mesa_cheia":
					s.open_page("proposta", {"deal": g.offers[0]})
					await _frames(4)
					await _snap("vida-chefe-proposta")
		_run_house(g, at)


## A semana de um empresário que aceita tudo, só para o tempo andar.
func _run_house(g: Variant, at: Dictionary) -> void:
	match String(at.kind):
		"depois": g.flags.erase("depois")
		"evento":
			var sc: Dictionary = g.scene(at)
			var told := false
			for i in (sc.get("opts", []) as Array).size():
				if sc.opts[i].on:
					g.answer(at, i)
					told = true
					break
			if not told:
				g.desk.erase(at)
		"ano", "noite": g.desk.erase(at)
		"assedio": g.answer_poach(at, "conversar")
		"renovacao":
			var want: Dictionary = g.asks(int(at.id))
			if g.renew(int(at.id), {"cut": want.cut, "bonus": mini(int(want.bonus), maxi(0, g.balance)), "allow": want.allow, "years": 3, "promise": ""}) != "sim":
				g.let_run(int(at.id))
		"luta": g.stage(at.deal)
		"ringue":
			var out: Array = g.play_out(g.pending)
			g.finish(out[0], out[1])
		_:
			if not g.offers.is_empty():
				g.accept(g.offers[0])
				return
			for id: int in g.stable:
				if g.bout_of(id).is_empty():
					g.pitch(id, "casa")
			if g.room > 0 and g.show.is_empty() and g.w.week % 40 == 0:
				g.plan_show(0, g.stable.slice(0, 3))
			if g.offers.is_empty():
				g.advance()


## A noite da luta de uma carreira no ringue em 3D: a luta que corre sozinha, em três momentos do primeiro round.
func _luta() -> void:
	_options()
	var g: Variant = _world(Boxer)
	g.begin({"first": "Caio", "last": "Bittencourt", "nick": "Trovão", "nation": "BRA", "city": "Santos", "div": 1, "origin": "selecao", "talent": "fenomeno", "amateur": false, "hero": {}})
	for i in 400:
		var kind := "depois" if g.flags.get("depois", false) else String(g.stop().kind)
		if kind == "ringue":
			break
		_walk(g, kind)
	AppSettings.fight_view = "octagon3d"
	AppSettings.fight_theater = true
	AppSettings.fight_quality = 3
	UIManager.goto("menu")
	await _frames(2)
	UIManager.push("box_life", {"league": g, "path": "user://foto-luta.cpb"})
	UIManager.current()._fight()
	var ring: Variant = UIManager.current()
	ring._start_round()
	ring._stage.intro = false
	for k in 3:
		await _frames(170)
		RenderingServer.render_loop_enabled = true
		await _frames(3)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/luta-%d.png" % [out_dir, k])
		RenderingServer.render_loop_enabled = false
