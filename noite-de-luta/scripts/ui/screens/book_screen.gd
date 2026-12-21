extends BaseScreen
## Marcar uma luta numa noite da liga (presidente). Abre nas "Ideias de luta" (3.20.0): as
## duplas que o matchmaker acha que o público quer nesta noite (`MatchIdeas.board`), cada uma
## com os dois frente a frente, o porquê em etiquetas, o hype, a balança de chances e o aceite.
## "Por categoria" é o caminho à mão: o corner vermelho (do campeão para baixo, com o momento de
## cada um), depois o adversário (ordenado pela nota de casamento) e por fim a oferta: cinturão,
## luta principal e bolsa.

var _div := ""
var _a := -1
var _all := false
var _mode := "ideias"
var _idiv := ""
const Sections := preload("res://scripts/ui/screens/sections_screen.gd")
const Fields := preload("res://scripts/ui/components/editor_ui.gd")
var _focus := "best"
var _scope := "all"
var _query := ""


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	_a = int(p.get("a", -1))
	_div = String(p.get("div", ""))
	if _div != "" or _a >= 0:
		_mode = "categoria"


func refresh() -> void:
	var w := world()
	var ev := w.event(int(params["event"]))
	var c := reset()
	if ev == null:
		c.add_child(UIKit.state_block("empty", "Evento não encontrado"))
		return
	screen_title = "Marcar luta  ·  %d/%d" % [Org.event_bouts(w, ev).size(), ev.slots]
	screen_subtitle = "%s · %s" % [RealOrgs.title_of(w, ev), GameWorld.fight_date_text(ev.week)]
	UIManager.refresh_chrome()
	var fa := w.fighter(_a)
	if fa != null and _div == "":
		_div = fa.division
	if _div == "":
		_div = String((DataDB.divisions()[3] as Dictionary)["id"])
	if fa == null:
		c.add_child(UIKit.segment([["ideias", "Ideias de luta"], ["categoria", "Por categoria"]], _mode, func(k: String):
			_mode = k
			refresh()))
		if _mode == "ideias":
			_ideas(w, ev, c)
		else:
			_pick_first(w, ev, c)
	else:
		_pick_second(w, ev, fa, c)
	hide_footer()
	TutorialKit.tip(self, "book")


func _div_tabs(c: VBoxContainer) -> void:
	var items: Array = []
	for d: Dictionary in Promotions.divisions(world()):
		items.append([String(d["id"]), Matchmaker.division_short(String(d["id"]))])
	c.add_child(UIKit.scroll_tabs(items, _div, func(k: String):
		_div = k
		_a = -1
		refresh()))


## As lutas que o público quer nesta noite, da melhor para a pior (sem repetir lutador).
func _ideas(w: GameWorld, ev: FightEvent, c: VBoxContainer) -> void:
	var items: Array = [["", "Todas"]]
	for d: Dictionary in Promotions.divisions(w):
		items.append([String(d["id"]), Matchmaker.division_short(String(d["id"]))])
	c.add_child(UIKit.scroll_tabs(items, _idiv, func(k: String):
		_idiv = k
		refresh()))
	if Org.event_bouts(w, ev).size() >= ev.slots:
		c.add_child(UIKit.state_block("empty", "Card cheio", "Tire uma luta do card para abrir vaga."))
		return
	var filters := [["best","Destaques"], ["balanced","Equilíbrio"], ["fresh","Inéditas"], ["hot","Embalados"],
		["idle","Sem lutar"], ["young","Promessas"], ["local","Da casa"], ["ranked","Top 15"], ["follow","Seguindo"]]
	c.add_child(UIKit.scroll_tabs(filters, _focus, func(k: String):
		_focus = k
		refresh()))
	var lst := MatchIdeas.board(w, ev, 10 if _idiv == "" else 8, _idiv, true, false, _focus)
	if lst.is_empty() and (_idiv != "" or _focus != "best"):
		c.add_child(UIKit.state_block("empty", "Nenhuma dupla disponível", "", "Limpar filtros", func():
			_focus = "best"
			_idiv = ""
			refresh()))
		return
	if lst.is_empty():
		c.add_child(UIKit.state_block("empty", "Ninguém disponível para essa data", "Quem tem luta marcada, está machucado ou descansando não entra. Tente outra noite."))
		return
	var n := 0
	for idea: Dictionary in lst:
		n += 1
		var fa: Fighter = idea["a"]
		var fb: Fighter = idea["b"]
		var title := bool(idea["rate"]["title"])
		var acc := _chance(w, ev, fa, fb, title, 1.0)
		var aid := fa.id
		var bid := fb.id
		c.add_child(MatchKit.idea_card(w, idea, acc, func(): _offer_sheet(w, ev, w.fighter(aid), w.fighter(bid)), n))


