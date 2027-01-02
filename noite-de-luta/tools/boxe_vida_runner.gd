extends "res://tools/modos_cenas_runner.gd"
## Fotos das duas carreiras de boxe: a criação e cada parada da semana, jogando no automático até chegar nela.
## --runner=boxe_vida_runner --out=DIR [--so=criar,boxeador,empresario] [--paradas=camp,ringue,…] [--semente=7]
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
			await _frames(6)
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
