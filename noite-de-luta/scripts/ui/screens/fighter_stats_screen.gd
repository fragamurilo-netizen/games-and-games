extends BaseScreen
## Fighter Stats (3.99). Sem parâmetros: a categoria inteira em ordem numa medida, para achar
## qualquer lutador. Com {id}: a página de números dele. Com {id, vs}: os dois frente a frente.

const Stats := preload("res://scripts/systems/fighter_stats.gd")
const Kit := preload("res://scripts/ui/components/stat_kit.gd")
const Wheel := preload("res://scripts/ui/components/stat_wheel.gd")
const ProgressiveRoster := preload("res://scripts/ui/components/progressive_roster.gd")
const TABS := [["geral", "Geral"], ["pe", "Em pé"], ["chao", "Chão"], ["lutas", "Lutas"]]
var _tab := "geral"
var _div := ""
var _metric := "slpm"
var _scope := "liga"


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Fighter Stats"
	_tab = String(p.get("tab", "geral"))
	_div = String(p.get("div", ""))


func refresh() -> void:
	var w := world()
	if w == null:
		return
	var c := reset()
	if not params.has("id"):
		_division(c, w)
		return
	var f := w.fighter(int(params["id"]))
	if f == null:
		c.add_child(UIKit.state_block("empty", "Este lutador não está mais no mundo"))
		return
	screen_subtitle = Matchmaker.division_short(f.division)
	UIManager.refresh_chrome()
	var other := w.fighter(int(params.get("vs", -1)))
	if f.is_pro() and other != null and other.is_pro():
		_versus(c, w, f, other)
	else:
		_page(c, w, f)


# --- A categoria --------------------------------------------------------------------------------

func _start_division(w: GameWorld) -> String:
	for f: Fighter in w.user_fighters():
		if f.is_pro():
			return f.division
	return String((DataDB.divisions()[0] as Dictionary)["id"])


func _division(c: VBoxContainer, w: GameWorld) -> void:
	if _div == "":
		_div = _start_division(w)
	screen_subtitle = Matchmaker.division_short(_div)
	UIManager.refresh_chrome()
	var filters := UIKit.hbox(UITokens.S1)
	filters.add_child(PickSheet.button(Matchmaker.division_short(_div), func():
		PickSheet.divisions("", _div, func(k: String):
			_div = k
			_top()), false, "Categoria"))
	filters.add_child(PickSheet.button(String((Stats.METRICS[_metric] as Array)[3]), _pick_metric, false, "Estatística"))
	c.add_child(filters)
	c.add_child(UIKit.segment([["liga", w.league_short()], ["mundo", "Mundo"]], _scope, func(k: String):
		_scope = k
		_top()))
	var rows := Stats.table(w, _div, [], _scope == "liga")
	var ids := Stats.order(rows, _metric)
	if ids.is_empty():
		c.add_child(UIKit.state_block("empty", "Ninguém com três lutas nesta categoria"))
		return
	c.add_child(UIKit.section(String((Stats.METRICS[_metric] as Array)[0])))
	var page := ProgressiveRoster.new()
	c.add_child(page)
	var list := UIKit.vbox(2)
	page.start(scroll(), list, ids.size(), func(box: Container, i: int):
		box.add_child(_leader(w, w.fighter(int(ids[i])), i + 1, float(rows[ids[i]][_metric]))), int(get_meta(&"scroll_y", 0)))


func _top() -> void:
	set_meta(&"scroll_y", 0)
	scroll_to_top()
	refresh()


func _pick_metric() -> void:
	var items: Array = []
	for key: String in Stats.METRICS:
		items.append([key, String((Stats.METRICS[key] as Array)[3])])
	PickSheet.open("Estatística", items, _metric, func(k: String):
		_metric = k
		_top())


func _leader(w: GameWorld, f: Fighter, pos: int, value: float) -> Control:
	var h := UIKit.hbox(UITokens.S2)
	var n := UIKit.colored(str(pos), UIColors.ACCENT if pos <= 3 else UIColors.MUTED, "Stat")
	n.custom_minimum_size.x = 58
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIKit.fit_font(n, 22)
	h.add_child(n)
	h.add_child(FightKit.cutout(w, f, 78, false, 1.12))
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nm := UIKit.label(f.display_name(), "Section")
	nm.uppercase = true
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UIKit.fit_font(nm, 19)
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(nm)
	var sub := UIKit.label("%s · %s" % [w.rank_text(f), f.record_text()], "Small")
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(sub)
	h.add_child(v)
	var val := UIKit.label(Stats.text(_metric, value), "Stat")
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(val)
	var row := UIKit.tap_row(h, UIManager.push.bind("fighter_stats", {"id": f.id}))
	row.find_child("Tap", true, false).accessibility_name = f.display_name()
	row.custom_minimum_size.y = 86
	return row


# --- Um lutador -----------------------------------------------------------------------------------

