extends "res://tools/career_diary_runner.gd"
const CircuitSystem := preload("res://scripts/systems/circuit.gd")
var mode := ""
var fixture := ""


func _start(w: GameWorld) -> void:
	GameManager.use_slot(1)
	Tutorial.skip(w)
	GameManager.start_career(w)
	UIManager.goto("hub")
	await _frames()


func _booking_manager(w: GameWorld) -> void:
	var invited: Array = []
	for f: Fighter in w.user_fighters():
		if not Matchmaker.bookable(w,f):
			continue
		invited = Matchmaker._offer_set(w,f)
		if invited.size() >= 2:
			break
	if not _check(invited.size() >= 2,"Oferta real com pelo menos dois caminhos"):
		return
	w.offers = invited
	var snap: Dictionary = invited[0].duplicate(true)
	var sid := int(snap.set)
	await _start(w)
	var rng := w.rng.state
	UIManager.push("offer_set", {"set":sid})
	await _frames()
	_fit("lista de caminhos do Empresário")
	_check(_said("Chance nas apostas") and _said("Preparação") and _said("Responder até") and w.rng.state==rng,"Explica a proposta real com aposta/camp sem consumir sorteio")
	# A recusa pede confirmação: o segundo toque é no botão da folha.
	if not await _tap("Recusar todas") or not await _tap("Recusar todas"):
		return
	_check(w.offers.is_empty(),"Recusa remove o lote inteiro")
	var re := await _save(w,1)
	if not _check(re != null and re.offers.is_empty(), "Continue confirma lote descartado"):
		return
	var n := re.bouts.size()
	_check(Matchmaker.accept_offer(re,snap)!="" and re.bouts.size()==n, "Botão antigo não reabre a proposta que foi recusada")
	var side := 0
	for f: Fighter in re.user_fighters():
		var dates := CircuitSystem.dates(re, f)
		for pick: Dictionary in dates:
			var bid := CircuitSystem.quote(re,pick,"equilibrio")
			if Matchmaker.offer_reason(re,bid)!="":
				continue
			for k in range(1,512):
				re.rng.seed = k
				var st := re.rng.state
				var rand := re.rng.randf()
				if rand >= float(bid.chance):
					continue
				re.rng.state = st
				var old_count := re.bouts.size()
				var result := CircuitSystem.send(re,bid)
				_check(bool(result.ok) and re.bouts.size()==old_count+1, "Agenda direta do Circuito ainda fecha proposta verificada")
				var replay := CircuitSystem.send(re,bid)
				_check(not bool(replay.ok) and re.bouts.size()==old_count+1, "Proposta direta não duplica o card")
				side = 2
				break
			if side > 0:
				break
		if side > 0:
			break
	_check(side==2, "Dois controles reais da agenda direta")
	var pair := {}
	for mine: Fighter in re.user_fighters():
		for target: Fighter in re.in_division(mine.division):
			if Matchmaker.challenge_block_reason(re, mine, target) == "":
				pair = {"m":mine.id,"t":target.id}
				break
		if not pair.is_empty():
			break
	if not _check(not pair.is_empty(), "Desafio positivo em outro slot desta temporada"):
		return
	UIManager.push("challenge", {"target":pair.t,"mine":pair.m})
	await _frames()
	var first := Matchmaker.challenge_date(re, re.fighter(int(pair.m)), re.fighter(int(pair.t)))
	var bill: FightPoster = null
	for p: FightPoster in UIManager.current().find_children("*", "FightPoster", true, false):
		bill = p
	_check(first != null and bill != null and bill.date == GameWorld.fight_date_text(first.week, false) and bill.place == first.city and _action("Desafiar") != null,
		"Positivo mostra o primeiro card elegível de verdade")
	var changed_cards := {}
	for unavailable: FightEvent in re.events.values():
		if unavailable.week >= re.week and unavailable.week <= re.week + 10:
			changed_cards[unavailable.id] = unavailable.done
			unavailable.done = true
	UIManager.current().refresh()
	await _frames()
	_fit("aviso de calendário indisponível")
	_check(_said("Não há card com vaga") and _action("Desafiar") == null, "Sem calendário, não oferece botão para gastar sorteio")
	for id: int in changed_cards:
		re.event(id).done = bool(changed_cards[id])
	UIManager.current().refresh()
	await _frames()
	var mine := re.fighter(int(pair.m))
	var opponent := re.fighter(int(pair.t))
	var date := Matchmaker.challenge_date(re,mine,opponent)
	if not _check(date != null, "A data original volta quando o card reabre"):
		return
	var chance := Matchmaker.challenge_chance(re,mine,opponent)
	var seeded := false
	for k in range(1,512):
		re.rng.seed = k
		var st := re.rng.state
		if re.rng.randf() < chance:
			re.rng.state = st
			seeded = true
			break
	if not _check(seeded, "Seed de aceite do desafio só na fixture") or not await _tap_prefix("Desafiar"):
		return
	var bid := mine.bout_id
	var bout := re.bout(bid)
	_check(bout != null and bout.event_id == date.id and date.bouts.count(bid) == 1,
		"O desafio legítimo marca o confronto uma vez no card que a tela mostrou")
	var resumed := await _save(re, 1)
	_check(resumed != null and resumed.bout(bid) != null and resumed.event(date.id).bouts.count(bid) == 1,
		"O compromisso da agenda continua único no disco")


