extends Node
## godot --headless res://tools/contract_talk_probe.tscn
const Market := preload("res://scripts/systems/athlete_market_read.gd")
var failed := false


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true
	else:
		print("ok ", label)


func _ready() -> void:
	AppSettings.real_ufc = true
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.WHITE, Color.BLACK, 25000000.0, 2027, "", "", true)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			await _preview(w, arg.substr(6))
	var f: Fighter
	for candidate: Fighter in w.fighters.values():
		if candidate.division == "F66" and w.age_of(candidate) < 33 and candidate.bout_id < 0 and not candidate.retired and not RealPhotos.eligible(candidate, w):
			f = candidate
			break
	if f == null:
		f = Fighter.new()
		f.id = w.new_id()
		f.first = "Helena"
		f.last = "Pires"
		f.birth_year = w.year() - 26
		w.fighters[f.id] = f
	if RealPhotos.eligible(f, w):
		get_tree().quit(1)
		return
	var img := Image.create(130, 160, false, Image.FORMAT_RGB8)
	img.fill(Color.CORAL)
	var err := RealPhotos.save_portrait(w, f, img, Rect2i(0, 0, 130, 130))
	var twin := Fighter.from_dict(f.to_dict().duplicate(true))
	twin.first += " II"
	_check(err == "" and RealPhotos.show_photo(twin, w) and Portraits.spec_of(w, f).has("photo"), "foto local persiste após salvar e renomear")
	twin.look["drawn_portrait"] = 1
	_check(not Portraits.spec_of(w, twin).has("photo"), "alternar para desenho")
	RealPhotos.remove(f)
	_check(not RealPhotos.has_photo(f, w), "remoção")
	f.vida.erase("ex")
	f.promo = {}
	f.league = {}
	f.sex = "f"
	f.division = "F66"
	f.natural_kg = 66
	f.record.w = 8
	f.record.l = 1
	f.streak = 4
	f.last_fight_week = w.week - 12
	f.bout_id = -1
	f.suspension = 0
	f.injury = {}
	f.retired = false
	f.team_id = -1
	w.followed = [f.id]
	f.promo.rv = w.week + 5
	var old := Market.snapshot(w)
	w.week += 1
	Market.notify_changes(w, old)
	_check(w.news.back().kind == "market_watch", "aviso de quatro semanas")
	_check(WeightPlan.talk_block(w, f, "F61") != "", "exclusividade")
	f.promo.clear()
	old = Market.snapshot(w)
	f.natural_kg = 80
	_check(WeightPlan.talk_block(w, f, "F61") != "", "corte perigoso recusado")
	f.natural_kg = 66
	WeightPlan.talk(w, f, "F61")
	_check(f.division == "F61" and not Promotions.on_roster(w, f), "pena feminina pode negociar no galo sem assinatura automática")
	w.event_counters["_ufc_slots_F61"] = 500
	Market.notify_changes(w, old)
	_check(Market.proposal_reason(w, f) == "" and "propor" in w.news.back().text, "abertura da contratação")
	Inbox.scan(w)
	_check(w.inbox.any(func(m): return m.get("t","") == "Atleta em observação"), "aviso na caixa")
	Promotions.recruit(w, f)
	_check(Portraits.spec_of(w, f).get("studio", false), "iluminação após contratação")

	var lower := w.fighter(int(w.champions["M70"]))
	var upper := w.fighter(int(w.champions["M77"]))
	for c: Fighter in [lower, upper]:
		c.bout_id = -1
		c.team_id = -1
		c.injury = {}
		c.suspension = 0
		c.rest_until = w.week
		c.last_fight_week = w.week - 12
	w.interim.clear()
	w.bouts.clear()
	w.events.clear()
	lower.natural_kg = 78
	lower.title_defenses = 1
	_check(Superfight.proposal(w, lower).reason != "", "uma defesa não basta")
	lower.title_defenses = 3
	var ev := FightEvent.new()
	ev.id = w.new_id()
	ev.tier = 2
	ev.week = w.week + 8
	w.events[ev.id] = ev
	var plan := Superfight.proposal(w, lower)
	_check(plan.reason == "", "superluta disponível " + str(plan.reason))
	if plan.reason == "":
		Superfight.accept(w, lower, plan.event.id, upper.id)
		var b := w.bout(lower.bout_id)
		_check(b != null and b.title and b.rounds == 5 and b.division == "M77" and w.champions["M70"] == lower.id, "superluta preserva o título de origem")
	get_tree().quit(1 if failed else 0)

func _preview(w: GameWorld, path: String) -> void:
	var window := get_window()
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var n := 0
	for athlete: Fighter in w.fighters.values():
		if athlete.retired or RealPhotos.eligible(athlete, w) or w.rank_of(athlete) == 0 or not Promotions.has_division(w, athlete.division):
			continue
		var copy := Fighter.from_dict(athlete.to_dict().duplicate(true))
		copy.promo = {"org":"ufc"}
		var view := FightKit.cutout(w, copy, 350, false, 1.12)
		view.position = Vector2(n * 350, 0)
		view.size = Vector2(350, 350)
		add_child(view)
		n += 1
		if n == 3:
			break
	print("Retratos pedidos ", n)
	for i in 600:
		await get_tree().create_timer(0.08).timeout
		if i > 12 and Portraits.pending() == 0:
			break
	await get_tree().create_timer(0.45).timeout
	print("Imagens pendentes ", Portraits.pending())
	await get_tree().create_timer(0.08).timeout
	_check(n == 3 and Portraits.pending() == 0 and get_viewport().get_texture().get_image().save_png(path) == OK, "prévia de retratos")