func _filter_box(c: VBoxContainer, fill: Callable) -> void:
	var filters := [["all","Todos"], ["ready","Disponíveis"], ["ranked","Top 15"], ["idle","Sem lutar"],
		["hot","Embalados"], ["young","Promessas"], ["local","Da casa"], ["follow","Seguindo"]]
	c.add_child(UIKit.scroll_tabs(filters, _scope, func(k: String):
		_scope = k
		refresh()))
	var rows := UIKit.vbox(UITokens.S1)
	var update := func(q: String):
		_query = q
		UIKit.clear(rows)
		fill.call(rows)
		if rows.get_child_count() == 0:
			rows.add_child(UIKit.state_block("empty", "Nenhum lutador encontrado", "", "Limpar filtros", _clear_filters))
	c.add_child(Fields.search("Nome, apelido ou país", _query, update, func(): pass))
	c.add_child(rows)
	update.call(_query)


func _clear_filters() -> void:
	_query = ""
	_scope = "all"
	refresh()


func _matches(w: GameWorld, ev: FightEvent, f: Fighter, why: String) -> bool:
	if _scope != "all" and (why != "" or not MatchIdeas.fits(w, ev, f, _scope)):
		return false
	if _query.strip_edges() == "":
		return true
	var terms := Sections.search_key(" ".join([f.display_name(), f.nickname, f.nation, DataDB.nation_name(f.nation)]))
	for word: String in Sections.search_key(_query).split(" ", false):
		if word not in terms:
			return false
	return true


## Passo 1: quem entra no card (os da liga na categoria, o campeão primeiro).
func _pick_first(w: GameWorld, ev: FightEvent, c: VBoxContainer) -> void:
	_div_tabs(c)
	var champ_id := int(w.champions.get(_div, -1))
	var tb := Org.title_booked(w, _div)
	if tb != null:
		c.add_child(UIKit.colored("Já há luta pelo cinturão marcada nesta categoria (%s)." % w.event(tb.event_id).name, UIColors.GOLD, "Small", true))
	elif champ_id < 0:
		c.add_child(UIKit.colored("Cinturão vago: marque dois do top 10 valendo o título.", UIColors.GOLD, "Small", true))
	else:
		var it := Titles.interim_of(w, _div)
		var out := Titles.champion_out(w, _div)
		if it != null:
			c.add_child(UIKit.colored("%s é o campeão interino: a próxima disputa de cinturão é a unificação contra o campeão." % it.display_name(), UIColors.GOLD, "Small", true))
		elif out != "":
			c.add_child(UIKit.colored("%s. Dá para marcar uma disputa de cinturão interino entre dois dos oito primeiros." % (out.substr(0, 1).to_upper() + out.substr(1)), UIColors.GOLD, "Small", true))
	_filter_box(c, _first_rows.bind(w, ev))


func _first_rows(c: VBoxContainer, w: GameWorld, ev: FightEvent) -> void:
	var roster := Org.roster(w, _div)
	if _scope == "idle":
		roster.sort_custom(func(a: Fighter, b: Fighter): return a.last_fight_week < b.last_fight_week)
	for f: Fighter in roster:
		var why := _status(w, ev, f)
		if not _matches(w, ev, f, why):
			continue
		var col := UIColors.RED if why != "" else Color(0, 0, 0, 0)
		var fid := f.id
		var mo := MatchIdeas.moment(w, f) if why == "" else ["", Color(0, 0, 0, 0)]
		if _scope == "idle":
			mo = ["%d semanas sem lutar" % (w.week - f.last_fight_week), UIColors.ORANGE]
		var row := FightKit.fighter_row(w, f, func():
			if why != "":
				UIManager.toast(why, UIColors.RED)
				return
			_a = fid
			_all = false
			_clear_filters(), why if why != "" else "%s · %s" % [f.record_text(), _last(w, f)], col, "", null, String(mo[0]), mo[1])
		FightKit.link_portraits(row, [f])
		var tap := row.find_child("Tap", true, false) as Button
		if tap != null:
			tap.accessibility_name = f.display_name()
			tap.accessibility_description = why if not why.is_empty() else "Escolher o primeiro atleta"
		if why != "":
			row.modulate.a = 0.6
		c.add_child(row)


