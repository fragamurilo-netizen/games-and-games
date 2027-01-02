extends "res://tools/boxe_jogado_runner.gd"
## As carreiras de boxeador e de empresário dentro do ringue: lutar um round no controle, sair, voltar pelo arquivo no
## mesmo ponto, simular o resto e receber a conta. --parte=boxeador|amador|empresario roda uma de cada vez.
const Boxer := preload("res://scripts/systems/boxing_life/boxer.gd")
const Office := preload("res://scripts/systems/boxing_life/office.gd")

var file := "user://jogada-%d.cpb" % Time.get_ticks_usec()


func _ready() -> void:
	Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	AppSettings.fight_view = "side"
	AppSettings.fight_controls = "jogo"
	AppSettings.fight_level = 0
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	UIManager.goto("menu")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--parte="):
			for part: String in a.get_slice("=", 1).split(","):
				await call("_" + part)
	print("Boxe, carreira jogada • %d verificações, %d falhas" % [checks, failures])
	UIManager.goto("menu")
	for frame in 12:
		await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	for suffix in ["", ".bak"]:
		if FileAccess.file_exists(file + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file + suffix))
	get_tree().quit(1 if failures else 0)


func _made(kind: GDScript, who: Dictionary) -> Variant:
	var g: Variant = kind.new()
	g.build(7, "BRA")
	while g.warm(60) < 1.0:
		pass
	g.begin(who)
	return g


func _caio(amateur: bool) -> Dictionary:
	return {"first": "Caio", "last": "Bittencourt", "nick": "Trovão", "nation": "BRA", "city": "Santos", "div": 1, "origin": "projeto" if amateur else "selecao", "talent": "fenomeno", "amateur": amateur, "hero": {}}


## Anda com a carreira até a noite da luta.
func _to_ring(g: Variant) -> void:
	for i in 400:
		var kind := String(g.stop().kind)
		match kind:
			"ringue": return
			"torneio":
				g.cup_bout()
				return
			"evento":
				var sc: Dictionary = g.scene()
				for k in (sc.opts as Array).size():
					if sc.opts[k].on:
						g.answer(k)
						break
			"empresario": g.hire_agent(g.agent_offers()[0])
			"luta": g.stage(g.bout_of(g.player))
			"ano": g.open_year()
			"propostas": g.accept(g.offers[0])
			_: g.advance(true)


func _enter(screen: String, g: Variant) -> Variant:
	UIManager.push(screen, {"league": g, "path": file} if g != null else {"path": file})
	return UIManager.current()


func _boxeador() -> void:
	var g: Variant = _made(Boxer, _caio(false))
	_to_ring(g)
	_check(not g.pending.is_empty() and bool(g.pending.pro), "A noite da estreia chega")
	_sturdy(g.pending)
	var money: int = g.balance
	var s: Variant = _enter("box_life", g)
	s._fight()
	var ring = UIManager.current()
	_check(ring.screen_name == "boxing_fight" and ring._league == g, "A luta da carreira abre no ringue")
	_bell(ring)
	var live = ring._live
	_check(_run(ring, 260.0, func() -> bool: return not live.playing()), "Primeiro round no controle até o gongo")
	_check(ring._engine.result.is_empty(), "A luta passa do primeiro round")
	var total: Dictionary = ring._engine.boxer(0).total.duplicate()
	_minute(ring, true, 9.0)
	_tap(_tending(ring), JOY_BUTTON_X)
	_check(ring._state == "corner" and ring._live == null, "Painel do canto depois do round")
	UIManager.back()
	_check(UIManager.current().screen_name == "box_life", "Sair da luta volta para a carreira")
	UIManager.back()
	s = _enter("box_life", null)
	g = s.l
	_check((g.pending.plans as Array).size() == 1 and (g.pending.played as Array).size() == 2, "O round lutado está no arquivo: %s" % [g.pending.get("played", []).size()])
	s._fight()
	ring = UIManager.current()
	_check(ring._engine.round_no == 1, "A luta continua do segundo round")
	var back: Dictionary = ring._engine.boxer(0).total
	_check(int(back.thrown) == int(total.thrown) and int(back.landed) == int(total.landed), "Os mesmos golpes: %s e %s" % [back.thrown, total.thrown])
	_check(int(total.thrown) > 0, "Houve golpe no primeiro round")
	# Simular pelo vestiário respeita o round que já foi lutado.
	var out: Array = g.play_out(g.pending)
	_check(str(out[1][0]) == str(g.pending.plans[0]) and int(out[0].stats[0].thrown) > int(total.thrown), "Simular o resto mantém o primeiro round")
	_bell(ring)
	live = ring._live
	_run(ring, 30.0, func() -> bool: return live.e.t > 20.0 and not live.e.boxe.counting())
	live._give(false)
	if ring._state == "ceremony":
		ring._skip()
	if ring._state == "corner":
		ring._resolve()
	_check(ring._state == "done", "A luta termina")
	for key: String in ["evolution", "judges", "round", "payment"]:
		ring._report = key
		ring.refresh()
	_check(g.flags.get("depois", false) and g.pending.is_empty() and g.me().fights() == 1, "A carreira recebe o resultado")
	_check(g.balance != money and int(g.last.slip.net) != 0, "A bolsa entra no caixa: %d para %d" % [money, g.balance])
	var laudo: Dictionary = g.last.health
	_check(laudo.has("damage") and laudo.has("rest"), "O laudo sai da luta jogada")
	UIManager.back()
	s = UIManager.current()
	_check(s.screen_name == "box_life", "De volta à carreira com o contracheque")
	await get_tree().process_frame
	s._after_done()
	s._home()
	_check(not g.flags.has("depois"), "A semana segue")
	UIManager.back()


