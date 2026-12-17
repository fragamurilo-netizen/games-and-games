extends Node
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=circuit_runner
const Circuit := preload("res://scripts/systems/circuit.gd")
var out_dir := "user://circuito"
var failures := 0
var checks := 0
var headless := DisplayServer.get_name() == "headless"


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func _shot(label: String, page: BaseScreen) -> void:
	for i in (2 if headless else 7):
		await get_tree().process_frame
	if not headless:
		for i in 600:
			if Portraits.pending() == 0:
				break
			await get_tree().process_frame
		for i in 4:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out_dir.path_join(label + ".png"))
	var sc := page.scroll()
	_check(sc.get_h_scroll_bar().max_value <= sc.size.x + 2, label + " não cabe na tela")
	print(label)


func _ready() -> void:
	_test_zen()
	if headless:
		Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	UIManager.goto("menu")
	var w := Career.new_career("Equipe Sertão", "SER", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 300000.0, 7100)
	var free := w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.bout_id < 0 and f.injury.is_empty())
	free.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	for athlete: Fighter in free:
		if Signing.block_reason(w, athlete) == "":
			Signing.offer(w, athlete, 0.15, 6, 5000.0)
		if w.user_fighters().size() >= 3:
			break
	GameManager.world = w
	RealWorld.sync(w)
	var state := w.rng.state
	var next := w.next_id
	var f: Fighter
	var picks := []
	for athlete: Fighter in w.user_fighters():
		var dates := Circuit.dates(w, athlete)
		print(athlete.short_name(), " ", athlete.division, " datas ", dates.size(), " ", Circuit.blocked(w, athlete))
		if dates.size() > picks.size():
			f = athlete
			picks = dates
	_check(f != null and not picks.is_empty(), "Faltam datas para a equipe")
	if f == null:
		get_tree().quit(1)
		return
	UIManager.push("circuito", {"id": f.id})
	var page = UIManager.current()
	await _shot("01-agenciar", page)
	page._review(picks[0])
	await _shot("02-contrato", page)
	page.term = "vitoria"
	page.refresh()
	await _shot("03-premio", page)
	page._open("agenda")
	await _shot("04-agenda", page)
	page._open("titulos")
	await _shot("05-fila", page)
	for k: String in ["zen", "vfl", "cont"]:
		page.league = k
		page.refresh()
		await _shot("06-" + k, page)
	_check(w.rng.state == state and w.next_id == next and picks == Circuit.dates(w, f), "Navegar não deve alterar o mundo")
	var bid := Circuit.quote(w, picks[0], "vitoria")
	var fixed := Circuit.quote(w, picks[0], "fixo")
	_check(bid.win > fixed.win and bid.show < fixed.show, "Garantia e prêmio")
	var fake := bid.duplicate()
	fake.show += 10000
	_check(not Circuit.send(w, fake).ok and state == w.rng.state, "Proposta adulterada")
	var ev := w.event(bid.event)
	var slots := ev.slots
	ev.slots = ev.bouts.size()
	_check(not Circuit.send(w, bid).ok and state == w.rng.state, "Sem vaga")
	ev.slots = slots
	var other := w.fighter(bid.opp)
	var suspension := other.suspension
	other.suspension = 26
	_check(not Circuit.send(w, bid).ok and state == w.rng.state, "Suspensão")
	other.suspension = suspension
	var copy := RandomNumberGenerator.new()
	copy.state = state
	while copy.randf() < float(bid.chance):
		w.rng.randf()
	_check(not Circuit.send(w, bid).ok and f.bout_id == -1, "Recusa")
	_check(Circuit.dates(w, f).all(func(p: Dictionary) -> bool: return p.opp != other.id), "Embargo")
	w.challenge_block.erase("%d:%d" % [f.id, other.id])
	copy.state = w.rng.state
	while copy.randf() >= float(bid.chance):
		w.rng.randf()
	_check(Circuit.send(w, bid).ok, "Fechar luta")
	var b := w.bout(f.bout_id)
	_check(b != null and b.has(other.id) and ev.bouts.has(b.id) and b.purse_of(f.id).win == bid.win, "Card e bolsa")
	_check(not Circuit.send(w, bid).ok, "Sem duplicar luta")
	page._open("agenciar")
	await _shot("07-confirmada", page)
	var restored := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	_check(b != null and restored.bout(b.id).purse_of(f.id).show == bid.show, "Garantia após recarregar")
	_check(w.offers.all(func(o: Dictionary) -> bool: return int(o.fighter) != f.id), "Limpar propostas do atleta")
	if b != null:
		while w.week <= b.week:
			for d: Dictionary in w.decisions.duplicate():
				Decisions.resolve(w, int(d.id), -1)
			Career.advance_week(w, true)
		_check(b.status == "feita" or b.status == "cancelada", "Noite resolvida")
		if b.status == "feita" and int(b.result.get("winner_id", -1)) >= 0:
			_check(Circuit.result_line(w, b).begins_with(w.fighter(b.result.winner_id).short_name()), "Anunciar o vencedor, não o índice do canto")
		_check(Circuit.stage_date(w, w.year(), "M70", "qf") != "", "Data das quartas")
		page.league = "vfl"
		page._open("titulos")
		await _shot("08-chave", page)
		page.league = "zen"
		page.refresh()
		await _shot("08-disputa", page)
		page.past = true
		page._open("agenda")
		await _shot("09-resultados", page)
	var pres := Org.new_career("Liga Global de Combate", "LGC", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], 2027)
	GameManager.world = pres
	UIManager.push("circuito")
	page = UIManager.current()
	_check(page.tab == "agenda" and Circuit.dates(pres, f).is_empty(), "Separação dos papéis")
	await _shot("10-presidencia", page)
	page._open("titulos")
	await _shot("11-presidencia", page)
	UIManager.goto("menu")
	for frame in 12:
		await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	GameManager.world = null
	print("Circuito · %d verificações · %d falhas" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)


func _test_zen() -> void:
	var w := GameWorld.new()
	w.week = 60
	var ev := FightEvent.new()
	ev.id = w.new_id()
	ev.week = 65
	ev.kind = "zen"
	w.events[ev.id] = ev
	var pool := []
	for i in 3:
		var f := Fighter.new()
		f.id = w.new_id()
		f.division = "M70"
		f.rating = 1500.0 - i * 10.0
		f.league = {"o": "zen", "pay": 10000.0, "n": 2}
		w.fighters[f.id] = f
		pool.append(f)
	var b := Bout.new()
	b.id = w.new_id()
	b.status = "feita"
	b.a = pool[1].id
	b.b = pool[2].id
	b.lg = "zen"
	w.bouts[b.id] = b
	pool[2].history.append({"week": 55, "bout": b.id, "res": "V"})
	_check(Leagues.zen_order(w, "M70")[0] == pool[2], "Forma recente na liga")
	b.lg = "vfl"
	_check(Leagues.zen_order(w, "M70")[0] == pool[0], "Ignorar outra liga")
	b.lg = "zen"
	pool[2].history[0].week = 2
	_check(Leagues.zen_order(w, "M70")[0] == pool[0], "Forma antiga não muda a fila")
