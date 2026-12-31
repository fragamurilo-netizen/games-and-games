extends BaseScreen
## Central de resultados: todas as noites de uma semana, da liga ao circuito regional, com o
## resultado de cada luta. É como o fã acompanha quem está subindo antes de chegar à elite.

static var _studio_runtime: GDScript
const Report := preload("res://scripts/systems/post_fight_report.gd")
const BoutMovement := preload("res://scripts/ui/components/bout_movement_badge.gd")
var _wk := -1


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Resultados"


func refresh() -> void:
	var w := world()
	if w == null:
		return
	if _wk < 0:
		_wk = w.week - 1
		# Presidente na semana da noite, depois de fechar: mostra a semana atual.
		for e: FightEvent in Calendar.events_in_week(w, w.week):
			if e.done or e.closed or Org.event_bouts(w, e).any(func(b: Bout) -> bool: return b.status == "feita"):
				_wk = w.week
	screen_subtitle = "Semana de " + GameWorld.week_short(_wk)
	UIManager.refresh_chrome()
	var c := reset()
	var items: Array = []
	for i in range(4):
		var k := w.week - i
		items.append([str(k), "Esta" if i == 0 else ("Passada" if i == 1 else "Há %d" % i)])
	c.add_child(UIKit.segment(items, str(_wk), func(k: String):
		_wk = int(k)
		refresh()))
	c.add_child(UIKit.menu_group([UIKit.menu_row("play", "CagePulse TV", "Os melhores momentos da semana", func(): UIManager.push("highlights"))]))
	var evs := Calendar.events_in_week(w, _wk)
	# Uma fila para a semana inteira (não uma por evento). Monta primeiro o que cabe
	# na tela; retornar rolado reconstrói tudo antes de restaurar a posição.
	var lines: Array = []
	for ev: FightEvent in evs:
		var done := Org.event_bouts(w, ev).filter(func(b: Bout) -> bool: return b.status == "feita")
		if done.is_empty():
			continue
		var scope_: Dictionary = _studio().scope(Promotions.identity(w, ev))
		lines.append([ev, null, scope_])
		done.reverse()
		for bout: Bout in done:
			lines.append([ev, bout, scope_])
	if lines.is_empty():
		_studio().state(c, _studio().scope(), "empty", I18n.t("Sem lutas nessa semana"), I18n.t("Os resultados aparecem depois do sábado."))
		return
	var feed := UIKit.vbox(UITokens.S2)
	c.add_child(feed)
	var first := lines.size() if int(get_meta(&"scroll_y", 0)) > 200 else 6
	UIKit.fill_rows(feed, lines.size(), func(i: int) -> Control:
		var line: Array = lines[i]
		var ev: FightEvent = line[0]
		var bout: Bout = line[1]
		var scope_: Dictionary = line[2]
		if bout != null:
			return _bulletin(w, bout, scope_)
		var tier := w.league_name() if ev.tier == 2 else Rankings.tier_name(ev.tier)
		return UIKit.section_header("%s · %s" % [RealOrgs.title_of(w, ev), tier], "Card", UIManager.push.bind("event", {"id":ev.id})), first, 5)


## Uma ficha por corner: em decisão B, empate ou luta anulada nenhum toque é
## desviado para A. Os resultados históricos vêm do combate, nunca do ranking atual.
static func _winner(b: Bout) -> int:
	if Report.voided(b):
		return -1
	var id := int(b.result.get("winner_id", -1))
	return id if id >= 0 and b.has(id) else -1