func _amador() -> void:
	var g: Variant = _made(Boxer, _caio(true))
	_to_ring(g)
	_check(not g.pending.is_empty() and not bool(g.pending.pro), "A chave do torneio chega")
	var s: Variant = _enter("box_life", g)
	s._fight()
	var ring = UIManager.current()
	_check(ring.screen_name == "boxing_fight" and ring._engine.rounds == 3, "Três rounds de luva grande")
	_bell(ring)
	_run(ring, 12.0, func() -> bool: return false)
	ring._live._give(false)
	if ring._state == "ceremony":
		ring._skip()
	# Largada no meio, a luta amadora recomeça do primeiro round.
	if ring._state == "corner":
		UIManager.back()
		s = UIManager.current()
		_check(not g.pending.is_empty(), "A luta amadora continua marcada")
		s._fight()
		ring = UIManager.current()
		_check(ring._engine.round_no == 0, "Recomeça do primeiro round")
		ring._resolve()
	_check(ring._state == "done", "A luta amadora termina")
	for key: String in ["evolution", "judges", "round"]:
		ring._report = key
		ring.refresh()
	_check(g.pending.is_empty() and bool(g.last.get("amateur", false)), "O torneio recebe o resultado")
	UIManager.back()
	_check(UIManager.current().screen_name == "box_life", "De volta à chave")
	await get_tree().process_frame
	UIManager.back()


func _empresario() -> void:
	var g: Variant = _made(Office, {"first": "Lia", "last": "Monteiro", "nation": "BRA", "city": "Santos", "origin": "ginasio", "fem": true, "seed": 41})
	for i in 300:
		var at: Dictionary = g.stop()
		if at.kind == "ringue":
			break
		match String(at.kind):
			"evento":
				var sc: Dictionary = g.scene(at)
				for k in (sc.opts as Array).size():
					if sc.opts[k].on:
						g.answer(at, k)
						break
			"luta": g.stage(at.deal)
			"renovacao": g.let_run(int(at.id))
			"assedio": g.answer_poach(at, "conversar")
			"ano", "noite": g.desk.erase(at)
			_:
				if not g.offers.is_empty():
					g.accept(g.offers[0])
				else:
					for id: int in g.stable:
						if g.bout_of(id).is_empty():
							g.pitch(id, "casa")
					if g.offers.is_empty():
						g.advance()
	_check(not g.pending.is_empty(), "A noite de um boxeador da casa chega")
	_sturdy(g.pending)
	var who := int(g.pending.a)
	var money: int = g.balance
	var s: Variant = _enter("box_office", g)
	s._fight()
	var ring = UIManager.current()
	_check(ring.screen_name == "boxing_fight", "O empresário vê a luta do córner")
	ring._start_round()
	_check(ring._state == "live", "Assistir abre o round")
	for i in 3:
		if ring._state == "live":
			ring._skip()
	_check(ring._engine.round_no == 1, "Um round visto")
	UIManager.back()
	UIManager.back()
	s = _enter("box_office", null)
	g = s.l
	_check((g.pending.plans as Array).size() == 1, "O round visto está no arquivo")
	s._fight()
	ring = UIManager.current()
	_check(ring._engine.round_no == 1, "A luta continua do segundo round")
	ring._resolve()
	_check(ring._state == "done" and g.flags.get("depois", false), "A luta termina e a mesa recebe")
	for key: String in ["evolution", "judges", "round", "payment"]:
		ring._report = key
		ring.refresh()
	_check(g.pug(who).fights() >= 1 and g.balance != money, "A comissão entra: %d para %d" % [money, g.balance])
	UIManager.back()
	_check(UIManager.current().screen_name == "box_office", "De volta à mesa")
	await get_tree().process_frame
	UIManager.back()