## Passo 2: o adversário.
func _pick_second(w: GameWorld, ev: FightEvent, fa: Fighter, c: VBoxContainer) -> void:
	c.add_child(UIKit.section_header("Corner vermelho", "Trocar", func():
		_a = -1
		_clear_filters()))
	c.add_child(FightKit.fighter_row(w, fa, func(): UIManager.push("fighter", {"id": fa.id}), "%s · %s" % [fa.record_text(), _last(w, fa)]))
	c.add_child(UIKit.section_header("Adversários sugeridos" if not _all else "Todos da categoria", "Ver todos" if not _all else "Só sugestões", func():
		_all = not _all
		_clear_filters()))
	_filter_box(c, _second_rows.bind(w, ev, fa))


func _second_rows(c: VBoxContainer, w: GameWorld, ev: FightEvent, fa: Fighter) -> void:
	var lst: Array
	if _all:
		lst = Org.roster(w, fa.division).filter(func(o: Fighter) -> bool: return o.id != fa.id)
	else:
		lst = Org.suggestions(w, ev, fa, 10 if _scope == "all" and _query.strip_edges() == "" else w.fighters.size())
	if _scope == "idle":
		lst.sort_custom(func(a: Fighter, b: Fighter): return a.last_fight_week < b.last_fight_week)
	for o: Fighter in lst:
		var why := Org.selection_reason(w, ev, fa, o)
		if not _matches(w, ev, o, why):
			continue
		var line := why
		var col := UIColors.RED
		var tag := ""
		var tag_col := Color(0, 0, 0, 0)
		if why == "":
			var r := MatchIdeas.rate(w, ev, fa, o)
			var title := bool(r["title"])
			var p := _chance(w, ev, fa, o, title, 1.0)
			line = "%s · aceite %s · hype %d" % [o.record_text(), Signing.chance_label(p).to_lower(), int(round(float(r["hype"])))]
			col = Color(0, 0, 0, 0)
			var tl: Array = r["tags"]
			# Contra o campeão todas valem o cinturão: mostra o que diferencia a luta.
			var ti := 1 if tl.size() > 1 and String(tl[0][1]) == MatchIdeas.BELT and bool(r["title"]) else 0
			if not tl.is_empty():
				tag = String(tl[ti][0])
				tag_col = MatchIdeas.tag_color(String(tl[ti][1]))
		if why == "" and _scope == "idle":
			tag = "%d semanas sem lutar" % (w.week - o.last_fight_week)
			tag_col = UIColors.ORANGE
		var oid := o.id
		var row := FightKit.fighter_row(w, o, func():
			if why != "":
				UIManager.toast(why, UIColors.RED)
				return
			_offer_sheet(w, ev, fa, w.fighter(oid)), line, col, "", null, tag, tag_col)
		FightKit.link_portraits(row, [o])
		var tap := row.find_child("Tap", true, false) as Button
		if tap != null:
			tap.accessibility_name = o.display_name()
			tap.accessibility_description = line
		if why != "":
			row.modulate.a = 0.6
		c.add_child(row)


static func _chance(w: GameWorld, ev: FightEvent, fa: Fighter, fb: Fighter, title: bool, mult: float) -> float:
	return float(Org.acceptance(w, ev, fa, fb, title, mult)[0]) * float(Org.acceptance(w, ev, fb, fa, title, mult)[0])


func _status(w: GameWorld, ev: FightEvent, f: Fighter) -> String:
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada":
		var e2 := w.event(b.event_id)
		return "Luta marcada na %s" % (e2.name if e2 != null else "outra noite")
	if not f.injury.is_empty():
		return "Machucado (%s)" % String(f.injury.get("name", "lesão")).to_lower()
	if f.suspension > ev.week - w.week:
		return "Suspenso pelo médico"
	if not Matchmaker.ready_to_book(w, f, ev.week - w.week):
		return "Descansando até depois dessa data"
	return ""


