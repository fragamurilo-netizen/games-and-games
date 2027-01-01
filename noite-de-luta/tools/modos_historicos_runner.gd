extends "res://tools/modos_runner.gd"
## Lutas históricas e Reinado, da lista ao resultado, em diretório de dados isolado.
## bash tools/ci_run.sh historicos res://tools/design_shots.gd -- --runner=modos_historicos_runner [--ficticio] [--so=historicas|historica_luta|reinado|reinado_historia|noite]
## Com tela, grava as fotos em --out. Com --fotos, desenha só as fotos e não joga.
const Historic := preload("res://scripts/systems/historic_fights.gd")
const Reign := preload("res://scripts/systems/reign_run.gd")


func _run() -> void:
	AppSettings.world_real = not "--ficticio" in OS.get_cmdline_user_args()
	AppSettings.fight_quality = 1
	for path: String in [Historic._file(), Reign.file(), Reign.file(Reign.HALL), Cup.file(), Cup.file(Cup.HISTORY)]:
		if FileAccess.file_exists(path):
			if "--limpo" in OS.get_cmdline_user_args():
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			else:
				printerr("O teste exige um diretório de dados vazio para proteger as partidas do jogador.")
				get_tree().quit(1)
				return
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="):
			only = a.substr(5)
	RenderingServer.render_loop_enabled = false
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	await UIManager.screens_ready()
	UIManager.goto("menu")
	await _frames(6)
	if only in ["", "historicas"]:
		await _historic()
	if only in ["", "historica_luta"]:
		await _historic_fight()
	if only in ["", "reinado"]:
		await _reign()
	if only in ["", "reinado_historia"]:
		await _reign_from_history()
	if only in ["", "noite"]:
		await _one_night()
	RenderingServer.render_loop_enabled = true
	await _close()