## 3.36: cada luta num cartão de confronto, como o card do evento: o corner vermelho à esquerda e o
## azul à direita, cada um com o rosto, o ranking, o nome em duas linhas e o cartel; no meio, o
## método grande e o round. Ambos têm movimento do ranking somente quando a luta guardou os
## snapshots; o perdedor tem só a foto atenuada. Replay segue como link pequeno no pé.
func _bulletin(w: GameWorld, b: Bout, _s: Dictionary) -> Control:
	var title := b.title
	var build := func(body: VBoxContainer) -> void: _versus(w, b, body)
	var panel: PanelContainer
	if title:
		panel = UIKit.ink_card(build, 8)
		ArenaArt.mount(panel, ArenaArt.Scene.TITLE, 0.42)
	else:
		var card := UIKit.card("Card", 8)
		build.call(card)
		panel = UIKit.card_panel(card)
	panel.set_meta(&"studio_bout", b.id)
	return panel


func _versus(w: GameWorld, b: Bout, body: VBoxContainer) -> void:
	var meta: Array[String] = []
	if b.title: meta.append(I18n.t("Cinturão"))
	elif b.main_event: meta.append(I18n.t("Luta principal"))
	meta.append(Matchmaker.division_short(b.division))
	meta.append(I18n.t("%d rounds") % b.rounds)
	var rematch := EventKit.rematch_text(w, b)
	if rematch != "": meta.append(rematch)
	if not (b.weigh.get("missed", []) as Array).is_empty(): meta.append(I18n.t("Peso combinado"))
	var tag := EventKit.bout_tag(w, b)
	if String(tag[0]) != "" and not b.title: meta.append(String(tag[0]))
	var head := UIKit.label(" · ".join(meta).to_upper(), "Caps", true)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if b.title:
		head.add_theme_color_override(&"font_color", ChampBelt.GOLD)
	body.add_child(head)
	var winner := _winner(b)
	var method := String(b.result.get("method", ""))
	var row := UIKit.hbox(6)
	row.add_child(_corner(w, b, 0, winner, false))
	# O miolo: o método em letra grande e o round com o tempo embaixo.
	var mid := UIKit.vbox(-2)
	mid.custom_minimum_size = Vector2(78, 0)
	mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var big := UIKit.label(_method_short(b, method, winner), "H2")
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.add_theme_color_override(&"font_color", UIColors.L_RED if winner >= 0 else UIColors.MUTED)
	mid.add_child(big)
	var rd := int(b.result.get("round", b.rounds))
	var tm := float(b.result.get("time", 300.0))
	if Bout.full_time(b.result): rd = b.rounds; tm = 300.0
	var when := UIKit.label("R%d · %s" % [rd, Fmt.elapsed(tm)], "Caps")
	when.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(when)
	row.add_child(mid)
	row.add_child(_corner(w, b, 1, winner, true))
	body.add_child(row)
	# O pé: como acabou, os juízes e o replay.
	var detail := AthleteKit.method_text(String(b.result.get("detail", "")), method)
	if Report.voided(b): detail = FightKit.method_line(b.result) if method == "SR" else I18n.t("Sem resultado")
	elif winner < 0: detail = I18n.t("Empate")
	var foot := UIKit.hbox(8)
	var fv := UIKit.vbox(0)
	fv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var dl := UIKit.label(detail, "Small", true)
	fv.add_child(dl)
	if method == "DEC" or b.result.has("ballots") or (winner < 0 and not (b.result.get("cards", []) as Array).is_empty()):
		var jl := UIKit.label(I18n.t("Juízes: %s") % FightKit.cards_text(b), "Small", true)
		jl.add_theme_color_override(&"font_color", UIColors.MUTED)
		fv.add_child(jl)
	foot.add_child(fv)
	if not b.reel.is_empty():
		var tv := Button.new()
		tv.theme_type_variation = "TextButton"
		tv.text = I18n.t("Replay")
		tv.icon = UIKit.icon("play")
		tv.focus_mode = Control.FOCUS_ALL
		tv.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		# 4.34: a medição de toque achou este botão com 42 px; o mínimo do jogo é 44.
		tv.custom_minimum_size.y = 44
		tv.accessibility_name = I18n.t("CagePulse TV")
		tv.pressed.connect(func():
			Sfx.click()
			UIManager.push("replay", {"bout": b.id}))
		foot.add_child(tv)
	body.add_child(foot)