func _page(c: VBoxContainer, w: GameWorld, f: Fighter) -> void:
	c.add_child(_hero(w, f))
	if not f.is_pro():
		c.add_child(UIKit.state_block("empty", "Ainda não lutou como profissional"))
		return
	sections(TABS, _tab, func(k: String):
		_tab = k
		refresh())
	var league := Stats.in_league(w, f)
	var rows := Stats.table(w, f.division, [f], league)
	match _tab:
		"geral":
			_general(c, w, f, rows, league)
		"pe":
			_striking(c, f, rows)
		"chao":
			_grappling(c, f, rows)
		"lutas":
			_bouts(c, w, f)
	if _tab != "lutas":
		columnize(c, 2, 2)


func _hero(w: GameWorld, f: Fighter) -> Control:
	var side := 132 if UILayout.is_short() else 216
	return UIKit.ink_card(func(v: VBoxContainer):
		var panel: Control = v.get_parent()
		ArenaArt.mount(panel, ArenaArt.profile(w, f), 0.6)
		var h := UIKit.hbox(UITokens.S2)
		var text := UIKit.vbox(4)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var first := UIKit.colored(f.last if f.family_first else f.first, UIColors.ON_INK_MUTED, "Section")
		first.uppercase = true
		first.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		first.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		first.visible = not UILayout.is_short()
		text.add_child(first)
		var last := UIKit.colored(f.first if f.family_first else f.short_name(), UIColors.ON_INK, "Title")
		last.uppercase = true
		last.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		UIKit.fit_font(last, 24)
		text.add_child(last)
		var rank := UIKit.hbox(8)
		rank.add_child(UIKit.flag(f.nation, 30))
		rank.add_child(UIKit.colored(w.rank_text(f), UIColors.ON_INK, "H3"))
		text.add_child(rank)
		# Deitado, cartel e forma dividem a linha para os números aparecerem sem rolar.
		var tally: BoxContainer = UIKit.hbox(UITokens.S2) if UILayout.is_short() else UIKit.vbox(4)
		tally.add_child(UIKit.colored(f.record_text(), UIColors.ON_INK, "StatBig"))
		var form := UIKit.hbox(4)
		for res in AthleteKit.recent_results(w, f):
			form.add_child(AthleteKit.result_square(res, 28))
		tally.add_child(form)
		text.add_child(tally)
		h.add_child(text)
		var pic := FightKit.cutout(w, f, side, true)
		pic.bust = true
		pic.size_flags_vertical = Control.SIZE_SHRINK_END
		h.add_child(pic)
		v.add_child(h)
		if f.is_pro():
			var acts := UIKit.hbox(UITokens.S1)
			var buttons := [UIKit.button("Comparar", "PrimaryButton", _pick_rival.bind(w, f), "swap")]
			# Na carreira de atleta a rota "fighter" abre sempre o próprio jogador.
			if w.role != "atleta":
				buttons.append(UIKit.button("Ficha", "InkButton", UIManager.push.bind("fighter", {"id": f.id}), "user"))
			for b: Button in buttons:
				b.custom_minimum_size.y = UIKit.segment_height()
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				acts.add_child(b)
			v.add_child(acts)
	, UITokens.S2)


func _card(title: String, items: Array) -> Control:
	var card := UIKit.card("Card", UITokens.S3)
	if title != "":
		card.add_child(UIKit.label(title, "Section"))
	for it: Control in items:
		card.add_child(it)
	return UIKit.card_panel(card)


func _metrics(title: String, keys: Array, f: Fighter, rows: Dictionary) -> Control:
	return _card(title, keys.map(func(k: String) -> Control: return Kit.metric(k, f, rows)))


func _general(c: VBoxContainer, w: GameWorld, f: Fighter, rows: Dictionary, league: bool) -> void:
	c.add_child(_card("%s · %s" % [Matchmaker.division_short(f.division), w.league_short() if league else I18n.t("Mundo")], [Wheel.make(rows, [f.id], [UIColors.L_RED])]))
	var rec := f.record
	var ways: Array = []
	for side: Array in [["Vitórias", "w", UIColors.GREEN], ["Derrotas", "l", UIColors.RED]]:
		var total := int(rec[side[1]])
		if total <= 0:
			continue
		ways.append(UIKit.kicker("%s · %d" % [I18n.t(String(side[0])), total]))
		for m: Array in [["Nocaute", "ko_"], ["Finalização", "sub_"], ["Decisão", "dec_"]]:
			ways.append(AthleteKit.method_row(String(m[0]), int(rec[String(m[1]) + String(side[1])]), total, side[2]))
	if not ways.is_empty():
		c.add_child(_card("Como terminam as lutas", ways))
	c.add_child(_metrics("Carreira", Stats.CAREER, f, rows))


func _striking(c: VBoxContainer, f: Fighter, rows: Dictionary) -> void:
	var st := CareerStats.ensure(f)
	c.add_child(AthleteKit.accuracy_block("Precisão de golpes", float(rows[f.id].acc), "Conectados", int(st["sl"]), "Desferidos", int(st["sa"])))
	c.add_child(_metrics("", Stats.STRIKING.filter(func(k: String) -> bool: return k != "acc"), f, rows))
	c.add_child(_card("Golpes certos por alvo", [AthleteKit.TargetFigure.make(CareerStats.targets(f))]))