func _booking_president(w: GameWorld) -> void:
	var ev: FightEvent = null
	for available: FightEvent in Org.upcoming_events(w):
		if available.week >= w.week + 4 and MatchIdeas.board(w,available,10).size() > 1:
			ev = available
			break
	if not _check(ev != null,"Confronto real numa noite da Presidente"):
		return
	await _start(w)
	var rng := w.rng.state
	UIManager.push("book", {"event":ev.id})
	await _frames()
	_fit("ideias de luta")
	var ideas: Array = UIManager.current().get("_ideas")
	_check(_on_poster(ideas[0]) and _said("Chance de aceitarem") and _visible("OFERECER A LUTA") and w.rng.state==rng, "A melhor ideia já abre montada no cartaz, com as condições, sem RNG")
	var label := "%s vs %s" % [ideas[1].a.display_name(), ideas[1].b.display_name()]
	if not await _tap(label):
		return
	_check(_on_poster(ideas[1]) and w.rng.state==rng, "Outra ideia reimprime o cartaz na mesma página")
	var eid := ev.id
	var re := await _save(w,1)
	if not _check(re != null, "Presidente: save voltou pela ação Continuar"):
		return
	UIManager.push("book", {"event":eid})
	await _frames()
	_check(_visible(label), "Mesma proposta e ordem reaparecem após Continue")
	# Oferecer até fechar: a recusa fica escrita na página, e uma bolsa maior abre a oferta de novo.
	var card := re.event(eid)
	var before := Org.event_bouts(re, card).size()
	for k in 40:
		if UIManager.current().screen_name != "book" or not await _tap("Oferecer a luta"):
			break
		re.bout_block.clear()
		if UIManager.current().screen_name == "book":
			UIManager.current().refresh()
			await _frames()
	_check(Org.event_bouts(re, card).size() == before + 1 and UIManager.current().screen_name != "book", "Luta aceita entra uma vez no card e volta para ele")
	UIManager.push("book", {"event":eid})
	await _frames()
	card.slots = card.bouts.size()
	UIManager.current().refresh()
	await _frames()
	_check(_said("Card cheio") and not _visible("OFERECER A LUTA"), "Card cheio não tem oferta")


func _on_poster(idea: Dictionary) -> bool:
	for p: FightPoster in UIManager.current().find_children("*", "FightPoster", true, false):
		if p.is_visible_in_tree() and p.a == idea.a and p.b == idea.b:
			return true
	return false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="): mode = arg.substr(7)
		if arg.begins_with("--fixture="): fixture = arg.substr(10)
	var tick := OS.get_user_data_dir()
	if not tick.contains("CagePulse-booking-aa6c04f2") or GameManager.any_save() or fixture.is_empty():
		push_error("Apenas arquivo de prova e perfil descartável.")
		get_tree().quit(1)
		return
	get_tree().root.size = Vector2i(320, 720)
	_check(get_tree().root.size == Vector2i(320, 720), "320×720 virtual")
	AppSettings.reduce_motion = true
	Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames()
	await UIManager.screens_ready()
	AppSettings.real_ufc = mode == "presidente"
	var saved = JSON.parse_string(FileAccess.get_file_as_string(fixture))
	if _check(saved is Dictionary, "Usou foto congelada do calendário de temporada"):
		var w := GameWorld.from_dict(saved)
		RealWorld.sync(w)
		if mode == "presidente":
			await _booking_president(w)
		else:
			await _booking_manager(w)
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames()
	main.queue_free()
	await _frames()
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("BOOKING UI %s: %d verificações, %d falhas" % [mode,checks,fails])
	get_tree().quit(1 if fails else 0)