func _photo(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	await _settle()
	await _shot(name)
	RenderingServer.render_loop_enabled = false


func _fight_now() -> FightScreen:
	var limit := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < limit:
		var s := UIManager.current() as FightScreen
		if s != null and s._e != null:
			return s
		await get_tree().process_frame
	return null


## Uma foto de dentro da luta, sem desenhar os quadros do caminho.
func _inside(frames: int, name: String) -> void:
	await _frames(frames)
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	await _frames(3)
	await _shot(name)
	RenderingServer.render_loop_enabled = false


func _open_row(day: String) -> Variant:
	UIManager.goto("menu")
	await _frames(3)
	var row: Dictionary = Historic.rows().filter(func(r: Dictionary) -> bool: return r.date == day and r.belt)[0]
	UIManager.push("historic", {"key": row.key})
	var h: Variant = UIManager.current()
	await _loaded(h)
	_check(h._row.key == row.key, "A página abre na luta escolhida")
	return h


func _historic() -> void:
	UIManager.push("historic")
	var h: Variant = UIManager.current()
	await _loaded(h)
	_check(Historic.rows().size() == History.fights().size(), "Todas as lutas da história na lista")
	await _photo("h1-lista")
	h._era = "3"
	h._reload()
	await _frames(20)
	await _photo("h2-epoca")
	h._era = h.TOP
	h._reload()
	await _frames(20)
	h = await _open_row("2022-08-20")
	await _photo("h3-luta")
	h._side = 1
	h._again()
	await _frames(6)
	await _photo("h4-outro-lado")


func _historic_fight() -> void:
	await Roster.ensure(get_tree())
	RealWorld.sync(Roster.world())
	var h: Variant = await _open_row("2022-08-20")
	var row: Dictionary = h._row
	h._late = true
	h._view = "octagon3d" if "--luta3d" in OS.get_cmdline_user_args() or AppSettings.only_3d() else "2d"
	h._again()
	await _frames(4)
	h._enter()
	var fight := await _fight_now()
	_check(fight != null and fight._e.round_no >= 4 and fight._e.cards.size() == 3, "A luta abre no quinto round, com os cartões dos quatro primeiros")
	await _inside(100, "h5-dentro")
	await _finish(fight)
	UIManager.back()
	await _frames(8)
	h = UIManager.current()
	_check(not h._result.is_empty() and Historic.played(row), "O resultado volta para a página")
	await _photo("h6-resultado")
	var same := {"winner": 0, "method": "KO", "detail": "nocaute (chute alto)", "round": 5, "time": 244.0, "stats": [{"sig_land": 40}, {"sig_land": 61}]}
	h._result = {"res": same, "fresh": Historic.record(row, 0, same), "side": 0}
	h._again()
	await _frames(10)
	_check(Historic.marks(row, 0) == 15, "A luta igual à história marca tudo")
	await _photo("h7-igual")
	var lost := {"winner": 0, "method": "DEC", "detail": "decisão unânime", "round": 5, "time": 300.0, "stats": [{"sig_land": 80}, {"sig_land": 61}]}
	h._side = 1
	h._result = {"res": lost, "fresh": Historic.record(row, 1, lost), "side": 1}
	h._again()
	await _frames(10)
	_check(Historic.consequence(row, 1, lost) != "", "Mudar o resultado muda a linhagem")
	await _photo("h8-mudou")


# --- Reinado -------------------------------------------------------------------------------------

func _reign() -> void:
	await Roster.ensure(get_tree())
	RealWorld.sync(Roster.world())
	UIManager.push("reign")
	var r: Variant = UIManager.current()
	await _loaded(r)
	await _photo("r1-comeco")
	r._run = Reign.create(r._holder(), "ufc", 21)
	r._keep()
	r.refresh()
	await _frames(6)
	_check(r._run.state.offers.size() == 3, "Três desafiantes para escolher")
	await _photo("r2-fila")
	for n in 3:
		_settle_reign(r, 0)
	r.refresh()
	await _frames(6)
	_check(r._run.state.defs == 3 and r._run.state.log.size() == 3, "Três defesas contadas")
	var again: Variant = Reign.restore()
	_check(again != null and again.state.defs == 3 and again.state.offers.size() == r._run.state.offers.size(), "Retoma o reinado do arquivo")
	await _photo("r3-defesas")
	_settle_reign(r, 1)
	r.refresh()
	await _frames(6)
	_check(r._run.state.over == "perdeu" and Reign.hall().size() == 1, "A derrota encerra e guarda o reinado")
	await _photo("r4-fim")


func _reign_from_history() -> void:
	await Roster.ensure(get_tree())
	RealWorld.sync(Roster.world())
	Reign.forget()
	var row: Dictionary = Historic.rows().filter(func(x: Dictionary) -> bool: return x.date == "2022-08-20" and x.belt)[0]
	var w := Historic.night(row, 1, false, 3)
	var b: Bout = w.bouts.values()[0]
	var e := Night.engine(w, b, false)
	var res := e.run_all()
	res["winner"] = 0
	Night.settle(w, b, e, res)
	UIManager.goto("menu")
	await _frames(4)
	UIManager.push("reign", {"run": Reign.from_history(row, 1, w, 9)})
	var r: Variant = UIManager.current()
	await _loaded(r)
	_check(r._run.state.offers.size() == 3 and r._run.state.offers[0].has("row"), "Depois da história vêm os desafiantes que vieram de verdade")
	await _photo("r5-da-historia")


## Uma defesa com o resultado escolhido, sem passar pela transmissão.
func _settle_reign(r: Variant, winner: int) -> void:
	var w: GameWorld = r._run.card_for(0)
	var b: Bout = w.bouts.values()[0]
	var e := Night.engine(w, b, false)
	var res := e.run_all()
	res["winner"] = winner
	Night.settle(w, b, e, res)
	r._finished(w)


# --- Grand Prix numa noite só --------------------------------------------------------------------

func _one_night() -> void:
	await Roster.ensure(get_tree())
	RealWorld.sync(Roster.world())
	UIManager.push("cup")
	var c: Variant = UIManager.current()
	await _loaded(c)
	c._mine = Roster.fighters("ufc", c._division)[5]
	c._one_night = true
	c.refresh()
	await _photo("g1-montar")
	var swapped := 0
	var hurt := 0
	var shown := false
	for take in 6:
		c._begin()
		var run: Cup = c._run
		_check(run.one_night() and run.state.reserves.size() == Cup.RESERVES, "Dois reservas no vestiário")
		var names: Array = run.state.cards.map(func(d: Dictionary) -> String: return d.first + d.last)
		_check(run.state.reserves.all(func(d: Dictionary) -> bool: return d.first + d.last not in names), "Reserva não está na chave")
		for guard in 12:
			if run.finished():
				break
			run.simulate(c._pick)
			c._after()
			if run.stage() == 1 and not run.finished():
				var tired := run.body(int(run.state.stages[1][0].a))
				hurt += int(Night.wear_of(tired) > 0.05)
				var came: Array = run.state.stages[1].filter(func(m: Dictionary) -> bool: return not m.has("w") and run.swaps(1).any(func(row: Array) -> bool: return int(row[1]) in [m.a, m.b]))
				if not came.is_empty() and not shown:
					shown = true
					c._pick = came[0]
					c.refresh()
					await _photo("g2-reserva")
				if take == 0:
					var again: Cup = Cup.restore()
					_check(again != null and again.one_night() and again.state.bodies.size() == run.state.bodies.size(), "O corpo de cada um volta do arquivo")
		swapped += run.state.swaps.size()
		_check(run.finished(), "A noite termina com um campeão")
		if take == 0:
			c.refresh()
			await _photo("g3-fim")
		c._quit()
	print("reservas que entraram em 6 noites: ", swapped, ", vencedores que chegaram marcados: ", hurt)
	_check(hurt >= 5, "O dano de uma luta chega na outra")