## O método numa palavra de placar.
static func _method_short(b: Bout, method: String, winner: int) -> String:
	if Report.voided(b):
		return "NC"
	if winner < 0:
		return I18n.t("EMPATE")
	match method:
		"KO", "TKO", "KO/TKO": return "KO/TKO"
		"SUB", "FIN": return I18n.t("FIN.")
		"DEC": return I18n.t("DEC.")
	return method if method != "" else "—"


## Um corner do confronto: o rosto e, por baixo, o ranking, o primeiro nome pequeno, o sobrenome
## grande e a bandeira com o cartel. `right`: o corner azul, alinhado à direita.
func _corner(w: GameWorld, b: Bout, side: int, winner: int, right: bool) -> Control:
	var fid := b.a if side == 0 else b.b
	var f := w.fighter(fid)
	var col := UIKit.vbox(0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f == null:
		return col
	var lost := winner >= 0 and winner != fid
	var al := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	var top := UIKit.hbox(6)
	top.alignment = BoxContainer.ALIGNMENT_END if right else BoxContainer.ALIGNMENT_BEGIN
	var pic := FightKit.portrait(w, f, 72)
	var badge := UIKit.vbox(4)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if winner == fid:
		badge.add_child(AthleteKit.result_square("V", 28))
	elif lost:
		badge.add_child(AthleteKit.result_square("D", 28))
	# O movimento é desta luta, mesmo ao rever semanas antigas.
	badge.add_child(BoutMovement.make(b, side, 18, true, b.title))
	if right:
		top.add_child(badge)
		top.add_child(pic)
	else:
		top.add_child(pic)
		top.add_child(badge)
	col.add_child(top)
	var ranks := BoutMovement.ranks(b, side)
	var rk := Report.rank_label(ranks[1], f) if not ranks.is_empty() and not Report.voided(b) else I18n.t("Sem registro")
	var r := UIKit.label(rk, "Caps", true)
	r.name = "RankAtFight"
	r.horizontal_alignment = al
	col.add_child(r)
	var first := f.first.get_slice(" ", 0) if not f.family_first else f.last
	var fl := UIKit.label(first, "Small")
	fl.uppercase = true
	fl.horizontal_alignment = al
	fl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	fl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(fl)
	var ln := UIKit.label(f.short_name() if not f.family_first else f.first, "H3")
	ln.uppercase = true
	ln.horizontal_alignment = al
	ln.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	col.add_child(UIKit.fit_font(ln, 15))
	var rec := UIKit.hbox(6)
	rec.alignment = BoxContainer.ALIGNMENT_END if right else BoxContainer.ALIGNMENT_BEGIN
	var fg := UIKit.flag(f.nation, 22)
	fg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rl := UIKit.label(f.record_text(), "Muted")
	if right:
		rec.add_child(rl)
		rec.add_child(fg)
	else:
		rec.add_child(fg)
		rec.add_child(rl)
	col.add_child(rec)
	if lost:
		pic.modulate = Color(1, 1, 1, 0.65)
	var tap := UIKit.tap_row(col, UIManager.push.bind("fighter", {"id": fid}), "RowPanel")
	var flat := StyleBoxEmpty.new()
	tap.add_theme_stylebox_override(&"panel", flat)
	tap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tb := tap.find_child("Tap", true, false) as Button
	if tb != null:
		tb.accessibility_name = I18n.t("Ficha") + ": " + f.display_name() + (" · " + I18n.t("Vitória") if winner == fid else "")
	tap.set_meta(&"studio_fighter", fid)
	tap.set_meta(&"studio_won", winner == fid)
	return tap


static func _studio() -> GDScript:
	if _studio_runtime == null:
		_studio_runtime = load("res://scripts/ui/studio/studio_ui.gd")
	return _studio_runtime
