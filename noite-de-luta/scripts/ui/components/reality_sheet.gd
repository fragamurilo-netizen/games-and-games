class_name RealitySheet
extends RefCounted
## As folhas do reality (Reality): a escolha dos técnicos, com um cartaz por dupla; a temporada no ar, com o placar dos
## times e quem segue na casa; e quem já venceu.


## A folha do momento do reality.
static func show(w: GameWorld, done: Callable) -> void:
	match Reality.state(w):
		"escolha":
			open(w, done)
		"casa", "final":
			_season(w)
		_:
			_past(w)


## Até três duplas. Tocar num cartaz e confirmar abre a temporada.
static func open(w: GameWorld, done: Callable) -> void:
	if Reality.state(w) != "escolha":
		return
	var s := Reality.season(w)
	var opts := Reality.available_options(w)
	if opts.is_empty():
		UIManager.toast(I18n.t("Sem dupla disponível agora. A liga vai tentar de novo no prazo final."))
		return
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Quem comanda a casa?"), "Section", true))
	v.add_child(UIKit.label(I18n.t("Os técnicos lutam entre si na noite da final. Escolha até %s.") % GameWorld.week_text(int(s["until"])), "", true))
	var wall := UIKit.hbox(10)
	for i in opts.size():
		var o: Array = opts[i]
		var ca := w.fighter(int(o[0]))
		var cb := w.fighter(int(o[1]))
		if ca == null or cb == null:
			continue
		var heat := Rivalry.heat(w, ca, cb)
		var p := FightPoster.of_pair(w, ca, cb, Matchmaker.division_short(String(o[2])), "", OrgLook.of(OrgLook.top_ident(w)), true)
		p.date = I18n.t("Vale cinturão") if w.rank_of(ca) == 0 or w.rank_of(cb) == 0 else (Rivalry.label(heat) if heat >= 20.0 else I18n.t("Nunca se bicaram"))
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.custom_minimum_size.y = 260
		wall.add_child(p.open(_ask.bind(w, i, opts, done), "%s vs %s" % [ca.display_name(), cb.display_name()]))
	v.add_child(wall)
	UIManager.show_modal(v, true)


static func _ask(w: GameWorld, i: int, opts: Array, done: Callable) -> void:
	var ca := w.fighter(int(opts[i][0]))
	var cb := w.fighter(int(opts[i][1]))
	UIManager.confirm(I18n.t("%s e %s no comando?") % [ca.short_name(), cb.short_name()], "", I18n.t("Abrir a casa"), func():
		Reality.choose(w, i, opts)
		UIManager.close_all_modals()
		GameManager.save_now()
		done.call()
		if Reality.state(w) == "casa":
			_season(w)
		else:
			UIManager.info(I18n.t("Dupla indisponível"), I18n.t("O elenco mudou. Confira as opções antes do fim do prazo.")))


## A temporada no ar: os técnicos no cartaz, o placar dos times e o próximo episódio; na final, a luta que decide.
static func _season(w: GameWorld) -> void:
	var s := Reality.season(w)
	var ca := w.fighter(int(s["c"][0]))
	var cb := w.fighter(int(s["c"][1]))
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	var p := FightPoster.of_pair(w, ca, cb, "%s %d" % [Reality.SHOW, int(s["n"])], Matchmaker.division_short(String(s["div"])), OrgLook.of(OrgLook.top_ident(w)))
	p.date = I18n.t("Placar %d a %d") % [int(s.score[0]), int(s.score[1])]
	p.custom_minimum_size.y = 430
	v.add_child(p)
	var fb := w.bout(int(s.get("fb", -1)))
	var ev := w.event(int(s.get("fin", -1)))
	if Reality.state(w) == "casa":
		p.place = I18n.t(Reality.round_name(int(s["round"])))
		var next := Reality.next_episode(w)
		if next != null:
			v.add_child(DuelSheet.facts([[I18n.t("Próximo episódio"), GameWorld.fight_date_text(next.week, false)]]))
		var rows := UIKit.vbox(0)
		for f: Fighter in Reality.alive(w):
			var side := int((s["team"] as Dictionary).get(str(f.id), 0))
			var r := PaperRow.of(w, f, _fighter.bind(f.id))
			r.under = I18n.t("Time de %s") % (ca if side == 0 else cb).short_name()
			r.side = f.record_text()
			rows.add_child(r)
		v.add_child(UIKit.label(I18n.t("Na casa"), "Section"))
		v.add_child(PaperSheet.of(rows))
	elif fb != null and ev != null:
		p.place = I18n.t("Final")
		v.add_child(UIKit.label(I18n.t("A final"), "Section"))
		v.add_child(HubKit.sized(FightPoster.of_bout(w, fb, ev)).open(func():
			UIManager.close_modal()
			UIManager.push("org_event", {"id": ev.id})))
	_winners(w, v)
	UIManager.show_modal(v, true)


static func _past(w: GameWorld) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(Reality.SHOW, "Section"))
	v.add_child(UIKit.label(I18n.t("Em fevereiro, duas estrelas treinam prospectos da mesma categoria. Quem vence a casa ganha contrato."), "", true))
	_winners(w, v)
	UIManager.show_modal(v, true)


static func _winners(w: GameWorld, v: VBoxContainer) -> void:
	var past: Array = w.reality.get("past", [])
	if past.is_empty():
		return
	v.add_child(UIKit.section_header(I18n.t("Quem já venceu")))
	var list := UIKit.vbox(0)
	for i in range(past.size() - 1, maxi(-1, past.size() - 6), -1):
		var one: Dictionary = past[i]
		list.add_child(ProgrammeLine.say(String(one["name"]), str(int(one["y"])), _fighter.bind(int(one["win"])), I18n.t("Time de %s") % String(one.get("wc", ""))))
	v.add_child(list)


static func _fighter(id: int) -> void:
	UIManager.close_modal()
	UIManager.push("fighter", {"id": id})