func _grappling(c: VBoxContainer, f: Fighter, rows: Dictionary) -> void:
	var st := CareerStats.ensure(f)
	c.add_child(AthleteKit.accuracy_block("Precisão de quedas", float(rows[f.id].tdacc), "Aplicadas", int(st["td"]), "Tentadas", int(st["ta"])))
	c.add_child(_metrics("", Stats.GRAPPLING.filter(func(k: String) -> bool: return k != "tdacc"), f, rows))


## Luta a luta, da mais nova para a mais velha. Onde há súmula, os golpes dos dois numa barra.
func _bouts(c: VBoxContainer, w: GameWorld, f: Fighter) -> void:
	var list: Array = PastFights.of(w, f) + f.history
	list.reverse()
	if list.is_empty():
		c.add_child(UIKit.state_block("empty", "Sem lutas no histórico"))
		return
	var page := ProgressiveRoster.new()
	c.add_child(page)
	page.start(scroll(), UIKit.vbox(2), list.size(), func(box: Container, i: int): box.add_child(_bout(w, f, list[i])), int(get_meta(&"scroll_y", 0)))


func _bout(w: GameWorld, f: Fighter, hst: Dictionary) -> Control:
	var v := UIKit.vbox(6)
	var top := UIKit.hbox(UITokens.S2)
	top.add_child(AthleteKit.result_square(String(hst.get("res", "")), 34))
	var names := UIKit.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var who := UIKit.label(String(hst.get("opp_name", "")), "H3")
	who.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	names.add_child(who)
	names.add_child(UIKit.label(AthleteKit.rtm_line(hst), "Small", true))
	top.add_child(names)
	v.add_child(top)
	var st: Array = hst.get("st", [])
	if st.size() >= 8:
		v.add_child(UIKit.versus_row("Golpes certos", str(int(st[0])), str(int(st[7])), float(st[0]), float(st[7])))
		var line := CareerStats.bout_line(hst)
		if float(st[6]) >= 1.0:
			line += " · " + I18n.t("%s de controle") % Fmt.elapsed(float(st[6]))
		v.add_child(UIKit.label(line, "Caps", true))
	var foe := w.fighter(int(hst.get("opp", -1)))
	if foe == null:
		var p := PanelContainer.new()
		p.theme_type_variation = "RowPanel"
		p.add_child(v)
		return p
	var row := UIKit.tap_row(v, UIManager.push.bind("fighter_stats", {"id": f.id, "vs": foe.id}))
	row.find_child("Tap", true, false).accessibility_name = foe.display_name()
	return row


# --- Frente a frente --------------------------------------------------------------------------------

func _pick_rival(w: GameWorld, f: Fighter) -> void:
	if UIManager.has_modal():
		return
	var items: Array = Stats.rivals(w, f).map(func(o: Fighter) -> Array: return [str(o.id), o.short_name(), w.rank_text(o)])
	if items.is_empty():
		UIManager.toast(I18n.t("Ninguém para comparar nesta categoria."))
		return
	PickSheet.open("Comparar com", items, str(params.get("vs", "")), func(k: String):
		params["vs"] = int(k)
		_top())


func _versus(c: VBoxContainer, w: GameWorld, a: Fighter, b: Fighter) -> void:
	c.add_child(FightKit.faceoff(w, a, b, 170 if UILayout.is_short() else 230, true, false))
	var acts := UIKit.hbox(UITokens.S1)
	for it: Button in [UIKit.button("Trocar adversário", "GhostButton", _pick_rival.bind(w, a), "swap"),
			UIKit.button(I18n.t("Só %s") % a.short_name(), "GhostButton", func():
				params.erase("vs")
				_top(), "user")]:
		it.custom_minimum_size.y = UIKit.segment_height()
		it.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		it.clip_text = true
		it.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		acts.add_child(it)
	c.add_child(acts)
	# Cada um na régua da própria categoria: o hexágono de um mosca e o de um pesado valem o mesmo.
	# Os dois na liga: a régua é a liga. Um de fora: os dois são medidos contra o mundo.
	var league := Stats.in_league(w, a) and Stats.in_league(w, b)
	var rows := Stats.table(w, a.division, [a], league)
	var away := rows if rows.has(b.id) else Stats.table(w, b.division, [b], league)
	var wheel: Control = Wheel.make(rows, [a.id], [UIColors.CORNER_RED, UIColors.CORNER_BLUE])
	wheel.shares.append(Stats.WHEEL.map(func(it: Array) -> float: return float(Stats.standing(away, b.id, String(it[0])).share)))
	c.add_child(_card("", [wheel]))
	for part: Array in [["Em pé", Stats.STRIKING], ["Chão", Stats.GRAPPLING], ["Carreira", Stats.CAREER]]:
		c.add_child(_card(String(part[0]), (part[1] as Array).map(func(k: String) -> Control:
			return Kit.duel(k, float(rows[a.id][k]), float(away[b.id][k])))))
	columnize(c, 2, 2)