func _last(w: GameWorld, f: Fighter) -> String:
	var h := PastFights.last(w, f)
	if h.is_empty():
		return "sem luta na liga ainda"
	var tpl: String = {"V": "venceu %s", "D": "perdeu %s", "E": "empatou %s"}.get(String(h.get("res", "")), "%s")
	return tpl % w.weeks_from_now(int(h.get("week", w.week)))


## A oferta: cinturão ou interino (quando pode), luta principal e a bolsa, com o hype que a
## luta traz para a noite, o lugar dela no card e a chance de aceite.
func _offer_sheet(w: GameWorld, ev: FightEvent, fa: Fighter, fb: Fighter) -> void:
	var basic := Org.selection_reason(w, ev, fa, fb)
	if not basic.is_empty():
		UIManager.toast(basic, UIColors.RED)
		return
	var can_title := Org.title_reason(w, fa, fb) == ""
	var can_interim := not can_title and Titles.interim_reason(w, fa, fb) == ""
	var belt_at_top := Calendar.ufc_calendar(w) and Card.has_belt(w, ev)
	var state := {"title": can_title and (w.rank_of(fa) == 0 or w.rank_of(fb) == 0 or int(w.champions.get(fa.division, -1)) < 0),
		"interim": can_interim, "main": not belt_at_top and not Org.has_main(w, ev), "mult": 1.0}
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(FightKit.faceoff(w, fa, fb, 84))
	if Matchmaker.teammates(fa, fb):
		v.add_child(UIKit.label(I18n.t("Mesma academia · camps separados. Prefira 8 semanas de preparo."), "Small", true))
	v.add_child(UIKit.kv(Matchmaker.division_title(fa.division), "%s  ×  %s" % [w.rank_text(fa), w.rank_text(fb)]))
	var rate := MatchIdeas.rate(w, ev, fa, fb)
	v.add_child(UIKit.label("Estimativa esportiva pelo rating · não é o resultado", "Small", true))
	v.add_child(MatchKit.odds_bar(float(rate["p"])))
	v.add_child(MatchKit.tags(rate, 4))
	var heat := UIKit.vbox(0)
	v.add_child(heat)
	var opts := UIKit.vbox(UITokens.S1)
	v.add_child(opts)
	var info := UIKit.vbox(4)
	v.add_child(info)
	var update := func() -> void:
		UIKit.clear(heat)
		UIKit.clear(info)
		var mult: float = state["mult"]
		var belt := bool(state["title"]) or bool(state["interim"])
		var why := _selection_block(w, ev, fa, fb, state)
		var send: Button = state.get("send")
		if is_instance_valid(send):
			send.disabled = not why.is_empty()
		if not why.is_empty():
			info.add_child(UIKit.colored(why, UIColors.ORANGE, "Small", true))
		else:
			info.add_child(UIKit.label("Disponíveis nesta data · " + Fmt.plural(maxi(0, ev.week - w.week), "semana de preparação", "semanas de preparação"), "Small", true))
		heat.add_child(EventKit.thermometer(Hype.pair(w, fa, fb, bool(state["title"]), bool(state["interim"]), ev.nation), "Hype da luta", "", false, 4))
		var slot := "principal" if belt or bool(state["main"]) else Card.slot_guess(w, ev, fa, fb, false)
		if slot == "principal" and not belt and not bool(state["main"]):
			slot = "co"
		var label := Card.slot_name(slot)
		if belt_at_top and belt:
			label = "Card principal · 5 rounds"
		info.add_child(UIKit.kv("Lugar no card", label))
		for f: Fighter in [fa, fb]:
			var p := Org.table_purse(w, f, bool(state["title"]))
			var k := mult * (Titles.PURSE_K if bool(state["interim"]) else 1.0)
			info.add_child(UIKit.kv("Bolsa de %s" % f.short_name(), "%s + %s" % [Fmt.money(snappedf(float(p["show"]) * k, 500.0)), Fmt.money(snappedf(float(p["win"]) * k, 500.0))]))
		var ch := _chance(w, ev, fa, fb, belt, mult)
		info.add_child(UIKit.kv("Chance de as equipes aceitarem", Signing.chance_label(ch), UIColors.GREEN if ch >= 0.5 else UIColors.ORANGE))
	if can_title:
		var unify := Titles.interim_of(w, fa.division) != null and int(w.champions.get(fa.division, -1)) >= 0
		var tb := CheckButton.new()
		tb.text = "Unificação do cinturão (5 rounds)" if unify else "Valendo o cinturão (5 rounds)"
		tb.button_pressed = bool(state["title"])
		tb.disabled = Matchmaker.teammates(fa, fb)
		tb.custom_minimum_size.y = UITokens.H_BUTTON_SM
		tb.toggled.connect(func(on: bool):
			state["title"] = on
			update.call())
		opts.add_child(tb)
	elif can_interim:
		var ib := CheckButton.new()
		ib.text = "Valendo o cinturão interino (5 rounds)"
		ib.button_pressed = true
		ib.disabled = Matchmaker.teammates(fa, fb)
		ib.custom_minimum_size.y = UITokens.H_BUTTON_SM
		ib.toggled.connect(func(on: bool):
			state["interim"] = on
			update.call())
		opts.add_child(ib)
		var out := Titles.champion_out(w, fa.division)
		opts.add_child(UIKit.label("%s. O vencedor fica com o interino e enfrenta o campeão na volta." % (out.substr(0, 1).to_upper() + out.substr(1)), "Small", true))
	# 3.31: o presidente do UFC pode pôr o cinturão BMF em jogo (Bmf.reason).
	state["bmf"] = false
	if not bool(state["title"]) and not can_interim and Bmf.reason(w, fa, fb) == "":
		var bb := CheckButton.new()
		bb.text = "Valendo o cinturão BMF (5 rounds)"
		bb.custom_minimum_size.y = UITokens.H_BUTTON_SM
		bb.toggled.connect(func(on: bool):
			state["bmf"] = on
			update.call())
		opts.add_child(bb)
	var mb := CheckButton.new()
	mb.text = "Luta principal da noite"
	mb.button_pressed = bool(state["main"])
	mb.custom_minimum_size.y = UITokens.H_BUTTON_SM
	mb.toggled.connect(func(on: bool):
		state["main"] = on
		update.call())
	if belt_at_top:
		mb.free()
	else:
		opts.add_child(mb)
	var items: Array = []
	for i in Org.PURSE_STEPS.size():
		items.append([str(i), Org.PURSE_NAMES[i]])
	opts.add_child(UIKit.label("Bolsa oferecida", "Caps"))
	opts.add_child(UIKit.segment(items, "0", func(k: String):
		state["mult"] = Org.PURSE_STEPS[int(k)]
		update.call()))
	var go := UIKit.button("Oferecer a luta", "PrimaryButton", func():
		var why := _selection_block(w, ev, fa, fb, state)
		if not why.is_empty():
			update.call()
			return
		var r := Org.offer_bout(w, ev, fa, fb, bool(state["title"]), bool(state["main"]), float(state["mult"]), bool(state["interim"]) and not bool(state["title"]))
		UIManager.close_modal()
		GameManager.save_now()
		if bool(r["ok"]):
			if bool(state["bmf"]) and not bool(state["title"]) and w.bout(int(r.get("bout", -1))) != null:
				Bmf.mark(w, w.bout(int(r["bout"])))
			Sfx.play("sign", -4.0)
			UIManager.toast(String(r["text"]), UIColors.GREEN)
			UIManager.back()
		else:
			UIManager.toast(String(r["text"]), UIColors.RED)
			refresh())
	state["send"] = go
	v.add_child(go)
	update.call()
	UIManager.show_modal(v, true)


static func _selection_block(w: GameWorld, ev: FightEvent, fa: Fighter, fb: Fighter, state: Dictionary) -> String:
	var main_belt := bool(state["title"])
	var interim := bool(state["interim"]) and not main_belt
	var why := Org.offer_block(w, ev, fa, fb, main_belt, bool(state["main"]), float(state["mult"]), interim)
	if not why.is_empty():
		return why
	if bool(state.get("bmf", false)) and not main_belt and not interim:
		return Bmf.reason(w, fa, fb)
	return ""
