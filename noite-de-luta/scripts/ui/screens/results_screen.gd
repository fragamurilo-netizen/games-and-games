extends BaseScreen
## Central de resultados: todas as noites de uma semana, da liga ao circuito regional, com o
## resultado de cada luta. É como o fã acompanha quem está subindo antes de chegar à elite.

static var _studio_runtime: GDScript
const Report := preload("res://scripts/systems/post_fight_report.gd")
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
	c.add_child(UIKit.button("CagePulse TV", "InkButton", func(): UIManager.push("highlights")))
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
		return UIKit.section_header("%s · %s" % [ev.name, tier], "Card", UIManager.push.bind("event", {"id":ev.id})), first, 5)


## Uma ficha por corner: em decisão B, empate ou luta anulada nenhum toque é
## desviado para A. Os resultados históricos vêm do combate, nunca do ranking atual.
static func _winner(b: Bout) -> int:
	if Report.voided(b):
		return -1
	var id := int(b.result.get("winner_id", -1))
	return id if id >= 0 and b.has(id) else -1


func _bulletin(w: GameWorld, b: Bout, s: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"RowPanel"
	_studio().apply_scope(panel, s)
	panel.set_meta(&"studio_bout", b.id)
	var body := UIKit.vbox(5)
	panel.add_child(body)
	var meta: Array[String] = []
	if b.main_event: meta.append(I18n.t("Luta principal"))
	meta.append(Matchmaker.division_short(b.division))
	meta.append(I18n.t("%d rounds") % b.rounds)
	var rematch := EventKit.rematch_text(w, b)
	if rematch != "": meta.append(rematch)
	if not (b.weigh.get("missed", []) as Array).is_empty(): meta.append(I18n.t("Peso combinado"))
	var tag := EventKit.bout_tag(w, b)
	if String(tag[0]) != "": meta.append(String(tag[0]))
	body.add_child(UIKit.label(" · ".join(meta), "Caps", true))
	var winner := _winner(b)
	for i in 2:
		var fid := b.a if i == 0 else b.b
		var f := w.fighter(fid)
		if f == null: continue
		# 3.36: o lutador numa linha de lista (foto, nome, país · ranking · cartel, setinha e o
		# quadradinho do resultado), sem a caixa de botão em volta de cada nome.
		var row := UIKit.hbox(10)
		var stripe := ColorRect.new()
		stripe.color = UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE
		stripe.custom_minimum_size.x = 4
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(stripe)
		row.add_child(FightKit.portrait(w, f, 48))
		var copy := UIKit.vbox(0)
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var nm := UIKit.label(f.display_name(), "H3")
		nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		copy.add_child(nm)
		copy.add_child(UIKit.label("%s · %s · %s" % [f.nation, w.rank_text(f), f.record_text()], "Muted"))
		row.add_child(copy)
		# 3.35: depois da noite, a setinha de quanto ele andou no ranking (só na semana mais nova:
		# a comparação é com o ranking de antes da última virada).
		if _wk >= w.week - 1:
			var mv := AthleteKit.rank_move(w, f, 20)
			if mv != null:
				row.add_child(mv)
		if winner == fid:
			row.add_child(AthleteKit.result_square("V", 40))
		elif winner >= 0:
			row.add_child(AthleteKit.result_square("D", 40))
		var line := UIKit.tap_row(row, UIManager.push.bind("fighter", {"id":fid}), "RowPanel")
		# O estilo do boletim desenha caixa em volta das linhas; aqui fica só o filete de baixo.
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color(0, 0, 0, 0)
		flat.border_color = Color(0.5, 0.5, 0.5, 0.18) if i == 0 else Color(0, 0, 0, 0)
		flat.border_width_bottom = 1
		flat.content_margin_top = 6
		flat.content_margin_bottom = 6
		line.add_theme_stylebox_override(&"panel", flat)
		var tap := line.get_node_or_null("Tap") as Button
		if tap != null:
			tap.accessibility_name = I18n.t("Ficha") + ": " + f.display_name() + (" · " + I18n.t("Vitória") if winner == fid else "")
			tap.tooltip_text = tap.accessibility_name
		line.set_meta(&"studio_fighter", fid)
		line.set_meta(&"studio_won", winner == fid)
		body.add_child(line)
	var method := String(b.result.get("method", ""))
	var detail := AthleteKit.method_text(String(b.result.get("detail", "")), method)
	if Report.voided(b): detail = I18n.t("Sem resultado")
	elif winner < 0: detail = I18n.t("Empate")
	var rd := int(b.result.get("round", b.rounds))
	var tm := float(b.result.get("time", 300.0))
	if method in ["DEC", "EMP"]: rd = b.rounds; tm = 300.0
	var score := UIKit.label("R%d  ·  %s  ·  %s" % [rd, Fmt.elapsed(tm), detail], "Small", true)
	_studio().number(score, s)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.add_child(score)
	if method == "DEC" or b.result.has("ballots") or (winner < 0 and not (b.result.get("cards", []) as Array).is_empty()):
		body.add_child(UIKit.label(I18n.t("Juízes: %s") % FightKit.cards_text(b), "Small", true))
	if not b.reel.is_empty():
		_studio().button(body, s, I18n.t("CagePulse TV"), UIManager.push.bind("replay", {"bout": b.id}), "secondary")
	return panel


static func _studio() -> GDScript:
	if _studio_runtime == null:
		_studio_runtime = load("res://scripts/ui/studio/studio_ui.gd")
	return _studio_runtime
